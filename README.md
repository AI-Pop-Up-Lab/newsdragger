# NewsDragger <img src="man/figures/logo.png" align="right" width="180" alt="NewsDragger logo, a robot pulling a trolley full of newspapers">

Model a day of possible news exposure in R. Give each reader a list of
publishers and a daily article count. The package samples URLs from
GDELT metadata **before** it requests any article text.

<br clear="right">

## Suggested citation

In R, use `citation("newsdragger")` to cite the installed version.

**APA**

Cerina, R., & Jonaitis, D. (2026). *NewsDragger* (Version 0.1.6) [Computer software]. [GitHub](https://github.com/AI-Pop-Up-Lab/newsdragger)

**BibTeX**

```bibtex
@Manual{cerina_jonaitis_2026_newsdragger,
  title   = {{NewsDragger}},
  author  = {Roberto Cerina and Danielius Jonaitis},
  year    = {2026},
  note    = {R package version 0.1.6},
  url     = {https://github.com/AI-Pop-Up-Lab/newsdragger}
}
```

## Install from GitHub

[Release 0.1.6](https://github.com/AI-Pop-Up-Lab/newsdragger/releases/tag/v0.1.6) includes all five rendered guides and a full-day offline example.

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
inspect the bundled inventory, reader assignments and retrieval results.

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
  I -->|No · default| J["Return 5 metadata rows"]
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
two outlets, the individual draw, the three-reader assignments and real
retrieval measurements. The first paragraph from each real extraction is included as
`first_paragraph`. Live results contain the complete `text`.

```r
library(newsdragger)
news_example$totals
news_example$individual[c("publisher", "characters", "error")]
news_example$sample$pages[c("characters", "error")]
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
reader[c("archive_id", "publisher", "url")]

# Each reader has a separate pool. Match daily counts to diets by ID.
diets <- list(A = diet, B = "foxnews.com", C = "cnn.com")
counts <- c(A = 5, B = 4, C = 3)
set.seed(7)
group <- collect_sample(day, diets, counts, inventory = snapshot)
table(group$assignments$reader, group$assignments$publisher)
length(unique(group$assignments$url))  # 11 pages for 12 assignments
```

## Try one live page

This uses the first recorded draw and makes one publisher request.
No GDELT downloads or API keys are needed.

```r
one <- fetch_articles(news_example$individual[1, c("archive_id", "publisher", "url")])
one$error
cat(one$text, "\n")
```

## How NewsDragger extracts text

`fetch_articles()` reads HTML with R’s `xml2::read_html()`, backed by
libxml2. `article_text()` selects `//article//p` and falls back to `//p`
when there are no paragraphs inside article elements. It trims whitespace,
drops empty paragraphs and joins the rest with blank lines. It does not
execute JavaScript. Captions and other page material can appear in the text.

## Read the complete extracted text

The public example stores the URLs, extraction errors and measured
character counts. To read full articles locally, run the following from
the repository root. This fetches the five individual pages and eleven
distinct shared pages once, using the original selections. No GDELT
download is needed. Skip this block if you already have the recording.

```r
library(newsdragger)
recording <- news_example
# Keep the original URL and draw order. Refresh both lengths and errors.
recording$individual <- fetch_articles(
  recording$individual[c("archive_id", "publisher", "url")]
)
recording$individual$characters <- nchar(recording$individual$text)
recording$sample <- fetch_sample(recording$sample$assignments)
recording$sample$pages$characters <- nchar(recording$sample$pages$text)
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
cat(recorded$text[1], "\n")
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
| Retrieve one approved draw | `fetch_articles(reader)` | One request per row |
| Retrieve a group preview | `fetch_sample(group$assignments, workers = 2)` | One request per distinct URL |
| Run one persona end to end | `collect_news(day, diet, 5, fetch = TRUE)` | Metadata and five selected pages |
| Run a sample end to end | `collect_sample(day, diets, counts, fetch = TRUE, workers = 2)` | Shared metadata and distinct selected pages |

The example day used about 501 MiB of compressed metadata. By default
ZIPs live in the R session's temporary directory. Set `cache` to a
persistent folder to reuse them. A missing download stops the run.
Rerun with the same cache to resume. Remove a damaged ZIP before retrying.
To skip parsing as well, save the inventory with `saveRDS()` and supply
it through `inventory` on a later call.

## How long will each reader wait?

```r
# Use a measured average from a comparable serial run when available.
# These examples assume two seconds per page and make no web requests.
estimate_fetch(reader, seconds_per_page = 2)
estimate_fetch(group$assignments, seconds_per_page = 2, workers = 2)
```

| Reader | Pages | Alone, serial | Last page ready in the group |
|---|---:|---:|---:|
| A | 5 | 10 s | 6 s |
| B | 4 | 8 s | 12 s |
| C | 3 | 6 s | 10 s |

With two workers the example batch takes an estimated **12 seconds**
versus **22 seconds** for the 11 unique pages in sequence. B waits
behind earlier Fox News requests. The batch returns once everyone is
ready. These estimates assume equal page times and exclude metadata,
worker startup and saving. To calibrate, time an approved serial draw
with `system.time(result <- fetch_articles(reader))[["elapsed"]] / nrow(reader)`.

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
  A --> T["12 assignments"]
  B --> T
  C --> T
  T --> U["11 unique URLs"]
  U --> F["Fox News queue"]
  U --> N["CNN queue"]
  F --> P["Shared page table"]
  N --> P
```

**Figure 2.** A and B share one article in the offline example. Both
assignments survive. A URL links each assignment to its text or error.

| Decision | One persona | Sample of readers |
|---|---|---|
| Sampling | One pool | Index sources once, then draw from a fresh pool per reader |
| Retrieval | Serial | Serial by default, optionally parallel across publishers |
| Output | One row per draw | `assignments` and `pages` linked by URL |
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
| Text | Prefer paragraphs inside article elements, otherwise use page paragraphs | Scripts do not run. Boilerplate, paywalls and non-news pages can appear. Inspect the results. |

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

| Column | Meaning |
|---|---|
| `archive_id` | First matching UTC archive timestamp, YYYYMMDDhhmmss |
| `publisher`, `url` | Reported source and original page address |
| `reader`, `draw` | Reader ID and position in that reader's sample |
| `text`, `error` | Extracted paragraphs or a failure message, with the other field missing |

When `fetch = FALSE`, individual results omit text and error, and the
sample's `pages` is NULL. Failed pages are never replaced with new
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
and recorded fetch measurements. No network access is needed to render.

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
