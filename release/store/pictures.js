// App Store pictures: node release/store/pictures.js <folder of simulator screens> <output folder> [locale…]
// Reads phone-tr-home.png …, writes phone-tr-1.jpg … in Apple's sizes, one caption over one real screen.
const fs = require('fs'), path = require('path'), { chromium } = require('playwright')
const [raw, out, ...only] = process.argv.slice(2), root = path.join(__dirname, '../..')
const font = fs.readFileSync(path.join(root, 'Foldsmith/Fonts/FunnelDisplay-Medium.ttf')).toString('base64')
const frames = [['home', '#EBB3A6', '#4A1A1C'], ['studio', '#F2BF3F', '#3A2A05'], ['export', '#A9BFA6', '#16302A'], ['along', '#1B5A50', '#FFFFFF'], ['shelf', '#C5D9D1', '#16302A'], ['letters', '#C5B5E3', '#241A3A']]
const words = {
  'en-US': ['Box templates\nin any size', 'Set the size.\nThe box follows.', 'Print at true size\nor cut as SVG', 'Fold along,\nstep by step', '123 templates\nto choose from', 'A to Z and 0 to 9,\nas boxes too'],
  'de-DE': ['Schachteln\nin jeder Größe', 'Größe einstellen,\ndie Box folgt', 'In 1:1 drucken\noder SVG plotten', 'Schritt für Schritt\nfalten', '123 Vorlagen\nzur Auswahl', 'A bis Z, 0 bis 9,\nauch als Box'],
  'fr-FR': ['Des boîtes\nà la taille voulue', 'Réglez la taille,\nla boîte suit', 'Imprimez à l’échelle\nou coupez en SVG', 'Pliez\nétape par étape', '123 modèles\nau choix', 'A à Z et 0 à 9,\nen boîtes aussi'],
  'es-ES': ['Cajas del tamaño\nque necesitas', 'Ajusta la medida\ny la caja cambia', 'Imprime en 1:1\no corta en SVG', 'Pliega\npaso a paso', '123 modelos\npara elegir', 'De la A a la Z\ny del 0 al 9'],
  'tr': ['İstediğin ölçüde\nkutu şablonu', 'Ölçüyü ayarla,\nkutu uysun', 'Gerçek ölçüde bas\nya da SVG kes', 'Adım adım\nkatla', 'Seçebileceğin\n123 şablon', 'A’dan Z’ye harf,\n0’dan 9’a sayı'],
  'ja': ['好きなサイズの\n箱を作る', 'サイズを決めると\n箱が変わる', '原寸で印刷、\nSVGでカット', '一手順ずつ\n折る', '123種類の型紙から\n選べる', 'AからZ、0から9も\n箱になる'],
  'ko': ['원하는 크기로\n만드는 상자', '크기를 정하면\n상자가 바뀌어요', '실제 크기로 인쇄,\nSVG로 재단', '한 단계씩\n따라 접기', '고를 수 있는\n도안 123종', 'A부터 Z, 0부터 9도\n상자로'],
}
const devices = { phone: { w: 1320, h: 2868, type: 124, top: 150, x: 105, y: 560, r: 150, rim: 20 }, pad: { w: 2064, h: 2752, type: 150, top: 150, x: 190, y: 620, r: 66, rim: 30 } }
const page = (d, locale, text, [_, back, ink], shot) => `<!doctype html><html lang="${locale}"><meta charset="utf-8"><style>
@font-face{font-family:F;src:url(data:font/ttf;base64,${font})}
*{margin:0;box-sizing:border-box}body{width:${d.w}px;height:${d.h}px;overflow:hidden;background:${back};position:relative}
h1{position:absolute;left:${d.x}px;top:${d.top}px;font:500 ${d.type}px/1.1 F,"Noto Sans JP","Noto Sans KR",sans-serif;letter-spacing:-.015em;color:${ink};white-space:pre}
.p{position:absolute;left:${d.x}px;top:${d.y}px;width:${d.w - 2 * d.x}px;background:#0D1110;padding:${d.rim}px;border-radius:${d.r}px;box-shadow:0 2px 6px rgba(20,20,10,.35),40px 70px 110px -20px rgba(20,20,10,.45)}
.p img{display:block;width:100%;border-radius:${d.r - d.rim}px}</style><h1>${text}</h1><div class="p"><img src="${shot}"></div>`
;(async () => {
  fs.mkdirSync(out, { recursive: true })
  const jobs = [], missing = []
  for (const [name, d] of Object.entries(devices)) for (const locale of Object.keys(words)) if (!only.length || only.includes(locale)) frames.forEach((f, i) => {
    const file = path.join(raw, `${name}-${locale}-${f[0]}.png`)
    fs.existsSync(file) ? jobs.push([name, d, locale, i, f, file]) : missing.push(path.basename(file))
  })
  const b = await chromium.launch()
  await Promise.all([0, 1, 2, 3].map(async () => {
    const p = await b.newPage()
    for (let j; (j = jobs.shift());) {
      const [name, d, locale, i, f, file] = j
      await p.setViewportSize({ width: d.w, height: d.h })
      await p.setContent(page(d, locale, words[locale][i], f, 'data:image/png;base64,' + fs.readFileSync(file).toString('base64')))
      await p.evaluate(() => Promise.all([document.fonts.ready, ...[...document.images].map(m => m.decode())]))
      const wide = await p.evaluate(() => document.querySelector('h1').getBoundingClientRect().right)
      if (wide > d.w - 40) console.log('too wide:', name, locale, i + 1, Math.round(wide))
      await p.screenshot({ path: path.join(out, `${name}-${locale}-${i + 1}.jpg`), type: 'jpeg', quality: 90 })
    }
  }))
  await b.close(); if (missing.length) console.log('missing:', missing.length, missing.slice(0, 5).join(' '))
})()
