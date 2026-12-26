# The website, stage 1

`kritzeltheater.app`: what the app does, the privacy policy, the allowance terms, help and the imprint, in German
(`de/`) and English (`en/`). Plain HTML and one stylesheet: no scripts, no cookies, no trackers, no outside fonts or
images (plan [privacy-and-store-texts](../docs/plans/m5-easy-ai-access-content-safety-8-privacy-and-store-texts.md)).

- **Build:** `python3 scripts/build_website.py` writes `build/website/`, filling the imprint's fields
  (`{{name}}`, `{{street}}`, …) from [`assets/legal/impressum.json`](../assets/legal/impressum.json), the file the
  app's "About and legal" reads too, with the git-ignored `assets/legal/impressum.local.json` merged over it when it
  exists. A block `<!--if:phone-->…<!--end:phone-->` stays only when the field is set.
- **The owner's private details are never committed** (the repository is public; owner, 2026-12-26). The committed
  `impressum.json` keeps the `<<…>>` placeholders in `name`, `street`, `postalCode`, `city` and `phone`; the values come
  from the repository secrets in GitHub Actions and from the git-ignored `impressum.local.json` locally, which
  `python3 scripts/write_impressum_local.py` writes from the environment variables of the same names (or write it by
  hand: a JSON object with only those fields). `python3 scripts/check_release_texts.py` fails on every change if a
  real value lands in a private field of the committed file or the local file stops being git-ignored.
- **Check:** `python3 scripts/check_website.py` (well-formed pages, both languages, links inside the site exist, no
  request to another server, outside links only to the allowlist in the script). CI runs it in `checks` and in
  `.github/workflows/pages.yml`.
- **Look at it:** `python3 scripts/build_website.py && python3 -m http.server -d build/website 8000`, then
  <http://localhost:8000/>.
- **Pages the app and the store texts link to:** `de/datenschutz.html`, `de/bedingungen.html`, `de/hilfe.html`,
  `de/impressum.html` and `en/privacy.html`, `en/terms.html`, `en/support.html`, `en/imprint.html`
  (`lib/app/about_screen.dart`, `fastlane/metadata/ios/*/…_url.txt`; tests keep them in step).
- The texts were drafted without legal review (the owner accepted the risk, 2026-12-21); the drafts behind them are
  in [`docs/legal/`](../docs/legal/).

## Owner steps before publishing
1. The Impressum's private details go into **repository secrets**, never into a file in git: Settings → Secrets and
   variables → Actions → **Secrets** (not Variables) → New repository secret, once per name:

   | Secret | Value |
   |---|---|
   | `IMPRESSUM_NAME` | Your name as in the Gewerbe registration |
   | `IMPRESSUM_STREET` | Street and number |
   | `IMPRESSUM_POSTAL_CODE` | Postal code |
   | `IMPRESSUM_CITY` | City |
   | `IMPRESSUM_PHONE` | Phone as it should appear, e.g. `+49 30 1234567`; leave the secret out to show none |
   | `IMPRESSUM_VAT_ID` | Optional: the VAT ID; set it here or commit it in `impressum.json` |
   | `IMPRESSUM_SUPERVISORY_AUTHORITY` | Optional: the data protection authority of your state; set it here or commit it |

   The public fields stay committed in `assets/legal/impressum.json`: `email`, `website`, `source`, `country`,
   `ukRepresentative` (once one is appointed), and `vatId` and `supervisoryAuthority` unless their secrets are set.
   Replace their `<<…>>` there (`vatId` as `""` while you have none). Then run the workflow "Pages" (Actions → Pages →
   Run workflow, on `main`): on `main` it writes the secrets into `impressum.local.json` and runs
   `python3 scripts/check_release_texts.py --strict` before it builds and deploys. A release tag's CI run does the
   same.
   **Store builds** are made on your machine: first write the local file, either with the variables
   (`IMPRESSUM_NAME=… IMPRESSUM_STREET=… IMPRESSUM_POSTAL_CODE=… IMPRESSUM_CITY=… IMPRESSUM_PHONE=…
   python3 scripts/write_impressum_local.py`) or by hand, then build; the app bundles the file when it exists
   (`pubspec.yaml` names the folder `assets/legal/`) and shows the placeholders without it; `python3
   scripts/check_release_bundle.py <apk|aab|ipa>` fails a store build that lacks it or still shows a placeholder. Never
   `git add -f` it.
2. Turn off "Temporary Output Storage" in the OpenRouter organisation account (the privacy policy says it is off) and
   make sure the e-mail address `hello@kritzeltheater.app` receives mail.
3. Enable GitHub Pages for the repository with the source "GitHub Actions" (Settings → Pages), and set the repository
   variable `PAGES_ENABLED` to `true` (Settings → Secrets and variables → Actions → Variables). The next push to
   `main` that touches the website deploys it (or run the workflow "Pages" by hand).
4. Custom domain: enter `kritzeltheater.app` under Settings → Pages, then at the registrar set the apex records
   (`A` 185.199.108.153, 185.199.109.153, 185.199.110.153, 185.199.111.153 and `AAAA` 2606:50c0:8000::153,
   2606:50c0:8001::153, 2606:50c0:8002::153, 2606:50c0:8003::153) and `www` as a `CNAME` to `alsherif.github.io`;
   verify the domain for the account, then tick "Enforce HTTPS". Check the addresses against GitHub's documentation
   ("Managing a custom domain for your GitHub Pages site") when you do it.
5. Later: the redirect domains, and links to the store listings once they exist.
