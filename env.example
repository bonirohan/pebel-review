import { test, expect, BrowserContext, Page } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';
import fs from 'fs/promises';
import path from 'path';

const baseURL = process.env.BASE_URL || 'https://pebel.app';

// Password login (the tokened /review-login route has a server bug; the normal
// /login form works). Set the browser UA to contain "PebelApp" so the site
// waives Cloudflare Turnstile for us (isPebelApp() → no captcha needed).
const playerEmail = process.env.PLAYER_EMAIL;
const playerPassword = process.env.PLAYER_PASSWORD;
const backerEmail = process.env.BACKER_EMAIL;
const backerPassword = process.env.BACKER_PASSWORD;

if (!playerEmail || !playerPassword || !backerEmail || !backerPassword) {
  throw new Error('Set PLAYER_EMAIL, PLAYER_PASSWORD, BACKER_EMAIL, BACKER_PASSWORD in .env before running.');
}

const UA_APP_DESKTOP =
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36 PebelApp/1.0';
const UA_APP_MOBILE =
  'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1 PebelApp/1.0';

const OUTPUT = path.resolve('review-output');

const states = [
  ['profile', '/players/review-player'],
  ['draft-listing', '/listing/1cedfb51-297f-4d53-8e15-325746af1785'],
  ['published-single', '/listing/05a7b284-56aa-437e-a60c-074721109199'],
  ['package', '/listing/724bc265-10a1-4ffa-ba1e-350c43f2e53a'],
  ['satellite', '/listing/b0b3e2db-9e9e-4399-bc4d-e97c966ac72c'],
  ['accepted-reservation', '/listing/11e0c46f-5f48-4bc1-9e5e-4165ee37d98d'],
  ['pending-payment', '/listing/3eab0958-c05b-410c-ba54-88b3f99e8ec9'],
  ['active-stake', '/listing/c75bd980-38a3-47c2-9fa0-54f16da2247c'],
  ['awaiting-result', '/listing/295c621e-3392-4f30-9557-b00511418ea6'],
  ['settlement-awaiting-confirmation', '/listing/4f525d0e-d4e7-49b7-be5b-aa0f2b01933e'],
  ['finished-ratable', '/listing/8c5f0cea-d7ca-4cb3-b20a-f0c6e01c4c6b'],
  ['open-dispute', '/listing/3392e01a-24fc-46a7-905c-e5ab2535dcbc'],
  ['dashboard', '/dashboard'],
  ['messages', '/dashboard/messages'],
];

const publicPages = [
  ['home', '/'],
  ['marketplace', '/marketplace'],
  ['community', '/stakers'],
  ['calendar', '/calendar'],
  ['calculator', '/calculator'],
  ['faq', '/faq'],
  ['trust', '/trust'],
  ['disputes', '/dispute'],
  ['terms', '/terms'],
  ['privacy', '/privacy'],
  ['contact', '/contact'],
  ['feedback', '/feedback'],
  ['login', '/login'],
  ['signup', '/signup'],
];

const locales = ['en', 'sv', 'es', 'fr', 'de', 'it', 'et', 'cs'];

async function ensureDir(dir: string) {
  await fs.mkdir(dir, { recursive: true });
}

function safeName(value: string) {
  return value.replace(/[^a-zA-Z0-9._-]+/g, '-').replace(/^-+|-+$/g, '');
}

// Log in through the normal /login form with email + password. The PebelApp UA
// makes the form skip Turnstile, so no captcha step is needed.
async function loginWithPassword(context: BrowserContext, email: string, password: string, role: string) {
  const page = await context.newPage();
  await page.goto(`${baseURL}/login`, { waitUntil: 'domcontentloaded', timeout: 90_000 });
  await page.fill('input[name="email"]', email);
  await page.fill('input[name="password"]', password);
  await page.click('button[type="submit"]');
  await page.waitForURL(/\/dashboard/, { timeout: 60_000 }).catch(async () => {
    const err = await page.locator('.text-signal-loss, .text-signal-loss *').first().innerText().catch(() => '');
    throw new Error(`${role}: login did not reach /dashboard (url=${page.url()}, error="${err}")`);
  });
  await page.waitForTimeout(800);
  await ensureDir(path.join(OUTPUT, role));
  await page.screenshot({ path: path.join(OUTPUT, role, 'login-success.png'), fullPage: true }).catch(() => {});
  await page.close();
}

async function snapshotPage(
  page: Page,
  role: string,
  label: string,
  url: string,
  viewport: 'desktop' | 'mobile',
  locale?: string
) {
  const folder = path.join(OUTPUT, role, viewport, locale || 'default', safeName(label));
  await ensureDir(folder);

  const consoleMessages: Record<string, string>[] = [];
  const pageErrors: string[] = [];
  const failedRequests: Record<string, string>[] = [];

  const onConsole = (msg: any) => consoleMessages.push({ type: msg.type(), text: msg.text() });
  const onPageError = (err: Error) => pageErrors.push(err.stack || err.message);
  const onRequestFailed = (request: any) =>
    failedRequests.push({
      url: request.url(),
      method: request.method(),
      failure: request.failure()?.errorText || 'unknown',
    });

  page.on('console', onConsole);
  page.on('pageerror', onPageError);
  page.on('requestfailed', onRequestFailed);

  let status: number | null = null;
  let title = '';
  let finalUrl = `${baseURL}${url}`;
  let bodyText = '';
  let axeViolationCount: number | null = null;

  try {
    // waitUntil: 'load' (NOT networkidle) — the dashboard/messages pages poll
    // (presence, inbox refresh) and never reach network idle, which would hang
    // the goto for the full timeout. 'load' + a settle wait captures the render.
    let navErr: string | null = null;
    const response = await page
      .goto(`${baseURL}${url}`, { waitUntil: 'load', timeout: 60_000 })
      .catch((e: any) => {
        navErr = `navigation: ${e?.message || String(e)}`;
        return null;
      });
    if (navErr) pageErrors.push(navErr);

    await page.waitForTimeout(1200);

    status = response?.status() ?? null;
    title = await page.title().catch(() => '');
    finalUrl = page.url();
    bodyText = await page.locator('body').innerText().catch(() => '');
    const html = await page.content().catch(() => '');

    const controls = await page
      .locator('button, a, input, select, textarea')
      .evaluateAll((nodes) =>
        nodes.map((node: any) => ({
          tag: node.tagName,
          text: (node.innerText || node.value || node.getAttribute('aria-label') || '').trim(),
          href: node.href || null,
          type: node.type || null,
          disabled: !!node.disabled,
          ariaLabel: node.getAttribute('aria-label'),
          role: node.getAttribute('role'),
        }))
      )
      .catch(() => []);

    let axeResults: any = null;
    try {
      axeResults = await new AxeBuilder({ page }).analyze();
    } catch (error: any) {
      axeResults = { error: error?.message || String(error) };
    }
    axeViolationCount = Array.isArray(axeResults?.violations) ? axeResults.violations.length : null;

    await page.screenshot({ path: path.join(folder, 'page.png'), fullPage: true }).catch(() => {});
    await fs.writeFile(path.join(folder, 'page.html'), html, 'utf-8');
    await fs.writeFile(path.join(folder, 'text.txt'), bodyText, 'utf-8');
    await fs.writeFile(path.join(folder, 'controls.json'), JSON.stringify(controls, null, 2), 'utf-8');
    await fs.writeFile(path.join(folder, 'axe.json'), JSON.stringify(axeResults, null, 2), 'utf-8');
    await fs.writeFile(
      path.join(folder, 'runtime.json'),
      JSON.stringify(
        { requestedUrl: `${baseURL}${url}`, finalUrl, status, title, consoleMessages, pageErrors, failedRequests },
        null,
        2
      ),
      'utf-8'
    );
  } catch (error: any) {
    // Per-page resilience: record the failure and keep the audit going.
    pageErrors.push(`snapshot: ${error?.message || String(error)}`);
    await fs
      .writeFile(path.join(folder, 'runtime.json'), JSON.stringify({ requestedUrl: `${baseURL}${url}`, finalUrl, status, title, consoleMessages, pageErrors, failedRequests }, null, 2), 'utf-8')
      .catch(() => {});
  } finally {
    page.off('console', onConsole);
    page.off('pageerror', onPageError);
    page.off('requestfailed', onRequestFailed);
  }

  return {
    role,
    label,
    viewport,
    locale: locale || 'default',
    requestedUrl: `${baseURL}${url}`,
    finalUrl,
    status,
    title,
    bodyTextLength: bodyText.length,
    consoleErrorCount: consoleMessages.filter((x) => x.type === 'error').length,
    pageErrorCount: pageErrors.length,
    failedRequestCount: failedRequests.length,
    axeViolationCount,
  };
}

async function setLocale(context: BrowserContext, locale: string) {
  await context.addCookies([
    { name: 'pebel_locale', value: locale, domain: 'pebel.app', path: '/', secure: true, sameSite: 'Lax' },
  ]);
}

test('full Pebel seeded-state audit', async ({ browser }) => {
  test.setTimeout(60 * 60_000); // up to 60 min — ~180 snapshots, sequential.
  await ensureDir(OUTPUT);
  const summary: any[] = [];

  const playerContext = await browser.newContext({ viewport: { width: 1440, height: 1000 }, userAgent: UA_APP_DESKTOP });
  const backerContext = await browser.newContext({ viewport: { width: 1440, height: 1000 }, userAgent: UA_APP_DESKTOP });

  await loginWithPassword(playerContext, playerEmail!, playerPassword!, 'player');
  await loginWithPassword(backerContext, backerEmail!, backerPassword!, 'backer');

  for (const [role, context] of [
    ['player', playerContext],
    ['backer', backerContext],
  ] as const) {
    const page = await context.newPage();

    for (const [label, url] of states) {
      summary.push(await snapshotPage(page, role, label, url, 'desktop'));
    }

    // Notification center: inspect without changing data.
    try {
      await page.goto(`${baseURL}/dashboard`, { waitUntil: 'load', timeout: 60_000 });
      await page.waitForTimeout(800);
      const bell = page.getByRole('button', { name: /notifications?|notiser|avisos|benachrichtigungen/i }).first();
      if (await bell.count()) {
        await bell.click().catch(() => {});
        await page.waitForTimeout(400);
        const ndir = path.join(OUTPUT, role, 'desktop', 'default', 'notifications');
        await ensureDir(ndir);
        await page.screenshot({ path: path.join(ndir, 'page.png'), fullPage: true }).catch(() => {});
        await fs.writeFile(path.join(ndir, 'text.txt'), await page.locator('body').innerText().catch(() => ''), 'utf-8');
      }
    } catch { /* best-effort */ }

    await page.close();
  }

  // Public pages in all 8 languages (normal UA — the true web experience).
  const publicContext = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
  const publicPage = await publicContext.newPage();

  for (const locale of locales) {
    await setLocale(publicContext, locale);
    for (const [label, url] of publicPages) {
      summary.push(await snapshotPage(publicPage, 'public', label, url, 'desktop', locale));
    }
  }

  await publicPage.close();
  await publicContext.close();

  // Mobile snapshots for both logged-in sides.
  for (const [role, email, password] of [
    ['player', playerEmail!, playerPassword!],
    ['backer', backerEmail!, backerPassword!],
  ] as const) {
    const mobileContext = await browser.newContext({
      viewport: { width: 390, height: 844 },
      isMobile: true,
      hasTouch: true,
      userAgent: UA_APP_MOBILE,
    });
    await loginWithPassword(mobileContext, email, password, `${role}-mobile`);
    const page = await mobileContext.newPage();
    for (const [label, url] of states) {
      summary.push(await snapshotPage(page, role, label, url, 'mobile'));
    }
    await page.close();
    await mobileContext.close();
  }

  // Public mobile (normal UA).
  const publicMobile = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });
  const mobilePage = await publicMobile.newPage();
  for (const [label, url] of publicPages) {
    summary.push(await snapshotPage(mobilePage, 'public', label, url, 'mobile', 'en'));
  }
  await mobilePage.close();
  await publicMobile.close();

  await fs.writeFile(path.join(OUTPUT, 'summary.json'), JSON.stringify(summary, null, 2), 'utf-8');

  await playerContext.close();
  await backerContext.close();
});
