# NewsDragger <img src="man/figures/logo.png" align="right" width="180" alt="NewsDragger logo, a robot pulling a trolley full of newspapers">

NewsDragger collects a day or a week of news for language model personas. It finds article URLs in GDELT’s Global Knowledge Graph (GKG), downloads publisher pages and saves the extracted text alongside the original metadata.

Part of the AI Pop-Up Lab project family with [SynthFrame](https://github.com/AI-Pop-Up-Lab/synthframe).

<br clear="right">

## Where does the article sit in the graph?

The [GDELT Global Knowledge Graph](https://gdeltproject.org/data.html) connects documents through the people, organizations, places and themes they mention. **Each web article has a record that points back to the publisher’s page.** The record describes the story. NewsDragger follows the URL to retrieve the article text.

```mermaid
flowchart LR
    A["Article A · example.nl<br/>Berlin opens a rail link"]
    B["Article B · example.org<br/>Berlin hosts a climate summit"]
    A -->|mentions| P(["Berlin · Germany · GM"])
    B -->|mentions| P
    A -->|covers| T(["Rail transport"])
    B -->|covers| U(["Climate policy"])
    A -->|names| O(["Deutsche Bahn"])
    classDef story fill:#edf4ff,stroke:#38649b,color:#142e51
    classDef entity fill:#e6f6f1,stroke:#237966,color:#103e36
    classDef shared fill:#fff1df,stroke:#b76020,color:#713309,stroke-width:2px
    class A,B story
    class T,U,O entity
    class P shared
```

*Figure 1. Two fictional articles share a place. A search for `--country GM` selects both because Berlin is in Germany. Adding `--domain example.nl` selects only article A. The arrows represent mentions in the articles.*

### From a publisher’s page to a GKG record

| Stage | What happens |
| --- | --- |
| 1. Find the story | GDELT monitors news outlets worldwide. Its [web crawlers](https://blog.gdeltproject.org/how-gdelt-3-0s-crawler-architecture-uses-realtime-global-network-monitoring-to-learn-and-adapt-its-global-url-routing/) request article URLs from publishers. Coverage depends on which pages GDELT discovers and can access. |
| 2. Describe the story | GDELT analyzes the page for names, places, themes and tone. It identifies geographic mentions such as Berlin and assigns a country code to each resolved location. |
| 3. Publish the record | GDELT releases [GKG updates every 15 minutes](https://gdeltproject.org/data.html). The graph arrives as zipped tables. Each row describes a document, and shared field values connect stories as in Figure 1. |
| 4. Retrieve the text | NewsDragger filters the rows, then requests each selected URL from the publisher. A page may have changed, moved or become inaccessible since GDELT analyzed it. |

**Inside article A’s row** · Selected [GKG fields][source-fields], simplified for readability

| GKG field | Illustrative value | How NewsDragger uses it |
| --- | --- | --- |
| `SourceCommonName` | `example.nl` | Matches `--domain` and supplies `source` |
| `DocumentIdentifier` | `https://example.nl/berlin-rail` | Supplies the URL for deduplication and download |
| `V2Locations` | `…#Berlin, Germany#GM#…` | Matches `--country GM` against the location code |
| `V2Organizations` | Deutsche Bahn | Preserves organization mentions in `organizations` |

## Quick start

From the repository root, use Python 3.10 or later. These commands set up a virtual environment on Linux or macOS and try five articles from yesterday’s archives.

```bash
# Create and activate an isolated Python environment.
python -m venv .venv
source .venv/bin/activate

# Install the local checkout and its dependencies.
python -m pip install -e .

# Try up to five URLs from nos.nl and its subdomains.
newsdragger --domain nos.nl --limit 5
```

Look in **`data/output/`** for the articles. Each line in the JSON Lines file contains one article, with its body in `text`.

## Case study

[US news, August 26–September 1, 2026](vignettes/vignette_us_2026.md) · [Runnable Python source](vignettes/vignette_us_2026.py)

[Inspect the first 12 records before filtering](vignettes/vignette_us_2026.md#inspect-the-unfiltered-records) and see why 659 of the first archive’s 1,271 records pass the US location filter.

## Pipeline arguments

**Supply at least one of `--domain` and `--country`.** When you supply both, each record must match both. The installed command `newsdragger` and `python scripts/run.py` accept the same arguments.

| Argument | Accepted values | Default | Effect |
| --- | --- | --- | --- |
| `--domain` | Publisher hostname or suffix, e.g. `nos.nl`, `nl`, `.nl` | All publishers | Matches the [source domain][source-fields] and its subdomains. Ignores case and leading dots. Omit the protocol and path. |
| `--country` | One [FIPS 10-4 country code][codes], e.g. `US`, `NL` or `GM` | All locations | Looks for the uppercased code between `#` delimiters in [GDELT’s location field][locations]. The publisher can be based anywhere. |
| `--days` | Exactly `1` or `7` | `1` | Number of UTC calendar days, including the end date. |
| `--end` | ISO calendar date, e.g. `2025-05-04` (`YYYY-MM-DD`) | Yesterday in UTC | Last day of the archive window. Article publication dates can differ. |
| `--limit` | Integer ≥ 1 | Unlimited | Stops after this many unique article URL attempts. Failed attempts count. |
| `--data-dir` | Writable directory path, relative or absolute | `data/` in the working directory | Creates `input/`, `processed/` and `output/` beneath this path. |
| `-h`, `--help` | No value | Off | Prints usage and exits without downloading anything. |

Use the [GDELT country lookup][codes] for geography. For example, Germany uses `GM` in the GKG and `.de` in web addresses. The remaining options control NewsDragger locally. Country codes and domains are matched as strings. A typo can produce zero matches. **Start with a small limit** because an unrestricted run can request many publisher pages.

### Example runs

| Goal | Command |
| --- | --- |
| Try ten articles mentioning the US from yesterday | `newsdragger --country US --limit 10` |
| Try twenty articles from .nl domains over the last seven complete UTC days | `newsdragger --domain nl --days 7 --limit 20` |
| Collect US mentions on nos.nl from 28 April through 4 May 2025 | `newsdragger --domain nos.nl --country US --days 7 --end 2025-05-04` |
| Save a single day’s collection under a custom directory | `newsdragger --domain nos.nl --end 2025-05-04 --data-dir ./archive` |

## How a run works

```mermaid
flowchart TD
    A["Select 1 or 7 UTC days"] --> B["List GKG archives in date order"]
    B -.-> M[("Input · archive URLs")]
    B --> C["Read archives and apply publisher and location filters"]
    C --> D["Keep the first match for each URL"]
    D -.-> P[("Processed · article metadata")]
    D --> E["Download the publisher page and extract text with Trafilatura"]
    E -->|Text found| O[("Output · metadata and text")]
    E -->|Request failed or no text| F[("Processed · error log")]
    C -->|Download or ZIP failure| F
    classDef step fill:#edf4ff,stroke:#38649b,color:#142e51
    classDef file fill:#e6f6f1,stroke:#237966,color:#103e36
    classDef error fill:#fff1df,stroke:#b76020,color:#713309
    class A,B,C,D,E step
    class M,P,O file
    class F error
```

*Figure 2. From GDELT archives to article text. Dotted arrows show files written along the way. Each unique matching URL counts toward the limit, whether extraction succeeds or fails. The collector continues after logged failures until it reaches the limit or runs out of archives.*

### Article text extraction

We selected Trafilatura to preserve the article body while excluding unrelated page content across a diverse set of publishers. Precision is the proportion of extracted text that belongs to the article. Recall is the proportion of the article’s text that the extractor recovers. In a news-specific evaluation, [Dallabetta et al. (2024)](https://alanakbik.github.io/research/fundus) reported mean recall of 96.85% and a mean F1 score of 93.62% for Trafilatura 1.12.0. In a separate [benchmark of 990 web documents maintained by the Trafilatura project](https://trafilatura.readthedocs.io/en/latest/evaluation.html), Trafilatura 2.3.0 in standard mode achieved higher recall than Newspaper4k 0.9.6 (94.6% versus 73.9%) and higher precision (90.6% versus 87.8%). High recall is particularly important for this corpus because omitted passages may contain qualifications or opposing views. These estimates apply to the benchmark datasets, and extraction quality on the NewsDragger corpus remains unmeasured.

## Files and exit codes

The four files share a name built from the start date, end date and UTC run timestamp. Paths below are relative to `--data-dir`.

| Path | Contents |
| --- | --- |
| `input/<run>.txt` | All selected archive URLs, including any left unread when the limit is reached |
| `processed/<run>.jsonl` | One record per attempted URL with GDELT identifiers, date, source, URL, themes, locations, people, organizations, tone, image and quotations |
| `output/<run>.jsonl` | Successful records with an additional `text` field extracted by Trafilatura |
| `processed/<run>.errors.jsonl` | Failed archive or article URL and error message |

| Exit code | Meaning | What to check |
| --- | --- | --- |
| `0` | Completed without logged failures, possibly with zero matches | Check the output count and review text for incomplete pages. |
| `1` | Collection failed or completed with errors | Check the terminal and error log. A master list failure or empty archive window can stop the run before files exist. |
| `2` | Invalid arguments | Run `newsdragger --help`. |

Each invocation runs once. Schedule repeated invocations externally. Exact URL deduplication applies within each run only. Git ignores generated files under the default data directories.

## Code guide

| File | Responsibility |
| --- | --- |
| [scripts/run.py](scripts/run.py) | Launch the installed pipeline from the checkout |
| [cli.py](scripts/newsdragger/cli.py) | Parse options, compute dates, coordinate downloads and report results |
| [gdelt.py](scripts/newsdragger/gdelt.py) | Select archives, filter records and parse tone fields |
| [articles.py](scripts/newsdragger/articles.py) | Fetch publisher HTML and extract article text with Trafilatura, excluding reader comments |
| [storage.py](scripts/newsdragger/storage.py) | Create run paths and write JSON Lines |
| [Offline tests](tests/test_pipeline.py) | Run with `python -m unittest discover -s tests` |
| [Jonaitis prototypes](scripts/prototype-jonaitis/) | Original script and notebook preserved for reference |

## License

[MIT License](LICENSE)

[codes]: https://gdeltproject.org/data/lookups/FIPS.country.txt
[source-fields]: https://data.gdeltproject.org/documentation/GDELT-Global_Knowledge_Graph_Codebook-V2.1.pdf#page=6
[locations]: https://data.gdeltproject.org/documentation/GDELT-Global_Knowledge_Graph_Codebook-V2.1.pdf#page=8
