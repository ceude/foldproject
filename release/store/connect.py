# Fills in the App Store page of Foldsmith through Apple's API. Never submits anything for review.
#   connect.py check                 reads and says what is missing
#   connect.py texts                 texts, categories, age rating, price, countries, build, in-app purchase
#   connect.py fill <picture folder> the same and the pictures
#   connect.py art <picture folder>  the header of the page and the picture among the search results
#   connect.py previews <film folder> the film of the app, <language>.mp4, above the pictures of the iPhone
#   connect.py rules                 what Apple accepts for those two
#   connect.py prices                what the full version costs in every country, reads only
#   connect.py newprices             gives it the prices of prices.json, at once and without a review: only when the owner has asked for it
# The log of a public repository can be read by anyone: nothing personal and no key is ever printed.
import base64, hashlib, json, os, re, sys, time, urllib.error, urllib.request
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
here = os.path.dirname(os.path.abspath(__file__))
APP, PRODUCT = "com.ceude.foldsmith", "com.ceude.foldsmith.full"
SITE, PRIVACY = "https://cudlabs.com/", "https://cudlabs.com/foldsmith/privacy/"
LOCALES = os.environ.get("LOCALES", "en-US de-DE fr-FR es-ES tr ja ko").split()
BUY = ("No account is needed. Gift box, folding carton, envelope and tray print for free in any size. "
       "The one-time purchase \"Full version\" unlocks the other 119 templates and the SVG and DXF files: open any box without the word Free, then Print or cut. "
       "Everything runs on the device, nothing is sent anywhere.")
# what App Review asks every new app (guideline 2.1), in the order of its questions
NOTE = open(os.path.join(here, "review.txt"), encoding="utf-8").read().strip()
assert len(NOTE) < 4000, len(NOTE)
IAP = {"en-US": ("Full version", "All boxes, SVG and DXF files"), "de-DE": ("Vollversion", "Alle Boxen, SVG- und DXF-Dateien"),
       "fr-FR": ("Version complète", "Toutes les boîtes, fichiers SVG et DXF"), "es-ES": ("Versión completa", "Todas las cajas, archivos SVG y DXF"),
       "tr": ("Tam sürüm", "Bütün kutular, SVG ve DXF dosyaları"), "ja": ("フルバージョン", "すべての箱、SVGとDXFファイル"),
       "ko": ("정식 버전", "모든 상자, SVG 및 DXF 파일")}

def b64(b): return base64.urlsafe_b64encode(b).rstrip(b"=")
_token = [0, ""]
def token():
    if time.time() - _token[0] < 600: return _token[1]
    raw = os.environ["ASC_KEY_P8"].replace("\\n", "\n")
    der = base64.b64decode(re.sub(r"[^A-Za-z0-9+/=]", "", re.sub(r"-+\s*(BEGIN|END)[A-Z ]*-*", "", raw)))
    key = serialization.load_der_private_key(der, None); now = int(time.time())
    head = b64(json.dumps({"alg": "ES256", "kid": os.environ["ASC_KEY_ID"].strip(), "typ": "JWT"}).encode())
    body = b64(json.dumps({"iss": os.environ["ASC_ISSUER_ID"].strip(), "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"}).encode())
    r, s = decode_dss_signature(key.sign(head + b"." + body, ec.ECDSA(hashes.SHA256())))
    _token[:] = [now, (head + b"." + body + b"." + b64(r.to_bytes(32, "big") + s.to_bytes(32, "big"))).decode()]
    return _token[1]
class Refused(Exception): pass
def call(method, path, body=None):
    url = path if path.startswith("http") else "https://api.appstoreconnect.apple.com" + path
    for turn in range(4):
        q = urllib.request.Request(url, method=method, data=None if body is None else json.dumps(body).encode(), headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(q, timeout=60) as r: t = r.read(); return json.loads(t) if t else {}
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503) and turn < 3: time.sleep(4 * (turn + 1)); continue
            try: why = "; ".join("%s: %s" % (x.get("code"), x.get("detail")) for x in json.loads(e.read()).get("errors", []))
            except Exception: why = ""
            raise Refused("%s %s → %d %s" % (method, re.sub(r"\?.*", "", path)[:90], e.code, why[:600]))
def get(path): return call("GET", path)
def every(path):
    out = []
    while path: d = get(path); out += d["data"]; path = d.get("links", {}).get("next")
    return out
def ref(type, id): return {"data": {"type": type, "id": id}}
def make(type, attributes=None, path=None, **links):
    d = {"type": type, "relationships": {k: v for k, v in links.items()}}
    if attributes: d["attributes"] = attributes
    return call("POST", path or "/v1/" + type, {"data": d})["data"]
def change(type, id, attributes, path=None): return call("PATCH", (path or "/v1/" + type) + "/" + id, {"data": {"type": type, "id": id, "attributes": attributes}})
bad = []
def step(name, f):
    try: print("ok   ", name, f() or "", flush=True)
    except Refused as e: bad.append(name); print("ERROR", name, e, flush=True)

def texts(locale):
    t = open(os.path.join(here, locale + ".txt"), encoding="utf-8").read()
    parts = re.split(r"^(NAME|SUBTITLE|KEYWORDS|PROMOTIONAL TEXT|DESCRIPTION|WHAT'S NEW)\n", t, flags=re.M)
    return {parts[i]: parts[i + 1].strip() for i in range(1, len(parts), 2)}
def upload(kind, file, more={}, **links):
    """Reserve, send, commit, as Apple wants it for every picture."""
    data = open(file, "rb").read()
    p = make(kind, {"fileName": os.path.basename(file), "fileSize": len(data), **more}, **links)
    for o in p["attributes"]["uploadOperations"]:
        q = urllib.request.Request(o["url"], method=o["method"], data=data[o["offset"]:o["offset"] + o["length"]], headers={h["name"]: h["value"] for h in o["requestHeaders"]})
        urllib.request.urlopen(q, timeout=120).read()
    change(kind, p["id"], {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()})
    return p["id"]

app = get("/v1/apps?filter[bundleId]=%s" % APP)["data"][0]; A = app["id"]
LIVE = ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION", "REPLACED_WITH_NEW_VERSION")
def unreleased(things, what):
    """The one being worked on. What is in the store can only be looked at."""
    things = list(things); state = lambda t: t["attributes"].get("state", t["attributes"].get("appStoreState"))
    for t in things:
        if (t["attributes"].get("appStoreState") or state(t)) not in LIVE and state(t) not in LIVE: return t
    if sys.argv[1:2] in (["check"], ["prices"], ["newprices"]): return things[0]
    if what == "version":
        # the number that the project has now; Apple copies texts and pictures of the last version into it
        number = re.search(r"MARKETING_VERSION = ([\d.]+);", open(os.path.join(here, "../../Foldsmith.xcodeproj/project.pbxproj")).read())[1]
        assert number not in [t["attributes"]["versionString"] for t in things], "version %s is in the store already" % number
        print("new version", number); return make("appStoreVersions", {"platform": "IOS", "versionString": number, "releaseType": "AFTER_APPROVAL"}, app=ref("apps", A))
    sys.exit("No %s that can be changed." % what)
versions = list(every("/v1/apps/%s/appStoreVersions?filter[platform]=IOS" % A)); version = unreleased(versions, "version"); V = version["id"]
# the very first version of an app has no news
first = all(v["id"] == V for v in versions)
info = unreleased(every("/v1/apps/%s/appInfos" % A), "app information"); I = info["id"]
iap = next(p for p in every("/v1/apps/%s/inAppPurchasesV2" % A) if p["attributes"]["productId"] == PRODUCT); P = iap["id"]
def builds(): return [b for b in every("/v1/builds?filter[app]=%s&sort=-uploadedDate&limit=20" % A) if b["attributes"]["processingState"] == "VALID" and not b["attributes"]["expired"]]

def check():
    a = get("/v1/appStoreVersions/" + V)["data"]["attributes"]; app = get("/v1/apps/" + A)["data"]; iap = get("/v2/inAppPurchases/" + P)["data"]
    print("version", a["versionString"], a["appStoreState"], "release:", a["releaseType"], "copyright:", bool(a["copyright"]))
    try: b = get("/v1/appStoreVersions/%s/build" % V)["data"]
    except Refused: b = None
    print("builds", [x["attributes"]["version"] for x in builds()], "chosen:", b and b["attributes"]["version"])
    for x in get("/v1/builds?filter[app]=%s&sort=-uploadedDate&limit=3" % A)["data"]:
        t = x["attributes"]; print("  build", t["version"], t["processingState"], "icon:", (t.get("iconAssetToken") or {}).get("templateUrl") or "none")
    try:
        for r in every("/v1/reviewSubmissions?filter[app]=%s" % A):
            print("review", r["attributes"]["state"], r["attributes"].get("submittedDate"), [i["attributes"]["state"] for i in every("/v1/reviewSubmissions/%s/items" % r["id"])])
    except Refused as e: print("review: not readable", e)
    for l in every("/v1/appStoreVersions/%s/appStoreVersionLocalizations" % V):
        x = l["attributes"]; sets = every("/v1/appStoreVersionLocalizations/%s/appScreenshotSets?include=appScreenshots" % l["id"])
        shots = {}
        for s in sets:
            got = every("/v1/appScreenshotSets/%s/appScreenshots" % s["id"])
            shots[s["attributes"]["screenshotDisplayType"]] = "%d (%s)" % (len(got), ",".join(sorted({(g["attributes"].get("assetDeliveryState") or {}).get("state", "?") for g in got})))
        for t, s in films(l["id"]).items(): shots["film " + t] = [((g["attributes"].get("assetDeliveryState") or g["attributes"].get("videoDeliveryState") or {}).get("state", "?"), g["attributes"].get("previewFrameTimeCode")) for g in every("/v1/appPreviewSets/%s/appPreviews" % s)]
        print("  page", x["locale"], {k: len(x[k] or "") for k in ("description", "keywords", "promotionalText", "whatsNew")}, "support:", x["supportUrl"], shots, {k: [p["attributes"].get("state") for p in placed(l["id"], k)] for k in ART})
    for l in every("/v1/appInfos/%s/appInfoLocalizations" % I): x = l["attributes"]; print("  name", x["locale"], x["name"], "|", x["subtitle"], "|", x["privacyPolicyUrl"])
    for c in ("primaryCategory", "secondaryCategory"):
        try: d = get("/v1/appInfos/%s/%s" % (I, c))["data"]
        except Refused: d = None
        print(c, d and d["id"])
    d = get("/v1/appInfos/%s/ageRatingDeclaration" % I)["data"]["attributes"]; print("age rating, not answered:", [k for k, v in d.items() if v is None])
    print("age:", info["attributes"].get("appStoreAgeRating"), "| third-party content:", app["attributes"].get("contentRightsDeclaration"))
    try: get("/v1/appPriceSchedules/%s/baseTerritory" % A); print("price:", [x["attributes"]["customerPrice"] for x in get("/v1/appPriceSchedules/%s/manualPrices?include=appPricePoint" % A).get("included", []) if x["type"] == "appPricePoints"] or "none chosen")
    except Refused as e: print("price: missing", e)
    try: get("/v1/apps/%s/appAvailabilityV2" % A); print("countries: set")
    except Refused as e: print("countries: missing", e)
    try:
        d = get("/v1/appStoreVersions/%s/appStoreReviewDetail" % V)["data"]; x = d["attributes"] if d else {}
        print("review contact, empty:", [k for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail") if not x.get(k)], "notes:", len(x.get("notes") or ""))
    except Refused as e: print("review contact: missing")
    print("purchase", iap["attributes"]["state"], "note:", len(iap["attributes"].get("reviewNote") or ""))
    for v in every("/v2/inAppPurchases/%s/versions" % P):
        print("  purchase version", v["attributes"], [(l["attributes"]["locale"], l["attributes"]["name"]) for l in every("/v1/inAppPurchaseVersions/%s/localizations" % v["id"])])
    try: print("  purchase picture:", (get("/v2/inAppPurchases/%s/appStoreReviewScreenshot" % P)["data"] or {}).get("attributes", {}).get("assetDeliveryState"))
    except Refused: print("  purchase picture: missing")

def fill(folder):
    pictures_here = sorted(os.listdir(folder)) if folder else []
    step("version", lambda: change("appStoreVersions", V, {"copyright": version["attributes"].get("copyright") or "2026 cud.labs", "releaseType": "AFTER_APPROVAL"}) and "")
    def rights(): change("apps", A, {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"})
    step("third-party content", rights)
    def categories():
        call("PATCH", "/v1/appInfos/" + I, {"data": {"type": "appInfos", "id": I, "relationships": {"primaryCategory": ref("appCategories", "GRAPHICS_AND_DESIGN"), "secondaryCategory": ref("appCategories", "LIFESTYLE")}}})
    step("categories", categories)
    def age():
        d = get("/v1/appInfos/%s/ageRatingDeclaration" % I)["data"]; have = d["attributes"]
        # nothing of all this is in an app about cardboard boxes
        yes = ["advertising", "ageAssurance", "datingAndRelationships", "gambling", "healthOrWellnessTopics", "lootBox", "messagingAndChat", "parentalControls", "sharedLocation", "socialMedia", "socialMediaAgeRestricted", "unrestrictedWebAccess", "userGeneratedContent"]
        level = ["alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons", "horrorOrFearThemes", "matureOrSuggestiveThemes", "medicalOrTreatmentInformation", "profanityOrCrudeHumor",
                 "sexualContentGraphicAndNudity", "sexualContentOrNudity", "violenceCartoonOrFantasy", "violenceRealistic", "violenceRealisticProlongedGraphicOrSadistic"]
        change("ageRatingDeclarations", d["id"], {**{k: False for k in yes if k in have}, **{k: "NONE" for k in level if k in have}})
        return "left empty: %s" % [k for k in have if k not in yes + level and have[k] is None]
    step("age rating", age)
    def price():
        try:
            if get("/v1/appPriceSchedules/%s/manualPrices" % A)["data"]: return "already set"
        except Refused: pass
        free = next(p for p in every("/v1/apps/%s/appPricePoints?filter[territory]=DEU&limit=200" % A) if float(p["attributes"]["customerPrice"]) == 0)
        call("POST", "/v1/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {"app": ref("apps", A), "baseTerritory": ref("territories", "DEU"), "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}},
             "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None}, "relationships": {"appPricePoint": ref("appPricePoints", free["id"])}}]})
        return "free"
    step("price", price)
    def countries():
        try: get("/v1/apps/%s/appAvailabilityV2" % A); return "already set"
        except Refused: pass
        all = [t["id"] for t in every("/v1/territories?limit=200")]
        call("POST", "/v2/appAvailabilities", {"data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True}, "relationships": {"app": ref("apps", A), "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": "${%s}" % t} for t in all]}}},
             "included": [{"type": "territoryAvailabilities", "id": "${%s}" % t, "attributes": {"available": True}, "relationships": {"territory": ref("territories", t)}} for t in all]})
        return "%d countries" % len(all)
    step("countries", countries)
    def build():
        b = builds()[0]; call("PATCH", "/v1/appStoreVersions/%s/relationships/build" % V, {"data": {"type": "builds", "id": b["id"]}}); return "build " + b["attributes"]["version"]
    step("build", build)
    def note():
        try: d = get("/v1/appStoreVersions/%s/appStoreReviewDetail" % V)["data"]
        except Refused: d = None
        if d and d["attributes"].get("notes") == NOTE: return "already there"
        x = {"notes": NOTE, "demoAccountRequired": False}
        change("appStoreReviewDetails", d["id"], x) if d else make("appStoreReviewDetails", x, appStoreVersion=ref("appStoreVersions", V))
    step("note for the review", note)
    names = {l["attributes"]["locale"]: l["id"] for l in every("/v1/appInfos/%s/appInfoLocalizations" % I)}
    for locale in LOCALES:
        t = texts(locale)
        def name():
            x = {"name": t["NAME"], "subtitle": t["SUBTITLE"], "privacyPolicyUrl": PRIVACY}
            change("appInfoLocalizations", names[locale], x) if locale in names else make("appInfoLocalizations", {"locale": locale, **x}, appInfo=ref("appInfos", I))
        step("name " + locale, name)
        # a new name makes Apple add the page of this language by itself
        pages = {l["attributes"]["locale"]: l["id"] for l in every("/v1/appStoreVersions/%s/appStoreVersionLocalizations" % V)}
        def page():
            x = {"description": t["DESCRIPTION"], "keywords": t["KEYWORDS"], "promotionalText": t["PROMOTIONAL TEXT"], "supportUrl": SITE, "marketingUrl": SITE, **({} if first else {"whatsNew": t["WHAT'S NEW"]})}
            if locale in pages: change("appStoreVersionLocalizations", pages[locale], x)
            else: pages[locale] = make("appStoreVersionLocalizations", {"locale": locale, **x}, appStoreVersion=ref("appStoreVersions", V))["id"]
        step("texts " + locale, page)
        for device, kind in (("phone", "APP_IPHONE_67"), ("pad", "APP_IPAD_PRO_3GEN_129")):
            files = [f for f in pictures_here if f.startswith("%s-%s-" % (device, locale))]
            def pictures():
                if not files or locale not in pages: return "no pictures"
                sets = {s["attributes"]["screenshotDisplayType"]: s["id"] for s in every("/v1/appStoreVersionLocalizations/%s/appScreenshotSets" % pages[locale])}
                s = sets.get(kind) or make("appScreenshotSets", {"screenshotDisplayType": kind}, appStoreVersionLocalization=ref("appStoreVersionLocalizations", pages[locale]))["id"]
                for old in every("/v1/appScreenshotSets/%s/appScreenshots" % s): call("DELETE", "/v1/appScreenshots/" + old["id"])
                ids = [upload("appScreenshots", os.path.join(folder, f), appScreenshotSet=ref("appScreenshotSets", s)) for f in files]
                call("PATCH", "/v1/appScreenshotSets/%s/relationships/appScreenshots" % s, {"data": [{"type": "appScreenshots", "id": i} for i in ids]})
                return "%d pictures" % len(ids)
            if folder: step("pictures %s %s" % (device, locale), pictures)
    # what is in the store already stays as it is, or Apple would have to look at the purchase again
    if iap["attributes"]["state"] == "APPROVED": print("ok    purchase: in the store, not touched"); return
    step("purchase, note", lambda: change("inAppPurchases", P, {"reviewNote": BUY}, "/v2/inAppPurchases") and "")
    def shot():
        try: d = get("/v2/inAppPurchases/%s/appStoreReviewScreenshot" % P)["data"]
        except Refused: d = None
        if d: call("DELETE", "/v1/inAppPurchaseAppStoreReviewScreenshots/" + d["id"])
        upload("inAppPurchaseAppStoreReviewScreenshots", os.path.join(folder, "purchase.png"), inAppPurchaseV2=ref("inAppPurchases", P))
    if "purchase.png" in pictures_here: step("purchase, picture", shot)
    def words():
        v = next((v for v in every("/v2/inAppPurchases/%s/versions" % P) if v["attributes"]["state"] in ("PREPARE_FOR_SUBMISSION", "MISSING_METADATA", "DEVELOPER_REJECTED", "REJECTED")), None)
        if not v: return "already with the version for the review"
        have = {l["attributes"]["locale"]: l["id"] for l in every("/v1/inAppPurchaseVersions/%s/localizations" % v["id"])}
        for l, (n, d) in IAP.items():
            if l not in have: make("inAppPurchaseLocalizations", {"locale": l, "name": n, "description": d}, "/v2/inAppPurchaseLocalizations", version=ref("inAppPurchaseVersions", v["id"]))
        return "%d languages" % len(IAP)
    step("purchase, texts", words)

ART = {"header": "PRODUCT_PAGE_HEADER_ASSET", "search": "APP_STORE_SEARCH_RESULTS_ASSET"}
def placed(page, kind): return every("/v1/appStoreVersionLocalizations/%s/placements?filter[placementType]=%s" % (page, ART[kind]))
def art(folder):
    """The header above the page and the picture among the search results, for every language."""
    library = get("/v1/apps/%s/assetLibrary" % A)["data"]["id"]; there = every("/v1/appAssetLibraries/%s/images?filter[category]=CREATIVE_ASSETS&limit=200" % library)
    pages = {l["attributes"]["locale"]: l["id"] for l in every("/v1/appStoreVersions/%s/appStoreVersionLocalizations" % V)}
    def picture(file):
        """Into the library, unless the same picture is there already, and wait until Apple has looked at it."""
        data = open(os.path.join(folder, file), "rb").read(); name = "%s %s" % (file.rsplit(".", 1)[0], hashlib.md5(data).hexdigest()[:8])
        p = next((x for x in there if x["attributes"].get("referenceName") == name and x["attributes"]["state"] not in ("AWAITING_UPLOAD", "FAILED", "ARCHIVED", "REJECTED")), None)
        if not p:
            p = make("appAssetLibraryImages", {"category": "CREATIVE_ASSETS", "fileName": file, "fileSize": len(data), "referenceName": name}, assetLibrary=ref("appAssetLibraries", library))
            for o in p["attributes"]["uploadOperations"]:
                q = urllib.request.Request(o["url"], method=o["method"], data=data[o["offset"]:o["offset"] + o["length"]], headers={h["name"]: h["value"] for h in o["requestHeaders"]})
                urllib.request.urlopen(q, timeout=120).read()
            change("appAssetLibraryImages", p["id"], {"uploaded": True})
        for _ in range(40):
            a = get("/v1/appAssetLibraryImages/" + p["id"])["data"]["attributes"]
            if a["state"] not in ("AWAITING_UPLOAD", "UPLOAD_COMPLETE"): break
            time.sleep(3)
        if a["state"] == "FAILED": raise Refused("%s: %s" % (file, a.get("stateDetails")))
        return p["id"], a["state"]
    ids = {}
    def load(file): ids[file], state = picture(file); return state
    for file in ["header.png"] + ["search-%s.jpg" % l for l in LOCALES]: step("picture " + file, lambda: load(file))
    for l in LOCALES:
        for kind, file in (("header", "header.png"), ("search", "search-%s.jpg" % l)):
            def place():
                if file not in ids: raise Refused("no picture")
                for old in placed(pages[l], kind): call("DELETE", "/v1/appAssetLibraryPlacements/" + old["id"])
                return make("appAssetLibraryPlacements", {"placementType": ART[kind], "placementGroup": "DEFAULT_PROFILE"}, image=ref("appAssetLibraryImages", ids[file]), appStoreVersionLocalization=ref("appStoreVersionLocalizations", pages[l]))["attributes"].get("state")
            step("%s %s" % (kind, l), place)
FILM, STILL = "IPHONE_67", "00:00:01:15"  # the size of the pictures too; the moment that stands there until the film runs (hours, minutes, seconds, pictures)
def films(page): return {s["attributes"]["previewType"]: s["id"] for s in every("/v1/appStoreVersionLocalizations/%s/appPreviewSets" % page)}
def previews(folder):
    """The film of the app, for every language that has one in the folder. The old one goes only after the new one has arrived."""
    pages = {l["attributes"]["locale"]: l["id"] for l in every("/v1/appStoreVersions/%s/appStoreVersionLocalizations" % V)}
    def film(l):
        s = films(pages[l]).get(FILM) or make("appPreviewSets", {"previewType": FILM}, appStoreVersionLocalization=ref("appStoreVersionLocalizations", pages[l]))["id"]
        there = list(every("/v1/appPreviewSets/%s/appPreviews" % s)); same = hashlib.md5(open(os.path.join(folder, l + ".mp4"), "rb").read()).hexdigest()
        for p in there:
            if p["attributes"].get("sourceFileChecksum") == same and (p["attributes"].get("assetDeliveryState") or p["attributes"].get("videoDeliveryState") or {}).get("state") == "COMPLETE": return p["id"]
        old = [p["id"] for p in there]
        while len(old) > 2: call("DELETE", "/v1/appPreviews/" + old.pop())  # three is the most that Apple keeps
        new = upload("appPreviews", os.path.join(folder, l + ".mp4"), {"mimeType": "video/mp4", "previewFrameTimeCode": STILL}, appPreviewSet=ref("appPreviewSets", s))
        for o in old: call("DELETE", "/v1/appPreviews/" + o)
        return new
    ids = {}
    def send(l): ids[l] = film(l)
    for l in LOCALES: step("film " + l, lambda: send(l))
    def seen(l):
        """Apple looks at every film; that takes a few minutes."""
        for _ in range(60):
            a = get("/v1/appPreviews/" + ids[l])["data"]["attributes"]; x = a.get("assetDeliveryState") or a.get("videoDeliveryState") or {}
            if x.get("state") in ("COMPLETE", "FAILED"): break
            time.sleep(10)
        if x.get("state") == "FAILED": raise Refused(json.dumps(x))
        if x.get("state") == "COMPLETE" and a.get("previewFrameTimeCode") != STILL: a = change("appPreviews", ids[l], {"previewFrameTimeCode": STILL})["data"]["attributes"]  # only now, before that Apple forgets it
        return "%s, still at %s" % (x.get("state"), a.get("previewFrameTimeCode"))
    for l in LOCALES:
        if l in ids: step("film looked at " + l, lambda: seen(l))
def rules():
    """What Apple accepts for the two."""
    for d in every("/v1/appAssetLibraryRefData"):
        for k in ("imageSpecs", "videoSpecs"):
            for x in d["attributes"][k]:
                if set(ART.values()) & set(x["compatiblePlacementTypes"]): print(k, json.dumps(x))

def costs():
    """What the full version costs now: the prices chosen by hand, and the ones Apple works out from the first country."""
    s = get("/v2/inAppPurchases/%s/iapPriceSchedule" % P)["data"]["id"]; base = get("/v1/inAppPurchasePriceSchedules/%s/baseTerritory" % s)["data"]["id"]; out = {}
    for kind in ("automaticPrices", "manualPrices"):
        path = "/v1/inAppPurchasePriceSchedules/%s/%s?include=inAppPurchasePricePoint,territory&limit=200" % (s, kind)
        while path:
            d = get(path); path = d.get("links", {}).get("next"); point = {x["id"]: x["attributes"] for x in d.get("included", []) if x["type"] == "inAppPurchasePricePoints"}
            for x in d["data"]:
                if x["attributes"].get("endDate"): continue # over, or soon over
                l = x["relationships"]; p = point[l["inAppPurchasePricePoint"]["data"]["id"]]; out[l["territory"]["data"]["id"]] = (float(p["customerPrice"]), float(p["proceeds"]), kind[0] == "m", x["attributes"].get("startDate"))
    return base, out
def prices():
    base, now = costs(); print("full version, first country %s, %d countries, %d by hand" % (base, len(now), sum(x[2] for x in now.values())))
    for t, (c, p, hand, since) in sorted(now.items(), key=lambda q: (not q[1][2], q[0])): print("  %s %s, for the owner %s%s%s" % (t, c, p, ", by hand" if hand else "", ", from " + since if since else ""))
def wanted():
    """The prices of prices.json as Apple has them: only what it offers, and never something near it without a word."""
    want = json.load(open(os.path.join(here, "prices.json"))); points, missing = {}, []
    for t, price in want["prices"].items():
        have = {float(x["attributes"]["customerPrice"]): x for x in every("/v2/inAppPurchases/%s/pricePoints?filter[territory]=%s&limit=200" % (P, t))}; p = have.get(float(price))
        if p: points[t] = p["id"]; print("  wanted %s %s, for the owner %s" % (t, price, p["attributes"]["proceeds"]))
        else: missing.append(t); print("  wanted %s %s: Apple does not have it, near it: %s" % (t, price, sorted(sorted(have, key=lambda q: abs(q - float(price)))[:7])))
    return want, points, missing
def newprices():
    want, points, missing = wanted()
    if missing: sys.exit("nothing changed")
    call("POST", "/v1/inAppPurchasePriceSchedules", {"data": {"type": "inAppPurchasePriceSchedules", "relationships": {"inAppPurchase": ref("inAppPurchases", P), "baseTerritory": ref("territories", want["first"]), "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${%s}" % t} for t in points]}}},
         "included": [{"type": "inAppPurchasePrices", "id": "${%s}" % t, "attributes": {"startDate": None}, "relationships": {"inAppPurchaseV2": ref("inAppPurchases", P), "inAppPurchasePricePoint": ref("inAppPurchasePricePoints", i)}} for t, i in points.items()]})
    time.sleep(5); _, now = costs(); wrong = {t: now.get(t) for t, price in want["prices"].items() if not now.get(t) or now[t][0] != float(price)}
    print("ERROR not as wanted: %s" % wrong if wrong else "ok    all %d prices are as wanted" % len(points)); bad.extend(["prices"] if wrong else [])

def submit():
    """Sends the version to the review, and only when nothing is missing. Run it only when the owner of the app has asked for it."""
    a = get("/v1/appStoreVersions/" + V)["data"]["attributes"]; b = get("/v1/appStoreVersions/%s/build" % V)["data"]; missing = []
    if a["appStoreState"] != "PREPARE_FOR_SUBMISSION": sys.exit("version %s is %s already" % (a["versionString"], a["appStoreState"]))
    if not b or b["attributes"]["version"] != max((x["attributes"]["version"] for x in builds()), key=int): missing.append("the newest build")
    pages = {l["attributes"]["locale"]: l for l in every("/v1/appStoreVersions/%s/appStoreVersionLocalizations" % V)}
    done = lambda g: (g["attributes"].get("assetDeliveryState") or g["attributes"].get("videoDeliveryState") or {}).get("state") == "COMPLETE"
    for l in LOCALES:
        if l not in pages: missing.append(l); continue
        t, x, page = texts(l), pages[l]["attributes"], pages[l]["id"]
        for k, n in (("description", "DESCRIPTION"), ("keywords", "KEYWORDS"), ("promotionalText", "PROMOTIONAL TEXT"), ("whatsNew", "WHAT'S NEW")):
            if (x[k] or "").strip() != t[n].strip(): missing.append("%s: %s is not the text of the project" % (l, k))
        have = {q["attributes"]["screenshotDisplayType"]: [done(g) for g in every("/v1/appScreenshotSets/%s/appScreenshots" % q["id"])] for q in every("/v1/appStoreVersionLocalizations/%s/appScreenshotSets" % page)}
        for k in ("APP_IPHONE_67", "APP_IPAD_PRO_3GEN_129"):
            if not have.get(k) or not all(have[k]): missing.append("%s: pictures %s" % (l, k))
        film = [done(g) for q in films(page).values() for g in every("/v1/appPreviewSets/%s/appPreviews" % q)]
        if not film or not all(film): missing.append("%s: film" % l)
    if missing: sys.exit("not sent, missing: " + "; ".join(missing))
    print("ok    nothing missing in", len(LOCALES), "languages, build", b["attributes"]["version"], flush=True)
    r = next((r for r in every("/v1/reviewSubmissions?filter[app]=%s&filter[platform]=IOS" % A) if r["attributes"]["state"] == "READY_FOR_REVIEW"), None) or make("reviewSubmissions", {"platform": "IOS"}, app=ref("apps", A))
    if not list(every("/v1/reviewSubmissions/%s/items" % r["id"])): make("reviewSubmissionItems", reviewSubmission=ref("reviewSubmissions", r["id"]), appStoreVersion=ref("appStoreVersions", V))
    change("reviewSubmissions", r["id"], {"submitted": True}); time.sleep(5)
    print("ok    sent:", get("/v1/reviewSubmissions/" + r["id"])["data"]["attributes"]["state"], flush=True)

if sys.argv[1] == "rules": rules(); sys.exit()
if sys.argv[1] in ("prices", "newprices"):
    prices()
    if sys.argv[1] == "newprices": newprices(); prices()
    else: wanted()
    sys.exit("not done" if bad else 0)
if sys.argv[1] == "submit": submit()
if sys.argv[1] == "art": art(sys.argv[2])
if sys.argv[1] == "previews": previews(sys.argv[2])
if sys.argv[1] == "fill": fill(sys.argv[2])
if sys.argv[1] == "texts": fill(None)
check()
if bad: sys.exit("not done: " + ", ".join(bad))
