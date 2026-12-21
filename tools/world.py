"""Rebuild the offline world boards. Run from the repository root, see NOTICE.md."""

import colorsys
import io
import json
import math
import random
from collections import defaultdict
from pathlib import Path

import cairosvg
from PIL import Image
from shapely import LineString, Point, get_parts, unary_union
from shapely.affinity import scale, translate
from shapely.geometry import Polygon, shape

root = Path("build/earth")
data = Path("data")


def read(path):
    return json.loads((root / path).read_text())


def save(path, obj):
    (data / path).write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")) + "\n")


original = ["MY", "JP", "AU", "NL"]
codes = """AD AE AF AG AL AM AO AR AT AU AZ BA BB BD BE BF BG BH BI BJ BN BO BR BS BT BW BY BZ CA CD CF CG CH CI CL CM CN CO CR CU CV CY CZ DE DJ DK DM DO DZ EC EE EG ER ES ET FI FJ FM FR GA GB GD GE GH GM GN GQ GR GT GW GY HN HR HT HU ID IE IL IN IQ IR IS IT JM JO JP KE KG KH KI KM KN KP KR KW KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MG MH MK ML MM MN MR MT MU MV MW MX MY MZ NA NE NG NI NL NO NP NR NZ OM PA PE PG PH PK PL PS PT PW PY QA RO RS RU RW SA SB SC SD SE SG SI SK SL SM SN SO SR SS ST SV SY SZ TD TG TH TJ TL TM TN TO TR TT TV TW TZ UA UG US UY UZ VA VC VE VN VU WS XK YE ZA ZM ZW""".split()
assert len(set(codes)) == 197
countries = read("pkg/countries.min.json")
for iso, name in dict(
    CD="DR Congo",
    TL="Timor-Leste",
    ST="São Tomé and Príncipe",
    TR="Türkiye",
    VA="Vatican City",
    CV="Cabo Verde",
).items():
    countries[iso]["name"] = name
codes = original + sorted(set(codes) - set(original), key=lambda c: countries[c]["name"])
names = {c: countries[c]["name"] for c in codes}
extra = dict(
    GB="UK Britain England Scotland Wales",
    CD="Democratic Republic of the Congo DRC Congo Kinshasa",
    CG="Congo Brazzaville",
    TR="Turkey",
    CI="Cote d'Ivoire Côte d’Ivoire",
    KR="South Korea",
    KP="North Korea",
    CZ="Czech Republic",
    US="USA America",
    TL="East Timor",
    MM="Burma",
    CV="Cape Verde",
    NL="Holland",
    SZ="Swaziland",
    ST="Sao Tome and Principe",
)
regions = dict(AS="Asia", EU="Europe", AF="Africa", NA="North America", SA="Latin America", OC="Oceania")


def areas(c):
    continent = countries[c]["continent"]
    result = [regions[continent]]
    if continent == "NA" and c not in ("US", "CA"):
        result.insert(0, "Latin America")
    if c in ("RU", "CY", "TR", "GE", "AZ", "AM", "KZ"):
        result = list(dict.fromkeys(result + ["Europe", "Asia"]))
    if c == "EG":
        result.append("Asia")
    return result


def style(c):
    if c in original:
        return original.index(c)
    for i, group in enumerate(
        [
            "BR CO EC VE PE BO GY SR ZA MZ MG KE TZ UG CD CG GA GQ CM GH BJ TG NG LR SL GW CI SN GN GM CF AO ST RW BI ZM MW ZW IN BD LK NP BT KH LA MM VN SG BN PH ID TH TL MU SC MV",
            "CN KR KP MN RU CA FI SE NO IS EE LV LT PL BY UA AT CH SI SK CZ DE LI NZ GE KZ KG TJ AM AF MK BA RS RO BG AD",
            "DZ EG LY MA TN EH MR NE ML TD SD SS SO DJ ER ET NA BW BF SZ SA YE QA AE BH OM KW JO SY IQ IR IL PS LB PK TM UZ MX CL CV",
        ]
    ):
        if c in group.split():
            return i
    return 0 if countries[c]["continent"] in ("NA", "OC") and c != "US" else 3


def build_maps():
    features = {}
    for f in read("../nlsources/ne10.json")["features"]:
        c = f["properties"]["ISO_A2_EH"]
        if c in codes and c not in features:
            features[c] = f
    assert set(codes) == features.keys(), set(codes) - features.keys()
    places = defaultdict(list)
    for f in read("places.json")["features"]:
        p = f["properties"]
        places[p["iso_a2"]].append((p["pop_max"], p["name"], p["longitude"], p["latitude"]))
    sheet = Image.new("RGBA", (16 * 160, 13 * 120))
    catalog = []
    for i, c in enumerate(codes):
        svg = root / f"icons/flags/4x3/{c.lower()}.svg"
        img = (
            Image.open(io.BytesIO(cairosvg.svg2png(url=str(svg), output_width=320, output_height=240)))
            .convert("RGBA")
            .resize((160, 120), Image.Resampling.LANCZOS)
        )
        sheet.paste(img, ((i % 16) * 160, i // 16 * 120))
        accents = []
        for num, rgba in sorted(img.getcolors(20000), reverse=True):
            r, g, b, a = rgba
            if (
                a > 200
                and max(r, g, b) - min(r, g, b) > 65
                and all(math.dist(rgba, v) > 85 for v in accents)
            ):
                accents.append(rgba)
            if len(accents) == 2:
                break
        accents.extend([(14, 96, 138, 255), (255, 201, 54, 255)])
        theme = style(c)
        rng = random.Random(c)
        hsv = [(0.275, 0.56, 0.83), (0.34, 0.46, 0.78), (0.105, 0.60, 0.94), (0.225, 0.53, 0.84)][theme]
        grass = colorsys.hsv_to_rgb(
            hsv[0] + rng.uniform(-0.026, 0.026),
            hsv[1] + rng.uniform(-0.07, 0.07),
            hsv[2] + rng.uniform(-0.05, 0.05),
        )
        entry = dict(
            code=c,
            name=names[c],
            regions=areas(c),
            theme=theme,
            alias=" ".join([extra.get(c, "")] + countries[c].get("alias", [])),
            trim=[bytes(v[:3]).hex() for v in accents[:2]],
            grass=bytes(round(x * 255) for x in grass).hex(),
        )
        catalog.append(entry)
        if c in original:
            continue
        f = features[c]
        parts = sorted(get_parts(shape(f["geometry"])), key=lambda p: -p.area)
        main = parts[0]
        x, y = main.centroid.coords[0]
        width = math.cos(math.radians(y))

        def xy(lon, lat):
            return ((lon - x + 180) % 360 - 180) * width, y - lat

        polys = []
        for part in parts:
            if part.area < main.area * 0.00045:
                break
            poly = Polygon([xy(lon, lat) for lon, lat, *_ in part.exterior.coords]).buffer(0)
            if not polys:
                span = max(poly.bounds[2] - poly.bounds[0], poly.bounds[3] - poly.bounds[1])
            # Focus on the main landmass and nearby islands. Avoid shrinking the board for remote territories.
            limit = {
                "FR": 0.18,
                "US": 0.024,
                "NO": 0.12,
                "ID": 1.4,
                "PH": 0.8,
                "NZ": 0.23,
                "GB": 0.22,
                "FJ": 0.65,
                "BS": 1.7,
                "MV": 16,
                "KI": 6,
                "MH": 8,
                "FM": 3,
                "TO": 2.4,
                "VU": 1.0,
            }.get(c, 0.34)
            if polys and poly.distance(polys[0]) > limit * span:
                continue
            polys.append(poly)
            if len(polys) == 46:
                break
        land = unary_union(polys).buffer(0)
        a, b, d, e = land.bounds
        zoom = min(14.6 / (d - a), 10.5 / (e - b))
        cx, cy = (a + d) / 2, (b + e) / 2
        land = scale(translate(land, -cx, -cy), zoom, zoom, origin=(0, 0)).simplify(0.035)
        if land.area < 8:
            land = land.buffer(0.22, quad_segs=3)

        def rings(distance):
            result = []
            for poly in get_parts(land.buffer(distance, quad_segs=2).simplify(0.028)):
                if poly.area < 0.002:
                    continue
                result.append([[round(a, 4), round(b, 4)] for a, b in list(poly.exterior.coords)[:-1]])
            return result

        cities = []
        for _, name, lon, lat in sorted(places[c], reverse=True):
            u, v = xy(lon, lat)
            q = Point((u - cx) * zoom, (v - cy) * zoom)
            if land.distance(q) < 0.23 and not any(q.distance(Point(a, b)) < 1.32 for _, a, b in cities):
                cities.append([name, round(q.x, 3), round(q.y, 3)])
            if len(cities) >= 14:
                break
        # Sweep parallel slices through the land. Alternating endpoints give the trail room to turn.
        wide = (d - a) > (e - b)

        def orient(u, v):
            return (v, u) if wide else (u, v)

        extent = max(d - a, e - b) * zoom * 0.5
        route = []
        rows = 8 if land.area < 57 else 6
        for j in range(rows):
            v = extent * ((j + 0.5) * 2 / rows - 1)
            cut = land.intersection(LineString([orient(-10, v), orient(10, v)]))
            segments = [s for s in get_parts(cut) if s.length > 0.05]
            if not segments:
                continue
            seg = max(segments, key=lambda s: s.length)
            end = [seg.interpolate(t, normalized=True).coords[0] for t in [0.095, 0.905]]
            if seg.length < 0.67:
                end = [seg.centroid.coords[0]]
            route += end[::-1] if j % 2 else end
        if len(route) < 6:
            route = sorted(
                [p.representative_point().coords[0] for p in get_parts(land)],
                key=lambda pt: orient(*pt)[1],
            )
        assert len(route) >= 2, c
        decor = []
        for _ in range(800):
            q = Point(rng.uniform(-7.3, 7.3), rng.uniform(-5.25, 5.25))
            if land.contains(q) and all(q.distance(v) > 0.99 for v in decor):
                decor.append(q)
            if len(decor) >= 26:
                break
        if not decor:
            decor = [land.representative_point()]
        save(
            f"world-{c}.json",
            dict(
                coasts=[rings(d) for d in (0.18, 0.13, 0.072, 0)],
                cities=cities,
                route=[[round(u, 4), round(v, 4)] for u, v in route],
                decor=[[round(q.x, 3), round(q.y, 3)] for q in decor],
            ),
        )
    save("destinations.json", catalog)
    sheet.save("art/world_flags.png")


if __name__ == "__main__":
    build_maps()
