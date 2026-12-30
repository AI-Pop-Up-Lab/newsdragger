# NewsDragger <img src="man/figures/logo.png" align="right" width="180" alt="NewsDragger logo, a robot pulling a trolley full of newspapers">

Model a day of possible news exposure in R. Give each reader a list of
publishers and a daily article count. The package samples URLs from
GDELT metadata **before** it requests any article text.

<br clear="right">

## Suggested citation

In R, use `citation("newsdragger")` to cite the installed version.

**APA**

Cerina, R., & Jonaitis, D. (2026). *NewsDragger* (Version 0.4.2) [Computer software]. [GitHub](https://github.com/AI-Pop-Up-Lab/newsdragger)

**BibTeX**

```bibtex
@Manual{cerina_jonaitis_2026_newsdragger,
  title   = {{NewsDragger}},
  author  = {Roberto Cerina and Danielius Jonaitis},
  year    = {2026},
  note    = {R package version 0.4.2},
  url     = {https://github.com/AI-Pop-Up-Lab/newsdragger}
}
```

## Install from GitHub

[Release 0.4.2](https://github.com/AI-Pop-Up-Lab/newsdragger/releases/tag/v0.4.2) includes all three rendered guides and a full-day offline example.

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

All three guides can use this file. The following prints the first full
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
are recalculated after every draw. Version 0.4.0 accepts article scores
only. Remove any former publisher argument from older calls.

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

**Changed in 0.3.0.** The table called `reader_draw` in 0.2.0 is now
`selections` in both workflows. Use `result$selections` for one row per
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
three Markdown files. The default uses the bundled snapshot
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

If R already uses a Python environment, it must contain Trafilatura 2.4.0.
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
