# Collecting news about the United States, August 26–September 1, 2026

Which stories did GDELT index during this week that mentioned a US location?
We start by checking that the archive list covers every quarter hour. A gap
could make a quiet period in our collection look like a lull in reporting.

## Study design

| Selection | Rule |
| --- | --- |
| Window | August 26 at 00:00 UTC through September 1 at 23:59 UTC, inclusive |
| Clock | GDELT archive timestamp. Publishers can post stories before GDELT indexes them. |
| Feed | Standard GKG files selected by [NewsDragger](../scripts/newsdragger/gdelt.py). The separate translation feed is excluded. |
| Geography | At the record stage, look for `#US#` in `V2Locations` using [GDELT’s location codes](https://gdeltproject.org/data/lookups/FIPS.country.txt). |
| Publishers | Any domain. A Dutch report mentioning Chicago can qualify. A US publisher alone does not qualify a story. |

*Table 1. Selection rules for the case study. The first checkpoint uses only the window and feed.*

## 1. Check the archive inventory

The [GDELT master list](https://data.gdeltproject.org/gdeltv2/masterfilelist.txt)
lists files for multiple datasets. The [GKG update interval](https://gdeltproject.org/data.html)
gives us an independent check on the selection. Four releases an hour over
seven full days give 4 × 24 × 7 = **672 expected timestamps**.

After [installing the package](../README.md#quick-start), run the
[Python vignette](vignette_us_2026.py) from the repository root.
It calls the same archive reader as the CLI and stops before the first ZIP download.

Run `python vignettes/vignette_us_2026.py` or use the following Python code.
The [archive reader](../scripts/newsdragger/gdelt.py) streams the master list
and selects standard GKG filenames within the inclusive date window.

*Snippet 1. Complete source used to save and audit the manifest.*

```python
"""US news, 26 August to 1 September 2026. Run from the repository root."""

from collections import Counter
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

import requests

from newsdragger.gdelt import archives

START = date(2026, 8, 26)
END = date(2026, 9, 1)
MANIFEST = Path("data/input/us_2026_08_26_to_09_01.txt")


def inventory():
    """Use the package's live index reader without fetching the archives."""
    with requests.Session() as session:
        session.headers["User-Agent"] = "NewsDragger/0.1"
        # Mirror collect() so the inspected order matches the normal CLI run.
        urls = sorted(set(archives(session, START, END)))
    if not urls:
        raise RuntimeError("No matching archives. Check the index and dates.")

    # Keep the inspected input stable if GDELT revises its historical index.
    content = "\n".join(urls) + "\n"
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    if MANIFEST.exists():
        if MANIFEST.read_text(encoding="utf-8") != content:
            raise RuntimeError("Index changed. Review the existing manifest before replacing it.")
    else:
        MANIFEST.write_text(content, encoding="utf-8")


def audit():
    """Check individual timestamps because a daily total can hide a gap."""
    urls = MANIFEST.read_text(encoding="utf-8").splitlines()
    stamps = [Path(url).name.removesuffix(".gkg.csv.zip") for url in urls]
    counts = Counter(stamp[:8] for stamp in stamps)
    expected = set()
    for offset in range((END - START).days + 1):
        day = START + timedelta(days=offset)
        prefix = day.strftime("%Y%m%d")
        print(day, counts[prefix], "of 96")
        for hour in range(24):
            for minute in (0, 15, 30, 45):
                expected.add(f"{prefix}{hour:02}{minute:02}00")

    print("First", urls[0], "\nLast", urls[-1])
    print("Listed", len(urls), "Expected", len(expected))
    print("Missing", sorted(expected - set(stamps)))
    print("Unexpected", sorted(set(stamps) - expected))
    print("Duplicates", len(stamps) - len(set(stamps)))
    print("Chronological", stamps == sorted(stamps))


if __name__ == "__main__":
    # Stop after the first checkpoint. No GKG ZIP or publisher requests.
    print("Index check (UTC)", datetime.now(timezone.utc).isoformat())
    inventory()
    audit()
```

**Console output from the original run**

```text
Index check (UTC) 2026-12-27T12:29:55.912191+00:00
2026-08-26 96 of 96
2026-08-27 96 of 96
2026-08-28 96 of 96
2026-08-29 96 of 96
2026-08-30 96 of 96
2026-08-31 96 of 96
2026-09-01 96 of 96
First https://data.gdeltproject.org/gdeltv2/20260826000000.gkg.csv.zip
Last https://data.gdeltproject.org/gdeltv2/20260901234500.gkg.csv.zip
Listed 672 Expected 672
Missing []
Unexpected []
Duplicates 0
Chronological True
```

*Snippet 2. Use the same Python session to turn the saved URLs into a daily coverage table.*

```python
urls = MANIFEST.read_text(encoding="utf-8").splitlines()
stamps = [Path(url).name[:14] for url in urls]
print("| UTC date | First manifest line | Last manifest line | Listed | Missing |")
print("| --- | ---: | ---: | ---: | ---: |")
missing = 0
for offset in range((END - START).days + 1):
    day = START + timedelta(days=offset)
    lines = [i for i, t in enumerate(stamps, 1) if t.startswith(day.strftime("%Y%m%d"))]
    slots = {f"{day:%Y%m%d}{h:02}{m:02}00" for h in range(24) for m in range(0, 60, 15)}
    gaps = len(slots.difference(stamps))
    missing += gaps
    first, last = (lines[0], lines[-1]) if lines else ("—", "—")
    print(f"| {day:%b} {day.day} | {first} | {last} | {len(lines)} | {gaps} |")
print(f"| **Week** | **1** | **{len(urls)}** | **{len(urls)}** | **{missing}** |")
```

| UTC date | First manifest line | Last manifest line | Listed | Missing |
| --- | ---: | ---: | ---: | ---: |
| Aug 26 | 1 | 96 | 96 | 0 |
| Aug 27 | 97 | 192 | 96 | 0 |
| Aug 28 | 193 | 288 | 96 | 0 |
| Aug 29 | 289 | 384 | 96 | 0 |
| Aug 30 | 385 | 480 | 96 | 0 |
| Aug 31 | 481 | 576 | 96 | 0 |
| Sep 1 | 577 | 672 | 96 | 0 |
| **Week** | **1** | **672** | **672** | **0** |

*Table 2. Live index checked December 27, 2026. Each day runs from 00:00 to 23:45 UTC. All timestamps were in order, with no duplicates or unexpected entries.*

### Inspect the first data product

Each line in the manifest points to a global archive. Its filename begins
with a UTC timestamp in `YYYYMMDDhhmmss` format.

*Snippet 3. Display the first hour, the month boundary and the last quarter hour.*

```python
from datetime import datetime
from pathlib import Path

# Read the local manifest without requesting any archive.
urls = Path("data/input/us_2026_08_26_to_09_01.txt").read_text().splitlines()
print("| Line | Date and time (UTC) | Archive URL |")
print("| ---: | --- | --- |")
for line in (1, 2, 3, 4, 576, 577, 672):
    # Manifest lines start at 1, while Python list indices start at 0.
    url = urls[line - 1]
    stamp = datetime.strptime(Path(url).name[:14], "%Y%m%d%H%M%S")
    print(f"| {line} | {stamp:%b %d, %H:%M} | <{url}> |")
```

| Line | Date and time (UTC) | Archive URL |
| ---: | --- | --- |
| 1 | Aug 26, 00:00 | <https://data.gdeltproject.org/gdeltv2/20260826000000.gkg.csv.zip> |
| 2 | Aug 26, 00:15 | <https://data.gdeltproject.org/gdeltv2/20260826001500.gkg.csv.zip> |
| 3 | Aug 26, 00:30 | <https://data.gdeltproject.org/gdeltv2/20260826003000.gkg.csv.zip> |
| 4 | Aug 26, 00:45 | <https://data.gdeltproject.org/gdeltv2/20260826004500.gkg.csv.zip> |
| 576 | Aug 31, 23:45 | <https://data.gdeltproject.org/gdeltv2/20260831234500.gkg.csv.zip> |
| 577 | Sep 01, 00:00 | <https://data.gdeltproject.org/gdeltv2/20260901000000.gkg.csv.zip> |
| 672 | Sep 01, 23:45 | <https://data.gdeltproject.org/gdeltv2/20260901234500.gkg.csv.zip> |

*Table 3. Seven of the [672 archive URLs](outputs/us_2026_08_26_to_09_01.txt) saved in Snippet 1. Each link points to a ZIP file. The pipeline has downloaded and opened zero archives so far.*

## 2. Open the first archive

We now inspect the **August 26, 00:00 UTC** release. Starting with one ZIP
lets us test the file format and the geography filter before scaling up.
Run `python vignettes/inspect_us_2026.py` from the repository root or execute
Snippets 4–7 in order in one Python session. The [script](inspect_us_2026.py)
reuses the local ZIP on subsequent runs.

*Snippet 4. Download the first ZIP, verify its integrity and count fields in each row.*

```python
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
```

```text
Member 20260826000000.gkg.csv
Bytes on disk 5481301
Bytes unpacked 16799923
Rows 1271
Fields per row and frequencies {27: 1271}
```

All 1,271 records have the 27 fields expected by the parser. Despite the
`.csv` suffix, the file uses tabs. The 5.48 MB ZIP contains 16.80 MB of
metadata. At this size per release, 672 ZIPs would total about 3.68 GB
compressed. That estimate uses a single observation and excludes publisher pages.

### Inspect the unfiltered records

Which records would the US filter keep? We read the first 12 in archive order
and mark each one using the same `#US#` test as the package. We then group
all 1,271 records by the countries GDELT identified in `V2Locations`.

*Snippet 5. Preview the first 12 records and count each record in the archive once.*

```python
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
```

| Row | Source | Country codes | Passes US filter? | URL |
| ---: | --- | --- | --- | --- |
| 1 | fwi.co.uk | — | No | <https://www.fwi.co.uk/machinery/grassland-maize/grassland-equipment-mowers/pottinger-brings-greater-output-to-trailed-mower-range> |
| 2 | fox9.com | US | Yes | <https://www.fox9.com/news/man-dressed-spider-man-costume-jake-lang-protest-charged-assault> |
| 3 | larepublica.net | CS, EC, QA, UK, US | Yes | <https://www.larepublica.net/autor/robert-garita> |
| 4 | fool.com | US | Yes | <https://www.fool.com/earnings/call-transcripts/2026/08/25/toll-brothers-tol-q3-2026-earnings-call-transcript/?source=iedfolrf0000001> |
| 5 | wkyufm.org | US | Yes | <https://www.wkyufm.org/news/2026-08-25/instagram-head-adam-mosseri-testifies-in-defense-of-meta-in-child-safety-trial> |
| 6 | westword.com | US | Yes | <https://www.westword.com/food-drink/denver-po-boy-popup-the-source-40926990/> |
| 7 | gazette-news.co.uk | NZ, UK | No | <https://www.gazette-news.co.uk/news/national/26495477.reform-uk-pledges-scrap-gdpr-light-touch-laws/> |
| 8 | keranews.org | US | Yes | <https://www.keranews.org/texas-news/2026-08-25/texas-drag-lawsuit-unconstitutional-law-sb12> |
| 9 | townsvillebulletin.com.au | — | No | <https://www.townsvillebulletin.com.au/news/national/brisbane-man-arrested-after-viral-cctv-footage-of-foreigners-in-sex-act/news-story/6cf44e9ba92f3c35bd951981581d754d&memtype=anonymous&mode=premium&nk=53b602a66b613f6e7e7241463cfced02-1787701601> |
| 10 | thenorthlines.com | IN | No | <https://thenorthlines.com/prez-murmu-lg-sinha-cm-omar-extend-milad-greetings/> |
| 11 | prima.co.uk | — | No | <https://www.prima.co.uk/leisure/celebrity/a73461248/gaby-roslin-the-joy-of-pets/> |
| 12 | fox2detroit.com | — | No | <https://www.fox2detroit.com/news/fox-2-traffic-reporter-kevin-sanderson-dies> |

*Table 4. First 12 records before filtering. A dash means GDELT supplied no country code.*

Row 3 passes because its five codes include `US`. Its URL suggests an author
profile. Row 12 from fox2detroit.com fails because GDELT supplied no country
code. These decisions tell us which places GDELT detected. They establish
neither the publisher’s country nor the type of page. We have fetched no publisher pages.

| Countries mentioned | Records |
| --- | ---: |
| No identified country | 352 |
| US only | 434 |
| US and other countries | 225 |
| Other countries only | 260 |
| Total | 1,271 |

*Table 5. Country mentions across the first archive, released August 26 at 00:00 UTC.*

### Check the US location filter

The package searches for `#US#` in the entire location field. As an independent
check, we extract each location’s country code from its third component
and compare the decisions row by row. One story can mention several countries.

*Snippet 6. Compare the package filter with explicit country codes from the same ZIP.*

```python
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
```

```text
Usable records 1271
With a country 919
Top five country codes [('US', 659), ('UK', 111), ('CA', 92), ('AS', 85), ('IN', 47)]
US filter matches 659
US matches with another country 225
US matches from distinct sources 204
Distinct US article URLs 659
Filter disagreements 0
```

The two methods agree on every row in this archive. **659 of 1,271 records
(51.8%)** mention a US location. Of those, 225 also mention another country.
These figures describe one release. They cannot establish how many distinct
stories will remain after deduplicating the full week.

### Inspect the matching URLs

*Snippet 7. Print the first five matching records in their original order.*

```python
# Display a small sample in archive order. Never request the article URLs.
print("| GKG record ID | Source | Countries | Article URL |")
print("| --- | --- | --- | --- |")
for item in us[:5]:
    codes = ", ".join(sorted(countries(item)))
    print(f'| {item["id"]} | {item["source"]} | {codes} | <{item["url"]}> |')
```

| GKG record ID | Source | Countries | Article URL |
| --- | --- | --- | --- |
| 20260826000000-1 | fox9.com | US | <https://www.fox9.com/news/man-dressed-spider-man-costume-jake-lang-protest-charged-assault> |
| 20260826000000-2 | larepublica.net | CS, EC, QA, UK, US | <https://www.larepublica.net/autor/robert-garita> |
| 20260826000000-3 | fool.com | US | <https://www.fool.com/earnings/call-transcripts/2026/08/25/toll-brothers-tol-q3-2026-earnings-call-transcript/?source=iedfolrf0000001> |
| 20260826000000-4 | wkyufm.org | US | <https://www.wkyufm.org/news/2026-08-25/instagram-head-adam-mosseri-testifies-in-defense-of-meta-in-child-safety-trial> |
| 20260826000000-5 | westword.com | US | <https://www.westword.com/food-drink/denver-po-boy-popup-the-source-40926990/> |

*Table 6. Five US matches from the first archive. The codes describe places mentioned in each document. The source identifies the publisher.*

**Stop for inspection.** The second URL contains `/autor/` and may point to
an author profile. The third appears to be an earnings call transcript.
These are candidate URLs. We have opened one of 672 archives and requested
zero publisher pages. The next decision is whether to keep all document
types or restrict the collection to news articles.
