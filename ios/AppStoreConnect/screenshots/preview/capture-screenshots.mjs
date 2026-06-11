#!/usr/bin/env node
/**
 * Génère les captures App Store L99 via Playwright (430×932 @3x → 1290×2796).
 * Usage: node capture-screenshots.mjs [port]
 */
import { chromium, devices } from 'playwright';
import { mkdir } from 'fs/promises';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const port = process.argv[2] || '8765';
const base = `http://127.0.0.1:${port}`;
const outDir = join(__dirname, '..', 'fr-FR', 'iphone-6.7');

const screens = [
  ['01-home', '01-accueil.png'],
  ['02-scanner', '02-scanner.png'],
  ['03-result', '03-resultat.png'],
  ['04-documents', '04-documents.png'],
  ['05-vocal', '05-vocal.png'],
];

await mkdir(outDir, { recursive: true });

const browser = await chromium.launch();
const context = await browser.newContext({
  ...devices['iPhone 14 Pro Max'],
  deviceScaleFactor: 3,
  viewport: { width: 430, height: 932 },
});
const page = await context.newPage();

for (const [slug, filename] of screens) {
  await page.goto(`${base}/${slug}.html`, { waitUntil: 'networkidle' });
  await page.locator('#screen').screenshot({
    path: join(outDir, filename),
    type: 'png',
  });
  console.log('OK', filename);
}

await browser.close();
console.log('Captures:', outDir);
