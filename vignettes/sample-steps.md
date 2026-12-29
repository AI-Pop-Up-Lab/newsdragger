Multi-persona example, step by step
================

Build a day of news for three readers who follow different combinations
of Fox News and CNN. **Multi-persona** means each reader draws from a
fresh pool. **Step by step** means we separate building the inventory,
assigning articles and retrieving shared pages so you can inspect each
decision.

We’ll follow one article from two readers’ assignments to a single
retrieval result, then reconstruct reader B’s four draws in order.

This guide uses the bundled day of news and runs offline by default. See
[Package example
data](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/vignettes/package-example-data.md)
for a tour of `news_example` and the recorded measurements.

## Run the workflow

We’ll check the shared inventory, assign URLs independently to each
reader and count the distinct pages to retrieve. Then we’ll use the page
table to look up all four of reader B’s results.

We pool distinct URLs across all 96 archives for the UTC day. Each
reader draws uniformly without replacement from their eligible URLs by
default. The `archive_id` records the first matching archive for each
URL.

### 1. Share one day of metadata

Three readers share the US location filter on 26 August 2026 UTC. The
bundled inventory covers all 96 archives and both sources they follow.

``` r
library(newsdragger)
day <- "2026-08-26"
inventory <- news_example$inventory
# Check that the timestamps match this exact day in archive order.
expected <- substr(basename(archive_urls(day)), 1, 14)
stopifnot(identical(inventory$coverage$archive_id, expected))
publishers(inventory)
```

    ##     publisher count
    ## 1 foxnews.com   105
    ## 2     cnn.com   102

For a new date or different sources, replace the snapshot with a single
live inventory before sampling. Run separate groups for different
countries.

``` r
if (params$live) {
  # Download GDELT metadata once for the group.
  inventory <- build_inventory(day, "US", cache = "~/gdelt-cache")
}
c(archives = nrow(inventory$coverage), matching_rows = sum(inventory$coverage$matches))
```

    ##      archives matching_rows
    ##            96         56370

### 2. Supply diets and counts by reader ID

Check the requested count against the number of eligible URLs for each
reader. Sampling without replacement requires at least that many URLs.

``` r
# A follows both sources. B and C each follow one.
diets <- list(A = c("foxnews.com", "cnn.com"), B = "foxnews.com", C = "cnn.com")
k <- c(A = 5, B = 4, C = 3)
# Inspect the number of eligible URLs before drawing.
available <- vapply(diets, function(diet) nrow(candidates(inventory, diet)), integer(1))
data.frame(available, requested = k)
```

    ##   available requested
    ## A       207         5
    ## B       105         4
    ## C       102         3

### 3. Draw independently and measure overlap

Use `assign_articles()` to generate one row per draw. Count assignments
by reader and publisher, then find URLs selected by more than one
reader.

``` r
# Set one seed for the entire group. Keep the reader order stable.
set.seed(7)
assigned <- assign_articles(inventory, diets, k)
table(assigned$reader, assigned$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##   A       2           3
    ##   B       0           4
    ##   C       3           0

``` r
# Count repeated URLs across readers without dropping any assignments.
uses <- table(assigned$url)
c(assignments = nrow(assigned), pages = length(uses))
```

    ## assignments       pages
    ##          12          11

``` r
shared <- names(uses[uses > 1])
assigned[assigned$url %in% shared, c("reader", "draw", "publisher")]
```

    ##   reader draw   publisher
    ## 1      A    1 foxnews.com
    ## 8      B    3 foxnews.com

``` r
shared
```

    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"

Seed 7 illustrates overlap. A’s first draw and B’s third draw have the
same URL. We retain all 12 assignments and queue 11 pages.

#### Inspect all 12 assignments

Each row records one reader’s draw. The `draw` counter restarts for each
reader. We number distinct URLs in order of first appearance for this
display. The links use the full addresses stored in `url`.

``` r
view <- assigned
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

#### Estimate page retrieval time

Two seconds per page is an illustrative assumption. Replace it with
elapsed seconds divided by pages attempted in a comparable serial run.
The estimate excludes archive processing and worker startup.

``` r
# Estimate from the existing draw without making any new requests.
estimate_fetch(assigned, seconds_per_page = 2, workers = 2L)
```

    ##   reader pages solo_seconds ready_seconds
    ## 1      A     5           10             6
    ## 2      B     4            8            12
    ## 3      C     3            6            10

The last page for A finishes at an estimated 6 seconds, B at 12 and C at
10. The batch returns together at roughly 12 seconds. The queues share
work, so adding reader times would overstate elapsed time.

### 4. Inspect the shared pages

The package includes the measured outcome of each of the 11 requests.
The offline example checks that the new draw matches the saved
assignments. Live mode measures the pages again and also returns their
text.

``` r
if (params$live) {
  out <- fetch_sample(assigned, workers = 2L)
  out$pages$characters <- nchar(out$pages$text)
} else {
  out <- news_example$sample
  stopifnot(identical(assigned$url, out$assignments$url))
}
c(assignments = nrow(out$assignments), pages = nrow(out$pages),
  extracted = sum(!is.na(out$pages$characters)), failures = sum(!is.na(out$pages$error)))
```

    ## assignments       pages   extracted    failures
    ##          12          11          11           0

#### Inspect the returned list and all 11 page results

`out$assignments` preserves draw order. `out$pages` has one row per
distinct URL. The offline data stores measured lengths and errors. A
live fetch also returns `text`, from which we calculated `characters`.
The structure below shows every field and its type without printing
entire article bodies.

``` r
str(out, vec.len = 1, nchar.max = 65)
```

    ## List of 2
    ##  $ assignments:'data.frame': 12 obs. of  5 variables:
    ##   ..$ reader    : chr [1:12] "A" ...
    ##   ..$ draw      : int [1:12] 1 2 ...
    ##   ..$ archive_id: chr [1:12] "20260826233000" ...
    ##   ..$ publisher : chr [1:12] "foxnews.com" ...
    ##   ..$ url       : chr [1:12] "https://www.foxnews.com/opinion/why-dolly-parton"| __truncated__ ...
    ##  $ pages      :'data.frame': 11 obs. of  3 variables:
    ##   ..$ url       : chr [1:11] "https://www.foxnews.com/opinion/why-dolly-parton"| __truncated__ ...
    ##   ..$ error     : chr [1:11] NA ...
    ##   ..$ characters: int [1:11] 7088 1275 ...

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

The recorded result for page 1 contains 7,088 characters and serves two
assignments. An `NA` error means no extraction error was recorded. A
failed page keeps its URL and error message with a missing character
count.

### 5. Match shared results back to reader B

Select B’s assignments and use each URL to find its page. The resulting
four rows should follow B’s original draw order.

``` r
# Matching by URL preserves draw order even if some pages fail.
b <- subset(out$assignments, reader == "B")
positions <- match(b$url, out$pages$url)
knitr::kable(data.frame(draw = b$draw, page = positions,
                        characters = out$pages$characters[positions],
                        error = out$pages$error[positions]))
```

| draw | page | characters | error |
|-----:|-----:|-----------:|:------|
|    1 |    6 |       4937 | NA    |
|    2 |    7 |      12202 | NA    |
|    3 |    1 |       7088 | NA    |
|    4 |    8 |       9286 | NA    |

B’s third draw reuses A’s first page. All 11 URLs returned paragraphs in
the recorded run. A failed request would keep its assignment and record
an error instead of a character count.

## Reproduce this guide

To regenerate this page from the repository root with newsdragger 0.1.2
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-steps.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to download missing archives and request selected pages.
