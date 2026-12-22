"""Build deterministic, offline trivia packs from the travel notes and archived cards."""

import bz2
import csv
import hashlib
import io
import json
import re
from collections import Counter, defaultdict
from functools import lru_cache
from pathlib import Path
from random import Random

import cairosvg
import world_cards as w
from PIL import Image
from world import codes, names, original, save

ROOT = Path(__file__).resolve().parents[1]
NOTES = ROOT / "tools"


def groups(filename):
    sections = {}
    for line in (NOTES / filename).read_text().splitlines():
        if line.startswith("#"):
            section = sections[line[1:]] = []
        elif line:
            section.append(line.split("|"))
    return sections


def words(text):
    return set(re.findall(r"\w{4,}", text.lower())) - {
        "with",
        "near",
        "from",
        "that",
        "over",
        "into",
        "which",
        "this",
        "what",
        "when",
    }


NOUN = {
    "City sights": "KL landmark",
    "Street food": "dish",
    "Snack bar": "snack",
    "Food": "dish",
    "Home cooking": "Dutch speciality",
    "Fruit market": "fruit",
    "Sweet treats": "treat",
    "Bakery": "bakery item",
    "Pantry": "food or drink",
    "Café": "café order",
    "On the road": "Malaysian state",
    "Around the country": "Dutch province",
    "Birds": "Australian bird",
    "Marsupials": "marsupial",
    "Wildlife": "wildlife entry",
    "City breaks": "city",
    "Cities": "city",
    "Screen time": "film or show",
    "Stories": "story",
    "Celebrations": "celebration",
    "Festivals": "festival",
    "Sport": "sport",
    "Sports": "sport",
    "Landmarks": "place",
    "Wild places": "destination",
    "National life": "answer",
    "Travel": "travel entry",
    "Art": "art guide entry",
    "Nature": "nature guide entry",
    "Island hopping": "destination",
    "Traditions": "cultural tradition",
    "Daily life": "everyday term",
    "Arts": "artist or group",
}


def heritage(country, rng):
    original = json.loads((ROOT / "archive" / (country.lower() + ".json")).read_text())
    for level, count in enumerate((14, 10, 6)):
        cards = [c for c in original if c[0] == level and c[7] == "Essentials"]
        if country == "Japan" and level == 2:
            cards[0][1] = "Which of Japan's four main islands is the smallest?"
        if country == "Netherlands" and level == 2:
            cards += [
                c for c in original if c[0] == 3 and c[7] == "Essentials" and "gap" not in c[1]
            ][:2]
        for c in cards[:count]:
            c[0] = level
            yield c
    if country == "Australia":
        slang = [r for r in original if r[7] == "Local lingo"]
        rng.shuffle(slang)
        for i, row in enumerate(slang[:24]):
            row[0] = int(i >= 12)
            yield row


def routes(country, records, rng):
    cities, events = records[:24], records[24:]
    region = {
        "Malaysia": "state",
        "Australia": "state or territory",
        "Japan": "main island",
        "Netherlands": "province",
    }[country]
    areas = sorted({r[1] for r in cities})
    for i, (city, area) in enumerate(cities[:15]):
        choices = rng.sample([a for a in areas if a != area], 3)
        yield [
            int(i >= 12),
            (
                f"Which {region} is home to {city}?"
                if country != "Japan"
                else f"Which of Japan's four main islands is home to {city}?"
            ),
            area,
            *choices,
            f"{city} is in {area}.",
            "Places",
            "",
            {"family": city},
        ]
    for i, (year, event) in enumerate(events[:20]):
        gap = 28 if i < 6 else (16 if i < 16 else 6)
        choices = [y for y, _ in events if abs(int(y) - int(year)) >= gap]
        choices = rng.sample(choices, 3)
        yield [
            1 if i < 6 else (2 if i < 16 else 3),
            f"When did this happen?  {event}",
            year,
            *choices,
            f"{year}  •  {event}",
            "History",
            "",
        ]


SOURCES = Path("build/research")
TARGETS = (280, 187, 140, 93)
STORIES = {
    c: row for c, *row in (s.split("|") for s in (NOTES / "stories.txt").read_text().splitlines())
}
assert set(STORIES) == set(codes)
ICONS = [
    i for _, icons in w.words.values() for i in icons if (SOURCES / f"svg/{ord(i):x}.svg").exists()
]


def make_atlas():
    sheet = Image.new("RGBA", (2048, 128 * ((len(ICONS) + 15) // 16)))
    for i, icon in enumerate(ICONS):
        path = SOURCES / f"svg/{ord(icon):x}.svg"
        tile = cairosvg.svg2png(url=str(path), output_width=120, output_height=120)
        sheet.paste(Image.open(io.BytesIO(tile)), (128 * (i % 16) + 4, 128 * (i // 16) + 4))
    sheet.save("art/vocabulary.png", optimize=True)


def key(text):
    return w.plain(text).strip()


def token(text):
    return hashlib.sha256(text.encode()).hexdigest()[:16]


COMMON = set(
    """name with which capital answer city means gave first came after from through have what before known history place whose country home most where japan japanese malaysia malaysia malaysian australia australian netherlands dutch founded year this happens happen under used found description fits born both clues clue sport place about called time animal food landmark when island title date member matches these arrives flat guide famous fruit order belongs postcard national part person term states state prize nobel award received category honoured field career compete became creative brought state province region people famous long given name many discovery word traditional""".split()
)


class Pack:
    def __init__(self, code):
        self.code = code
        self.rng = Random(code + "-quiz-2")
        self.rows = []
        self.used = set()
        self.concepts = []
        self.prompts = set()
        self.notes = set()
        self.count = Counter()

    def add(
        self,
        level,
        topic,
        form,
        q,
        a,
        options,
        note,
        subject="",
        image="",
        source="",
        stamp="",
        fixed=False,
    ):
        subject = key(subject or a)
        # Preserve saved progress when an editorial correction changes a subject.
        previous = {
            ("EC", "toquilla"): "a palm",
            ("MM", "aromatic wood"): "tree bark",
            ("NL", "bamischijf"): "bami schijf",
        }.get((self.code, subject), subject)
        fact = token(self.code + "/" + previous)
        # Look past the wording and compare the clue, answer and teaching note.
        concepts = words(f"{q} {a} {note}") - COMMON
        if (
            not stamp
            and self.code in original
            and any(
                len(concepts & other) >= 3
                or (
                    len(concepts & other) >= 2
                    and len(concepts & other) * 2 >= min(len(concepts), len(other))
                )
                for other in self.concepts
            )
        ):
            return False
        if fact in self.used or key(q) in self.prompts or key(note) in self.notes:
            return False
        if (
            not a
            or not note
            or len(a) > 36
            or len(q) > (88 if image else 124)
            or len(note) > 147
            or w.plain(a) in w.plain(q)
        ):
            return False
        choices = [a]
        options = list(dict.fromkeys(options))
        if not fixed:
            self.rng.shuffle(options)
        for b in options:
            if (
                not b
                or len(b) > 36
                or w.plain(b) in w.plain(q)
                or any(key(b) == key(t) for t in choices)
            ):
                continue
            choices.append(b)
            if len(choices) == 4:
                break
        if len(choices) != 4:
            return False
        meta = {"id": fact, "family": subject, "format": form}
        if image:
            meta["picture"] = image
        if stamp:
            meta["stamp"] = stamp
        if self.code == "general":
            meta["general"] = True
        self.used.add(fact)
        self.concepts.append(concepts)
        self.notes.add(key(note))
        self.prompts.add(key(q))
        self.count[level] += 1
        self.rows.append([level, q, *choices, note, topic, source, meta])
        return True

    def authored(self, level, topic, form, row, **kwargs):
        q, a, x, y, z, note = row
        return self.add(level, topic, form, q, a, [x, y, z], note, fixed=True, **kwargs)


def classics(pack):
    name = names[pack.code]
    for stamp, *row in groups("finals.txt")[name]:
        assert pack.authored(3, stamp, "detail", row, stamp=stamp), row
    for i, (image, *row) in enumerate(groups("pictures.txt")[name]):
        pack.authored([0, 0, 0, 1, 1, 2][i], "Picture round", "picture", row, image=image)
    for i, row in enumerate(groups("life.txt")[name]):
        pack.authored(0 if i < 9 else 1, "Daily life", "situation", row)
    prompts = dict(groups("prompts.txt").get(name, []))
    for header, entries in groups(name.lower() + ".txt").items():
        topic, ratings = header.split("|")
        for i, (item, clue, extra) in enumerate(entries):
            others = [r for r in entries if r[0] != item and not words(item) & words(r[0])]
            noun = NOUN.get(topic, "answer")
            if topic == "Sports" and name == "Netherlands":
                noun = "Dutch sports star"
            if item in prompts:
                q = prompts[item]
                a = item
                options = [r[0] for r in others]
                form = "situation" if " you " in q.lower() else q.split()[0].lower()
            elif i % 3 == 1 or words(item) & words(clue):
                if topic in {
                    "Street food",
                    "Home cooking",
                    "Sweet treats",
                    "Bakery",
                    "Pantry",
                    "Café",
                    "Snack bar",
                    "Food",
                }:
                    q = f"You order {item}. What arrives?"
                elif topic in {
                    "Cities",
                    "City breaks",
                    "Wild places",
                    "Landmarks",
                    "Island hopping",
                    "On the road",
                    "Around the country",
                }:
                    q = f"Which clue belongs on a postcard from {item}?"
                else:
                    q = f"Which description fits {item}?"
                a = clue
                options = [r[1] for r in others]
                form = "description"
            else:
                q = f"Which {noun} fits both clues?  {clue}  •  {extra}"
                a = item
                options = [r[0] for r in others]
                form = "two clues"
                if i % 3 == 2 and len(clue) >= 14:
                    q = f"“{clue}”  •  Which {noun} is it?"
                    form = "single clue"
            pack.add(
                int(ratings[i]),
                topic,
                form,
                q,
                a,
                options,
                f"{item}  •  {clue}  •  {extra}",
                item,
            )
    for r in heritage(name, pack.rng):
        if r[7] == "Essentials":
            if any(key(r[2]) in (key(t[2]), t[9]["family"]) for t in pack.rows):
                continue
            if any(
                w.plain(t[2]) in w.plain(r[1]) and w.plain(r[2]) in w.plain(t[6]) for t in pack.rows
            ):
                continue
            pack.authored(r[0], "Essentials", "quick", r[1:7])
        elif r[7] == "Local lingo":
            pack.authored(r[0], r[7], "phrase", r[1:7])
    for r in routes(name, groups("routes.txt")[name], pack.rng):
        if r[7] == "Places":
            pack.add(
                r[0] + 1,
                "Places",
                "hometown",
                r[1],
                r[2],
                r[3:6],
                r[6],
                r[9]["family"],
                fixed=True,
            )
        elif r[2].isdigit() and len(r[2]) == 4:
            pack.add(
                max(1, r[0]),
                "History",
                "year",
                r[1],
                r[2],
                r[3:6],
                r[6],
                r[6].split("•")[-1],
                fixed=True,
            )


def basics(pack):
    c = pack.code
    home = w.article(c)
    rng = pack.rng
    near = sorted((k for k in codes if k != c), key=lambda k: w.nearby(c, k))
    if c in w.cap_ok and c not in ["LR", "PW"]:
        city = w.cap[c]
        pack.add(
            0,
            "Capitals",
            "capital",
            f"What is the capital of {home}?",
            city,
            [w.cap[k] for k in near[:14]],
            f"{city} is the capital of {home}.",
        )
    if c not in "PS ZW CU VE SL PA SV BT LS NA SZ KH".split():
        currency = w.money[c]
        # A country name in the currency would give this away.
        unit = currency.split()[-1].lower()
        # Keep geographic names and acronyms such as CFA in their original case.
        display = " ".join([*currency.split()[:-1], unit]).replace("Israeli New ", "Israeli new ")
        if unit not in ("francs", "units", "marka") and len(unit) > 2:
            pack.add(
                0,
                "Money",
                "purchase",
                f"Which currency is used in {home}?",
                unit.capitalize(),
                [
                    "Dollar",
                    "Peso",
                    "Euro",
                    "Rupee",
                    "Taka",
                    "Yen",
                    "Dinar",
                    "Pound",
                    "Franc",
                    "Shilling",
                    "Baht",
                    "Ringgit",
                ],
                f"The currency of {home} is the {display} ({w.ccy[c]}).",
            )
    if c in w.peak and c not in "AG VC FM VA NL AU IL PS CN BT ID IN CO MH FR AM GB".split():
        mountain = w.peak[c]
        elevation = w.field(w.books[c], "Geography", "Elevation", "highest point")
        height = re.search(r" (\d{1,3}(?:,\d{3})?) m\b", elevation)
        detail = f" at {height[1]} m above sea level" if height else ""
        # Both sides of the border name the same peak in their own language.
        alternatives = [
            None if {c, k} == {"AL", "MK"} else w.peak.get(k) for k in near[:20]
        ]
        pack.add(
            2,
            "Mountains",
            "summit",
            f"Which is the highest point in {home}?",
            mountain,
            alternatives,
            f"{mountain} is the highest point in {home}{detail}.",
        )
    if c in w.anthem and c not in "TV NZ ZA DK".split():
        song = w.anthem[c]
        if (song != "God Save the King" or c == "GB") and key(names[c]) not in key(song):
            pack.add(
                2,
                "Music",
                "anthem",
                "Which anthem did the Islamic Republic of Afghanistan adopt in 2006?"
                if c == "AF" else f"What is the title of the national anthem of {home}?",
                song,
                [w.anthem.get(k) for k in near[:12]],
                "“Milli Surood” was the anthem of the Islamic Republic of Afghanistan."
                if c == "AF" else f"“{song}” is the national anthem of {home}.",
                source="https://www.afghanmission.it/afghanistan/national-anthem/" if c == "AF" else "",
            )
    if (
        c not in "LS GM IL PS IN PK CN TW XK RS RU UA GE AM AZ MA DZ ES FR GB NL US".split()
        and w.border[c]
    ):
        b = rng.choice(w.border[c])
        others = [w.article(k) for k in w.border[c] if k != b]
        extra = f" It also borders {others[0]}." if others else ""
        # Keep the pool size stable so later questions keep their seeded choices.
        # GeoNames omits the short border at Kazungula.
        options = [k for k in near[:15] if k not in w.border[c] and c not in w.border[k]]
        for i, other in enumerate(options):
            if {c, other} == {"BW", "ZM"}:
                options[i] = next(k for k in near[15:] if k not in w.border[c] and c not in w.border[k])
        pack.add(
            0,
            "Neighbours",
            "border",
            f"Which of these countries shares a land border with {home}?",
            names[b],
            [names[k] for k in options],
            f"{home[0].upper() + home[1:]} shares a land border with {w.article(b)}.{extra}",
        )
    indep = w.field(w.books[c], "Government", "Independence")
    match = re.fullmatch(r"\d+ (\w+) (\d{4}) \(from (?:the )?([A-Za-z ]+)\)", indep)
    if match and match[3] in [
        "UK",
        "France",
        "Spain",
        "Portugal",
        "Belgium",
        "Italy",
        "Netherlands",
        "US",
        "USSR",
        "Australia",
        "South Africa",
        "Sudan",
        "Yugoslavia",
    ]:
        year = match[2]
        former = {
            "UK": "United Kingdom",
            "US": "United States",
            "USSR": "Soviet Union",
        }.get(match[3], match[3])
        origin = (
            "the "
            if former in ["United Kingdom", "United States", "Soviet Union", "Netherlands"]
            else ""
        ) + former
        pack.add(
            1,
            "History",
            "independence",
            f"Which country did {home} gain independence from in {year}?",
            former,
            ["France", "Portugal", "United Kingdom", "Spain", "Belgium", "Netherlands"],
            f"{names[c]} gained independence in {match[1]} {year} from {origin}.",
        )


LANGUAGE_LABELS = {
    "zu": "Zulu",
    "xh": "Xhosa",
    "yo": "Yoruba",
    "ig": "Igbo",
    "ak": "Akan",
    "gd": "Scottish Gaelic",
    "cy": "Welsh",
    "mi": "Māori",
    "sw": "Swahili",
}


def language_label(lang):
    return LANGUAGE_LABELS.get(lang, w.languages.get(lang))


def vocabulary(pack):
    c = pack.code
    english = w.dictionary("en")
    langs = w.locales(c)
    for topic, (context, icons) in w.words.items():
        items = []
        for lang in langs:
            label = language_label(lang)
            if not label or lang == "en":
                continue
            lex = w.dictionary(
                {"tl": "fil"}.get(lang, lang)
                if c not in ("PT", "TW")
                else ("pt-PT" if c == "PT" else "zh-Hant")
            )
            for icon in icons:
                term = lex.get(icon, "")
                meaning = english.get(icon, "")
                if (
                    icon not in ICONS
                    or icon in "🐩🐈🐕🐒🐦🐟🐠🐳🐻🍏🍎🐪🐫🐅🐆🦄🧢👒👑🛵🚌🚗🚆🛳🥽"
                    or not term
                    or not meaning
                    or max(len(term), len(meaning)) > 21
                ):
                    continue
                if key(term) == key(meaning) or words(term) & words(meaning):
                    continue
                items.append((label, term, meaning, icon))
        pack.rng.shuffle(items)
        accepted = 0
        offset = 0 if c in original else list(w.words).index(topic) % 3
        for label, term, meaning, icon in items:
            similar = [
                t
                for l, t, m, i in items
                if l == label
                and m != meaning
                and key(t) != key(term)
                and not set(t.split()) & set(term.split())
            ]
            if len(similar) < 3:
                continue
            image = ""
            if (accepted + offset) % 3 == 0:
                q = f"{context}, what is this called in {label}?"
                image = "item-" + str(ICONS.index(icon))
                a, options = term, similar
                form = "picture"
            elif (accepted + offset) % 3 == 1:
                q = f"{context}, what does “{term}” mean in {label}?"
                a = meaning
                options = [
                    english[x]
                    for x in icons
                    if x in english
                    and x != icon
                    and not set(meaning.split()) & set(english[x].split())
                ]
                form = "translate"
            else:
                q = f"How do you say “{meaning}” in {label}?"
                a, options = term, similar
                form = "phrase"
            level = 1 if form == "picture" else 2
            if pack.add(
                level,
                topic,
                form,
                q,
                a,
                options,
                f"“{term}” is {label} for “{meaning}”.",
                meaning,
                image,
            ):
                pack.rows[-1][9]["language"] = True
                accepted += 1
            if accepted >= (3 if c in original else 1):
                break


def landmarks(pack):
    c = pack.code
    symbols = w.field(w.books[c], "Government", "National symbol(s)").split(",")[0].split(" (")[0]
    animals = "AF AD AG AT BS BD BE BZ BJ BO BW BG BF BI CM CF TD CL CN CO CR CU CD DK DM DO EC EG ER EE SZ ET FI FR GA GM DE GT GN GY HT HN IS IQ CI JO KZ KE KI KW KG LA LV LU MW MX MD ME NA NR NE NG NO PA PG PY PE PL CG RO RU KN SN SL SG SO ZA SS LK SD SY TG TT TM UG AE GB US VE YE ZM".split()
    if c in animals and c not in ["CU", "IR", "SG", "DM", "KI", "NR", "LR", "FM"] and symbols:
        bird = any(
            x in symbols
            for x in "eagle parrot falcon frigatebird swallow marlin pelican condor ibis crane bird rooster wagtail pheasant trogon macaw palmchat quetzal troupial".split()
        )
        options = (
            ["Penguin", "Puffin", "Toucan", "Ostrich", "Albatross", "Kingfisher"]
            if bird
            else ["Koala", "Yak", "Gorilla", "Gazelle", "Walrus", "Rhinoceros"]
        )
        pack.add(
            1,
            "Symbols",
            "symbol",
            f"Which animal is a national symbol of {w.article(c)}?",
            symbols.capitalize(),
            options,
            f"The {symbols} is a national symbol of {w.article(c)}.",
        )
    old = w.field(w.books[c], "Government", "Country name", "former").split(", ")[-1]
    if c in "BD BZ BO BW SZ GH GW GY IR JO KI LS NR WS LK TW TH TL TO TV AE VU ZM".split():
        old = {
            "WS": "Western Samoa",
            "KI": "Gilbert Islands",
            "TW": "Formosa",
            "TH": "Siam",
        }.get(c, old)
        pack.add(
            1,
            "Geography" if c == "KI" else "History",
            "island group" if c == "KI" else "former",
            "Which island group in Kiribati includes the atoll of Tarawa?"
            if c == "KI" else f"Which older name was used for {w.article(c)}?",
            old,
            [
                "Phoenix Islands",
                "Line Islands",
                "Caroline Islands",
                "Mariana Islands",
                "Cook Islands",
                "Society Islands",
                "Tuamotu Islands",
                "Marquesas Islands",
            ] if c == "KI" else [
                "Ceylon",
                "Upper Volta",
                "Siam",
                "New Hebrides",
                "Abyssinia",
                "Gold Coast",
                "Ellice Islands",
                "Basutoland",
            ],
            "Tarawa is in the Gilbert Islands. The other two main groups in Kiribati are the Phoenix and Line Islands."
            if c == "KI" else f"{old} is a historical name for {w.article(c)}.",
            source="https://mfed.gov.ki/sites/default/files/2025-06/KIRIBATI%20BIODIVERSITY%20AREA%20Report%20-%20KBA%20REPORT%20FINAL.pdf#page=16" if c == "KI" else "",
        )
    if w.region[c] in ("Micronesia", "Polynesia", "Melanesia", "Caribbean") or not w.border[c]:
        reg = w.region[c]
        pack.add(
            0,
            "Geography",
            "region",
            f"Which region includes {w.article(c)}?",
            reg,
            [
                "Caribbean",
                "Polynesia",
                "Melanesia",
                "Micronesia",
                "Western Africa",
                "Eastern Asia",
                "Northern Europe",
            ],
            f"{names[c]} is in the {reg} region.",
        )
    for title, year, category, number in w.sites[c]:
        if not title or any(
            key(r[2]) == key(title) or w.plain(title) in w.plain(r[1]) for r in pack.rows
        ):
            continue

        # The other sites are all in different countries.
        pool = [
            site[0]
            for k in codes
            if k != c and w.region[k] == w.region[c]
            for site in w.sites[k]
            if site[2] == category and key(names[k]) not in key(site[0])
        ]
        if pack.add(
            2,
            "Heritage",
            "site",
            f"Which UNESCO World Heritage site is in {w.article(c)}?",
            title,
            pool,
            f"{title} joined the World Heritage List in {year}.",
            source=f"https://whc.unesco.org/en/list/{number}/",
        ):
            break


@lru_cache(None)
def resources():
    by_code = defaultdict(list)
    for item in json.loads((SOURCES / "living.json").read_text()):
        name = w.clean(item["title_en"])
        cs = [c.strip('"') for c in item["countries"] or []]
        if (
            len(cs) != 1
            or len(name) > 36
            or len(name) < 3
            or cs[0] not in names
            or key(names[cs[0]]) in key(name)
        ):
            continue
        by_code[cs[0]].append((name, item))
    return by_code


@lru_cache(None)
def people():
    areas = {
        "Sport": {
            "SOCCER PLAYER": "Football",
            "TENNIS PLAYER": "Tennis",
            "CYCLIST": "Cycling",
            "BASKETBALL PLAYER": "Basketball",
            "SWIMMER": "Swimming",
            "BOXER": "Boxing",
            "GYMNAST": "Gymnastics",
            "RACING DRIVER": "Motor racing",
            "SKIER": "Skiing",
            "WRESTLER": "Wrestling",
        },
        "Arts": {
            "COMPOSER": "Composing music",
            "PAINTER": "Painting",
            "WRITER": "Writing",
            "ARCHITECT": "Architecture",
            "SCULPTOR": "Sculpture",
            "FILM DIRECTOR": "Film directing",
            "SINGER": "Singing",
            "ACTOR": "Acting",
            "DESIGNER": "Design",
            "DANCER": "Dance",
        },
        "Discovery": {
            "PHYSICIST": "Physics",
            "CHEMIST": "Chemistry",
            "ASTRONOMER": "Astronomy",
            "BIOLOGIST": "Biology",
            "MATHEMATICIAN": "Mathematics",
            "PHYSICIAN": "Medicine",
            "ASTRONAUT": "Space flight",
            "ARCHAEOLOGIST": "Archaeology",
        },
    }
    countries = {v: k for k, v in names.items()}
    countries.update(
        {
            "Turkey": "TR",
            "Czech Republic": "CZ",
            "Democratic Republic of the Congo": "CD",
            "United States of America": "US",
            "Ivory Coast": "CI",
        }
    )
    persons = defaultdict(list)
    with bz2.open(SOURCES / "pantheon25", "rt") as f:
        for r in csv.DictReader(f):
            code = countries.get(r["bplace_country"])
            if (
                not code
                or not r["birthyear"]
                or int(float(r["birthyear"])) < 1000
                or not w.short(r["name"])
                or int(r["l"]) < 19
            ):
                continue
            for topic, area in areas.items():
                if r["occupation"] in area:
                    persons[code].append((topic, area[r["occupation"]], r))
    return persons


@lru_cache(None)
def laureates():
    return json.loads((SOURCES / "laur.json").read_text())["laureates"]


def culture(pack):
    c = pack.code
    for title, item in resources()[c]:
        if any(w.plain(title) in w.plain(t[6]) for t in pack.rows):
            continue
        other = [
            s
            for code, rows in resources().items()
            if code != c and w.region[c] != w.region[code]
            for s, _ in rows
        ]
        if pack.add(
            2,
            "Traditions",
            "tradition",
            f"Which tradition did {w.article(c)} register with UNESCO in {item['inscription_year']}?",
            title,
            other,
            f"{title} was recognised as living heritage in {item['inscription_year']}.",
            source=item["http_url_en"],
        ):
            break
    prizes = laureates()
    awards = Counter()
    for winner in prizes:
        if (
            winner.get("bornCountryCode") != c
            or not winner.get("surname")
            or len(winner.get("prizes", [])) != 1
        ):
            continue
        prize = winner["prizes"][0]
        category = prize["category"].title()
        if category == "Economics" or awards[category] >= 1 or len(awards) >= 2:
            continue
        name = w.clean(winner["firstname"] + " " + winner["surname"])
        if len(name) > 32:
            continue
        note = (
            f"{name} received the {prize['year']} Nobel Prize in {category}."
            if category != "Peace"
            else f"{name} received the {prize['year']} Nobel Peace Prize."
        )
        if pack.add(
            2,
            "Nobel prizes",
            "award",
            f"Which Nobel category honoured {name} in {prize['year']}?",
            category,
            ["Peace", "Chemistry", "Physics", "Medicine", "Literature"],
            note,
            name,
            source=f"https://api.nobelprize.org/v1/laureate.json?id={winner['id']}",
        ):
            awards[category] += 1
    seen = Counter()
    for topic, field, r in people()[c]:
        if seen[topic] >= 3 or seen[field]:
            continue
        name = r["name"]
        if (
            not r["bplace_name"]
            or r["bplace_name"] == "Unknown"
            or len(r["bplace_name"]) > 24
            or any(
                w.plain(name) in w.plain(t[6])
                or (t[9]["format"] == "award" and key(name.split()[-1]) in key(t[1]).split())
                for t in pack.rows
            )
        ):
            continue
        q = {
            "Arts": f"Which art form is {name} known for?",
            "Discovery": f"Which field is {name} known for?",
            "Sport": f"In which sport did {name} compete?",
        }[topic]
        options = {
            "Arts": [
                "Glassblowing",
                "Ballet choreography",
                "Pottery",
                "Architecture",
                "Printmaking",
                "Weaving",
            ],
            "Discovery": [
                "Archaeology",
                "Botany",
                "Geology",
                "Oceanography",
                "Space flight",
            ],
            "Sport": [
                "Rowing",
                "Tennis",
                "Volleyball",
                "Badminton",
                "Fencing",
                "Boxing",
                "Cycling",
            ],
        }[topic]
        note = f"{name} was born in {r['bplace_name']} and became known for {field.lower()}."
        level = 1 if int(r["l"]) > 60 else (2 if int(r["l"]) > 32 else 3)
        if pack.add(
            level,
            topic,
            "person",
            q,
            field,
            options,
            note,
            name,
            source="https://www.wikidata.org/wiki/" + r["wd_id"],
        ):
            seen[topic] += 1
            seen[field] += 1


TASTING = {code: row for group in groups("tasting.txt").values() for code, *row in group}
assert set(TASTING) == set(codes) - {"MY"}


def tasting(pack):
    c = pack.code
    dish, desc = w.food[c]
    recipe, prompt, answer, *wrong = TASTING[c]
    q = prompt.format(dish)
    note = f"{dish}  •  {desc}"
    image = "dish-" + recipe
    assert len(wrong) == 3 and len(q) <= 88 and w.plain(answer) not in w.plain(q), c
    if c in original:
        # Keep the existing fact ID and replace its text clue, not a second card.
        row = next(r for r in pack.rows if r[2] == dish)
        row[1:7] = [q, answer, *wrong, note]
        row[9].update(picture=image, format="picture")
        return
    assert pack.add(
        0, "Food", "picture", q, answer, wrong, note, dish, image=image, fixed=True
    ), (c, q, answer, wrong)


def local_pack(c):
    pack = Pack(c)
    story_source = {
        "AF": "https://whc.unesco.org/document/222817",
        "NP": "https://nzhistory.govt.nz/edmund-hillary-and-tensing-norgay-reach-summit-of-everest",
    }
    assert pack.authored(1, "Culture", "story", STORIES[c], source=story_source.get(c, ""))
    for topic, rows in groups("extra.txt").items():
        for country, level, *row in rows:
            if c != country:
                continue
            image = "flag-" + str(codes.index(c)) if topic == "Flags" else ""
            assert pack.authored(
                int(level), topic, "flag" if image else "local scene", row, image=image
            ), row
    if c in original:
        classics(pack)
    else:
        basics(pack)
        landmarks(pack)
    culture(pack)
    vocabulary(pack)
    for topic, entries in groups("discoveries.txt").items():
        for country, level, *row, source in entries:
            if c == country:
                image = "coast" if c == "BN" else ""
                assert pack.authored(
                    int(level), topic, "discovery", row, image=image, source=source
                ), row
    if c != "MY":
        tasting(pack)
    else:
        for card in pack.rows:
            if card[2] in ("Nasi lemak", "Satay"):
                card[9]["picture"] = "rice" if card[2] == "Nasi lemak" else "skewers"
                card[9]["format"] = "picture"
            if card[2] == "Thank you":
                card[1] = (
                    "You hand back a lost purse and hear ‘terima kasih’. What did the owner say?"
                )
    # Use distinct, recognisable outlines and show all four as unlabelled maps.
    for group in (
        "MY JP NZ PH",
        "IT GB GR NO",
        "AU IN BR ZA",
        "TH VN CL AR",
        "EG MX FR KE",
        "ID CU IS LK",
        "ES DE PL UA",
        "KR PT IE IL",
        "CA DK MG TR",
        "AT CN RU PA",
        "US HR NP SA",
        "CO VE EC PE",
        "PK BO SE ET",
        "FI SO NG MN",
        "DO BD MM MA",
        "YE TN UY NA",
        "KZ BY GT PG",
        "SI KH CY CZ",
        "RO LA BG IR",
        "TZ RS SN AE",
        "PY UG EE NE",
        "ZM AZ GE CR",
        "BE IQ CD HU",
        "KG OM CM LV",
    ):
        shapes = group.split()
        if c in shapes:
            options = ["outline-" + k for k in shapes if k != c]
            assert pack.authored(
                1,
                "Geography",
                "silhouette",
                [
                    "Which outline belongs to " + w.article(c) + "?",
                    "outline-" + c,
                    *options,
                    "The highlighted outline is "
                    + w.article(c)
                    + ", with north at the top.",
                ],
            )
    return pack


def links(rows):
    """Pairs of normalised clues and answers, including sentence boundaries."""
    return [(w.plain(r[1]), w.plain(r[2])) for r in rows]


def reverse_pair(pair, others):
    clue, answer = pair
    return any(answer in other_clue and other_answer in clue for other_clue, other_answer in others)


def write_locals(general):
    shared = links(general.rows)
    for i, pair in enumerate(shared):
        assert not reverse_pair(pair, shared[:i]), general.rows[i][1]
    stamps = groups("passports.txt")
    save("passports.json", stamps)
    with open("tools/question_counts.csv", "w") as out:
        writer = csv.writer(out, lineterminator="\n")
        writer.writerow(
            [
                "Country",
                "Local",
                "General",
                "Local Easy",
                "Local Hard",
                "Local Impossible",
                "Local Goh",
                "General Easy",
                "General Hard",
                "General Impossible",
                "General Goh",
            ]
        )
        for c in codes:
            pack = local_pack(c)
            local = links(pack.rows)
            for i, pair in enumerate(local):
                assert not reverse_pair(pair, local[:i]), (c, pack.rows[i][1])
            # Never pair “A is the clue for B” with “B is the clue for A”,
            # including when one of the cards is in the shared bank.
            available = Counter()
            for row, pair in zip(general.rows, shared):
                if names[c] in row[9].get("exclude", []):
                    continue
                if (
                    reverse_pair(pair, local)
                    or key(row[1]) in pack.prompts
                    or key(row[6]) in pack.notes
                ):
                    row[9].setdefault("exclude", []).append(names[c])
                else:
                    available[row[0]] += 1
            counts = [pack.count[i] for i in range(4)]
            assert all(available[i] + n >= TARGETS[i] for i, n in enumerate(counts)), (c, available)
            assert all(0 < a <= b for a, b in zip(counts, TARGETS)), (c, counts)
            writer.writerow(
                [
                    names[c],
                    sum(counts),
                    sum(TARGETS) - sum(counts),
                    *counts,
                    *[b - a for a, b in zip(counts, TARGETS)],
                ]
            )
            save(
                (names[c].lower() if c in original else "cards-" + c) + ".json",
                pack.rows,
            )


# Cards about the same incident as a local story are swapped for another
# general card at that level. These are editorial judgements, not word matches.
OVERLAP = {
    "Yuri Gagarin": "KZ",
    "Phonograph": "US",
    "Printing press": "DE",
    "Albert Einstein": "DE",
    "Marie Curie": "PL",
    "Alan Turing": "GB",
    "Charles Darwin": "EC GB",
    "Kangaroo": "AU",
    "Wombat": "AU",
    "Platypus": "AU",
    "Orangutan": "MY",
    "Sepak takraw": "MY",
    "Hayao Miyazaki": "JP",
    "Johannes Vermeer": "NL",
    "Vincent van Gogh": "NL",
    "Andes": "PE",
    "Kiwi": "NZ",
    "Arctic Ocean": "NO",
    "Arthur Conan Doyle": "GB",
    "Sahara": "DZ NE",
}


GENERAL_SOURCES = {
    "Aeroplane": "https://www.nps.gov/places/000/first-flight-landing.htm",
    "Skin": "https://medlineplus.gov/ency/article/004014.htm",
    "Permafrost": "https://nsidc.org/learn/parts-cryosphere/frozen-ground-permafrost/quick-facts-frozen-ground",
    "Light-year": "https://science.nasa.gov/exoplanets/what-is-a-light-year/",
    "Mercury": "https://science.nasa.gov/mercury/facts/",
    "Venus": "https://science.nasa.gov/venus/venus-facts/",
    "Ganymede": "https://science.nasa.gov/jupiter/jupiter-moons/ganymede/facts/",
    "Ellipse": "https://science.nasa.gov/solar-system/orbits-and-keplers-laws/",
}


def general_pack():
    pack = Pack("general")
    for topic, entries in groups("general.txt").items():
        for item, q, note in entries:
            level, a = int(item[0]), item[1:]
            others = [row[0][1:] for row in entries if row[0][1:] != a]
            if topic == "Everyday maths":
                others = [
                    str(n)
                    for n in sorted(
                        {
                            int(a) + 1,
                            int(a) - 1,
                            int(a) * 2,
                            int(a) // 2,
                            int(a) + 5,
                            int(a) - 5,
                        }
                    )
                ]
            form = q.split()[0].lower()
            if form in ("which", "what"):
                form += "-" + topic.lower()
            assert pack.add(
                level, topic, form, q, a, others, note, source=GENERAL_SOURCES.get(a, "")
            ), (item, q)
            if a in OVERLAP:
                pack.rows[-1][9]["exclude"] = [names[k] for k in OVERLAP[a].split()]
    assert tuple(pack.count[i] for i in range(4)) == TARGETS
    for card in pack.rows:
        if card[2] in ("Cuckoo", "Woodpecker"):
            card[9].update(picture="sound-" + card[2].lower(), format="sound")
        if card[2] == "Suez Crisis":
            card[1:7] = [
                "Which event happened after World War II but before the Cuban Missile Crisis?",
                "Suez Crisis",
                "Great Depression",
                "Fall of the Berlin Wall",
                "Arab Spring",
                "The Suez Crisis in 1956 came between the war’s end in 1945 and the missile crisis in 1962.",
            ]
            card[9]["format"] = "timeline"
        if card[2] == "Penguin":
            card[1:7] = [
                "Three of these birds fly. Which one swims with its wings instead?",
                "Penguin",
                "Kingfisher",
                "Albatross",
                "Pelican",
                "A penguin’s wings are stiff flippers that propel it through water.",
            ]
            card[9]["format"] = "odd one out"
    pack.rng.shuffle(pack.rows)
    return pack


if __name__ == "__main__":
    make_atlas()
    general = general_pack()
    write_locals(general)
    save("general.json", general.rows)
