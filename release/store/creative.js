// The picture among the search results of the App Store, with its line in every language, and the header above the app's page, which needs no words.
//   foldtool store <folder> && node release/store/creative.js <that folder> <output folder> [en-US tr ...]
// The line stays inside the part Apple never cuts off: 2168 x 1030 pixels in the middle.
const fs = require('fs'), path = require('path'), { chromium } = require('playwright')
const [, , raw, out, ...only] = process.argv
const font = fs.readFileSync(path.join(__dirname, '../../Foldsmith/Fonts/FunnelDisplay-Medium.ttf')).toString('base64')
const words = {
  'en-US': 'Box templates\nin any size', 'de-DE': 'Schachteln\nin jeder Größe', 'fr-FR': 'Des boîtes\nà la taille voulue', 'es-ES': 'Cajas del tamaño\nque necesitas',
  'tr': 'İstediğin ölçüde\nkutu şablonu', 'ja': '好きなサイズの\n箱を作る', 'ko': '원하는 크기로\n만드는 상자',
}
const safe = { x: 836, y: 765, w: 2168, h: 1030 }
const page = (locale, text, w, h, back) => `<!doctype html><html lang="${locale}"><meta charset="utf-8"><style>
@font-face{font-family:F;src:url(data:font/ttf;base64,${font})}
*{margin:0}body{width:${w}px;height:${h}px;overflow:hidden;position:relative}img{position:absolute;width:100%;height:100%}
h1{position:absolute;left:0;right:0;margin:auto;width:max-content;top:${safe.y - 34}px;font:500 220px/1.06 F,"Noto Sans JP","Noto Sans KR",sans-serif;letter-spacing:-.018em;color:#FBF6E9;white-space:pre;text-align:center}</style><img src="${back}">${text ? `<h1>${text}</h1>` : ''}`
;(async () => {
  fs.mkdirSync(out, { recursive: true })
  const b = await chromium.launch(), url = n => 'data:image/bmp;base64,' + fs.readFileSync(path.join(raw, n + '.bmp')).toString('base64')
  const search = url('search'), jobs = [['header', '', 3840, 1646, url('header')], ...Object.keys(words).filter(l => !only.length || only.includes(l)).map(l => ['search-' + l, words[l], 3840, 2560, search])]
  await Promise.all([0, 1, 2, 3].map(async () => {
    const p = await b.newPage()
    for (let j; (j = jobs.shift());) {
      const [name, text, w, h, back] = j
      await p.setViewportSize({ width: w, height: h })
      await p.setContent(page(name.slice(7) || 'en', text, w, h, back))
      await p.evaluate(() => Promise.all([document.fonts.ready, ...[...document.images].map(m => m.decode())]))
      if (text) { const r = await p.evaluate(() => { const r = document.querySelector('h1').getBoundingClientRect(); return [r.left, r.right, r.bottom] }); if (r[0] < safe.x || r[1] > safe.x + safe.w) console.log('too wide:', name, r.map(Math.round)); }
      await p.screenshot(text ? { path: path.join(out, name + '.jpg'), type: 'jpeg', quality: 92 } : { path: path.join(out, name + '.png') })
    }
  }))
  await b.close()
})()
