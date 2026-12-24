# Writes one text file per language for App Store Connect and checks Apple's limits: python3 release/store/make.py
import os, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(here, "../../tools/strings"))
sys.dont_write_bytecode = True
from words import W
order = "gift tuck pillow card drawer mailer bag envelope hex round pyramid slice explosion popcorn cone tray divider".split()
def names(i, sep=", "): return sep.join(W["style." + s][i] if i in (1, 5, 6) else W["style." + s][i].lower() for s in order)
# Names other accounts already hold: "Foldsmith: Box Template Maker", "Foldsmith: plantillas de cajas".
# No brand names among the keywords: Apple's rules for them do not allow it.
T = {
"en-US": (0, "Foldsmith: Box Templates", "Any size, print or cut SVG", "packaging,dieline,papercraft,gift,maker,pattern,envelope,cardboard,dxf,mailer,carton,files,folding",
"Say what goes in. See the box fold in 3D. Print a template that fits.",
"""Gift boxes, shipping boxes and packaging in exactly the size you need: Foldsmith draws the box template, you print, cut and fold.

Choose what goes in, or set width, depth and height yourself. Turn the box, zoom in and watch it fold. Then print the template at home or send it to your cutting machine.

17 BOXES
{names}

WHAT YOU GET
• Inside measurements: what you type is what fits
• Material thickness worked into every fold, from paper to corrugated cardboard
• PDF at true size for A4, A3, Letter, Legal and Tabloid. Large boxes are split over several pages with marks for joining
• Colors and patterns to print on the outside
• Folding step by step, with the box in 3D
• SVG for Cricut, DXF for Silhouette Studio and laser cutters, with cut and score lines on separate layers
• Millimeters or inches

The gift box, folding carton, envelope and tray are free to print in any size. One payment unlocks all boxes, SVG and DXF. No subscription, no account, works offline. You may sell the boxes you make."""),
"de-DE": (1, "Foldsmith: Schachtel-Vorlagen", "Boxen drucken, falten, plotten", "faltschachtel,geschenkbox,schachteln,basteln,verpackung,karton,vorlage,box,svg,plotter,papier,dxf",
"Sag, was reinkommt. Sieh die Box in 3D. Druck eine Vorlage, die passt.",
"""Geschenkboxen, Versandkartons und Verpackungen genau in deiner Größe: Foldsmith zeichnet die Vorlage, du druckst, schneidest und faltest.

Wähle, was reinkommt, oder stell Breite, Tiefe und Höhe selbst ein. Dreh die Box, geh nah ran und sieh zu, wie sie sich faltet. Dann druckst du die Vorlage zu Hause oder schickst sie an deinen Schneideplotter.

17 BOXEN
{names}

DAS IST DRIN
• Innenmaße: Was du eingibst, passt hinein
• Die Materialstärke ist in jede Faltung eingerechnet, von Papier bis Wellpappe
• PDF in Originalgröße für A4, A3, Letter, Legal und Tabloid. Große Boxen verteilen sich auf mehrere Seiten mit Klebemarken
• Farben und Muster für die Außenseite
• Falten Schritt für Schritt, mit der Box in 3D
• SVG für Cricut, DXF für Silhouette Studio und Laser, Schneide- und Falzlinien auf eigenen Ebenen
• Millimeter oder Zoll

Geschenkbox, Faltschachtel, Umschlag und Tablett druckst du kostenlos in jeder Größe. Einmal zahlen schaltet alle Boxen, SVG und DXF frei. Kein Abo, kein Konto, funktioniert offline. Selbst gemachte Boxen darfst du verkaufen."""),
"fr-FR": (2, "Foldsmith : patrons de boîtes", "À imprimer ou découper en SVG", "boite,patron,gabarit,emballage,cadeau,carton,papier,enveloppe,pliage,loisirs,creatifs,packaging,dxf",
"Dites ce que vous y mettez. Voyez la boîte en 3D. Imprimez un patron qui va.",
"""Boîtes cadeaux, boîtes postales et emballages exactement à la bonne taille : Foldsmith dessine le patron, vous imprimez, découpez et pliez.

Choisissez ce que vous y mettez, ou réglez vous-même largeur, profondeur et hauteur. Tournez la boîte, approchez-vous et regardez-la se plier. Imprimez ensuite le patron chez vous ou envoyez-le à votre machine de découpe.

17 MODÈLES
{names}

CE QUE VOUS AVEZ
• Mesures intérieures : ce que vous saisissez rentre dedans
• Épaisseur du matériau comptée dans chaque pli, du papier au carton ondulé
• PDF à taille réelle pour A4, A3, Letter, Legal et Tabloid. Les grandes boîtes se répartissent sur plusieurs pages avec des repères d'assemblage
• Couleurs et motifs à imprimer à l'extérieur
• Pliage étape par étape, avec la boîte en 3D
• SVG pour Cricut, DXF pour Silhouette Studio et laser, coupe et pli sur des calques séparés
• Millimètres ou pouces

La boîte cadeau, l'étui pliant, l'enveloppe et le plateau s'impriment gratuitement à toutes les tailles. Un seul paiement débloque tous les modèles, SVG et DXF. Sans abonnement, sans compte, hors ligne. Vous pouvez vendre les boîtes que vous fabriquez."""),
"es-ES": (3, "Foldsmith: Cajas a medida", "Plantillas para imprimir y SVG", "moldes,regalo,papel,carton,embalaje,empaque,sobre,manualidades,caja,plantilla,patron,troquel,dxf",
"Di qué va dentro. Mira la caja en 3D. Imprime una plantilla a medida.",
"""Cajas de regalo, cajas de envío y embalajes justo del tamaño que necesitas: Foldsmith dibuja la plantilla, tú imprimes, cortas y pliegas.

Elige qué va dentro o ajusta ancho, fondo y alto. Gira la caja, acércate y mira cómo se pliega. Después imprime la plantilla en casa o envíala a tu máquina de corte.

17 MODELOS
{names}

QUÉ INCLUYE
• Medidas interiores: lo que escribes es lo que cabe
• El grosor del material se cuenta en cada pliegue, del papel al cartón ondulado
• PDF a tamaño real para A4, A3, Letter, Legal y Tabloid. Las cajas grandes se reparten en varias páginas con marcas para unirlas
• Colores y estampados para imprimir por fuera
• Plegado paso a paso, con la caja en 3D
• SVG para Cricut, DXF para Silhouette Studio y láser, con corte y pliegue en capas separadas
• Milímetros o pulgadas

La caja de regalo, el estuche plegable, el sobre y la bandeja se imprimen gratis en cualquier tamaño. Un solo pago desbloquea todas las cajas, SVG y DXF. Sin suscripción, sin cuenta, funciona sin conexión. Puedes vender las cajas que hagas."""),
"tr": (4, "Foldsmith: Kutu Şablonları", "Her ölçüde yazdır, SVG kes", "hediye,karton,ambalaj,kalıp,kutusu,yapımı,tasarım,zarf,kağıt,el işi,lazer,dxf,katlama,kargo,şablonu",
"İçine ne koyacağını seç. Kutuyu 3B gör. Tam oturan şablonu bas.",
"""Hediye kutusu, kargo kutusu ve ambalaj, tam istediğin ölçüde: Foldsmith kutu şablonunu çizer, sen yazdırır, keser ve katlarsın.

İçine ne koyacağını seç ya da genişlik, derinlik ve yüksekliği kendin ayarla. Kutuyu çevir, yaklaş, nasıl katlandığını izle. Sonra şablonu evde yazdır ya da kesim makinene gönder.

17 KUTU
{names}

NELER VAR
• İç ölçü: yazdığın ölçü içine sığar
• Kâğıttan oluklu mukavvaya, malzeme kalınlığı her katta hesaba katılır
• A4, A3, Letter, Legal ve Tabloid için gerçek ölçüde PDF. Büyük kutular birleştirme işaretleriyle birkaç sayfaya bölünür
• Dış yüze basılacak renkler ve desenler
• 3B kutuyla adım adım katlama
• Cricut için SVG, Silhouette Studio ve lazer için DXF; kesim ve kat çizgileri ayrı katmanda
• Milimetre ya da inç

Hediye kutusu, karton kutu, zarf ve tepsi her ölçüde ücretsiz yazdırılır. Tek ödeme bütün kutuları, SVG ve DXF'yi açar. Abonelik yok, hesap yok, internetsiz çalışır. Yaptığın kutuları satabilirsin."""),
"ja": (5, "Foldsmith: 箱の型紙・展開図", "ギフトボックスも好きなサイズで印刷・SVGカット", "ペーパークラフト,ラッピング,梱包,封筒,厚紙,紙箱,工作,手作り,作り方,カッティングマシン,テンプレート,ハンドメイド,パッケージ,化粧箱,ダンボール,紙袋,設計,自作,レーザー,dxf",
"入れる物を選び、3Dで箱を確かめて、ぴったりの型紙を印刷。",
"""ギフトボックスも発送用の箱もパッケージも、必要なサイズぴったりに。Foldsmithが型紙を描くので、あとは印刷して、切って、折るだけです。

入れる物を選ぶか、幅・奥行き・高さを自分で決めます。箱を回し、近づいて、折れていく様子を見られます。型紙は自宅で印刷するか、カッティングマシンに送れます。

17種類の箱
{names}

できること
• 内寸で指定。入力したサイズの物がそのまま入ります
• 紙から段ボールまで、素材の厚みをすべての折りに反映
• A4、A3、Letter、Legal、Tabloidに原寸のPDFで印刷。大きな箱は合わせ印つきで複数ページに分割
• 外側に印刷できる色と柄
• 3Dの箱を見ながら一手順ずつ折る
• Cricut用のSVG、Silhouette Studioとレーザー用のDXF。切る線と折る線は別レイヤー
• ミリまたはインチ

ギフトボックス、キャラメル箱、封筒、トレーは、どのサイズでも無料で印刷できます。一度の購入ですべての箱とSVG、DXFが使えます。サブスクもアカウントも不要、オフラインで動きます。作った箱は販売できます。"""),
"ko": (6, "Foldsmith: 상자 도안·전개도", "선물 상자를 원하는 크기로 인쇄·SVG 재단", "포장,패키지,봉투,만들기,종이공예,페이퍼크래프트,커팅기,템플릿,박스,택배,공예,칼선,지함,쇼핑백,디자인,제작,골판지,종이접기,핸드메이드,선물상자,단상자,프린트,dxf",
"넣을 물건을 고르고, 3D로 상자를 보고, 딱 맞는 도안을 인쇄하세요.",
"""선물 상자도 택배 상자도 포장 상자도 필요한 크기에 딱 맞게. Foldsmith가 도안을 그려 주면 인쇄하고, 자르고, 접기만 하면 됩니다.

넣을 물건을 고르거나 너비, 깊이, 높이를 직접 정하세요. 상자를 돌리고 가까이 보면서 접히는 모습을 확인하세요. 그런 다음 집에서 인쇄하거나 커팅기로 보내세요.

상자 17종
{names}

주요 기능
• 안쪽 치수 기준: 입력한 크기의 물건이 그대로 들어갑니다
• 종이부터 골판지까지 재료 두께를 모든 접는 선에 반영
• A4, A3, Letter, Legal, Tabloid용 실제 크기 PDF. 큰 상자는 맞춤 표시와 함께 여러 장으로 나뉩니다
• 바깥면에 인쇄할 색과 무늬
• 3D 상자를 보며 한 단계씩 접기
• Cricut용 SVG, Silhouette Studio와 레이저용 DXF. 자르는 선과 접는 선은 별도 레이어
• 밀리미터 또는 인치

선물 상자, 단상자, 봉투, 트레이는 어떤 크기든 무료로 인쇄할 수 있습니다. 한 번 결제하면 모든 상자와 SVG, DXF가 열립니다. 구독도 계정도 없고 오프라인에서 작동합니다. 만든 상자는 판매해도 됩니다."""),
}
bad = 0
for lang, (i, name, sub, keys, promo, text) in T.items():
    text = text.replace("{names}", names(i, "、" if lang == "ja" else ", "))
    for what, s, top in (("name", name, 30), ("subtitle", sub, 30), ("keywords", keys, 100), ("promo", promo, 170), ("description", text, 4000)):
        if len(s) > top: print(lang, what, len(s), ">", top); bad = 1
    used = (name + " " + sub).lower().replace(":", " ").replace(",", " ").split()
    for k in keys.split(","):
        if k in used: print(lang, "keyword already in the name:", k); bad = 1
    if len(set(keys.split(","))) != len(keys.split(",")): print(lang, "keyword twice"); bad = 1
    open(os.path.join(here, lang + ".txt"), "w").write(f"NAME\n{name}\n\nSUBTITLE\n{sub}\n\nKEYWORDS\n{keys}\n\nPROMOTIONAL TEXT\n{promo}\n\nDESCRIPTION\n{text}\n")
    print(lang, len(name), len(sub), len(keys))
sys.exit(bad)
