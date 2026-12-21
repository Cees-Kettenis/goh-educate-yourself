#!/usr/bin/env bash
# Optional build inputs only. Starting a game never contacts these services.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/earth build/nlsources/work
touch build/.gdignore
fetch_source() {
    if [ ! -s "$1" ]; then
        curl --fail --location --retry 2 --silent --show-error "$2" --output "$1.part"
        mv "$1.part" "$1"
    fi
}
natural_earth=https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson
fetch_source build/nlsources/ne10.json "$natural_earth/ne_10m_admin_0_countries.geojson"
fetch_source build/nlsources/work/football.csv https://raw.githubusercontent.com/martj42/international_results/master/results.csv
cd build/earth
fetch_source places.json "$natural_earth/ne_10m_populated_places_simple.geojson"
fetch_source cities.zip https://download.geonames.org/export/dump/cities15000.zip
fetch_source geocountry.txt https://download.geonames.org/export/dump/countryInfo.txt
fetch_source book.zip https://codeload.github.com/factbook/factbook.json/zip/refs/heads/master
unzip -qo book.zip
fetch_source sites.json 'https://data.unesco.org/api/explore/v2.1/catalog/datasets/whc001/exports/json?select=name_en%2Ciso_codes%2Cdate_inscribed%2Ccategory%2Cid_no%2Cgeo_point_2d'
extract_package() {
    fetch_source "$1.tgz" "https://registry.npmjs.org/$2/-/$2-$3.tgz"
    mkdir -p "$1"
    tar -xzf "$1.tgz" --strip-components=1 -C "$1"
}
extract_package pkg countries-list 3.4.1
extract_package icons flag-icons 7.9.0
extract_package cldr cldr-annotations-full 49.0.0

# Sources for people, living traditions, prize categories and picture cards.
mkdir -p ../research/svg
cd ../research
fetch_source living.json 'https://data.unesco.org/api/explore/v2.1/catalog/datasets/ich001/exports/json?select=title_en%2Cinscription_year%2Cconcepts_primary_names%2Cconcepts_secondary_names%2Chttp_url_en%2Ccountries%2Cdescription_en'
fetch_source laur.json https://api.nobelprize.org/v1/laureate.json
fetch_source pantheon25 https://storage.googleapis.com/pantheon-public-data/person_2025_update.csv.bz2
fetch_source svg.tgz https://registry.npmjs.org/@twemoji/svg/-/svg-15.0.0.tgz
tar -xzf svg.tgz --strip-components=1 -C svg
