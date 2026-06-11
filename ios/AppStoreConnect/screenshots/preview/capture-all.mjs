#!/usr/bin/env node
/**
 * Capture iPhone 6.7, iPhone 6.9 et iPad 13 pour App Store Connect.
 * Prérequis: serveur preview sur :8765 (racine preview/) et :8765/ipad/
 */
import { chromium } from 'playwright';
import { mkdir } from 'fs/promises';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const port = process.env.PORT || '8765';
const root = `http://127.0.0.1:${port}`;

const jobs = [
  {
    dir: join(__dirname, '..', 'fr-FR', 'iphone-6.7'),
    size: [1290, 2796],
    viewport: { width: 430, height: 932 },
    scale: 3,
    prefix: '',
  },
  {
    dir: join(__dirname, '..', 'fr-FR', 'iphone-6.9'),
    size: [1320, 2868],
    viewport: { width: 440, height: 956 },
    scale: 3,
    prefix: '',
  },
  {
    dir: join(__dirname, '..', 'fr-FR', 'ipad-13'),
    size: [2064, 2752],
    viewport: { width: 1032, height: 1376 },
    scale: 2,
    prefix: 'ipad/',
  },
];

const screens = [
  ['01-home', '01-accueil.png'],
  ['02-scanner', '02-scanner.png'],
  ['03-result', '03-resultat.png'],
  ['04-documents', '04-documents.png'],
  ['05-vocal', '05-vocal.png'],
];

const browser = await chromium.launch();
for (const job of jobs) {
  await mkdir(job.dir, { recursive: true });
  const context = await browser.newContext({
    viewport: job.viewport,
    deviceScaleFactor: job.scale,
  });
  const page = await context.newPage();
  for (const [slug, filename] of screens) {
    await page.goto(`${root}/${job.prefix}${slug}.html`, { waitUntil: 'networkidle' });
    const raw = join(job.dir, `.tmp-${filename}`);
    await page.locator('#screen').screenshot({ path: raw, type: 'png' });
    const { execSync } = await import('child_process');
    execSync(`sips -z ${job.size[1]} ${job.size[0]} "${raw}" --out "${join(job.dir, filename)}"`, {
      stdio: 'inherit',
    });
    execSync(`rm -f "${raw}"`);
    console.log(job.dir, filename, job.size.join('x'));
  }
  await context.close();
}
await browser.close();
