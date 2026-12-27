# Collecting news about the United States, August 26–September 1, 2026

Which stories did GDELT index during this week that mentioned a US location?
We start by checking that the archive list covers every quarter hour. A gap
could make a quiet period in our collection look like a lull in reporting.

## First output · 672 archive URLs

[View all 672 rows of the saved manifest](outputs/us_2026_08_26_to_09_01.txt)

Each line identifies one global GDELT archive. The table shows the first hour,
the change of month and the final quarter hour. Selecting a ZIP link downloads
the corresponding archive. US article records will appear after filtering.

| Line | Date and time (UTC) | Archive URL |
| ---: | --- | --- |
| 1 | Aug 26, 00:00 | <https://data.gdeltproject.org/gdeltv2/20260826000000.gkg.csv.zip> |
| 2 | Aug 26, 00:15 | <https://data.gdeltproject.org/gdeltv2/20260826001500.gkg.csv.zip> |
| 3 | Aug 26, 00:30 | <https://data.gdeltproject.org/gdeltv2/20260826003000.gkg.csv.zip> |
| 4 | Aug 26, 00:45 | <https://data.gdeltproject.org/gdeltv2/20260826004500.gkg.csv.zip> |
| 576 | Aug 31, 23:45 | <https://data.gdeltproject.org/gdeltv2/20260831234500.gkg.csv.zip> |
| 577 | Sep 01, 00:00 | <https://data.gdeltproject.org/gdeltv2/20260901000000.gkg.csv.zip> |
| 672 | Sep 01, 23:45 | <https://data.gdeltproject.org/gdeltv2/20260901234500.gkg.csv.zip> |

*Table 1. Seven lines from the saved manifest. The date and time are decoded from each filename.*

## Study design

| Selection | Rule |
| --- | --- |
| Window | August 26 at 00:00 UTC through September 1 at 23:59 UTC, inclusive |
| Clock | GDELT archive timestamp. Publishers can post stories before GDELT indexes them. |
| Feed | Standard GKG files selected by [NewsDragger](../scripts/newsdragger/gdelt.py). The separate translation feed is excluded. |
| Geography | At the record stage, look for `#US#` in `V2Locations` using [GDELT’s location codes](https://gdeltproject.org/data/lookups/FIPS.country.txt). |
| Publishers | Any domain. A Dutch report mentioning Chicago can qualify. A US publisher alone does not qualify a story. |

*Table 2. Selection rules for the case study. The first checkpoint uses only the window and feed.*

## 1. Check the archive inventory

The [GDELT master list](https://data.gdeltproject.org/gdeltv2/masterfilelist.txt)
lists files for multiple datasets. The [GKG update interval](https://gdeltproject.org/data.html)
gives us an independent check on the selection. Four releases an hour over
seven full days give 4 × 24 × 7 = **672 expected timestamps**.

After [installing the package](../README.md#quick-start), run the
[Python vignette](vignette_us_2026.py) from the repository root.
It calls the same archive reader as the CLI and stops before the first ZIP download.

*Snippet 1. Retrieve the index, save the selected URLs and compare their timestamps with the expected schedule.*

```bash
python vignettes/vignette_us_2026.py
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

*Table 3. Live index checked December 27, 2026. Each day runs from 00:00 to 23:45 UTC. All timestamps were in order, with no duplicates or unexpected entries.*

### Inspect the first data product

Open `data/input/us_2026_08_26_to_09_01.txt` locally. Each line points to a
global archive. The filename starts with `YYYYMMDDhhmmss` in UTC. Snippet 1 recreates this local file. The [published snapshot](outputs/us_2026_08_26_to_09_01.txt) preserves the original run independently of later index changes.

*Snippet 2. Inspect the endpoints and month boundary without making network requests.*

```bash
sed -n '1p;576p;577p;672p' data/input/us_2026_08_26_to_09_01.txt
```

```text
https://data.gdeltproject.org/gdeltv2/20260826000000.gkg.csv.zip
https://data.gdeltproject.org/gdeltv2/20260831234500.gkg.csv.zip
https://data.gdeltproject.org/gdeltv2/20260901000000.gkg.csv.zip
https://data.gdeltproject.org/gdeltv2/20260901234500.gkg.csv.zip
```

**Stop for inspection.** The index covers the full week. We have yet to test
whether the ZIP files open, how many records mention the US, or which
publisher pages remain accessible. The next checkpoint will inspect one
archive before expanding to the week.
