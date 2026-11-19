// Contrôle visuel des nouveaux composants (bandeau de risque, actions, résumé).
// Reproduit la mise en page SwiftUI en HTML avec les couleurs et tailles du thème Ink,
// lit les traductions réelles dans L10n.swift, puis capture et mesure avec Playwright.
// Limite : c'est une approximation HTML, pas le rendu SwiftUI.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

// Chemin relatif au dépôt : ce script vit dans docs/handoff/, les sources iOS dans ios/.
const L10N = path.join(__dirname, '..', '..', 'ios', 'MonAdmin', 'MonAdmin', 'L10n', 'L10n.swift');
if (!fs.existsSync(L10N)) {
  console.error(`L10n.swift introuvable : ${L10N}`);
  process.exit(1);
}
const OUT = path.join(__dirname, 'shots');
fs.mkdirSync(OUT, { recursive: true });

// ---- traductions réelles -------------------------------------------------
const src = fs.readFileSync(L10N, 'utf8');
const LANGS = ['fr', 'en', 'es', 'de', 'it', 'pt'];
const T = {};
for (const lang of LANGS) {
  const m = src.match(new RegExp(`private static let ${lang}: \\[String: String\\] = \\[([\\s\\S]*?)\\n    \\]`));
  T[lang] = {};
  for (const line of m[1].split('\n')) {
    const k = line.match(/^\s*"([\w.\-_]+)":\s*"((?:[^"\\]|\\.)*)",?\s*$/);
    if (k) T[lang][k[1]] = k[2].replace(/\\"/g, '"');
  }
}
const t = (lang, key) => T[lang][key] ?? T.fr[key] ?? key;

// ---- couleurs du thème Ink (InkTheme.swift) --------------------------------
const C = {
  light: { paper: '#FAFAF9', surface: '#FFFFFF', fg: '#18181B', sec: '#71717A', hair: '#EAEAE8', danger: '#DC2626', warning: '#D97706', accent: '#2D5BFF' },
  dark:  { paper: '#0E0E10', surface: '#1C1C1F', fg: '#FAFAF9', sec: '#A1A1AA', hair: '#2A2A2E', danger: '#F87171', warning: '#FBBF24', accent: '#2D5BFF' },
};

// ---- contraste WCAG ----------------------------------------------------------
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const lum = ([r, g, b]) => {
  const f = (v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
  return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
};
const over = (fg, bg, a) => hex(fg).map((v, i) => Math.round(v * a + hex(bg)[i] * (1 - a)));
const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };

const contrastReport = () => {
  const rows = [];
  for (const scheme of ['light', 'dark']) {
    const c = C[scheme];
    for (const [name, tint] of [['danger', c.danger], ['warning', c.warning]]) {
      const bg = over(tint, c.paper, 0.12);
      // Après correction : titre, conseil, signaux et pied en texte principal.
      rows.push({ scheme, pair: `texte du bandeau ${name} (couleur principale)`, ratio: ratio(hex(c.fg), bg) });
      // Icône et bordure = éléments graphiques : seuil de 3 (WCAG 1.4.11), contre le fond de page.
      rows.push({ scheme, pair: `icône et bordure ${name} sur le fond de page (seuil 3)`, ratio: ratio(hex(tint), hex(c.paper)) });
    }
    rows.push({ scheme, pair: 'texte secondaire sur carte', ratio: ratio(hex(c.sec), hex(c.surface)) });
    const btnBg = over(c.accent, c.surface, 0.15);
    rows.push({ scheme, pair: 'bouton Envoyer (accent sur fond teinté)', ratio: ratio(hex(c.accent), btnBg) });
  }
  return rows;
};

// ---- contenu d'exemple -----------------------------------------------------
const SAMPLE = {
  fr: { title: 'Amende impayée : régularisation immédiate', org: 'Expéditeur inconnu',
        explain: "Ce courrier demande un paiement immédiat par carte cadeau. Les organismes officiels n'utilisent pas ce moyen de paiement.",
        action: "Ne payez pas. Vérifiez auprès de l'organisme officiel.",
        signals: ['Paiement demandé par carte cadeau', 'Menace de poursuites sous 24 heures'],
        summary: "Courrier suspect reçu aujourd'hui : demande de paiement par carte cadeau. Je ne paie rien et je vérifie." },
  en: { title: 'Unpaid fine: settle immediately', org: 'Unknown sender',
        explain: 'This letter demands immediate payment by gift card. Official organizations do not use this payment method.',
        action: 'Do not pay. Check with the official organization.',
        signals: ['Payment requested by gift card', 'Threat of legal action within 24 hours'],
        summary: 'Suspicious letter received today: it asks for payment by gift card. I am not paying and will check.' },
};
const sample = (lang) => SAMPLE[lang] ?? SAMPLE.en;

const ACTIONS = ['verifier_arnaque', 'ignorer'];
const SYMBOL = { verifier_arnaque: '🛡', ignorer: '✕', payer: '€', envoyer: '➤', contester: '!', appeler: '☎', conserver: '▣', prendre_rdv: '＋', fournir_justificatif: '▤' };

const html = ({ lang, scheme, scale, level }) => {
  const c = C[scheme];
  const s = sample(lang);
  const tint = level === 'eleve' ? c.danger : c.warning;
  const r = (px) => `${px / 16}rem`;
  const adviceKey = level === 'eleve' ? 'risk.high.advice' : 'risk.check.advice';
  const titleKey = level === 'eleve' ? 'risk.high.title' : 'risk.check.title';
  return `<!doctype html><html lang="${lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=390">
<style>
*{box-sizing:border-box;margin:0;padding:0}
html{font-size:${16 * scale}px;-webkit-text-size-adjust:none}
/* Comme SwiftUI : seules les polices suivent la taille de texte (rem) ; marges et rayons restent en points fixes. */
body{width:390px;background:${c.paper};color:${c.fg};font-family:-apple-system,"SF Pro Text","Segoe UI",Helvetica,Arial,sans-serif;padding:20px;overflow-wrap:anywhere}
.stack>*+*{margin-top:20px}
.badge{display:inline-block;padding:4px 12px;border-radius:999px;background:${c.danger}22;color:${c.danger};font-size:${r(15)};font-weight:600}
h1{font-size:${r(27)};font-weight:700;margin-top:8px;line-height:1.15}
.org{font-size:${r(16)};color:${c.sec};margin-top:8px}
.risk{padding:20px;border-radius:16px;background:${over(tint, c.paper, 0.12).map((v)=>v.toString(16).padStart(2,'0')).reduce((a,b)=>a+b,'#')};border:2px solid ${tint}}
.risk>*+*{margin-top:10px}
.risk h2{font-size:${r(19)};font-weight:700;color:${c.fg}}
.risk h2 .ic{color:${tint}}
.risk .advice{font-size:${r(17)}}
.risk .sig{font-size:${r(16)}}
.risk .foot{font-size:${r(15)};color:${c.fg}}
.card{padding:20px;border-radius:16px;background:${c.surface};border:1px solid ${c.hair}}
.card>*+*{margin-top:10px}
.card h3{font-size:${r(17)};font-weight:600}
.card p{font-size:${r(18)};line-height:1.35}
.act{font-size:${r(18)}}
.btn{display:flex;align-items:center;justify-content:center;min-height:52px;border-radius:14px;background:${c.accent}26;color:${c.accent};font-size:${r(17)};font-weight:500;padding:0 12px;text-align:center}
</style></head><body><div class="stack">
<div><span class="badge">${t(lang, 'urgence.rouge')}</span><h1>${s.title}</h1><div class="org">▣ ${s.org}</div></div>
<section class="risk" id="risk"><h2><span class="ic">⚠</span> ${t(lang, titleKey)}</h2><p class="advice">${t(lang, adviceKey)}</p>
${s.signals.map((x) => `<p class="sig">◉ ${x}</p>`).join('')}<p class="foot">${t(lang, 'risk.footer')}</p></section>
<section class="card"><h3>${t(lang, 'result.explain')}</h3><p>${s.explain}</p></section>
<section class="card"><h3>${t(lang, 'result.action')}</h3><p>${s.action}</p></section>
<section class="card" id="actions"><h3>${t(lang, 'result.actions_title')}</h3>
${ACTIONS.map((a, i) => `<p class="act" style="font-weight:${i === 0 ? 600 : 400}">${SYMBOL[a]} ${t(lang, 'action.' + a)}</p>`).join('')}</section>
<section class="card" id="family"><h3>${t(lang, 'result.family_summary_title')}</h3><p>${s.summary}</p>
<div class="btn">⇪ ${t(lang, 'result.family_summary_share')}</div></section>
</div></body></html>`;
};

(async () => {
  const browser = await chromium.launch();
  const jobs = [];
  for (const lang of LANGS) jobs.push({ lang, scheme: 'light', scale: 1, level: 'eleve' });
  jobs.push({ lang: 'de', scheme: 'dark', scale: 2, level: 'eleve' });
  jobs.push({ lang: 'fr', scheme: 'dark', scale: 2, level: 'eleve' });
  jobs.push({ lang: 'en', scheme: 'light', scale: 1, level: 'a_verifier' });
  jobs.push({ lang: 'it', scheme: 'dark', scale: 2, level: 'a_verifier' });

  const findings = [];
  for (const job of jobs) {
    const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, colorScheme: job.scheme });
    const page = await ctx.newPage();
    await page.setContent(html(job));
    const name = `${job.lang}-${job.scheme}-${job.scale * 100}pct-${job.level}.png`;
    await page.screenshot({ path: path.join(OUT, name), fullPage: true });
    const overflow = await page.evaluate(() => {
      const bad = [];
      for (const el of document.querySelectorAll('body *')) {
        if (el.scrollWidth > el.clientWidth + 1 && el.clientWidth > 0) bad.push(el.tagName + ':' + el.textContent.slice(0, 40));
      }
      return { page: document.documentElement.scrollWidth > 390, bad };
    });
    findings.push({ name, overflowPage: overflow.page, overflowElements: overflow.bad });
    await ctx.close();
  }
  await browser.close();

  console.log('--- Contraste WCAG (AA : 4.5 pour du texte courant, 3 pour du gros texte) ---');
  for (const r of contrastReport()) console.log(`${r.scheme.padEnd(5)} ${r.ratio.toFixed(2).padStart(5)}  ${r.ratio >= 4.5 ? 'OK ' : r.ratio >= 3 ? 'gros texte seulement' : 'INSUFFISANT'}  ${r.pair}`);
  console.log('--- Débordements horizontaux ---');
  for (const f of findings) console.log(`${f.overflowPage || f.overflowElements.length ? 'PROBLEME' : 'ok      '}  ${f.name}  ${f.overflowElements.join(' | ')}`);
})();
