A sample of readers, step by step
================

To regenerate this page from the repository root with newsdragger,
knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-steps.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to download missing archives and request selected pages.

## 1. Share one day of metadata

Three readers share the US location filter on 26 August 2026 UTC. The
bundled inventory covers all 96 slots and both sources they follow.

``` r
library(newsdragger)
day <- "2026-08-26"
inventory <- readRDS(system.file("extdata", "us-day.rds", package = "newsdragger"))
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
```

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

## 4. Retrieve shared text and inspect one reader

``` r
if (params$live) {
  # Run only after reviewing the queue. One worker handles each publisher.
  out <- fetch_sample(assigned, workers = 2L)
  # Match by URL to keep B's original draw order, including failed pages.
  b <- subset(out$assignments, reader == "B")
  positions <- match(b$url, out$pages$url)
  b$text <- out$pages$text[positions]
  b$error <- out$pages$error[positions]
  data.frame(b[c("reader", "draw")], characters = nchar(b$text), error = b$error)
}
```

The two workers can contact different publishers concurrently. A failed
shared page produces one error available to every affected reader.
Saving the two tables separately avoids storing the same text
repeatedly.
