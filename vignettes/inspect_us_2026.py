"""Checkpoint 2. Run from the repository root with the installed package."""

from collections import Counter
from pathlib import Path
from zipfile import ZipFile

import requests

# Read the published inventory to avoid querying the live index again.
manifest = Path("vignettes/outputs/us_2026_08_26_to_09_01.txt")
url = manifest.read_text(encoding="utf-8").splitlines()[0]
archive = Path("data/input") / Path(url).name
if not archive.exists():
    response = requests.get(url, timeout=60)
    response.raise_for_status()
    archive.parent.mkdir(parents=True, exist_ok=True)
    archive.write_bytes(response.content)

# Check the entire compressed member before counting tab-separated fields.
with ZipFile(archive) as bundle:
    if bundle.testzip() is not None:
        raise ValueError("ZIP integrity check failed")
    member, = bundle.infolist()
    with bundle.open(member) as stream:
        widths = Counter(line.count(b"\t") + 1 for line in stream)

print("Member", member.filename)
print("Bytes on disk", archive.stat().st_size)
print("Bytes unpacked", member.file_size)
print("Rows", sum(widths.values()))
print("Fields per row and frequencies", dict(widths))

# Replay the downloaded ZIP through the actual NewsDragger parser.
# Only the HTTP request is replaced. Both passes read exactly the same bytes.
from unittest.mock import Mock
from newsdragger.gdelt import records

cached = requests.Response()
cached.status_code = 200
cached._content = archive.read_bytes()
session = Mock()
session.get.return_value = cached
rows = list(records(session, url))

# Each location is a hash-delimited record. Count each country at most once
# per document, even when several cities in that country appear together.
def countries(item):
    parts = (place.split("#") for place in item["locations"].split(";"))
    return {p[2] for p in parts if len(p) > 2 and p[2]}

print("| Row | Source | Country codes | Passes US filter? | URL |")
print("| ---: | --- | --- | --- | --- |")
for number, item in enumerate(rows[:12], start=1):
    codes = ", ".join(sorted(countries(item))) or "—"
    passes = "Yes" if "#US#" in item["locations"] else "No"
    print(f'| {number} | {item["source"]} | {codes} | {passes} | <{item["url"]}> |')

# Count each record once, regardless of how many places it mentions.
groups = Counter()
for item in rows:
    codes = countries(item)
    if "US" in codes:
        group = "US only" if len(codes) == 1 else "US and other countries"
    else:
        group = "Other countries only" if codes else "No identified country"
    groups[group] += 1

print()
print("| Countries mentioned | Records |")
print("| --- | ---: |")
for group, count in groups.items():
    print(f"| {group} | {count:,} |")
print(f"| Total | {groups.total():,} |")

us = list(records(session, url, country="US"))
mentions = Counter(code for item in rows for code in countries(item))
print("Usable records", len(rows))
print("With a country", sum(bool(countries(item)) for item in rows))
print("Top five country codes", mentions.most_common(5))
print("US filter matches", len(us))
print("US matches with another country", sum(len(countries(r)) > 1 for r in us))
print("US matches from distinct sources", len({r["source"] for r in us}))
print("Distinct US article URLs", len({r["url"] for r in us}))
print("Filter disagreements", sum(("US" in countries(r)) != ("#US#" in r["locations"]) for r in rows))

# Display a small sample in archive order. Never request the article URLs.
print("| GKG record ID | Source | Countries | Article URL |")
print("| --- | --- | --- | --- |")
for item in us[:5]:
    codes = ", ".join(sorted(countries(item)))
    print(f'| {item["id"]} | {item["source"]} | {codes} | <{item["url"]}> |')

from html import escape

fields = """
GKGRECORDID DATE SourceCollectionIdentifier SourceCommonName DocumentIdentifier
Counts V2Counts Themes V2Themes Locations V2Locations Persons V2Persons
Organizations V2Organizations V2Tone Dates GCAM SharingImage RelatedImages
SocialImageEmbeds SocialVideoEmbeds Quotations AllNames Amounts TranslationInfo
ExtrasXML
""".split()

# Retrieve the original columns by ID, including those omitted by the parser.
wanted = {item["id"] for item in rows[:12] + us[:5]}
original = {}
with ZipFile(archive) as bundle, bundle.open(member.filename) as stream:
    for line in stream:
        values = line.rstrip(b"\r\n").decode("utf-8", "backslashreplace").split("\t")
        if values[0] in wanted:
            original[values[0]] = values

def show_fields(sample):
    for number, item in enumerate(sample, 1):
        values = original[item["id"]]
        print("<details>")
        print(f'<summary>{number}. {escape(item["source"])} · {item["id"]}</summary>')
        print("<table><tr><th>#</th><th>Field</th><th>Value</th></tr>")
        for pos, (name, value) in enumerate(zip(fields, values, strict=True), 1):
            cell = f"<code>{escape(value)}</code>" if value else "<em>empty</em>"
            print(f"<tr><td>{pos}</td><td>{name}</td><td>{cell}</td></tr>")
        print("</table></details>\n")

show_fields(rows[:12])
show_fields(us[:5])
