A sample of readers, step by step
================

To regenerate this page from the repository root with newsdragger 0.1.1
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-steps.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to download missing archives and request selected pages.

## 1. Share one day of metadata

Three readers share the US location filter on 26 August 2026 UTC. The
bundled inventory covers all 96 slots and both sources they follow.

``` r
library(newsdragger)
day <- "2026-08-26"
inventory <- news_example$inventory
# Check that the timestamps match this exact day in archive order.
expected <- substr(basename(archive_urls(day)), 1, 14)
stopifnot(identical(inventory$coverage$slot, expected))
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
c(slots = nrow(inventory$coverage), matching_rows = sum(inventory$coverage$matches))
```

    ##         slots matching_rows
    ##            96         56370

## 2. Supply diets and counts by reader ID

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

## 3. Draw independently and measure overlap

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

### Estimate page retrieval time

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

## 4. Inspect the shared pages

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

## 5. Match shared results back to reader B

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
