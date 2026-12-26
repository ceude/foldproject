# Writes one text file per language for App Store Connect and checks Apple's limits: python3 release/store/make.py
import os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(here, "../../tools/strings"))
sys.dont_write_bytecode = True
from words import W
# the boxes as they stand in the app, group by group
boxes = re.findall(r"StyleInfo\(id: \.(\w+), free: \w+, shelf: \.(\w+)", open(os.path.join(here, "../../Foldsmith/Core/Spec.swift"), encoding="utf-8").read())
def names(i):
    """One line for every group: its name and what is in it."""
    small = lambda t: t if i in (1, 5, 6) else t[0].lower() + t[1:]
    return "\n".join(W["shelf." + g][i] + ("：" if i == 5 else " : " if i == 2 else ": ") + ("、" if i == 5 else ", ").join(small(W["style." + b][i]) for b, x in boxes if x == g) for g in dict.fromkeys(g for _, g in boxes))
# Names other accounts already hold: "Foldsmith: Box Template Maker", "Foldsmith: plantillas de cajas".
# No brand names among the keywords: Apple's rules for them do not allow it.
T = {
"en-US": (0, "Foldsmith: Box Templates", "Any size, print or cut SVG", "packaging,dieline,papercraft,gift,maker,pattern,envelope,cardboard,dxf,mailer,carton,files,folding",
"Say what goes in. See the box fold in 3D. Print a template that fits.",
"""Gift boxes, shipping boxes and packaging in exactly the size you need: Foldsmith draws the box template, you print, cut and fold.

Choose what goes in, or set width, depth and height yourself. Turn the box, zoom in and watch it fold. Then print the template at home or send it to your cutting machine.

{count} BOXES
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

{count} BOXEN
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

{count} MODÈLES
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

{count} MODELOS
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

{count} KUTU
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

{count}種類の箱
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

상자 {count}종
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
# Version 1.1
NEW = {
"en-US": """{count} boxes instead of 17. New are the heart, star, flower and oval box, the treasure chest, the takeout box, cake box, burger box, cup and milk carton, the lantern, the basket, the counter display, the shadow box and many more.

• All boxes stand in six groups. Tap a group to see everything in it
• More ready-made sizes: shoes, earrings, records, tea bags, photo frame
• Each box offers the materials it folds well from
• Fixed: in very narrow or very deep sizes, the holes for the ribbon of the pyramid and the side creases of the gift bag could reach past the edge, and a window could run into the thumb notch. Please print such a template again

Full version already unlocked? Then all new boxes are yours at no extra cost.""",
"de-DE": """{count} Boxen statt 17. Neu sind Herz-, Stern-, Blumen- und ovale Box, Schatztruhe, Take-away-Box, Tortenkarton, Burgerbox, Becher und Milchkarton, Laterne, Körbchen, Thekenaufsteller, tiefer Rahmen und viele mehr.

• Alle Boxen stehen in sechs Gruppen. Tippe auf eine Gruppe, um alles darin zu sehen
• Mehr fertige Größen: Schuhe, Ohrringe, Schallplatten, Teebeutel, Bilderrahmen
• Jede Box bietet die Materialien an, aus denen sie sich gut falten lässt
• Behoben: Bei sehr schmalen oder sehr tiefen Maßen konnten die Bandlöcher der Pyramide und die Seitenfalze der Geschenktüte über den Rand reichen, und ein Fenster konnte in die Griffmulde laufen. Bitte druck so eine Vorlage noch einmal

Vollversion schon freigeschaltet? Dann gehören dir alle neuen Boxen ohne Aufpreis.""",
"fr-FR": """{count} boîtes au lieu de 17. Nouveautés : boîtes cœur, étoile, fleur et ovale, coffre au trésor, boîte à emporter, boîte à gâteau, boîte à burger, gobelet, brique de lait, lanterne, panier, présentoir, cadre profond et bien d'autres.

• Toutes les boîtes sont rangées en six groupes. Touchez un groupe pour tout voir
• Plus de tailles prêtes : chaussures, boucles d'oreilles, disques, sachets de thé, cadre photo
• Chaque boîte propose les matériaux avec lesquels elle se plie bien
• Corrigé : pour des tailles très étroites ou très profondes, les trous du ruban de la pyramide et les plis latéraux du sac cadeau pouvaient dépasser du bord, et une fenêtre pouvait toucher l'encoche. Réimprimez ces patrons

Version complète déjà débloquée ? Toutes les nouvelles boîtes sont à vous, sans supplément.""",
"es-ES": """{count} cajas en lugar de 17. Novedades: cajas corazón, estrella, flor y ovalada, cofre del tesoro, caja para llevar, caja de tarta, caja de hamburguesa, vaso, cartón de leche, farolillo, cesta, expositor, marco con fondo y muchas más.

• Todas las cajas están en seis grupos. Toca un grupo para verlo entero
• Más medidas listas: zapatos, pendientes, discos, bolsitas de té, marco de fotos
• Cada caja ofrece los materiales con los que se pliega bien
• Corregido: en medidas muy estrechas o muy profundas, los agujeros de la cinta de la pirámide y los pliegues laterales de la bolsa de regalo podían salirse del borde, y una ventana podía tocar la muesca. Imprime de nuevo esas plantillas

¿Ya tienes la versión completa? Todas las cajas nuevas son tuyas sin coste adicional.""",
"tr": """17 yerine {count} kutu. Yeniler: kalp, yıldız, çiçek ve oval kutu, hazine sandığı, paket servis kutusu, pasta kutusu, burger kutusu, bardak, süt kutusu, fener, sepet, tezgâh standı, derin çerçeve ve daha pek çoğu.

• Bütün kutular altı grupta. Bir gruba dokun, içindekilerin hepsini gör
• Daha çok hazır ölçü: ayakkabı, küpe, plak, poşet çay, fotoğraf çerçevesi
• Her kutu, düzgün katlandığı malzemeleri gösterir
• Düzeltildi: Çok dar ya da çok derin ölçülerde piramidin kurdele delikleri ve hediye çantasının yan katları kenardan taşabiliyor, pencere parmak oyuğuna girebiliyordu. Böyle bir şablonu lütfen yeniden yazdır

Tam sürümü daha önce açtıysan yeni kutuların hepsi ek ücret olmadan senin.""",
"ja": """箱が17種類から{count}種類に増えました。ハート、星、花、だ円の箱、宝箱、テイクアウト箱、ケーキボックス、バーガーボックス、カップ、牛乳パック、ランタン、バスケット、店頭ディスプレイ、立体フレームなどが加わりました。

• 箱を6つのグループに整理。グループをタップするとすべて表示されます
• 用意済みのサイズを追加：靴、ピアス、レコード、ティーバッグ、写真立て
• 箱ごとに、きれいに折れる素材だけを選べます
• 修正：とても細い、または奥行きの深いサイズで、ピラミッドのリボン穴やギフトバッグの横の折り線が紙の端からはみ出したり、窓が指かけの切り込みに重なったりすることがありました。該当する型紙は印刷し直してください

フルバージョンをお持ちの方は、新しい箱もすべて追加料金なしで使えます。""",
"ko": """상자가 17종에서 {count}종으로 늘었습니다. 하트, 별, 꽃, 타원 상자, 보물 상자, 테이크아웃 상자, 케이크 상자, 버거 상자, 컵, 우유갑, 랜턴, 바구니, 진열 상자, 입체 액자 등이 새로 들어왔습니다.

• 모든 상자를 여섯 묶음으로 정리했습니다. 묶음을 누르면 전부 보입니다
• 준비된 크기 추가: 신발, 귀걸이, 레코드판, 티백, 사진 액자
• 상자마다 깔끔하게 접히는 재료만 보여 줍니다
• 수정: 아주 좁거나 깊은 크기에서 피라미드의 리본 구멍과 쇼핑백 옆면의 접는 선이 가장자리를 벗어나거나, 창이 손가락 홈과 겹칠 수 있었습니다. 이런 도안은 다시 인쇄해 주세요

정식 버전을 이미 구매했다면 새 상자를 모두 추가 비용 없이 쓸 수 있습니다.""",
}
bad = 0
for lang, (i, name, sub, keys, promo, text) in T.items():
    text = text.replace("{names}", names(i)).replace("{count}", str(len(boxes))); new = NEW[lang].replace("{count}", str(len(boxes)))
    for what, s, top in (("name", name, 30), ("subtitle", sub, 30), ("keywords", keys, 100), ("promo", promo, 170), ("description", text, 4000), ("what is new", new, 4000)):
        if len(s) > top: print(lang, what, len(s), ">", top); bad = 1
    used = (name + " " + sub).lower().replace(":", " ").replace(",", " ").split()
    for k in keys.split(","):
        if k in used: print(lang, "keyword already in the name:", k); bad = 1
    if len(set(keys.split(","))) != len(keys.split(",")): print(lang, "keyword twice"); bad = 1
    open(os.path.join(here, lang + ".txt"), "w").write(f"NAME\n{name}\n\nSUBTITLE\n{sub}\n\nKEYWORDS\n{keys}\n\nPROMOTIONAL TEXT\n{promo}\n\nDESCRIPTION\n{text}\n\nWHAT'S NEW\n{new}\n")
    print(lang, len(name), len(sub), len(keys), len(text), len(new))
sys.exit(bad)
