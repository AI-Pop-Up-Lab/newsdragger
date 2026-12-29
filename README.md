# NewsDragger <img src="man/figures/logo.png" align="right" width="180" alt="NewsDragger logo, a robot pulling a trolley full of newspapers">

Model a day of possible news exposure in R. Give each reader a list of
publishers and a daily article count. The package samples URLs from
GDELT metadata **before** it requests any article text.

<br clear="right">

## Suggested citation

In R, use `citation("newsdragger")` to cite the installed version.

**APA**

Cerina, R., & Jonaitis, D. (2026). *NewsDragger* (Version 0.2.0) [Computer software]. [GitHub](https://github.com/AI-Pop-Up-Lab/newsdragger)

**BibTeX**

```bibtex
@Manual{cerina_jonaitis_2026_newsdragger,
  title   = {{NewsDragger}},
  author  = {Roberto Cerina and Danielius Jonaitis},
  year    = {2026},
  note    = {R package version 0.2.0},
  url     = {https://github.com/AI-Pop-Up-Lab/newsdragger}
}
```

## Install from GitHub

[Release 0.2.0](https://github.com/AI-Pop-Up-Lab/newsdragger/releases/tag/v0.2.0) includes all five rendered guides and a full-day offline example.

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

Start with [Package example data](vignettes/package-example-data.md) to
inspect the bundled inventory, reader draws and retrieval results.

| Who are you modelling? | Walk through the decisions | Run the workflow |
|---|---|---|
| One persona | [Step by step](vignettes/steps.md) | [One call](vignettes/individual-one-call.md) |
| A sample of readers | [Step by step](vignettes/sample-steps.md) | [One call](vignettes/sample-one-call.md) |

[PDF reference manual](manual.pdf) · [R source](R) · [Offline tests](tests/workflow.R)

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
print(news_example$individual$reader_draw)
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
reader$reader_draw

# Each reader has a separate pool. Match daily counts to diets by ID.
diets <- list(A = diet, B = "foxnews.com", C = "cnn.com")
counts <- c(A = 5, B = 4, C = 3)
set.seed(7)
group <- collect_sample(day, diets, counts, inventory = snapshot)
table(group$reader_draw$reader, group$reader_draw$publisher)
length(unique(group$reader_draw$url))  # 11 pages for 12 draws
```

## Try one live page

This uses the first recorded draw and makes one publisher request.
No GDELT downloads or API keys are needed.

```r
one <- fetch_articles(news_example$individual$reader_draw[1, ])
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
  recording$individual$reader_draw, timing = TRUE
)
recording$sample <- fetch_sample(recording$sample$reader_draw, workers = 2L, timing = TRUE)
dir.create("local-results", showWarnings = FALSE)
saveRDS(recording, "local-results/recorded.rds")
```

All five guides can use this file. The following prints the first full
article in R and renders every guide to a separate local HTML document.
The saved recording preserves publisher responses even if pages later change.

```r
path <- normalizePath("local-results/recorded.rds", mustWork = TRUE)
recorded <- readRDS(path)$individual
names(recorded)
cat(recorded$pages$text[1], "\n")
for (guide in list.files("vignettes", pattern = "[.]Rmd$", full.names = TRUE)) {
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
| Retrieve one approved draw | `fetch_articles(reader$reader_draw)` | One request per distinct URL |
| Retrieve a group preview | `fetch_sample(group$reader_draw, workers = 2)` | One request per distinct URL |
| Run one persona end to end | `collect_news(day, diet, 5, fetch = TRUE)` | Metadata and five selected pages |
| Run a sample end to end | `collect_sample(day, diets, counts, fetch = TRUE, workers = 2)` | Shared metadata and distinct selected pages |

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
estimate_fetch(batch$reader_draw, seconds_per_page = rate, workers = 2L)

# Match every draw to its actual completion time, including setup.
clock <- attr(batch$pages, "timing")
index <- match(batch$reader_draw$url, clock$pages$url)
tapply(clock$pages$ready_seconds[index], batch$reader_draw$reader, max)
clock$elapsed_seconds
```

Pass `timing = TRUE` to a retrieval call to record your own timings.
The [sample guide](vignettes/sample-steps.md) shows the comparison in R.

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
| Output | `reader_draw` and `pages` linked by URL | Same two tables, with shared URLs stored once |
| Failure | Keep the row and record the error | Share the same error across affected readers |

Set `workers` to limit parallel R processes. A publisher's queue runs
sequentially. With two sources, at most two workers are useful. Sampling
finishes before workers start. Results are shared within a run only.
Save the returned object to preserve fetched text.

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

### How weights change the first draw

Each URL starts with weight 1. Multiply its URL score by its publisher
multiplier, then divide by the sum of remaining weights. Repeat after
removing each selected URL.

| Publisher | Eligible URLs | Equal weights | CNN multiplier of 2 |
|---|---:|---:|---:|
| Fox News | 105 | 105 / 207 = 50.7% | 105 / 309 = 34.0% |
| CNN | 102 | 102 / 207 = 49.3% | 204 / 309 = 66.0% |

```r
# Every CNN URL gets double weight. Neither outlet has a guaranteed share.
set.seed(26)
sample_articles(snapshot, diet, 5, publisher_weights = c(foxnews.com = 1, cnn.com = 2))
```

Use `popularity_weights` for externally supplied scores named by exact
URL. Each supplied vector must cover every eligible key. Zero excludes
a candidate. Missing, negative or nonfinite scores and pools with fewer
than `k` positive candidates cause an error.

## Reading the results

**Changed in 0.2.0.** `collect_news()` and `fetch_articles()` now return
the same list as their sample counterparts. Use `result$reader_draw`
for one row per draw and `result$pages` for one row per distinct URL.
The default reader ID for a single persona is `individual`. For sample results, replace `result$assignments` with `result$reader_draw`. Older code
that read `result$text` should use `result$pages$text`.

```r
# This works with either news_example$individual or news_example$sample.
result <- news_example$individual
index <- match(result$reader_draw$url, result$pages$url)
articles <- cbind(result$reader_draw, result$pages[index, c("error", "text")])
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

## Regenerate the package artifacts

Run from the checkout root. The [MIT license](LICENSE.md) accompanies
the package license metadata in `LICENSE`. The R source contains the
documentation for every function.

### Offline vignette data

The [refresh script](data-raw/news_example.R) builds
`data/news_example.rda` from the 96 GDELT archives and measures the
five individual and eleven distinct sample pages. To refresh deliberately,
run `Rscript data-raw/news_example.R` after installation. Set
`GDELT_CACHE` to reuse existing ZIPs. Publisher responses can change.
Rendering the offline guides never runs this script.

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
five Markdown files and the chart. The default uses the bundled snapshot
and recorded responses. No network access is needed to render.

```r
# Each guide runs top to bottom in its own environment.
for (guide in list.files("vignettes", pattern = "[.]Rmd$", full.names = TRUE)) {
  rmarkdown::render(guide, "github_document", envir = new.env())
}
```

For just one guide, run
`rmarkdown::render("vignettes/individual-one-call.Rmd", "github_document")`.
To repeat the live collection, add `params = list(live = TRUE)` to that
call. This downloads missing metadata and requests selected publisher
pages. Live results can change. Render again offline before committing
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

If R already uses a Python environment, it must contain Trafilatura 2.4.0.
To let reticulate manage it, restart R and run
`Sys.setenv(RETICULATE_PYTHON = "managed")` before using Python.

```r
# Use one saved selection to try the default extractor.
selected <- news_example$individual$reader_draw[1, ]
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
