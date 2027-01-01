// Draws the colour pictures shown in flood notifications: one per level and language.
// The words come from lib/l10n/strings.dart, so run this again after changing them there.
//
//   npm i playwright @fontsource/noto-sans @fontsource/noto-sans-sinhala @fontsource/noto-sans-tamil
//   node scripts/notif_pictures.js <folder that holds node_modules>
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');
const { chromium } = require('playwright');

const root = path.join(__dirname, '..');
const out = path.join(root, 'android_icons/drawable-nodpi');
const fonts = path.join(path.resolve(process.argv[2] || root), 'node_modules/@fontsource');
const strings = fs.readFileSync(path.join(root, 'lib/l10n/strings.dart'), 'utf8');

const langs = ['en', 'si', 'ta'];
const levels = {
  alert: { bg: '#D9A400', fg: '#1B1400', action: 'doAlert', shape: '<circle cx="50" cy="50" r="48"/>', y: 0 },
  minor: { bg: '#C45506', fg: '#FFFFFF', action: 'doMinor', shape: '<path d="M50 8 L95 92 H5 Z" stroke-width="8" stroke-linejoin="round"/>', y: 8 },
  major: { bg: '#C21F1F', fg: '#FFFFFF', action: 'doMajor', shape: '<path d="M30 2H70L98 30V70L70 98H30L2 70V30Z"/>', y: 0 },
};

/** The n-th language's text for a key; the file lists English, Sinhala, Tamil in that order. */
function text(key, n) {
  const all = [...strings.matchAll(new RegExp(`^\\s*'${key}': '(.*)',$`, 'gm'))].map((m) => m[1]);
  if (all.length !== langs.length) throw new Error(`${key}: expected ${langs.length} texts, found ${all.length}`);
  return all[n];
}

const sign = (l, size, fill, mark) => `<svg width="${size}" height="${size}" viewBox="0 0 100 100" style="flex:none">
  <g fill="${fill}" stroke="${fill}" stroke-width="0">${l.shape}</g>
  <rect x="44" y="${24 + l.y}" width="12" height="34" rx="5" fill="${mark}"/><circle cx="50" cy="${72 + l.y}" r="7" fill="${mark}"/></svg>`;

(async () => {
  const faces = ['noto-sans', 'noto-sans-sinhala', 'noto-sans-tamil'].flatMap((f) => [600, 800].map((w) =>
    `@import url("${pathToFileURL(path.join(fonts, f, `${w}.css`))}");`)).join('');
  const css = `${faces} *{box-sizing:border-box} body{margin:0;font-family:"Noto Sans","Noto Sans Sinhala","Noto Sans Tamil"}
    #p{width:1024px;height:512px;padding:36px 56px;display:flex;flex-direction:column;justify-content:center;gap:26px}
    #h{display:flex;align-items:center;gap:32px;font-weight:800;line-height:1.15} #a{font-weight:600;line-height:1.35}`;
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 512 } });
  const tmp = path.join(require('os').tmpdir(), `notif-${process.pid}.html`);
  const draw = async (html, file, clip, transparent) => {
    fs.writeFileSync(tmp, `<!doctype html><meta charset="utf-8"><style>${css}</style>${html}`);
    await page.goto(pathToFileURL(tmp).href);
    await page.evaluate(() => document.fonts.ready);
    const fits = await page.evaluate(() => {
      const p = document.getElementById('p');
      if (!p) return true;
      // Largest text that still fits the picture.
      for (let s = 56; s >= 32; s -= 2) {
        document.getElementById('a').style.fontSize = `${s}px`;
        document.getElementById('h').style.fontSize = `${Math.max(64, s * 1.5)}px`;
        const [h, a] = ['h', 'a'].map((id) => document.getElementById(id));
        if (h.offsetHeight + 26 + a.offsetHeight <= 440 && p.scrollWidth <= 1024) return true;
      }
      return false;
    });
    if (!fits) throw new Error(`${file}: the text does not fit`);
    await page.screenshot({ path: path.join(out, file), clip: { x: 0, y: 0, ...clip }, omitBackground: transparent });
  };
  for (const [name, l] of Object.entries(levels)) {
    await draw(sign(l, 256, l.bg, '#FFFFFF'), `notif_icon_${name}.png`, { width: 256, height: 256 }, true);
    for (const [n, lang] of langs.entries()) {
      await draw(`<div id="p" style="background:${l.bg};color:${l.fg}"><div id="h">${sign(l, 130, l.fg, l.bg)}<span>${text(name, n)}</span></div>
        <div id="a">${text(l.action, n)}</div></div>`, `notif_picture_${name}_${lang}.png`, { width: 1024, height: 512 }, false);
    }
  }
  fs.unlinkSync(tmp);
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
