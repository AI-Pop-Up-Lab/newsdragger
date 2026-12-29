Multi-persona example
================

What changes when several readers follow the same outlets? In this
**multi-persona** example, three readers share one day of news but each
has a separate diet and daily target. We pass all three to
`collect_sample()` in one call.

We’ll inspect the 12 assignments, trace them to 11 distinct pages and
see why two readers can share a page without losing either assignment.

This guide uses the bundled day of news and runs offline by default. See
[Package example
data](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/vignettes/package-example-data.md)
for a tour of `news_example` and the recorded measurements.

## Run the workflow

We’ll give `collect_sample()` two inputs keyed by reader ID. The list
`diets` sets the allowed sources and the vector `k` sets the daily
counts. We’ll check the returned assignments before examining shared
pages.

We pool distinct URLs across all 96 archives for the UTC day. Each
reader draws uniformly without replacement from their eligible URLs by
default. The `archive_id` records the first matching archive for each
URL.

### Preview a day for three readers

The snapshot contains every eligible URL for these diets across the full
UTC day. The preview returns assignments and leaves the page table
empty.

``` r
library(newsdragger)
# An optional local RDS holds the original responses, including text.
stopifnot(!(params$live && nzchar(params$recording)))
saved_run <- if (nzchar(params$recording)) readRDS(params$recording) else news_example
# Use the same ID in the list of diets and the vector of daily counts.
diets <- list(A = c("foxnews.com", "cnn.com"), B = "foxnews.com", C = "cnn.com")
k <- c(A = 5, B = 4, C = 3)
snapshot <- news_example$inventory
c(archives = nrow(snapshot$coverage), eligible = nrow(snapshot$articles))
```

    ## archives eligible
    ##       96      207

``` r
set.seed(7)
preview <- collect_sample("2026-08-26", diets, k, inventory = snapshot)
# Count assignments separately from the number of pages to request.
table(preview$assignments$reader)
```

    ##
    ## A B C
    ## 5 4 3

``` r
length(unique(preview$assignments$url))
```

    ## [1] 11

``` r
is.null(preview$pages)
```

    ## [1] TRUE

### What does the preview contain?

`collect_sample()` returns a list. With retrieval disabled, the first
element contains all assignments and the second is `NULL`. Inspect the
list before comparing the publisher mix across readers.

``` r
str(preview, vec.len = 1, nchar.max = 65)
```

    ## List of 2
    ##  $ assignments:'data.frame': 12 obs. of  5 variables:
    ##   ..$ reader    : chr [1:12] "A" ...
    ##   ..$ draw      : int [1:12] 1 2 ...
    ##   ..$ archive_id: chr [1:12] "20260826233000" ...
    ##   ..$ publisher : chr [1:12] "foxnews.com" ...
    ##   ..$ url       : chr [1:12] "https://www.foxnews.com/opinion/why-dolly-parton"| __truncated__ ...
    ##  $ pages      : NULL

### What did each reader draw?

``` r
# A cross-tabulation shows which publishers supplied the requested draws.
table(preview$assignments$reader, preview$assignments$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##   A       2           3
    ##   B       0           4
    ##   C       3           0

### Inspect all 12 assignments

Each row records one reader’s draw. The `draw` counter restarts for each
reader. We number distinct URLs in order of first appearance for this
display. The links use the full addresses stored in `url`.

``` r
view <- preview$assignments
dim(view)
```

    ## [1] 12  5

``` r
vapply(view, typeof, character(1))
```

    ##      reader        draw  archive_id   publisher         url
    ## "character"   "integer" "character" "character" "character"

``` r
# Use the same page number wherever the same address appears.
addresses <- unique(view$url)
page_number <- match(view$url, addresses)
view$url <- sprintf("[Page %d](%s)", page_number, view$url)
knitr::kable(view, row.names = FALSE, escape = FALSE)
```

| reader | draw | archive_id     | publisher   | url                                                                                                                                                |
|:-------|-----:|:---------------|:------------|:---------------------------------------------------------------------------------------------------------------------------------------------------|
| A      |    1 | 20260826233000 | foxnews.com | [Page 1](https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing)                                     |
| A      |    2 | 20260826120000 | foxnews.com | [Page 2](https://radio.foxnews.com/2026/08/26/is-foreign-cash-influencing-influencers/)                                                            |
| A      |    3 | 20260826024500 | cnn.com     | [Page 3](https://edition.cnn.com/2026/08/25/science/spacex-launch-site-louisiana)                                                                  |
| A      |    4 | 20260826014500 | foxnews.com | [Page 4](https://www.foxnews.com/politics/democratic-newcomer-scores-runoff-upset-oklahoma-vows-impeach-trump-elected)                             |
| A      |    5 | 20260826100000 | cnn.com     | [Page 5](https://www.cnn.com/2026/08/26/middleeast/former-israeli-hostage-evyatar-david-hamas-captivity-intl)                                      |
| B      |    1 | 20260826201500 | foxnews.com | [Page 6](https://www.foxnews.com/us/illegal-immigrant-charged-abusing-kids-setting-fire-house-mental-health-defense)                               |
| B      |    2 | 20260826114500 | foxnews.com | [Page 7](https://www.foxnews.com/entertainment/dolly-parton-life-own-words-smoky-mountains-poverty-country-music-immortality)                      |
| B      |    3 | 20260826233000 | foxnews.com | [Page 1](https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing)                                     |
| B      |    4 | 20260826043000 | foxnews.com | [Page 8](https://www.foxnews.com/outkick-analysis/newly-released-texts-confirm-anthony-fauci-other-experts-always-knew-mask-mandates-wouldnt-work) |
| C      |    1 | 20260826120000 | cnn.com     | [Page 9](https://edition.cnn.com/science/ganges-shark-indonesia-spc-c2e)                                                                           |
| C      |    2 | 20260826054500 | cnn.com     | [Page 10](https://us.cnn.com/2026/08/26/business/iran-sanctions-treasury-economic-outcast)                                                         |
| C      |    3 | 20260826054500 | cnn.com     | [Page 11](https://www.cnn.com/2026/08/25/politics/south-carolina-georgia-oklahoma-takeaways)                                                       |

Page 1 appears twice, once for A and once for B. Even when two rows
share an archive ID and publisher, only an exact URL match identifies a
shared page.

The readers receive 12 assignments. Two readers share a URL, so this
example needs 11 page requests. The amount saved varies with overlap.

### Estimate page retrieval time

Two seconds per page is an illustrative assumption. Replace it with
elapsed seconds divided by pages attempted in a comparable serial run.
The estimate excludes archive processing and worker startup.

``` r
# Estimate from the existing draw without making any new requests.
estimate_fetch(preview$assignments, seconds_per_page = 2, workers = 2L)
```

    ##   reader pages solo_seconds ready_seconds
    ## 1      A     5           10             6
    ## 2      B     4            8            12
    ## 3      C     3            6            10

The last page for A finishes at an estimated 6 seconds, B at 12 and C at
10. The batch returns together at roughly 12 seconds. The queues share
work, so adding reader times would overstate elapsed time.

### Inspect the shared pages

The package includes the measured outcome of each of the 11 requests.
The offline example checks that the new draw matches the saved
assignments. Live mode measures the pages again and also returns their
text.

``` r
if (params$live) {
  set.seed(7)
  out <- collect_sample("2026-08-26", diets, k, inventory = snapshot,
                        fetch = TRUE, workers = 2L)
  out$pages$characters <- nchar(out$pages$text)
} else {
  out <- saved_run$sample
  stopifnot(identical(preview$assignments$url, out$assignments$url))
}
c(assignments = nrow(out$assignments), pages = nrow(out$pages),
  extracted = sum(!is.na(out$pages$characters)), failures = sum(!is.na(out$pages$error)))
```

    ## assignments       pages   extracted    failures
    ##          12          11          11           0

### Inspect the returned list and all 11 page results

`out$assignments` preserves draw order. `out$pages` has one row per
distinct URL. The offline data stores measured lengths and errors. A
live fetch or full recording also includes `text`. The structure below
shows field types. The complete page records follow the table.

``` r
str(out, vec.len = 0, nchar.max = 65)
```

    ## List of 2
    ##  $ assignments:'data.frame': 12 obs. of  5 variables:
    ##   ..$ reader    : chr [1:12]  ...
    ##   ..$ draw      : int [1:12] NULL ...
    ##   ..$ archive_id: chr [1:12]  ...
    ##   ..$ publisher : chr [1:12]  ...
    ##   ..$ url       : chr [1:12]  ...
    ##  $ pages      :'data.frame': 11 obs. of  3 variables:
    ##   ..$ url       : chr [1:11]  ...
    ##   ..$ error     : chr [1:11]  ...
    ##   ..$ characters: int [1:11] NULL ...

``` r
# Check that we can resolve every draw and that no URL was fetched twice.
positions <- match(out$assignments$url, out$pages$url)
stopifnot(!anyNA(positions), !anyDuplicated(out$pages$url))
# Add usage counts for display without changing the saved results.
pages <- out$pages[c("url", "characters", "error")]
pages$assignments <- tabulate(positions, nbins = nrow(pages))
pages$url <- sprintf("[Page %d](%s)", match(pages$url, addresses), pages$url)
knitr::kable(pages, row.names = FALSE, escape = FALSE)
```

| url                                                                                                                                                | characters | error | assignments |
|:---------------------------------------------------------------------------------------------------------------------------------------------------|-----------:|:------|------------:|
| [Page 1](https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing)                                     |       7088 | NA    |           2 |
| [Page 2](https://radio.foxnews.com/2026/08/26/is-foreign-cash-influencing-influencers/)                                                            |       1275 | NA    |           1 |
| [Page 3](https://edition.cnn.com/2026/08/25/science/spacex-launch-site-louisiana)                                                                  |       5325 | NA    |           1 |
| [Page 4](https://www.foxnews.com/politics/democratic-newcomer-scores-runoff-upset-oklahoma-vows-impeach-trump-elected)                             |       4076 | NA    |           1 |
| [Page 5](https://www.cnn.com/2026/08/26/middleeast/former-israeli-hostage-evyatar-david-hamas-captivity-intl)                                      |       5811 | NA    |           1 |
| [Page 6](https://www.foxnews.com/us/illegal-immigrant-charged-abusing-kids-setting-fire-house-mental-health-defense)                               |       4937 | NA    |           1 |
| [Page 7](https://www.foxnews.com/entertainment/dolly-parton-life-own-words-smoky-mountains-poverty-country-music-immortality)                      |      12202 | NA    |           1 |
| [Page 8](https://www.foxnews.com/outkick-analysis/newly-released-texts-confirm-anthony-fauci-other-experts-always-knew-mask-mandates-wouldnt-work) |       9286 | NA    |           1 |
| [Page 9](https://edition.cnn.com/science/ganges-shark-indonesia-spc-c2e)                                                                           |       7911 | NA    |           1 |
| [Page 10](https://us.cnn.com/2026/08/26/business/iran-sanctions-treasury-economic-outcast)                                                         |       5519 | NA    |           1 |
| [Page 11](https://www.cnn.com/2026/08/25/politics/south-carolina-georgia-oklahoma-takeaways)                                                       |       7666 | NA    |           1 |

### Read every field from the retrieval

Each block prints the actual field names and values for one URL.
`characters` counts the complete extraction. The bundled measurements
omit `text`. A full local recording or live run prints every paragraph
in `text`, including any boilerplate. An unsuccessful request retains
its error and missing text.

<style>pre, pre code {white-space: pre-wrap; overflow-wrap: anywhere;}</style>

``` r
# Each shared URL occurs once. The assignment table above identifies its readers.
recorded <- out$pages
# Print values directly to avoid console truncation of long strings.
for (i in seq_len(nrow(recorded))) {
  cat("\nRecord ", i, "\n", sep = "")
  for (field in names(recorded)) {
    cat(field, " = ", recorded[[field]][i], "\n", sep = "")
  }
}
```

    ##
    ## Record 1
    ## url = https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing
    ## error = NA
    ## characters = 7088
    ##
    ## Record 2
    ## url = https://radio.foxnews.com/2026/08/26/is-foreign-cash-influencing-influencers/
    ## error = NA
    ## characters = 1275
    ##
    ## Record 3
    ## url = https://edition.cnn.com/2026/08/25/science/spacex-launch-site-louisiana
    ## error = NA
    ## characters = 5325
    ##
    ## Record 4
    ## url = https://www.foxnews.com/politics/democratic-newcomer-scores-runoff-upset-oklahoma-vows-impeach-trump-elected
    ## error = NA
    ## characters = 4076
    ##
    ## Record 5
    ## url = https://www.cnn.com/2026/08/26/middleeast/former-israeli-hostage-evyatar-david-hamas-captivity-intl
    ## error = NA
    ## characters = 5811
    ##
    ## Record 6
    ## url = https://www.foxnews.com/us/illegal-immigrant-charged-abusing-kids-setting-fire-house-mental-health-defense
    ## error = NA
    ## characters = 4937
    ##
    ## Record 7
    ## url = https://www.foxnews.com/entertainment/dolly-parton-life-own-words-smoky-mountains-poverty-country-music-immortality
    ## error = NA
    ## characters = 12202
    ##
    ## Record 8
    ## url = https://www.foxnews.com/outkick-analysis/newly-released-texts-confirm-anthony-fauci-other-experts-always-knew-mask-mandates-wouldnt-work
    ## error = NA
    ## characters = 9286
    ##
    ## Record 9
    ## url = https://edition.cnn.com/science/ganges-shark-indonesia-spc-c2e
    ## error = NA
    ## characters = 7911
    ##
    ## Record 10
    ## url = https://us.cnn.com/2026/08/26/business/iran-sanctions-treasury-economic-outcast
    ## error = NA
    ## characters = 5519
    ##
    ## Record 11
    ## url = https://www.cnn.com/2026/08/25/politics/south-carolina-georgia-oklahoma-takeaways
    ## error = NA
    ## characters = 7666

The recorded result for page 1 contains 7,088 characters and serves two
assignments. An `NA` error means no extraction error was recorded. A
failed page keeps its URL and error message with a missing character
count.

### Save and reopen the two tables

Save the complete list and read it back to verify that both tables
survive the round trip, including the order of the assignments.

``` r
# A temporary file keeps repeated renders from overwriting research data.
path <- tempfile(fileext = ".rds")
saveRDS(out, path)
saved <- readRDS(path)
names(saved)
```

    ## [1] "assignments" "pages"

``` r
identical(saved, out)
```

    ## [1] TRUE

``` r
# Inspect the first two measured page lengths after reopening.
knitr::kable(saved$pages[1:2, c("characters", "error")], row.names = FALSE)
```

| characters | error |
|-----------:|:------|
|       7088 | NA    |
|       1275 | NA    |

If you already approved a preview, use
`fetch_sample(preview$assignments, workers = 2L)` to keep those exact
draws. The default of one worker avoids process startup for small jobs.
Two workers can help here because two publishers are represented. Higher
settings cannot add parallelism for this diet.

## Reproduce this guide

For all extracted paragraphs, follow the [local recording
instructions](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text).
Pass the absolute file path as `params = list(recording = path)` to
render the same responses without new publisher requests.

To regenerate this page from the repository root with newsdragger 0.1.2
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-one-call.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to request the 11 selected pages using the packaged
inventory.
