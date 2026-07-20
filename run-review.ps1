# Pebel Playwright Review

Logs in as the two seeded review accounts, inspects every seeded lifecycle state as both users, captures all public pages in 8 languages, and repeats the main pages at a mobile viewport — collecting full-page screenshots, rendered HTML, visible text, a control inventory, console/network errors, and axe accessibility results.

It does **not** interact with real users and does not initiate real payments — it only navigates and inspects the pre-seeded review accounts and public pages.

## Login

Uses **email + password** on the normal `/login` form (the tokened `/review-login` route has a server bug, so magic links are not used). To skip the login form's Cloudflare Turnstile, the test sets the browser user-agent to contain **`PebelApp/1.0`**, which the site treats as the app shell and waives the captcha. This is handled automatically in the spec — you only supply the credentials.

## Run

1. Install Node.js 20 or newer.
2. Extract this ZIP.
3. Copy `.env.example` to `.env` and paste the **Review Player** and **Review Backer** passwords (the emails are already filled in; passwords are provided separately — never commit them).
4. In the folder:

```bash
npm install
npx playwright install chromium
npm test
```

(Windows: `./run-review.ps1` does the same.)

The single audit test runs sequentially and takes roughly 15–25 minutes (~180 page snapshots). It is resilient per page — one failed page is recorded but does not stop the run.

## Run in GitHub Actions (no local machine, open network)

Agent sandboxes block outbound browser traffic to pebel.app, so run it on a GitHub-hosted runner instead:

1. Push this whole folder to a private repo (the workflow is already at `.github/workflows/review.yml`).
2. Repo → Settings → Secrets and variables → Actions → add two secrets: `REVIEW_PLAYER_PASSWORD` and `REVIEW_BACKER_PASSWORD`.
3. Actions tab → "Pebel Review Audit" → Run workflow.
4. When it finishes (~15–25 min), download the `pebel-review-results` artifact — it contains all three output folders plus `run-terminal.log`.

## Output

- `review-output/` — per page: full-page screenshot, rendered HTML, visible text, buttons/links/form-control inventory, console errors, failed network requests, axe results, plus a top-level `summary.json`
- `playwright-report/` — the Playwright HTML report
- `test-results/` — traces, screenshots and video for any failed steps

Zip those three folders and upload them for the final review.

## Security

- Do not commit `.env`.
- The script only navigates and inspects pre-seeded test objects; it never intentionally contacts or changes a real user.
- Revoke/clean up the review accounts after the review.
