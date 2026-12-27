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

**Stop for inspection.** The index covers the full week. We have yet to test
whether the ZIP files open, how many records mention the US, or which
publisher pages remain accessible. The next checkpoint will inspect one
archive before expanding to the week.
