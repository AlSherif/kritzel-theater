# The website, stage 1

`kritzeltheater.app`: what the app does, the privacy policy, the allowance terms, help and the imprint, in German
(`de/`) and English (`en/`). Plain HTML and one stylesheet: no scripts, no cookies, no trackers, no outside fonts or
images (plan [privacy-and-store-texts](../docs/plans/m5-easy-ai-access-content-safety-8-privacy-and-store-texts.md)).

- **Build:** `python3 scripts/build_website.py` writes `build/website/`, filling the imprint's fields
  (`{{name}}`, `{{street}}`, …) from [`assets/legal/impressum.json`](../assets/legal/impressum.json), the file the
  app's "About and legal" reads too. A block `<!--if:phone-->…<!--end:phone-->` stays only when the field is set.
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
1. Fill every `<<…>>` in `assets/legal/impressum.json`: name, street, postal code, city, phone (or `""`), VAT ID
   (or `""`), the data protection authority of your state (for the privacy policy), and `ukRepresentative` once one is
   appointed. `python3 scripts/check_release_texts.py --strict` must pass; the deploy job runs it.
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
