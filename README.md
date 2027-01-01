# NewsDragger <img src="man/figures/logo.png" align="right" width="180" alt="NewsDragger logo, a robot pulling a trolley full of newspapers">

NewsDragger is an R package for studying which news articles a reader
might encounter on a given day. Choose a date, publisher domains and an
article count. The package samples distinct web addresses from the
Global Database of Events, Language, and Tone (GDELT) before it downloads
any publisher pages. Retrieving the article text is optional.

Start with the [offline news example](#try-the-full-day-offline).
A separate [Wikipedia workflow](#wiki-event-dragging) builds a dated
collection of historical events for a country or subdivision.

<br clear="right">

## Suggested citation

In R, use `citation("newsdragger")` to cite the installed version.

**APA**

Cerina, R., & Jonaitis, D. (2027). *NewsDragger* (Version 0.5.0) [Computer software]. [GitHub](https://github.com/AI-Pop-Up-Lab/newsdragger)

**BibTeX**

```bibtex
@Manual{cerina_jonaitis_2027_newsdragger,
  title   = {{NewsDragger}},
  author  = {Roberto Cerina and Danielius Jonaitis},
  year    = {2027},
  note    = {R package version 0.5.0},
  url     = {https://github.com/AI-Pop-Up-Lab/newsdragger}
}
```

## Install from GitHub

The current branch includes both news sampling and Wiki-event dragging.
See [what changed in 0.5.0](NEWS.md).

Run these commands in R 4.1 or later. No local checkout is needed.

```r
# Install remotes once. It will install missing package dependencies.
install.packages("remotes")
remotes::install_github("AI-Pop-Up-Lab/newsdragger", upgrade = "never")
library(newsdragger)
```

[Try the full day offline](#try-the-full-day-offline) or open a guide below.
To browse the guides inside R, install Pandoc and run this optional
installation with vignette building enabled.

```r
install.packages(c("knitr", "rmarkdown"))
remotes::install_github("AI-Pop-Up-Lab/newsdragger", build_vignettes = TRUE,
                        force = TRUE, upgrade = "never")
browseVignettes("newsdragger")
```

| Guide | What it covers |
|---|---|
| [Package example data](vignettes/package-example-data.md) | Inspect the bundled inventory, reader draws and retrieval results |
| [Single persona example](vignettes/individual.md) | Draw five articles for one reader |
| [Multi-persona example](vignettes/sample.md) | Draw articles for three readers and retrieve shared URLs once |
| [Wiki-event dragging](vignettes/wiki-events.md) | Collect, audit and export dated events for a country and a subdivision |

[PDF reference manual](manual.pdf) · [R source](R) · [Offline tests](tests)

## Choose a news workflow

A **media diet** is a character vector of publisher domains, such as
`c("cnn.com", "foxnews.com")`. A **draw** is one URL selected for a reader.
NewsDragger simulates exposure. It has no records of what a person read.

| Goal | Start here |
|---|---|
| Sample for one reader | `collect_news()` |
| Sample for several readers | `collect_sample()` |
| Reuse one day across analyses | `build_inventory()`, then `publishers()` and `candidates()` |
| Choose articles without downloading text | `sample_articles()` or `assign_articles()` |
| Estimate retrieval time | `estimate_fetch()` |
| Download pages after reviewing a selection | `fetch_articles()` or `fetch_sample()` |
| Extract text from HTML you already have | `article_text()` |
| Inspect archive addresses or read a saved archive | `archive_urls()` or `read_gkg()` |

All news dates use Coordinated Universal Time (UTC). For news, `country`
matches a GDELT location mention in the Global Knowledge Graph (GKG).
It does not identify the publisher's headquarters or the reader's
location. The default is `"US"`. Use `NULL` for all locations. Wikipedia
uses a separate set of [geographic codes](#complete-input-codebook).

## What happens to a day of news?

The numbers below come from **26 August 2026 UTC**. The example reader
follows Fox News and CNN and has five opportunities to read.

```mermaid
flowchart TD
  A["96 GDELT metadata ZIPs"] --> B["Filter for US mentions and keep distinct URLs"]
  B --> C["56,370 URLs across 5,033 sources"]
  C --> D["Reader's diet"]
  D --> E["foxnews.com · 105"]
  D --> F["cnn.com · 102"]
  E --> G["207 eligible URLs"]
  F --> G
  G --> H["Sample 5 without replacement"]
  H --> I{"Fetch text?"}
  I -->|No · default| J["Return 5 draws and NULL pages"]
  I -->|Yes| K["Request 5 pages and retain any errors"]
```

**Figure 1.** Only the last branch contacts publishers. All five pages
returned paragraphs in the live test. The sample contained four Fox News
URLs and one CNN URL. Those proportions can change with the seed.

### What gets sampled?

**The sampling unit is a distinct URL.** NewsDragger reads all 96 archives
for the UTC day, filters by location, combines the rows and keeps the first
occurrence of each exact URL. It then applies each reader's diet. There is
no random choice of archive, time interval or publisher.

For a reader following both outlets, the default draw gives each of the
207 eligible URLs a 1/207 chance on the first draw and a 5/207 chance
of appearing among five draws without replacement. An archive with more
eligible URLs contributes more chances. Optional weights change the URL
probabilities. Each reader starts with a fresh pool.

The `archive_id` is the 14-digit UTC prefix of the first matching archive
filename. For example, `20260826001500.gkg.csv.zip` gives `20260826001500`
(26 August 2026, 00:15 UTC). The article may have been published earlier.

## Try the full day offline

After `library(newsdragger)`, the built-in `news_example` dataset loads
on first use. It contains all 96 match counts, 207 eligible URLs for the
two outlets, the individual draw, the three-reader draws and
unmodified retrieval results, including the complete `text` and `error` fields.

```r
library(newsdragger)
news_example$totals
print(news_example$individual$selections)
print(news_example$sample$pages)
```

Recreate both draws without a network connection.

```r
library(newsdragger)
day <- "2026-08-26"
snapshot <- news_example$inventory

# One persona draws five URLs across the two sources combined.
diet <- c("foxnews.com", "cnn.com")
set.seed(26)
reader <- collect_news(day, diet, k = 5, inventory = snapshot)
reader$selections

# Each reader has a separate pool. Match daily counts to diets by ID.
diets <- list(A = diet, B = "foxnews.com", C = "cnn.com")
counts <- c(A = 5, B = 4, C = 3)
set.seed(7)
group <- collect_sample(day, diets, counts, inventory = snapshot)
table(group$selections$reader, group$selections$publisher)
length(unique(group$selections$url))  # 11 pages for 12 draws
```

## Try one live page

This uses the first recorded draw and makes one publisher request.
No GDELT downloads or API keys are needed.

```r
one <- fetch_articles(news_example$individual$selections[1, ])
one$pages$error
cat(one$pages$text, "\n")
```

## Read the complete extracted text

The saved example includes the original extraction results. To see the five
individual rows as returned by `fetch_articles()`, use the following.

```r
recorded <- news_example$individual
print(recorded$pages)
```

To repeat the requests, run the following from the repository root.
This fetches five individual and eleven shared pages using the saved
selections. Skip this step to keep the original responses.

```r
library(newsdragger)
recording <- news_example
# Keep the original URL and draw order. Preserve every field from the new call.
recording$individual <- fetch_articles(
  recording$individual$selections, timing = TRUE
)
recording$sample <- fetch_sample(recording$sample$selections, workers = "auto", timing = TRUE)
dir.create("local-results", showWarnings = FALSE)
saveRDS(recording, "local-results/recorded.rds")
```

All three news guides can use this file. The following prints the first full
article in R and renders each news guide to a separate local HTML document.
The saved recording preserves publisher responses even if pages later change.

```r
path <- normalizePath("local-results/recorded.rds", mustWork = TRUE)
recorded <- readRDS(path)$individual
names(recorded)
cat(recorded$pages$text[1], "\n")
for (guide in file.path("vignettes", c("individual.Rmd", "sample.Rmd", "package-example-data.Rmd"))) {
  rmarkdown::render(guide, output_dir = dirname(path),
                    params = list(recording = path), envir = new.env())
}
```

## Choose how much to download

| Goal | Call | Network activity |
|---|---|---|
| Explore a new day | `inv <- build_inventory(day, "US", cache = "~/gdelt-cache")` | Missing GDELT ZIPs only |
| Find a domain | `publishers(inv, "Fox News")` | None |
| Inspect eligible rows | `candidates(inv, diet)` | None |
| Retrieve one approved draw | `fetch_articles(reader$selections)` | One request per distinct URL |
| Retrieve a group preview | `fetch_sample(group$selections, workers = "auto")` | One request per distinct URL |
| Run one persona end to end | `collect_news(day, diet, 5, fetch = TRUE)` | Metadata and five selected pages |
| Run a sample end to end | `collect_sample(day, diets, counts, fetch = TRUE, workers = "auto")` | Shared metadata and distinct selected pages |

The example day used about 501 MiB of compressed metadata. By default
ZIPs live in the R session's temporary directory. Set `cache` to a
persistent folder to reuse them. A missing download stops the run.
Rerun with the same cache to resume. Remove a damaged ZIP before retrying.
To skip parsing as well, save the inventory with `saveRDS()` and supply
it through `inventory` on a later call.

## Retrieval time

On 29 December 2026 the five selected pages took **6.69 seconds** in a
fresh R session. Setup took 5.04 seconds. Download and extraction averaged
**0.330 seconds per URL**. The subsequent two-worker sample took **8.59
seconds** for 11 distinct URLs, including 2.83 seconds before the first
request. Both runs reused the inventory and installed Python dependencies.

| Reader | Pages | Estimated after startup | Observed after startup | Observed including startup |
|---|---:|---:|---:|---:|
| A | 5 | 0.99 s | 1.66 s | 4.49 s |
| B | 4 | 1.98 s | 2.25 s | 5.08 s |
| C | 3 | 1.65 s | 5.71 s | 8.54 s |

In `estimate_fetch()`, `solo_seconds` assumes one reader's pages are fetched
one at a time in isolation. `ready_seconds` estimates when that reader's last
page finishes in the shared queue, with one or more workers. Both exclude setup. All readers receive
the batch together. The estimate assumes equal page durations, but one
download alone took 2.75 seconds. Network and startup costs vary.

```r
# Calibrate on the measured five-page run. No new requests are made.
pilot <- attr(news_example$individual$pages, "timing")$pages
rate <- mean(pilot$download_seconds + pilot$extract_seconds)
batch <- news_example$sample
estimate_fetch(batch$selections, seconds_per_page = rate, workers = 2L)

# Match every draw to its actual completion time, including setup.
clock <- attr(batch$pages, "timing")
index <- match(batch$selections$url, clock$pages$url)
tapply(clock$pages$ready_seconds[index], batch$selections$reader, max)
clock$elapsed_seconds
```

Pass `timing = TRUE` to a retrieval call to record your own timings.
The [sample guide](vignettes/sample.md) shows the comparison in R.

## How often is metadata collected?

| Scope | Downloads | Parsing |
|---|---|---|
| First run with an empty cache | 96 ZIPs for the day | Once for the entire group |
| Another run using the same cache | Only missing ZIPs | Repeats for the new call |
| Supply the saved inventory | None | None |

```r
# Run once for a day and country. Retain the full inventory for new diets.
inv <- build_inventory(day, "US", cache = "~/gdelt-cache")
saveRDS(inv, "us-2026-08-26.rds")
# Reuse it for both entry points, even across R sessions.
inv <- readRDS("us-2026-08-26.rds")
collect_news(day, diet, 5, inventory = inv)
collect_sample(day, diets, counts, inventory = inv)
```

## Why a separate sample function?

You supply the sample of readers through `diets` and `counts`.
The package draws articles for those readers. It does not select the readers.


```mermaid
flowchart LR
  I["One daily inventory"] --> A["A · 5 draws"]
  I --> B["B · 4 draws"]
  I --> C["C · 3 draws"]
  A --> T["12 draws"]
  B --> T
  C --> T
  T --> U["11 unique URLs"]
  U --> F["Fox News queue"]
  U --> N["CNN queue"]
  F --> P["Shared page table"]
  N --> P
```

**Figure 2.** A and B share one article in the offline example. Both
draws survive. A URL links each draw to its text or error.

| Decision | One persona | Sample of readers |
|---|---|---|
| Sampling | One pool | Index sources once, then draw from a fresh pool per reader |
| Retrieval | Serial | Serial by default, optionally parallel across publishers |
| Output | `selections` and `pages` linked by URL | Same two tables, with shared URLs stored once |
| Failure | Keep the row and record the error | Share the same error across affected readers |

### How many workers should I use?

**Each publisher gets at most one worker at a time.** A worker is an R
process that requests one publisher's pages in sequence. When it finishes,
it takes the next waiting publisher. In this example, six Fox News URLs
and five CNN URLs can use two workers, even on a 16-core machine.

| Setting | Behaviour |
|---|---|
| `workers = "auto"` (default) | Smallest of `parallelly::availableCores()`, the number of publishers with selected URLs and eight |
| `workers = 1L` | One R process visits all URLs in sequence |
| `workers = 4L` | Up to four publishers at once, even if fewer CPUs are available |

Eight is a conservative default cap because each worker loads its own
extractor. For small samples, starting workers can take longer than the
time saved. With `timing = TRUE`, inspect the requested and actual counts.

```r
# The bundled run used an explicit two-worker setting.
clock <- attr(news_example$sample$pages, "timing")
clock[c("workers_requested", "workers_used")]
```

Sampling finishes before retrieval. Readers can have different diets and
draw counts. Identical URLs are fetched once and linked to every reader
who drew them. Changing the worker count never changes the draw.

## What the model assumes

| Choice | Rule | Consequence |
|---|---|---|
| Day | Standard GKG archives from 00:00 through 23:45 UTC | The timestamp identifies the archive. Publication and reading time may differ. |
| Geography | Match literal `#US#` in V2Locations by default | A story can mention several countries. Use `country = NULL` to skip this filter. Group readers by country. |
| Source | Use GDELT's lowercase SourceCommonName | Search ignores spaces and punctuation. Sampling requires exact domains. Aliases and subdomains need explicit entries. |
| Identity | Keep the first occurrence of an exact URL | Alternate URLs and syndicated copies may survive. |
| Reader | Supply a diet and a positive integer `k` | Readers can share a URL. Each reader sees it at most once. |
| Exposure | Uniform draw over eligible URLs by default | Higher-volume sources get more chances. No audience or click counts are inferred. |
| Reproducibility | Set the seed once and keep input order fixed | Changing the order of readers can change later draws. |
| Text | [Article extraction](#how-newsdragger-extracts-text) excludes reader comments | Scripts do not run. Boilerplate, paywalls and non-news pages can appear. Inspect the results. |

### How each reader draws articles

Each reader has a media diet and a target number of articles `k`.
Draw directly from all eligible URLs without replacement. By default,
each URL has weight one. CNN has 102 of the 207 eligible URLs in this
example, giving it a 49.3% chance on the first draw.

**When comparable viewership data is available, we recommend using
article views** as `popularity_weights`. Use the same measurement window
and definition of a view across outlets. NewsDragger does not obtain
view counts from GDELT.

| On each draw | Probability |
|---|---|
| One article | Its views divided by all remaining eligible views |
| One publisher | Views across its remaining articles divided by all remaining eligible views |

A publisher with fewer stories can account for more views. No separate
publisher score is applied. Use one numeric vector named by URL for
shared view counts, or a list keyed by reader ID for different audiences.
The example below illustrates how to supply different scores for one
article. The scores are illustrative and do not represent measured views.

```r
# Both readers follow the same outlets but have different preferences.
domains <- c("foxnews.com", "cnn.com")
diets <- list(A = domains, B = domains)
counts <- c(A = 5, B = 3)

# A favours one CNN story. B excludes it. Other URLs keep weight one.
pool <- candidates(news_example$inventory, domains)
scores <- setNames(rep(1, nrow(pool)), pool$url)
story <- pool$url[which(pool$publisher == "cnn.com")[1]]
articles <- list(A = scores, B = scores)
articles$A[story] <- 4
articles$B[story] <- 0

set.seed(26)
weighted <- collect_sample("2026-08-26", diets, counts,
                           inventory = news_example$inventory,
                           popularity_weights = articles)
table(weighted$selections$reader, weighted$selections$publisher)
```

Every list must name all readers. Use `NULL` for a reader who should use
the default. Each vector must cover every eligible URL for that
reader. Zero excludes a choice. Negative or nonfinite weights and fewer
than `k` eligible positive-weight URLs cause an error.

A selected URL leaves only that reader's pool. The remaining probabilities
are recalculated after every draw. Supply popularity scores by article URL. If you are updating code written
before version 0.4.0, remove any publisher-weight argument.

### Select the top K by headline

Use `candidates()` to get headlines before downloading any pages. The
`headline` column contains the first matching GDELT record's `PAGE_TITLE`.
Blank or missing titles become `NA`. A page title may differ from the
headline shown on the publisher's site.

Score the headlines outside NewsDragger and keep the scores keyed by exact
URL. For an LLM, save the model version, prompt and returned scores so
others can reproduce your selection. These scores represent predictions.

```r
pool <- candidates(news_example$inventory, c("foxnews.com", "cnn.com"))
k <- 5L
# Replace these illustrative scores with your named scores.
scores <- setNames(rep(c(2, 4, 1, 5, 3), length.out = nrow(pool)), pool$url)
score <- scores[pool$url]
stopifnot(!anyDuplicated(names(scores)), all(is.finite(score)), k <= nrow(pool))

# Break ties by inventory order. Preserve rank when fetching directly.
top <- order(-score, seq_along(score))[seq_len(k)]
ranked <- pool[top, ]
ranked$headline
# result <- fetch_articles(ranked)

# For the sampling interface, give only those k URLs positive weight.
weights <- setNames(as.numeric(seq_len(nrow(pool)) %in% top), pool$url)
chosen <- sample_articles(news_example$inventory, unique(pool$publisher),
                          k, popularity_weights = weights)
stopifnot(setequal(chosen$url, ranked$url))
```

Binary weights fix membership while draw order remains random. For a
sample, construct one such vector per reader using their own diet and
`k`. Passing continuous nonnegative scores instead produces a weighted
random draw. Decide how to score missing titles before ranking.

## Reading the results

Use `result$selections` for one row per
draw and `result$pages` for one row per distinct URL. The default reader
ID for a single persona is `individual`.

```r
# This works with either news_example$individual or news_example$sample.
result <- news_example$individual
index <- match(result$selections$url, result$pages$url)
articles <- cbind(result$selections, result$pages[index, c("error", "text")])
```

| Column | Meaning |
|---|---|
| `archive_id` | First matching UTC archive timestamp, YYYYMMDDhhmmss |
| `publisher`, `url` | Reported source and original page address |
| `reader`, `draw` | Reader ID and position in that reader's sample |
| `text`, `error` | Extracted text or a failure message, with the other field missing |

With `fetch = FALSE`, both workflows return draws and set `pages` to NULL. Failed pages are never replaced with new
draws. Review the selected URLs and respect publisher access and reuse terms.

The [GKG field guide](https://data.gdeltproject.org/documentation/GDELT-Global_Knowledge_Graph_Codebook-V2.1.pdf)
describes the source fields. The [archive reader](R/day.R) documents
which fields are retained and how to reproduce the daily inventory.

## Rebuild the examples and documentation

Run from the checkout root. The [MIT license](LICENSE.md) accompanies
the package license metadata in `LICENSE`. The R source contains the
documentation for every public function. These steps are for package
maintainers. Readers can use the installed examples directly.

### Offline vignette data

The [refresh script](data-raw/news_example.R) builds
`data/news_example.rda` from the 96 GDELT archives and measures the
five individual and eleven distinct sample pages. To refresh deliberately,
run `Rscript data-raw/news_example.R` after installation. Set
`GDELT_CACHE` to reuse existing ZIPs. Publisher responses can change.
Rendering the offline guides never runs this script.

To refresh the separate Wikipedia snapshot, run
`Rscript data-raw/wiki_example.R`, review the warnings and update the
revision links in `inst/wiki/SOURCES.md`. Reinstall the package before
rendering. To render the Wikipedia guide against live pages directly,
run `rmarkdown::render("vignettes/wiki-events.Rmd", "github_document",
params = list(live = TRUE))`.

To regenerate the codebook on a Debian-compatible system, install
the `iso-codes` data files and Python Babel 2.18.0, then run
`python3 data-raw/wiki.py`. Check the generated CSV differences before
reinstalling. The generator reads ISO 3166 data from
`/usr/share/iso-codes/json`. Ordinary use of the package requires
neither Babel nor a local ISO database.

### Run the checks

Install the checkout with `R CMD INSTALL .` before testing. Run these
commands from the repository root in a shell with R on the path.

```sh
Rscript tests/workflow.R
Rscript tests/wiki.R
Rscript tests/wiki_master.R
Rscript evaluation/render.R
R CMD build .
R_RD4PDF=times,hyper R CMD check newsdragger_0.5.0.tar.gz
```

The news tests require the `zip` command and local sockets for parallel
workers. To test the Python extractor as well, run
`RETICULATE_PYTHON=managed NEWSDRAGGER_TEST_PYTHON=true Rscript tests/workflow.R`.
The first run can download Python dependencies. The Wikipedia tests use
fixtures and saved responses. The [replication guide](evaluation/README.md)
explains how to make fresh measurements.

### R help and PDF

With roxygen2 and LaTeX installed, rebuild `NAMESPACE`, the help pages in
`man/` and the [manual](manual.pdf), including internal helpers.

```sh
Rscript -e 'roxygen2::roxygenise()'
R_RD4PDF=times,hyper R CMD Rd2pdf --internals --no-preview --force -o manual.pdf .
```

### GitHub guides

Download or clone this repository and open R at its root. With newsdragger,
knitr, rmarkdown and Pandoc installed, run the following to rebuild all
four Markdown files. The default uses the bundled snapshot
and recorded responses. No network access is needed to render.

```r
# Each guide runs top to bottom in its own environment.
for (guide in list.files("vignettes", pattern = "[.]Rmd$", full.names = TRUE)) {
  rmarkdown::render(guide, "github_document", envir = new.env())
}
```

For just one guide, run
`rmarkdown::render("vignettes/individual.Rmd", "github_document")`.
To repeat the live collection, add `params = list(live = TRUE)` to that
call. This requests the selected publisher pages using the saved inventory. Live results can change. Render again offline before committing
the published example.

## How NewsDragger extracts text

| Stage | What happens | Access |
|---|---|---|
| Discovery | R downloads 96 quarter-hour [GDELT GKG archives](https://www.gdeltproject.org/data.html) per UTC day and reuses cached ZIPs | Public files, no API key |
| Selection | R filters metadata and draws URLs for each reader | Local, no Python |
| Retrieval | With `fetch = TRUE`, R requests the selected HTML directly from publishers, once per distinct sample URL | Publishers can restrict access |
| Extraction | [Trafilatura 2.4.0](https://pypi.org/project/trafilatura/2.4.0/) processes the response bytes locally | No extraction service or API key |

**First live extraction.** [reticulate](https://rstudio.github.io/reticulate/reference/py_require.html)
can download and cache Python 3.10+ and the pinned extractor automatically.
Allow extra setup time and internet access on the first run. No terminal
activation is needed. Reading the example and sampling URLs work offline
with the supplied inventory.

If R already uses a Python environment, it needs Trafilatura 2.4.0,
PySocks and a Python shared library that reticulate can load.
To let reticulate manage it, restart R and run
`Sys.setenv(RETICULATE_PYTHON = "managed")` before using Python.

```r
# Use one saved selection to try the default extractor.
selected <- news_example$individual$selections[1, ]
page <- fetch_articles(selected)
cat(page$pages$text)

# Optional alternative for an R session without Python.
legacy <- fetch_articles(selected, backend = "xml2")
```

All four retrieval functions accept `backend`. The default passes the original
bytes and URL to Python's `trafilatura.extract(..., include_comments=False)`.
R keeps the complete returned string, including Unicode and line breaks.
This is the extracted article body. Trafilatura decides what to omit, so
inspect the result for missing content or promotions. Neither method runs
JavaScript. The explicit `xml2` option reads paragraphs within article tags
or falls back to all paragraphs. A Python setup failure stops the run
before publisher requests. Individual page failures stay in `error`.

## Wiki-event dragging

Collect historical events from Wikipedia year pages without setting up a
news inventory or Python. Each event includes a description, dates when
available, geographic scope, language and a link to the source revision.
Start with the [offline example](#try-the-event-corpus-offline),
[worked guide](vignettes/wiki-events.md) or [R Markdown source](vignettes/wiki-events.Rmd).

| What you have | What to use |
|---|---|
| A country and year | `wiki_catalogue()` finds possible articles before collection |
| A specific article title | `wiki_events()` with `page` and `language` |
| A list of English annual URLs | `wiki_url_catalogue()`, then `search_wiki_pages()` |
| Several years or locations | `collect_wiki_events()` returns events and a report |
| A saved page inventory | `search_wiki_pages()` works offline and `update_wiki_catalogue()` checks for new pages |
| A table of extracted events | `write_wiki_events()` writes one JSON object per line |

See the [evaluation and replication guide](evaluation/README.md) for
page matching, false positives, multilingual extraction and large collections.

```mermaid
flowchart TD
  A["Countries, subdivisions, years and language mode"] --> B["wiki_catalogue()"]
  Q["Known English year URLs"] --> R["wiki_url_catalogue() · match geography offline"]
  R --> J
  B --> C["Public Wikidata API · edition links"]
  B --> D["Public Wikipedia APIs · title search and categories"]
  C --> E{"Requested edition found?"}
  D --> E
  E -->|Yes| F["Catalogue of annual and monthly candidates"]
  E -->|No| G{"English fallback allowed and available?"}
  G -->|Yes| H["Flag fallback and retain requested language"]
  H --> F
  G -->|No| I["Record missing edition or discovery error"]
  I --> F
  F --> J["search_wiki_pages() · filter offline"]
  J --> K["collect_wiki_events() · review selection and warn on fallback"]
  K --> L["Read cached article or fetch Wikipedia HTML"]
  L --> M["Parse dates, descriptions and revision metadata"]
  M --> N["Coverage report · counts, skips and failures"]
  M --> O["Deduplicate event IDs and keep additional sources"]
  O --> P["write_wiki_events() · UTF-8 JSON Lines"]
```

### Find pages before collecting events

`wiki_catalogue()` builds an inventory for the places and years you request.
It uses the public [Wikidata sitelinks](https://www.wikidata.org/wiki/Help:Sitelinks),
[Wikipedia search](https://www.mediawiki.org/wiki/API:Search) and
[category members](https://www.mediawiki.org/wiki/API:Categorymembers)
APIs. No API key is needed. It checks localized titles even when no
English article links to them. It does not download the event articles.

```r
library(newsdragger)
index <- wiki_catalogue("NL", 2025, languages = "all", cache = "wiki-cache")
saveRDS(index, "pages.rds")

# Search the saved inventory with no network calls.
search_wiki_pages("pages.rds", "Netherlands", status = NULL)
choices <- search_wiki_pages(index, countries = "NL", languages = c("en", "fr"))
if (nrow(choices)) {
  batch <- collect_wiki_events(catalogue = choices, cache = "wiki-cache")
  print(batch$report)
  if (nrow(batch$events)) write_wiki_events(batch$events, "nl-2025.jsonl")
}
```

Search matches literal text in titles and place names, ignoring case and
accents. It returns available candidates by default. Use `status = NULL`
to see missing editions and discovery failures. Check ambiguous page
titles before collection. A match establishes a candidate, not the
presence of usable dated entries. Filtered-out pages stay in the original
inventory. Pass the entire catalogue to include unmet requests in the report.

### Match supplied URLs

```r
library(newsdragger)
known <- wiki_url_catalogue(c(
  "https://en.wikipedia.org/wiki/1840_in_Wales",
  "https://en.wikipedia.org/wiki/2025_in_the_Netherlands",
  "https://en.wikipedia.org/wiki/1951_in_Malaya"
))
subset(known, status == "unmatched")
pages <- search_wiki_pages(known)
```

`wiki_url_catalogue()` maps English annual URLs to country and subdivision
codes offline. It leaves unsupported historic and ambiguous names unmatched.
For a text file, use `wiki_url_catalogue(readLines("pages.txt", encoding = "UTF-8"))`.
Filter with `search_wiki_pages()` before collection. Review the titles,
since URL matching cannot verify article existence or content.

### Inspect page coverage

Use the bundled example to try offline search and visualization.

```r
library(newsdragger)
pilot <- wiki_pilot()
search_wiki_pages(pilot, countries = "NL", years = 2025, status = NULL)
coverage <- wiki_coverage(pilot)
plot(coverage)
```

The matrix distinguishes **local**, **alternative**, **missing** (no
match among searched editions), **incomplete** (a discovery failure) and
**unchecked** (outside the requests). Incomplete takes precedence over
partial results. Use `regions = TRUE` to audit subdivisions separately.

### Build a master catalogue

```r
index <- build_wiki_catalogue(c("NL", "JP"), 2023:2025)
index <- update_wiki_catalogue(index, years = 2026)
saveRDS(index, "catalogue.rds", compress = "xz")
```

The builder defaults to annual pages in all discovered editions,
a persistent response cache and two retries after a failed request.
Use `countries = "all"` for all 249 country and territory codes.
The updater refreshes only the requested years and scopes. Use matching
discovery settings to avoid replacing an earlier search with a narrower
one. Failed refreshes preserve previous candidates with a diagnostic.

### Collect several years or locations

```r
batch <- collect_wiki_events(
  countries = c("US", "NL"), years = 2024:2025,
  include_regions = "US-SC", languages = "local",
  fallback = TRUE, cache = "wiki-cache", resume = TRUE
)
table(batch$report$status)
batch$report[c("page", "days", "ranges", "uncertain", "skipped", "detail")]
```

| Language mode | Pages requested |
|---|---|
| `"local"` | Local default, with a warning and English fallback when available |
| `"english"` | English only |
| `"selected"` | Supply `selected = c("fr", "nl")`. Set `fallback = FALSE` to require those editions |
| `"all"` | Local and English candidates plus every discovered Wikipedia sitelink. Missing editions remain visible |

Use `include_regions = TRUE` to add every coded subdivision. This can
make thousands of requests. Start small and keep the cache. By default
the cache lasts for the R session. Give it a persistent directory to
resume after interruption. Use `monthly = FALSE` to skip separate monthly searches.

### Check for newly published pages

```r
current <- wiki_catalogue("NL", 2027, languages = "all", cache = "wiki-cache")
search_wiki_pages(current, languages = "nl", status = NULL)
```

By default, `refresh = TRUE` rechecks discovery, including previous misses.
If Wikidata and search do not list a page yet, NewsDragger checks expected
titles such as `2027 in Nederland` directly. New pages with unexpected titles
can still be missed. If you know the title, use `wiki_events()` with `page`.

| Settings | What happens on the next run |
|---|---|
| `refresh = TRUE, resume = TRUE` (defaults) | Requery discovery and check article revisions. Reuse unchanged HTML |
| `refresh = FALSE, resume = TRUE` | Reuse saved responses, including missing titles. Fetch only uncached requests |
| `resume = FALSE` | Ignore previous runs, regardless of `refresh` |

`search_wiki_pages()` always filters offline. Supplying `catalogue` to
`collect_wiki_events()` fixes the page selection. To add new pages to a
saved index, run `index <- update_wiki_catalogue(index, 2027, countries = "NL")`
and save the returned data frame.

### Interpret a collection report

| Status | Meaning and next step |
|---|---|
| `collected` | Read `events`, `days`, `ranges`, `uncertain` and `skipped` for counts on this page |
| `missing` | Discovery found no matching title. Try an explicit title or another edition |
| `discovery_error` | A lookup failed. Check `discovery_note` and retry |
| `unsupported_language` | Use `wiki_events()` with the exact `section` and twelve `months` |
| `download_error` | Check the title, connection and error in `detail` |
| `parse_error` | Inspect the article headings, date conventions and layout. The page may have no dated entries |

Check `discovery_note` for partial API failures even when a page was
collected. `detail` includes extraction warnings. An empty event table
retains the output columns. Page counts precede deduplication. `batch$duplicates` retains
additional rows from other pages with the same event ID.

### Collect thousands of pages

By default the result stays in memory. For larger catalogues, choose a
new output directory. With `output_dir`, the result's `events` and
`duplicates` fields are paths to UTF-8 JSON Lines files. The report
remains a data frame and is also saved as `report.rds`.

```r
pages <- search_wiki_pages("catalogue.rds")
large <- collect_wiki_events(catalogue = pages, cache = "wiki-cache",
                             output_dir = "export-01", chunk_size = 64L)
table(large$report$status)
readLines(large$events, n = 1)
```

The default batch size is 100 catalogue rows. Event IDs, the catalogue
and report stay in memory. The exporter deduplicates across batches and
publishes the directory after processing the last batch. After an
interruption, rerun with the same cache and `refresh = FALSE`. Parsing restarts, while completed
downloads are reused.

### Collect one known year page

```r
library(newsdragger)
us <- wiki_events(2025, "US")
sc <- wiki_events(2025, "US", "US-SC")
nl <- wiki_events(2025, "NL")                  # requests Dutch first
fr <- wiki_events(2025, "NL", language = "fr", fallback = FALSE)
write_wiki_events(rbind(us, sc, nl, fr), "events-2025.jsonl")
```

**Single-page language selection.** The simpler `wiki_events()` function uses the English year page
as an index and follows its link to the requested Wikipedia edition.
When the link or built-in language rules are missing, NewsDragger warns
immediately and uses English. Use `fallback = FALSE` to stop instead.
Use `language = "en"` for English directly. Network failures, missing
index pages and parsing errors stop the call. A missing link alone
doesn't establish whether a local article exists.

For an unlinked article or unusual title, give the exact title on the
desired edition, e.g. `wiki_events(2025, "NL", language = "fr",
page = "2025 aux Pays-Bas")`. This bypasses discovery and fallback.
Check the title, scope and year, especially for ambiguous place names.
Use `section` for alternative level-two headings and `months` for twelve
localized month names in calendar order. Supply both for an edition
without built-in rules.

### Try the event corpus offline

The bundled snapshot includes 17 South Carolina and 37 Netherlands
events. The Netherlands request fell back from Dutch to English. Two
multi-day entries have inclusive date ranges. Inspect the edition and revision before
combining records across locations.

```r
library(newsdragger)
events <- readRDS(system.file("wiki", "events-2025.rds",
                             package = "newsdragger", mustWork = TRUE))
unique(events[c("country", "region", "requested_language", "language", "fallback_used")])
subset(events, country == "US" & date == as.Date("2025-03-02"),
       select = c(date, region, text, source_revision))
```

[Snapshot sources and license](inst/wiki/SOURCES.md) ·
[Refresh script](data-raw/wiki_example.R)

### Complete input codebook

ISO 3166 codes identify places. A Wikipedia edition code is the subdomain
in the article address, for example `nl` in `nl.wikipedia.org`.
The CSV files are bundled with the package. Run `codes <- wiki_codes()`
to access the same tables offline. Treat all codes as strings, including
Namibia's `"NA"`.

* [Countries](inst/wiki/countries.csv) lists 249 ISO 3166-1 alpha-2
  codes, English names and default languages (`codes$countries`).
* [Subdivisions](inst/wiki/regions.csv) lists 5,046 full ISO 3166-2 codes,
  names and default languages (`codes$regions`). Use the matching country
  prefix, e.g. `"US"` with `"US-SC"`.
* [Languages](inst/wiki/languages.csv) lists every supplied language
  default and preset (`codes$languages`). Use the Wikipedia subdomain
  code. The 60 presets include section headings and month forms, with
  alternatives separated by `|`. Blank headings indicate no preset.
  `und` indicates an undetermined language.

* [Localized names](inst/wiki/labels.csv) lists the country names used
  for title searches in each supported edition (`codes$labels`).

Defaults approximate local usage using CLDR speaker shares, prioritizing
official or de facto official languages. Subdivisions inherit the national
choice with selected regional overrides. Multilingual locations may need
an explicit language. See the [generator](data-raw/wiki.py) for the
iso-codes and Babel/CLDR inputs and overrides. Codes identify locations,
not guaranteed article coverage.

### Output schema v3

Each line is an independent JSON object. The writer refuses existing
files and keeps the first row for each duplicate ID.

| Field | Meaning |
| --- | --- |
| `date`, `end_date` | Inclusive Gregorian YYYY-MM-DD endpoints. Equal for one day, null when uncertain |
| `precision` | day, range, month or year |
| `time`, `time_zone` | Leading clock as HH:MM or HH:MM:SS and explicit zone or offset. Null when absent |
| `calendar`, `source_year`, `source_month` | Source calendar, year and starting month when known |
| `country`, `region` | Page scope, with null region for national requests |
| `text` | Source-language description with citation markers removed and whitespace normalized. Nested entries include parent context |
| `event_id` | SHA-256 of country, region (NA if absent), actual language, date or interval and text joined by vertical bars in UTF-8 |
| `requested_language`, `language`, `fallback_used` | Desired edition, actual edition and boolean fallback flag |
| `source_url`, `revision_id`, `source_revision` | Canonical article, revision number as a string and permanent revision URL |
| `retrieved_at` | UTC collection timestamp |
| `attribution`, `license` | Contributor credit and CC BY-SA 4.0 URL. Preserve attribution, link to the source and identify changes when redistributing |
| `schema_version` | Integer 3 |

Use `text` for retrieval and keep the other fields as metadata. Edits to
the description change its ID. Reports of the same incident across
languages or geographic scopes remain separate. Geography reflects the
article's coverage and may include events abroad.

### Dates and coverage limits

The default calendar is Gregorian. Named months accept day-first and
month-first order. With `date_order = "auto"`, both collection functions
accept numeric year-first dates, including ISO dates, and unambiguous
pairs with slash, dot or hyphen separators. Ambiguous dates such as
`03/04` are skipped with a diagnostic. Set `date_order = "dmy"` for
3 April or `"mdy"` for March 4. Use separate calls for conflicting
conventions. Invalid numeric dates and conflicting numeric years are skipped.

A leading 12-hour or 24-hour time remains in local source time. UTC, GMT,
Z and numeric offsets are retained when explicit. No country-based zone
or missing time is inferred. Times later in prose remain in the text.

The parser handles nested lists, month and day headings, definition
lists, simple date-first tables, several numeral systems and common
ranges. Set `uncertain = TRUE` to retain entries with only month or year
context. Review those records for non-event text. To filter an interval,
use `date <= last_day & end_date >= first_day`.

For standalone month pages set `page_month` in `wiki_events()`. For a
non-Gregorian page give its explicit title, year in the source calendar
and `calendar = "persian"`, `"islamic-civil"` or `"buddhist"`. ICU converts
the dates. Civil Islamic dates can differ from observed dates.

Discovery checks a limited set of title patterns, the first 50 search
hits per edition and matching category members. Coverage varies with
spelling, language links, article scope and markup. A missing result
does not establish that no article exists. The catalogue is scoped to
your requests. It is not a census of Wikipedia.
