"""Lookup tables for the offline question compiler, see NOTICE.md."""

import html
import json
import re
import zipfile
from collections import defaultdict
from functools import lru_cache
from pathlib import Path

from world import codes, countries, names, read, root


def clean(text):
    return " ".join(re.sub("<[^>]+>", " ", html.unescape(text)).replace("’", "'").split())


def plain(t):
    return " " + re.sub(r"[\W_]+", " ", t.lower()).strip() + " "


def field(obj, *keys):
    for k in keys:
        obj = obj.get(k, {})
    return clean(obj.get("text", ""))


def short(t):
    return 1 < len(t) <= 34 and not re.search(r"[^a-zA-Z\u00c0-\u024f\- '.&,()/]", t)


geo = {
    d[0]: d
    for l in (root / "geocountry.txt").read_text().splitlines()
    if len(d := l.split("\t")) > 17
}
ne = {
    f["properties"]["ISO_A2_EH"]: f["properties"]
    for f in read("../nlsources/ne10.json")["features"][::-1]
}
languages = read("pkg/minimal/languages.en.min.json")
currencies = read("pkg/currencies.min.json")
food = {
    c: (name, desc)
    for c, name, desc in (l.split("|") for l in Path("tools/food.txt").read_text().splitlines())
}
assert set(food) == set(codes)
places = defaultdict(list)
for feature in read("places.json")["features"]:
    p = feature["properties"]
    c = p["iso_a2"]
    if c in codes and short(p["name"]):
        places[c].append((p["pop_max"], p["name"], p["latitude"], p["longitude"]))
with zipfile.ZipFile(root / "cities.zip") as archive:
    for line in archive.read("cities15000.txt").decode().splitlines():
        d = line.split("\t")
        if d[8] in codes and short(d[1]) and d[7] in ("PPL", "PPLA", "PPLA2", "PPLC"):
            places[d[8]].append((int(d[14]), d[1], float(d[4]), float(d[5])))
sites = defaultdict(list)
for item in read("sites.json"):
    name = clean(item["name_en"])
    if item["iso_codes"] and len(item["iso_codes"]) == 1 and short(name):
        sites[item["iso_codes"][0]].append(
            (name, str(item["date_inscribed"])[:4], item["category"], item["id_no"])
        )
ccy = {}
money = {}
cap = {}
peak = {}
anthem = {}
region = {}
border = {}
lat = {}
lon = {}
books = {}
for c in codes:
    code = {"IL": "IS", "NO": "NO", "SS": "OD"}.get(c, ne[c]["FIPS_10"])
    paths = list(root.glob("factbook.json-master/*/" + code.lower() + ".json"))
    book = json.loads(paths[0].read_text()) if paths else {}
    books[c] = book
    ccy[c] = countries[c]["currency"][0]
    money[c] = currencies.get(ccy[c], {}).get("name", geo[c][11])
    cap[c] = {"LK": "Sri Jayawardenepura Kotte", "SZ": "Mbabane", "GQ": "Ciudad de la Paz"}.get(
        c, countries[c]["capital"]
    )
    region[c] = ne[c]["SUBREGION"]
    border[c] = [k for k in geo[c][17].split(",") if k in codes and {c, k} != {"US", "CU"}]
    lat[c], lon[c] = ne[c]["LABEL_Y"], ne[c]["LABEL_X"]
    if places[c]:
        _, _, lat[c], lon[c] = min(places[c], key=lambda x: (x[1] != cap[c], -x[0]))
    top = field(book, "Geography", "Elevation", "highest point")
    t = re.split(r"\s+\d|\s*\(|;|, ", top)[0]
    if short(t) and t[0].isupper() and "unnamed" not in t.lower() and "near " not in t:
        peak[c] = t
    song = re.search(r'"([^"]+)"', field(book, "Government", "National anthem(s)", "title"))
    if song and short(song[1]):
        anthem[c] = song[1]
    sites[c].sort()
cap_ok = [
    c
    for c in codes
    if c not in "NR PS IL GQ ZA BO LK SZ CH ID YE SD".split() and cap[c].lower() != names[c].lower()
]


def article(c):
    return ("the " if c in "GB AE US NL PH BS GM CG DO MV CF MH".split() else "") + names[c]


def nearby(c, k):
    return abs(lat[c] - lat[k]) + abs((lon[c] - lon[k] + 180) % 360 - 180) * 0.7


# Short travel vocabulary, grouped by what a player might do on a trip.
words = {
    "Fruit": ("At a fruit stall", "🍇🍈🍉🍊🍋🍌🍍🥭🍎🍏🍐🍑🍒🍓🫐🥝🥥🥑"),
    "Vegetables": ("In a grocery shop", "🍅🍆🥔🥕🌽🌶🥒🥬🥦🧄🧅🍄🥜🫘"),
    "Café": (
        "On a café menu",
        "🍞🥐🥖🥨🥯🥞🧇🧀🥚🍳🥓🥪🍕🌭🍔🍟🥗🍝🥟🍤🍨🍩🍪🍰🥧🍫🍬🍯",
    ),
    "Animals": (
        "In a wildlife guide",
        "🐒🦍🦧🐕🐩🐺🦊🦝🐈🦁🐅🐆🐎🦄🦓🦌🦬🐂🐄🐖🐗🐏🐐🐪🐫🦙🦒🐘🦏🦛🐁🐇🦔🦇🐻🐨🐼🦥🦦🦨🦘",
    ),
    "Birds": ("In a bird guide", "🦃🐔🐓🐧🐦🦅🦆🦢🦉🦩🦚🦜"),
    "Sea life": ("At an aquarium", "🐢🐳🐬🦭🐟🐠🐡🦈🐙🐚🦀🦞🦐🦑🦪"),
    "Gardens": ("In a nature book", "🐌🦋🐛🐜🐝🪲🐞🦗🪳🕷🦂🦟🪰🪱🌷🌹🌺🌻🌵🌴🌲🍀🍁"),
    "On the road": (
        "In a travel guide",
        "🚂🚆🚇🚊🚌🚑🚒🚕🚗🚚🚜🚲🛵🚁🚀🚢🚤⛵🛶🚦⛽🏥🏦🏨🏫🏭🏰",
    ),
    "Packing": (
        "On a packing list",
        "🧦🧤🧣👕👖👗👘👙👚👜🎒👞👟👠👡👢👑👒🎩🧢👓🕶🥽💍💄🧳📷🔑🔦🕯🪥🧼🪒",
    ),
    "Pastimes": (
        "In a hobby shop",
        "🎸🎹🎺🎻🥁🪕🪗🪘🎤🎧🎨🎲🧩🧸🪁🪀🎯🎮🎾🎿🏀🏐🏈🏉🥏🎳🏓🏸🥊🛷",
    ),
}


@lru_cache(None)
def dictionary(lang):
    file = f"cldr/annotations/{lang}/annotations.json"
    if not (root / file).exists():
        return {}
    annotations = read(file)["annotations"]["annotations"]
    return {k: v["tts"][0] for k, v in annotations.items() if v.get("tts") and v["tts"][0] != "↑↑↑"}


def locales(c):
    langs = countries[c]["languages"][:3]
    # Include widely used local languages where the country list only names English.
    langs = {
        "GB": ["cy", "gd"],
        "NZ": ["mi"],
        "NG": ["yo", "ig", "ha"],
        "GH": ["ak"],
        "CM": ["fr"],
        "US": ["es"],
        "ZW": ["nd"],
        "ZM": ["ny"],
        "MU": ["fr"],
        "IE": ["ga"],
        "IN": ["hi", "ta", "bn"],
        "SG": ["ms", "zh", "ta"],
        "ZA": ["af", "zu", "xh"],
        "UG": ["sw"],
    }.get(c, langs)
    return langs
