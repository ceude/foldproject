# Writes one text file per language for App Store Connect and checks Apple's limits: python3 release/store/make.py
import os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(here, "../../tools/strings"))
sys.dont_write_bytecode = True
from words import W
# the boxes as they stand in the app, group by group
boxes = re.findall(r"StyleInfo\(id: \.(\w+), free: \w+, shelf: \.(\w+)", open(os.path.join(here, "../../Foldsmith/Core/Spec.swift"), encoding="utf-8").read())
# the letters and the numbers, which the app makes one after the other
SIGNS = [
    ('Letters: A to Z, as boxes with a lid or open', 'Numbers: 0 to 9, as boxes with a lid or open'),
    ('Buchstaben: A bis Z, als Box mit Deckel oder offen', 'Zahlen: 0 bis 9, als Box mit Deckel oder offen'),
    ('Lettres : de A à Z, en boîtes avec couvercle ou ouvertes', 'Chiffres : de 0 à 9, en boîtes avec couvercle ou ouvertes'),
    ('Letras: de la A a la Z, como cajas con tapa o abiertas', 'Números: del 0 al 9, como cajas con tapa o abiertas'),
    ("Harfler: A'dan Z'ye, kapaklı ya da açık kutu olarak", "Sayılar: 0'dan 9'a, kapaklı ya da açık kutu olarak"),
    ('アルファベット：AからZまで、ふた付きまたはふたなしの箱', '数字：0から9まで、ふた付きまたはふたなしの箱'),
    ('알파벳: A부터 Z까지, 뚜껑이 있거나 열린 상자', '숫자: 0부터 9까지, 뚜껑이 있거나 열린 상자'),
]
count = len(boxes) + 26 + 10
def names(i):
    """One line for every group: its name and what is in it."""
    small = lambda t: t if i in (1, 5, 6) else t[0].lower() + t[1:]
    return "\n".join([W["shelf." + g][i] + ("：" if i == 5 else " : " if i == 2 else ": ") + ("、" if i == 5 else ", ").join(small(W["style." + b][i]) for b, x in boxes if x == g) for g in dict.fromkeys(g for _, g in boxes)] + list(SIGNS[i]))
# Names other accounts already hold: "Foldsmith: Box Template Maker", "Foldsmith: plantillas de cajas".
# No brand names among the keywords: Apple's rules for them do not allow it.
T = {
"en-US": (0, "Foldsmith: Box Templates", "Any size, print or cut SVG", "packaging,dieline,papercraft,gift,maker,pattern,envelope,cardboard,dxf,mailer,carton,letter,folding",
"Say what goes in. See the box fold in 3D. Print a template that fits.",
"""Gift boxes, shipping boxes and packaging in exactly the size you need: Foldsmith draws the box template, you print, cut and fold.

Choose what goes in, or set width, depth and height yourself. Turn the box, zoom in and watch it fold. Then print the template at home or send it to your cutting machine.

{count} TEMPLATES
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
"de-DE": (1, "Foldsmith: Schachtel-Vorlagen", "Boxen drucken, falten, plotten", "faltschachtel,geschenkbox,schachteln,basteln,verpackung,karton,vorlage,box,svg,plotter,buchstabe,dxf",
"Sag, was reinkommt. Sieh die Box in 3D. Druck eine Vorlage, die passt.",
"""Geschenkboxen, Versandkartons und Verpackungen genau in deiner Größe: Foldsmith zeichnet die Vorlage, du druckst, schneidest und faltest.

Wähle, was reinkommt, oder stell Breite, Tiefe und Höhe selbst ein. Dreh die Box, geh nah ran und sieh zu, wie sie sich faltet. Dann druckst du die Vorlage zu Hause oder schickst sie an deinen Schneideplotter.

{count} VORLAGEN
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
"fr-FR": (2, "Foldsmith : patrons de boîtes", "À imprimer ou découper en SVG", "boite,patron,gabarit,emballage,cadeau,carton,lettre,enveloppe,pliage,loisirs,creatifs,packaging,dxf",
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
"es-ES": (3, "Foldsmith: Cajas a medida", "Plantillas para imprimir y SVG", "moldes,regalo,letras,carton,embalaje,empaque,sobre,manualidades,caja,plantilla,patron,troquel,dxf",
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
"tr": (4, "Foldsmith: Kutu Şablonları", "Her ölçüde yazdır, SVG kes", "hediye,karton,ambalaj,kalıp,kutusu,yapımı,tasarım,zarf,harf,el işi,lazer,dxf,katlama,kargo,şablonu",
"İçine ne koyacağını seç. Kutuyu 3B gör. Tam oturan şablonu bas.",
"""Hediye kutusu, kargo kutusu ve ambalaj, tam istediğin ölçüde: Foldsmith kutu şablonunu çizer, sen yazdırır, keser ve katlarsın.

İçine ne koyacağını seç ya da genişlik, derinlik ve yüksekliği kendin ayarla. Kutuyu çevir, yaklaş, nasıl katlandığını izle. Sonra şablonu evde yazdır ya da kesim makinene gönder.

{count} ŞABLON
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
"ja": (5, "Foldsmith: 箱の型紙・展開図", "ギフトボックスも好きなサイズで印刷・SVGカット", "ペーパークラフト,ラッピング,梱包,封筒,厚紙,紙箱,工作,手作り,作り方,カッティングマシン,テンプレート,ハンドメイド,パッケージ,化粧箱,ダンボール,紙袋,設計,自作,レーザー,文字,dxf",
"入れる物を選び、3Dで箱を確かめて、ぴったりの型紙を印刷。",
"""ギフトボックスも発送用の箱もパッケージも、必要なサイズぴったりに。Foldsmithが型紙を描くので、あとは印刷して、切って、折るだけです。

入れる物を選ぶか、幅・奥行き・高さを自分で決めます。箱を回し、近づいて、折れていく様子を見られます。型紙は自宅で印刷するか、カッティングマシンに送れます。

{count}種類の型紙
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
"ko": (6, "Foldsmith: 상자 도안·전개도", "선물 상자를 원하는 크기로 인쇄·SVG 재단", "포장,패키지,봉투,만들기,종이공예,페이퍼크래프트,커팅기,템플릿,박스,택배,공예,칼선,지함,쇼핑백,디자인,제작,골판지,종이접기,핸드메이드,선물상자,단상자,프린트,알파벳,dxf",
"넣을 물건을 고르고, 3D로 상자를 보고, 딱 맞는 도안을 인쇄하세요.",
"""선물 상자도 택배 상자도 포장 상자도 필요한 크기에 딱 맞게. Foldsmith가 도안을 그려 주면 인쇄하고, 자르고, 접기만 하면 됩니다.

넣을 물건을 고르거나 너비, 깊이, 높이를 직접 정하세요. 상자를 돌리고 가까이 보면서 접히는 모습을 확인하세요. 그런 다음 집에서 인쇄하거나 커팅기로 보내세요.

도안 {count}종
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
# Version 1.2
NEW = {
"en-US": """{count} templates instead of 58.

• 29 new boxes: moon, cloud, bear, bunny, butterfly, pumpkin, castle, crown, purse, chest of drawers, desk organizer, tissue box, cupcake wrapper and more
• The letters A to Z and the numbers 0 to 9 as boxes, with a lid or open
• Boxes in a shape have a group of their own
• Fixed: box dividers now take the color and pattern you choose, on both sides
• Fixed: the largest boxes print every page, and no blank ones

Full version already unlocked? Then all new templates are yours at no extra cost.""",
"de-DE": """{count} Vorlagen statt 58.

• 29 neue Boxen: Mond, Wolke, Bär, Hase, Schmetterling, Kürbis, Burg, Krone, Handtasche, Mini-Kommode, Tisch-Organizer, Taschentuchbox, Cupcake-Banderole und mehr
• Die Buchstaben A bis Z und die Zahlen 0 bis 9 als Box, mit Deckel oder offen
• Boxen in besonderen Formen haben eine eigene Gruppe
• Behoben: Der Fächereinsatz übernimmt jetzt die gewählte Farbe und das Muster, auf beiden Seiten
• Behoben: Sehr große Boxen drucken jede Seite, und keine leeren mehr

Vollversion schon freigeschaltet? Dann gehören dir alle neuen Vorlagen ohne Aufpreis.""",
"fr-FR": """{count} modèles au lieu de 58.

• 29 nouvelles boîtes : lune, nuage, ours, lapin, papillon, citrouille, château fort, couronne, sac à main, mini-commode, organiseur de bureau, boîte à mouchoirs, caissette à cupcake et d'autres
• Les lettres de A à Z et les chiffres de 0 à 9 en boîtes, avec couvercle ou ouvertes
• Les boîtes aux formes originales ont leur propre groupe
• Corrigé : les intercalaires prennent la couleur et le motif choisis, des deux côtés
• Corrigé : les très grandes boîtes impriment toutes leurs pages, sans page vide

Version complète déjà débloquée ? Tous les nouveaux modèles sont à vous, sans supplément.""",
"es-ES": """{count} modelos en lugar de 58.

• 29 cajas nuevas: luna, nube, oso, conejo, mariposa, calabaza, castillo, corona, bolso, cajonera, organizador, caja de pañuelos, funda de cupcake y más
• Las letras de la A a la Z y los números del 0 al 9 como cajas, con tapa o abiertas
• Las cajas con forma tienen su propio grupo
• Corregido: los separadores toman el color y el estampado que eliges, por los dos lados
• Corregido: las cajas muy grandes imprimen todas sus páginas, sin páginas en blanco

¿Ya tienes la versión completa? Todos los modelos nuevos son tuyos sin coste adicional.""",
"tr": """58 yerine {count} şablon.

• 29 yeni kutu: ay, bulut, ayıcık, tavşan, kelebek, balkabağı, kale, taç, el çantası, çekmece kulesi, masa düzenleyici, mendil kutusu, cupcake sargısı ve daha fazlası
• A'dan Z'ye harfler ve 0'dan 9'a sayılar kutu olarak, kapaklı ya da açık
• Şekilli kutuların artık kendi grubu var
• Düzeltildi: Kutu bölmesi seçtiğin rengi ve deseni artık iki yüzüne de alıyor
• Düzeltildi: Çok büyük kutularda bütün sayfalar basılıyor, boş sayfa çıkmıyor

Tam sürümü daha önce açtıysan yeni şablonların hepsi ek ücret olmadan senin.""",
"ja": """型紙が58種類から{count}種類に増えました。

• 新しい箱29種類：月、雲、くま、うさぎ、ちょう、かぼちゃ、お城、王冠、ハンドバッグ、引き出しチェスト、卓上オーガナイザー、ティッシュケース、カップケーキラッパーなど
• AからZのアルファベットと0から9の数字も箱に。ふた付きでも、ふたなしでも作れます
• かたちの箱を独立したグループにまとめました
• 修正：仕切りにも、選んだ色と柄が両面に付くようになりました
• 修正：とても大きい箱でも全ページが印刷され、白紙のページは出なくなりました

フルバージョンをお持ちの方は、新しい型紙もすべて追加料金なしで使えます。""",
"ko": """도안이 58종에서 {count}종으로 늘었습니다.

• 새 상자 29종: 달, 구름, 곰돌이, 토끼, 나비, 호박, 성, 왕관, 핸드백, 미니 서랍장, 책상 정리함, 티슈 케이스, 컵케이크 래퍼 등
• A부터 Z까지의 알파벳과 0부터 9까지의 숫자도 상자로, 뚜껑이 있거나 열린 형태로
• 모양 상자를 따로 묶었습니다
• 수정: 칸막이에도 고른 색과 무늬가 양면에 적용됩니다
• 수정: 아주 큰 상자도 모든 페이지가 인쇄되고, 빈 페이지는 나오지 않습니다

정식 버전을 이미 구매했다면 새 도안을 모두 추가 비용 없이 쓸 수 있습니다.""",
}
bad = 0
for lang, (i, name, sub, keys, promo, text) in T.items():
    text = text.replace("{names}", names(i)).replace("{count}", str(count)); new = NEW[lang].replace("{count}", str(count))
    for what, s, top in (("name", name, 30), ("subtitle", sub, 30), ("keywords", keys, 100), ("promo", promo, 170), ("description", text, 4000), ("what is new", new, 4000)):
        if len(s) > top: print(lang, what, len(s), ">", top); bad = 1
    used = (name + " " + sub).lower().replace(":", " ").replace(",", " ").split()
    for k in keys.split(","):
        if k in used: print(lang, "keyword already in the name:", k); bad = 1
    if len(set(keys.split(","))) != len(keys.split(",")): print(lang, "keyword twice"); bad = 1
    open(os.path.join(here, lang + ".txt"), "w").write(f"NAME\n{name}\n\nSUBTITLE\n{sub}\n\nKEYWORDS\n{keys}\n\nPROMOTIONAL TEXT\n{promo}\n\nDESCRIPTION\n{text}\n\nWHAT'S NEW\n{new}\n")
    print(lang, len(name), len(sub), len(keys), len(text), len(new))
sys.exit(bad)
