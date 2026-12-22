"""Check shipped cards against offline reference records from the deck compiler.

Run at the repository root with the same source cache as compile_decks.py.
This checks source agreement, not the real-world accuracy of each source.
"""

import argparse
import csv
import hashlib
import json
import math
import re
from collections import Counter
from pathlib import Path

import compile_decks as decks
import world_cards as w
from world import names, original, read

# Flag answers paraphrase the archived Factbook. Match the field and the
# illustration as well as the answer, since several flags use the same symbols.
FLAGS = {
    "FM": ("The four states", "chuuk, kosrae, pohnpei, and yap"),
    "NR": ("The equator", "equator (the gold stripe)"),
    "MH": ("Ralik and Ratak", "ralik chain", "ratak chain"),
    "TV": ("They map the islands", "map of the country"),
    "PW": ("The full moon", "moon"),
    "LR": ("Independence signatories", "signatories"),
    "VC": ("Gems of the Antilles", "gems of the antilles"),
    "SB": ("Sunshine", "yellow for sunshine"),
    "BB": ("A break with colonial rule", "independence and a break"),
    "AG": ("A new era", "dawn of a new era"),
    "DM": ("Parishes", "parishes"),
    "LS": ("A traditional hat", "basotho straw hat"),
    "BS": ("Sandy beaches", "golden beaches"),
    "GY": ("Rivers", "white for the rivers"),
    "WS": ("Southern Cross", "southern cross"),
    "MV": ("Peace and prosperity", "green for peace and prosperity"),
    "BT": ("Jewels", "jewels"),
    "KI": ("Pacific Ocean", "pacific ocean"),
    "GM": ("A river", "gambia river"),
    "GD": ("Six parishes", "administrative divisions", "central star"),
    "TL": ("A guiding light", "guiding light"),
}

# Recalculate answers independently of the numbers saved in general.txt.
MATHS = {
    "eggs are in a dozen": 2 * 6,
    "minutes are in one hour": 60,
    "jacket costs": 100 // 2,
    "eight-hour shifts": 3 * 8,
    "centimetres": 100,
    "non-leap year": 7 * 31 + 4 * 30 + 28,
    "right angle": 360 // 4,
    "sweets": 50 // 5,
    "tip on": 75 * 20 // 100,
    "square garden": 6**2,
    "three quarters": 60 * 3 // 4,
    "triangle total": 180,
    "recipe uses": 4 * 24 // 6,
    "average speed": 120 * 60 // 100,
    "positive square": next(
        n * n for n in range(1, 145) if n * n % 16 == 0 and n * n % 9 == 0
    ),
    "price falls": (80 - 60) * 100 // 80,
    "handshakes": math.comb(8, 2),
    "stand in a line": math.factorial(5),
    "faces of a standard die": sum(range(1, 7)),
    "choose three people": math.comb(7, 3),
}


REVIEWS = Path(__file__).with_name("editorial_review.csv")


def fingerprint(code, row):
    # Include the options, teaching note, source and picture key in sign-off.
    content = json.dumps(
        [code, row], ensure_ascii=False, sort_keys=True, separators=(",", ":")
    )
    return hashlib.sha256(content.encode()).hexdigest()


def editorial_reviews(cards, errors, report=None, include_reviewed=False):
    records = {}
    with REVIEWS.open(encoding="utf-8", newline="") as stream:
        for entry in csv.DictReader(stream):
            key = entry["id"]
            if key in records or entry["decision"] not in {"reviewed", "revised"}:
                errors.append(("Invalid review record", key))
            records[key] = entry

    rows = []
    outstanding = 0
    for code, scope, row in cards:
        key = row[9]["id"]
        digest = fingerprint(code, row)
        entry = records.pop(key, None)
        current = entry and entry["digest"] == digest
        if not current:
            outstanding += 1
        if report and (include_reviewed or not current):
            rows.append(
                [
                    code,
                    scope,
                    key,
                    *row[1:9],
                    entry["decision"] if current else "pending",
                    entry["reference"] if current else "",
                    digest,
                ]
            )
    if records:
        errors.append(("Obsolete review IDs", sorted(records)))
    if report:
        with report.open("w", newline="", encoding="utf-8") as out:
            writer = csv.writer(out, lineterminator="\n")
            writer.writerow(
                [
                    "deck",
                    "review",
                    "id",
                    "question",
                    "answer",
                    "alternative 1",
                    "alternative 2",
                    "alternative 3",
                    "note",
                    "topic",
                    "source",
                    "decision",
                    "reference",
                    "digest",
                ]
            )
            writer.writerows(rows)
    return outstanding


def check(report=None, include_reviewed=False):
    prizes = {p["id"]: p for p in decks.laureates()}
    sites = {str(s["id_no"]): s for s in read("heritage.json")}
    profiles = {
        r["wd_id"]: (c, field, r)
        for c, entries in decks.people().items()
        for _, field, r in entries
    }
    countries = {r["cca2"]: r for r in read("mledoze.json")}
    by_name = {name: code for code, name in names.items()}
    english = w.dictionary("en")
    checked = Counter()
    errors = []
    editorial = []
    heritage = {
        item["http_url_en"][-5:]: item
        for item in json.loads((decks.SOURCES / "living.json").read_text())
        if item["http_url_en"]
    }
    seen_math = set()
    for row in json.loads(Path("data/general.json").read_text()):
        if row[7] != "Everyday maths":
            editorial.append(("General", "editorial", row))
            continue
        keys = [key for key in MATHS if key in row[1]]
        if len(keys) != 1 or str(MATHS[keys[0]]) != row[2]:
            errors.append(("General", "maths", row[1], row[2]))
        seen_math.update(keys)
        checked["maths"] += 1
    if set(MATHS) != seen_math:
        errors.append(("Missing maths questions", sorted(set(MATHS) - seen_math)))
    for code, name in names.items():
        file = name.lower() if code in original else "cards-" + code
        for row in json.loads(Path("data", file + ".json").read_text()):
            _, question, answer, *_, note, _topic, url, meta = row
            kind = meta["format"]
            if kind == "flag" and code in FLAGS:
                expected, *terms = FLAGS[code]
                record = w.field(w.books[code], "Government", "Flag").lower()
                ok = (
                    answer == expected
                    and all(term in record for term in terms)
                    and meta.get("picture") == f"flag-{decks.codes.index(code)}"
                )
            elif kind == "independence":
                record = w.field(w.books[code], "Government", "Independence")
                former = {
                    "United Kingdom": "UK",
                    "United States": "US",
                    "Soviet Union": "USSR",
                }.get(answer, answer)
                ok = (
                    former in record
                    and record.split()[2] in question
                    and " ".join(record.split()[1:3]) in note
                    and answer in note
                )
            elif kind == "former" and code not in ("KI", "WS", "TW", "TH"):
                record = w.field(w.books[code], "Government", "Country name", "former")
                ok = answer in record and answer in note
            elif kind == "discovery":
                # A matching source confirms provenance, not every claim in the prose.
                if url.startswith("https://ich.unesco.org/"):
                    item = heritage.get(url[-5:], {})
                    if code not in [x.strip('"') for x in item.get("countries", [])]:
                        errors.append((code, "UNESCO reference", url))
                elif "github.com/factbook/" in url:
                    path = w.root / "factbook.json-master" / url.split("/master/")[-1]
                    if (
                        not path.exists()
                        or json.loads(path.read_text()) != w.books[code]
                    ):
                        errors.append((code, "Factbook reference", url))
                editorial.append((code, "sourced prose", row))
                continue
            elif kind == "award":
                person = prizes[url.split("=")[-1]]
                prize = person["prizes"][0]
                ok = (
                    prize["category"].title() == answer
                    and prize["year"] in question
                    and person["bornCountryCode"] == code
                    and w.clean(person["firstname"] + " " + person["surname"])
                    in question
                )
            elif kind == "site":
                site = sites[url.rstrip("/").split("/")[-1]]
                ok = (
                    code in site["iso_codes"]
                    and str(site["date_inscribed"]) in note
                    and answer in site["name_en"]
                )
            elif kind == "person":
                place, field, person = profiles[url.split("/")[-1]]
                ok = (
                    place == code
                    and field == answer
                    and person["name"] in question
                    and person["bplace_name"] in note
                )
            elif kind in ("phrase", "translate", "picture") and meta.get("language"):
                term, language, meaning = re.fullmatch(
                    "“(.+)” is (.+) for “(.+)”[.]", note
                ).groups()
                langs = [
                    lang
                    for lang in w.locales(code)
                    if decks.language_label(lang) == language
                ]
                if langs and code in ("PT", "TW"):
                    langs = ["pt-PT" if code == "PT" else "zh-Hant"]
                icons = (
                    [decks.ICONS[int(meta["picture"].split("-")[1])]]
                    if kind == "picture"
                    else english
                )
                ok = (
                    answer == (meaning if kind == "translate" else term)
                    and language in question
                    and (
                        kind == "picture"
                        or (term if kind == "translate" else meaning) in question
                    )
                    and any(
                        english.get(icon) == meaning
                        and w.dictionary("fil" if lang == "tl" else lang).get(icon)
                        == term
                        for icon in icons
                        for lang in langs
                    )
                )
            elif kind == "summit":
                record = w.field(
                    w.books[code], "Geography", "Elevation", "highest point"
                )
                ok = record.startswith(answer) and answer in note
            elif kind == "anthem":
                record = w.field(
                    w.books[code], "Government", "National anthem(s)", "title"
                )
                ok = answer in record and answer in note
            elif kind == "symbol":
                record = w.field(w.books[code], "Government", "National symbol(s)")
                ok = answer.casefold() in record.casefold()
            elif kind == "tradition":
                ok = any(
                    title == answer
                    and url == item["http_url_en"]
                    and str(item["inscription_year"]) in question
                    for title, item in decks.resources()[code]
                )
            elif kind == "region":
                ok = answer == w.ne[code]["SUBREGION"]
            elif kind == "silhouette":
                ok = answer == "outline-" + code and name in question
            elif kind == "capital":
                ok = answer in countries[code]["capital"]
            elif kind == "border":
                matches = [
                    a
                    for a in row[2:6]
                    if countries[by_name[a]]["cca3"] in countries[code]["borders"]
                ]
                ok = matches == [answer]
            elif kind == "purchase":
                # ISO codes avoid spelling differences such as tugrik and tögrög.
                currencies = countries[code]["currencies"] or [w.geo[code][10]]
                ok = (
                    any("(" + currency + ")" in note for currency in currencies)
                    and answer.lower() in note.lower().split(" (")[0].split()[-1]
                )
            else:
                editorial.append((code, "editorial", row))
                continue
            checked[kind] += 1
            if not ok:
                errors.append((code, kind, answer, note))
    outstanding = editorial_reviews(editorial, errors, report, include_reviewed)
    print(
        sum(checked.values()),
        "source or calculation checks,",
        len(editorial) - outstanding,
        "editorial reviews,",
        outstanding,
        "awaiting review",
    )
    print(dict(checked))
    for issue in errors:
        print(*issue)
    return len(errors) + outstanding


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--review",
        type=Path,
        help="Write cards requiring editorial judgement to a CSV file",
    )
    parser.add_argument(
        "--include-reviewed",
        action="store_true",
        help="Include completed cards in the review CSV",
    )
    args = parser.parse_args()
    raise SystemExit(bool(check(args.review, args.include_reviewed)))
