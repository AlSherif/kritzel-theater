#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Start a release APK on an emulator and prove that it runs past its start, native code included (platform.yml, job
`android-release`; TASKS.md, "Follow-up of the release crash fix (2026-12-22)").

A release build has no Dart VM service, so the integration tests can't drive it. This script works from outside:

1. installs the APK freshly, starts it, and answers the first-start question with "Later" (the button found by its
   label in `uiautomator dump`; the label comes from lib/core/l10n/app_*.arb);
2. the start screen then speaks its hint by itself in the app's own voice: the ONNX Runtime loads the voice's models
   and runs them, which is where R8's renaming broke the release build (a crash in ai.onnxruntime.OrtSession.run);
3. waits for the voice's WAV clip in the app's cache (lib/features/audio/voices/data/clip_cache.dart): it is written
   only after a model ran and its answer came back to Dart;
4. waits HOLD seconds more, then judges the process and logcat.

Passes only when the clip is there, the process that was started still runs, and logcat shows no crash of the app and no
plugin that failed to register. An "isn't responding" or "keeps stopping" dialog is only tapped away, whoever it is about:
a launcher that hung while the emulator booted says nothing about the app (Platform run 53139228494, where its dialog lay
over the first-start question in both attempts), and whether the app itself hung or crashed is read from logcat and its
process. So a native abort, a Java crash, a Dart start that never draws and an ONNX failure the
app would hide (it falls back to the system's voice) all fail. A crash or a hang (ANR) of the app fails at once; an attempt without a crash
and without the clip is repeated once from a fresh install (a slow or disturbed emulator).

Needs an emulator image whose adb can become root (`google_apis`, not `google_apis_playstore`): the app's cache of a
release build is readable only to root.

    python3 .github/scripts/check_release_start.py <serial> <apk> <evidence folder>
    python3 .github/scripts/check_release_start.py --self-test

Writes logcat, the last screen (PNG) and the last UI dump per attempt and `results.txt` into the evidence folder. Python 3,
standard library only.
"""
import contextlib
import io
import json
import re
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ElementTree
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = "app.kritzeltheater.kritzel_theater"
CLIPS = f"/data/data/{PACKAGE}/cache/theater/voice-clips"
LABEL_KEY = "lookFirstStartLater"
LIMIT = 300  # seconds for one attempt, from the app's start to the clip
HOLD = 15  # seconds the app must go on after the clip
ATTEMPTS = 2
MIN_CLIP = 1000  # bytes: more than a WAV header

CRASHED = "crashed"  # proven: fail at once
UNPROVEN = "unproven"  # no crash seen, but the proof is missing: one more attempt
PASSED = "passed"


# --- judging (pure) ---------------------------------------------------------------------------------------------------

LOG_LINE = re.compile(r"^\d\d-\d\d \d\d:\d\d:\d\d\.\d+ +(?P<pid>\d+) +\d+ (?P<level>[VDIWEF]) (?P<tag>.*?) *: (?P<text>.*)$")


def started_pids(logcat):
    """The app's processes whose start the ActivityManager logged."""
    return {int(pid) for pid in re.findall(rf"Start proc (\d+):{re.escape(PACKAGE)}/", logcat)}


def crash_lines(logcat, pids):
    """The logcat lines that show a crash or a hang of the app (its processes [pids]) or a plugin that didn't register."""
    package = re.escape(PACKAGE)
    own = started_pids(logcat) | set(pids)
    about_app = re.compile(
        rf">>> {package} <<<"  # debuggerd's tombstone header
        rf"|Process: {package}, PID: \d+"  # AndroidRuntime, below FATAL EXCEPTION
        rf"|ANR in {package}(?![\w.])"  # ActivityManager: the app didn't respond
        rf"|Process {package} \(pid \d+\) has died")  # ActivityManager
    in_app = re.compile(
        r"JNI DETECTED ERROR IN APPLICATION|Fatal signal \d+|FATAL EXCEPTION"
        r"|Error registering plugin|Tried to automatically register plugins")
    found = []
    for line in logcat.splitlines():
        match = LOG_LINE.match(line)
        if not match:
            continue
        if about_app.search(match["text"]) or (int(match["pid"]) in own and in_app.search(match["text"])):
            found.append(line)
    return found


def judge(logcat, first_pid, last_pid, clips, answered):
    """(PASSED | CRASHED | UNPROVEN, reasons) of one attempt.

    [first_pid], [last_pid]: the app's process after its start and at the end (None: none); [clips]: the sizes of the
    voice's clips in bytes; [answered]: the first-start question was seen and answered."""
    crashes = crash_lines(logcat, [pid for pid in (first_pid, last_pid) if pid])
    if crashes:
        return CRASHED, [f"logcat: {line}" for line in crashes[:8]]
    if first_pid is not None and last_pid is None:
        return CRASHED, [f"the app's process {first_pid} is gone at the end"]
    if first_pid is not None and last_pid != first_pid:
        return CRASHED, [f"the app's process changed from {first_pid} to {last_pid}: it ended and was started again"]
    if first_pid is None:
        return UNPROVEN, ["the app's process was never seen"]
    if first_pid not in started_pids(logcat):
        return UNPROVEN, ["logcat doesn't hold the app's start, so a crash could be missing from it too"]
    if not any(size >= MIN_CLIP for size in clips):
        question = "was answered" if answered else "was never seen (did its label or the first start change?)"
        return UNPROVEN, [f"no voice clip in {CLIPS}: the ONNX Runtime ran no model; the first-start question {question}"]
    return PASSED, [f"process {first_pid} alive, {len(clips)} voice clip(s) of {', '.join(map(str, clips))} bytes "
                    "rendered by the ONNX Runtime, no crash in logcat"]


def nodes(dump):
    """(attributes, middle (x, y)) of the nodes with an area in the uiautomator [dump]; none if it can't be read."""
    start = dump.find("<?xml")
    end = dump.rfind("</hierarchy>")
    if start < 0 or end < 0:
        return []
    try:
        tree = ElementTree.fromstring(dump[start:end + len("</hierarchy>")].encode("utf-8"))
    except ElementTree.ParseError:
        return []
    found = []
    for node in tree.iter("node"):
        box = re.fullmatch(r"\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]", node.get("bounds", ""))
        if box:
            left, top, right, bottom = map(int, box.groups())
            if right > left and bottom > top:
                found.append((node.attrib, ((left + right) // 2, (top + bottom) // 2)))
    return found


def button_centre(dump, labels):
    """The middle (x, y) of the node in the uiautomator [dump] that is called one of [labels]; None without one."""
    for node, centre in nodes(dump):
        if labels & {line.strip() for key in ("content-desc", "text") for line in node.get(key, "").split("\n")}:
            return centre
    return None


def error_dialog(dump):
    """(title, middle of the button that sends it away) of the system's dialog about an app that hangs or crashed, if
    the [dump] shows one: "Wait" where it is offered, otherwise "Close app"."""
    system = {node.get("resource-id", ""): (node.get("text", ""), centre)
              for node, centre in nodes(dump) if node.get("package") == "android"}
    for button in ("android:id/aerr_wait", "android:id/aerr_close"):
        if button in system:
            return system.get("android:id/alertTitle", ("a dialog", None))[0], system[button][1]
    return None


def later_labels():
    labels = {json.loads(path.read_text(encoding="utf-8")).get(LABEL_KEY)
              for path in (ROOT / "lib" / "core" / "l10n").glob("app_*.arb")} - {None}
    if not labels:
        sys.exit(f"no {LABEL_KEY} in lib/core/l10n/app_*.arb: adapt this script to the app's first start")
    return labels


# --- the emulator -----------------------------------------------------------------------------------------------------

class DeviceLost(Exception):
    """The emulator dropped off adb: nothing is proven about the app."""


class Device:
    """The emulator over adb. Every call is bounded; a call that fails answers with what it printed."""

    def __init__(self, serial):
        self.serial = serial

    def adb(self, *args, timeout=60):
        """(exit code, output) of `adb -s <serial> <args>`; -1 after [timeout]."""
        try:
            done = subprocess.run(["adb", "-s", self.serial, *args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  timeout=timeout)
        except subprocess.TimeoutExpired:
            return -1, f"adb {' '.join(args[:3])}: no answer within {timeout} s"
        return done.returncode, done.stdout.decode("utf-8", "replace")

    def shell(self, command, timeout=60):
        return self.adb("shell", command, timeout=timeout)[1]

    def become_root(self):
        self.adb("root")
        # adbd restarts as root: the connection is gone for a moment.
        for _ in range(15):
            self.adb("wait-for-device")
            user = self.shell("id -u").strip()
            if user == "0":
                return
            time.sleep(2)
        sys.exit(f"adb is not root on {self.serial} (id -u: {user!r}); use a google_apis image")

    def install(self, apk):
        self.adb("uninstall", PACKAGE)
        code, output = self.adb("install", str(apk), timeout=300)
        return None if code == 0 else output.strip()

    def start(self):
        self.shell("logcat -G 16M; logcat -b all -c")
        # For dialogs from now on; one that is there already stays (watch taps it away).
        self.shell("settings put global hide_error_dialogs 1")
        return self.shell(f"am start -n {PACKAGE}/.MainActivity")

    def pid(self):
        # "pidof" answers nothing for no process; the "end" tells that from an emulator that doesn't answer.
        for _ in range(5):
            output = self.shell(f"pidof {PACKAGE}; echo end").split()
            if output[-1:] == ["end"]:
                return int(output[0]) if output[0].isdigit() else None
            time.sleep(2)
        raise DeviceLost("the emulator doesn't answer")

    def clips(self):
        listed = self.shell(f"stat -c %s {CLIPS}/*.wav 2>/dev/null")
        return [int(line) for line in listed.split() if line.isdigit()]

    def ui(self):
        # Empty when no dump was written now (e.g. "could not get idle state" while something moves).
        path = "/data/local/tmp/release-start-ui.xml"
        return self.shell(f"rm -f {path}; uiautomator dump {path} >/dev/null 2>&1; cat {path} 2>/dev/null")

    def tap(self, x, y):
        self.shell(f"input tap {x} {y}")

    def logcat(self):
        code, output = self.adb("logcat", "-d", "-v", "threadtime", "-b", "main,system,crash", timeout=120)
        if code != 0:
            raise DeviceLost("logcat can't be read")
        return output

    def screenshot(self, path):
        try:
            with open(path, "wb") as file:
                subprocess.run(["adb", "-s", self.serial, "exec-out", "screencap", "-p"], stdout=file, timeout=60)
        except subprocess.TimeoutExpired:
            pass


def attempt(device, apk, labels, evidence, **clocks):
    """One fresh install and start, judged; the evidence goes to files that start with [evidence]."""
    try:
        return watch(device, apk, labels, evidence, **clocks)
    except DeviceLost as lost:
        return UNPROVEN, [str(lost)]


def watch(device, apk, labels, evidence, clock=time.monotonic, sleep=time.sleep):
    failed = device.install(apk)
    if failed is not None:
        return UNPROVEN, [f"the install failed: {failed}"]
    print(device.start().strip())
    begin = clock()
    first = None
    answered = False
    asked = True  # still looking for the first-start question
    dialogs = []  # the titles of the system's error dialogs that were tapped away
    dump = ""
    while clock() - begin < LIMIT:
        pid = device.pid()
        if first is None:
            first = pid
        elif pid != first:
            break
        if any(size >= MIN_CLIP for size in device.clips()):
            break
        if first is not None and asked:
            # Only what is on the screen now: a tap on an old dump's "Later" would hit the start screen behind it.
            fresh = device.ui()
            dump = fresh or dump
            dialog = error_dialog(fresh)
            centre = button_centre(fresh, labels)
            if dialog:
                print(f"{clock() - begin:.0f}s: the system's dialog '{dialog[0]}' is there, sending it away")
                device.tap(*dialog[1])
                dialogs.append(dialog[0])
            elif centre:
                print(f"{clock() - begin:.0f}s: the first-start question is there, tapping 'Later' at {centre}")
                device.tap(*centre)
                answered = True
            elif answered and fresh:
                asked = False
        sleep(3)
    waited = clock() - begin
    # Lets the clip play, and a crash right after it (or a tombstone still being written) reach logcat.
    sleep(HOLD)
    last = device.pid()
    clips = device.clips()
    logcat = device.logcat()
    Path(f"{evidence}-logcat.txt").write_text(logcat, encoding="utf-8")
    Path(f"{evidence}-ui.xml").write_text(dump, encoding="utf-8")
    device.screenshot(f"{evidence}-screen.png")
    verdict, reasons = judge(logcat, first, last, clips, answered)
    if dialogs:
        reasons.append(f"{len(dialogs)} dialog(s) of the system sent away: {', '.join(sorted(set(dialogs)))}")
    return verdict, reasons + [f"watched for {waited:.0f} s + {HOLD} s"]


def check(device, apk, labels, folder, **clocks):
    """Up to ATTEMPTS attempts; only an unproven one is repeated. True when the app runs past its start."""
    folder.mkdir(parents=True, exist_ok=True)
    device.become_root()
    lines = []
    verdict = UNPROVEN
    for number in range(1, ATTEMPTS + 1):
        verdict, reasons = attempt(device, apk, labels, folder / f"attempt-{number}", **clocks)
        lines += [f"attempt {number}: {verdict}", *(f"  {reason}" for reason in reasons)]
        if verdict != UNPROVEN:
            break
    (folder / "results.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    if verdict != PASSED:
        print(f"::error::The release APK does not run past its start ({verdict}); see the evidence artifact")
    return verdict == PASSED


# --- self-test --------------------------------------------------------------------------------------------------------

# Recorded on an API 34 emulator on 2026-12-22 from the release APK without the ONNX Runtime keep rule (shortened).
RECORDED_CRASH = """\
12-22 19:15:18.781 20237 20259 F kritzel_theater: runtime.cc:699] JNI DETECTED ERROR IN APPLICATION: java_class == null
12-22 19:15:18.781 20237 20259 F kritzel_theater: runtime.cc:699]     in call to GetMethodID
12-22 19:15:18.781 20237 20259 F kritzel_theater: runtime.cc:699]     from boolean[] ai.onnxruntime.OrtSession.run(long, long, long, java.lang.String[], long[], long, java.lang.String[], long, ai.onnxruntime.OnnxValue[], long[], long)
12-22 19:15:18.781 20237 20259 F libc    : Fatal signal 6 (SIGABRT), code -1 (SI_QUEUE) in tid 20259 (flutter-worker-), pid 20237 (kritzel_theater)
12-22 19:15:18.992 20294 20294 F DEBUG   : Cmdline: app.kritzeltheater.kritzel_theater
12-22 19:15:18.992 20294 20294 F DEBUG   : pid: 20237, tid: 20259, name: flutter-worker-  >>> app.kritzeltheater.kritzel_theater <<<
12-22 19:15:19.001   554 20299 W ActivityTaskManager:   Force finishing activity app.kritzeltheater.kritzel_theater/.MainActivity
12-22 19:15:19.024   554   933 I ActivityManager: Process app.kritzeltheater.kritzel_theater (pid 20237) has died: prcp CRE 
"""
# Written by hand in logcat's format (no release start was recorded before this job existed): a good start beside
# another app's crash, which must not count.
GOOD_START = """\
--------- beginning of main
01-01 10:00:00.100   554   933 I ActivityManager: Start proc 4242:app.kritzeltheater.kritzel_theater/u0a190 for next-top-activity {app.kritzeltheater.kritzel_theater/app.kritzeltheater.kritzel_theater.MainActivity}
01-01 10:00:01.100  4242  4242 I flutter : Using the Impeller rendering backend.
01-01 10:00:02.000  3000  3001 F libc    : Fatal signal 11 (SIGSEGV), code 1 (SEGV_MAPERR) in tid 3001 (binder), pid 3000 (com.android.foo)
01-01 10:00:02.100  3005  3005 F DEBUG   : pid: 3000, tid: 3001, name: binder  >>> com.android.foo <<<
01-01 10:00:02.200  3000  3000 E AndroidRuntime: FATAL EXCEPTION: main
01-01 10:00:02.200  3000  3000 E AndroidRuntime: Process: com.android.foo, PID: 3000
01-01 10:00:02.300   554   933 I ActivityManager: Process com.android.foo (pid 3000) has died: fg  TOP 
"""
JAVA_CRASH = GOOD_START + """\
01-01 10:00:03.000  4242  4242 E AndroidRuntime: FATAL EXCEPTION: main
01-01 10:00:03.000  4242  4242 E AndroidRuntime: Process: app.kritzeltheater.kritzel_theater, PID: 4242
01-01 10:00:03.000  4242  4242 E AndroidRuntime: java.lang.NoSuchMethodError: no static method
"""
# The line as the ActivityManager writes it, by hand: run 53139228494's launcher hung before logcat was cleared.
LAUNCHER_HANGS = GOOD_START + """\
01-01 10:00:02.500   554   933 E ActivityManager: ANR in com.google.android.apps.nexuslauncher (com.google.android.apps.nexuslauncher/.NexusLauncherActivity)
"""
APP_HANGS = GOOD_START + """\
01-01 10:00:09.500   554   933 E ActivityManager: ANR in app.kritzeltheater.kritzel_theater (app.kritzeltheater.kritzel_theater/.MainActivity)
"""
PLUGIN_MISSING = GOOD_START + """\
01-01 10:00:01.000  4242  4242 E GeneratedPluginRegistrant: Error registering plugin flutter_onnxruntime, com.masicai.flutteronnxruntime.FlutterOnnxruntimePlugin
"""


def question(label):
    return ("<?xml version='1.0' encoding='UTF-8' standalone='yes' ?><hierarchy rotation=\"0\">"
            '<node text="" content-desc="" bounds="[0,0][1080,2400]">'
            '<node text="" content-desc="For little ones&#10;Later on" bounds="[40,500][520,900]" />'
            f'<node text="" content-desc="{label}" bounds="[400,2200][680,2300]" /></node></hierarchy>')


def system_dialog(title, buttons=("close", "wait")):
    """The dialog of Platform run 53139228494 (shortened): uiautomator sees only it, not the app behind it."""
    bounds = {"close": "[70,1174][1010,1300]", "wait": "[70,1300][1010,1426]"}
    return ("<?xml version='1.0' encoding='UTF-8' standalone='yes' ?><hierarchy rotation=\"0\">"
            '<node text="" resource-id="" package="android" content-desc="" bounds="[28,983][1052,1489]">'
            f'<node text="{title}" resource-id="android:id/alertTitle" package="android" bounds="[133,1072][947,1135]" />'
            + "".join(f'<node text="" resource-id="android:id/aerr_{button}" package="android" bounds="{bounds[button]}" />'
                      for button in buttons) + "</node></hierarchy>")


class FakeDevice:
    """An app that asks its question, then renders a clip, unless [breaks] says where it goes wrong."""

    def __init__(self, breaks=()):
        self.breaks = list(breaks)  # one entry per install; missing: a good start
        self.now = 0.0
        self.installs = 0
        self.rooted = False

    def clock(self):
        return self.now

    def sleep(self, seconds):
        self.now += seconds

    def become_root(self):
        self.rooted = True

    def install(self, apk):
        self.mode = self.breaks[self.installs] if self.installs < len(self.breaks) else "good"
        self.installs += 1
        self.tapped = None
        self.dialog = {"launcher hangs": "Pixel Launcher isn't responding",
                       "launcher hangs for good": "Pixel Launcher isn't responding",
                       "app hangs": "Kritzel-Theater isn't responding"}.get(self.mode)
        return "INSTALL_FAILED" if self.mode == "install" else None

    def start(self):
        self.started = self.now
        return "Starting: Intent"

    def _since_tap(self):
        return -1 if self.tapped is None else self.now - self.tapped

    def _dead(self):
        return self.mode == "at start" and self.now - self.started > 2 or self.mode == "in the model" and self._since_tap() > 5

    def pid(self):
        if self.mode == "restart" and self._since_tap() > 5:
            return 4300
        if self.mode == "lost" and self._since_tap() > 5:
            raise DeviceLost("the emulator doesn't answer")
        return None if self._dead() else 4242

    def clips(self):
        assert self.rooted
        good = self.mode in ("good", "late crash", "launcher hangs", "app hangs") and self._since_tap() > 8
        return [180044] if good else [44] if self.mode == "silent" else []

    def ui(self):
        # No dump while the app starts and for a while after the tap, as from a screen that moves.
        if self.now - self.started < 6 or 0 <= self._since_tap() < 7:
            return ""
        if self.dialog:
            return system_dialog(self.dialog)
        return question("Later") if self.tapped is None and self.mode != "no question" else question("Library")

    def tap(self, x, y):
        if self.dialog:
            assert (x, y) == (540, 1363), (x, y)
            if self.mode != "launcher hangs for good":
                self.dialog = None
            return
        assert (x, y) == (540, 2250), (x, y)
        assert self.tapped is None, "tapped again where the question is gone"
        self.tapped = self.now

    def logcat(self):
        if self.mode == "late crash":
            return JAVA_CRASH
        if self.mode == "app hangs":
            return APP_HANGS
        return RECORDED_CRASH.replace("20237", "4242") if self._dead() else GOOD_START

    def screenshot(self, path):
        pass


def self_test():
    wrong = 0

    def expect(name, got, wanted):
        nonlocal wrong
        wrong += got != wanted
        print(f"{'ok  ' if got == wanted else 'FAIL'} {name}: {got}" + ("" if got == wanted else f" (expected {wanted})"))

    clip = [180044]
    expect("a good start", judge(GOOD_START, 4242, 4242, clip, True)[0], PASSED)
    expect("the recorded crash of 2026-12-22", judge(RECORDED_CRASH, 20237, None, [], True)[0], CRASHED)
    # Every recorded line that names the crash is enough by itself, also when the process was never seen.
    for line in RECORDED_CRASH.splitlines():
        if re.search(r"JNI DETECTED|Fatal signal|>>>|has died", line):
            expect(f"only '{line[33:80]}…'", judge(line, 20237, 20237, clip, True)[0], CRASHED)
    expect("the recorded crash, process never seen", judge(RECORDED_CRASH, None, None, [], False)[0], CRASHED)
    expect("a Java crash after the clip", judge(JAVA_CRASH, 4242, 4242, clip, True)[0], CRASHED)
    expect("another app hangs", judge(LAUNCHER_HANGS, 4242, 4242, clip, True)[0], PASSED)
    expect("the app hangs", judge(APP_HANGS, 4242, 4242, clip, True)[0], CRASHED)
    expect("a plugin that didn't register", judge(PLUGIN_MISSING, 4242, 4242, clip, True)[0], CRASHED)
    expect("the process is gone", judge(GOOD_START, 4242, None, clip, True)[0], CRASHED)
    expect("the process was restarted", judge(GOOD_START, 4242, 4300, clip, True)[0], CRASHED)
    expect("alive without a clip", judge(GOOD_START, 4242, 4242, [], True)[0], UNPROVEN)
    expect("alive with an empty clip", judge(GOOD_START, 4242, 4242, [44], True)[0], UNPROVEN)
    expect("a logcat without the start", judge("", 4242, 4242, clip, True)[0], UNPROVEN)
    expect("never started", judge("", None, None, [], False)[0], UNPROVEN)

    expect("the button's middle", button_centre(question("Later"), {"Later", "Später"}), (540, 2250))
    expect("the German button", button_centre("UI dumped\n" + question("Später"), {"Later", "Später"}), (540, 2250))
    expect("another screen", button_centre(question("Library"), {"Later"}), None)
    expect("no dump", button_centre("ERROR: could not get idle state.", {"Later"}), None)
    expect("a cut dump", button_centre("<?xml version='1.0' ?><hierarchy><node </hierarchy>", {"Later"}), None)
    launcher = "Pixel Launcher isn't responding"
    expect("a dialog over the app", error_dialog(system_dialog(launcher)), (launcher, (540, 1363)))
    expect("a dialog without Wait", error_dialog(system_dialog("It keeps stopping", ["close"])),
           ("It keeps stopping", (540, 1237)))
    expect("no dialog", error_dialog(question("Later")), None)
    expect("the labels in the app's texts", bool(later_labels()), True)

    # The whole run on a fake device: what the job's exit code will be, and how often it tried.
    for name, breaks, wanted in [
        ("a good app", [], (True, 1)),
        ("closes at start", ["at start"], (False, 1)),
        ("closes when the model runs", ["in the model"], (False, 1)),
        ("crashes after the clip", ["late crash"], (False, 1)),
        ("closes and starts again", ["restart"], (False, 1)),
        ("the voice fails quietly", ["silent", "silent"], (False, 2)),
        ("the question never comes", ["no question", "no question"], (False, 2)),
        ("can't be installed", ["install", "install"], (False, 2)),
        ("the emulator is lost for good", ["lost", "lost"], (False, 2)),
        ("another app's dialog over the question", ["launcher hangs"], (True, 1)),
        ("another app's dialog that stays", ["launcher hangs for good"] * 2, (False, 2)),
        ("the app's own hang, its dialog sent away", ["app hangs"], (False, 1)),
        ("a disturbed first attempt", ["silent"], (True, 2)),
        ("the emulator is lost once", ["lost"], (True, 2)),
        ("a disturbed first attempt, then a crash", ["silent", "in the model"], (False, 2)),
    ]:
        with tempfile.TemporaryDirectory() as folder:
            device = FakeDevice(breaks)
            # Its "::error::" line must not become an annotation of the self-test's own job.
            with contextlib.redirect_stdout(io.StringIO()):
                passed = check(device, "app.apk", {"Later"}, Path(folder), clock=device.clock, sleep=device.sleep)
            written = (Path(folder) / "results.txt").read_text(encoding="utf-8")
        expect(f"run: {name}", (passed, device.installs), wanted)
        expect(f"run: {name}, results.txt", "passed" in written, passed)
    print("self-test FAILED" if wrong else "self-test passed")
    return 1 if wrong else 0


def main():
    if sys.argv[1:] == ["--self-test"]:
        return self_test()
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    serial, apk, folder = sys.argv[1:]
    if not Path(apk).is_file():
        sys.exit(f"{apk}: no such file")
    return 0 if check(Device(serial), apk, later_labels(), Path(folder)) else 1


if __name__ == "__main__":
    sys.exit(main())
