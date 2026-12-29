A sample of readers in one call
================

To regenerate this page from the repository root with newsdragger 0.1.1
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-one-call.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to request the 11 selected pages using the packaged
inventory.

## Preview a day for three readers

The snapshot contains every eligible URL for these diets across the full
UTC day. The preview returns assignments and leaves the page table
empty.

``` r
library(newsdragger)
# Use the same ID in the list of diets and the vector of daily counts.
diets <- list(A = c("foxnews.com", "cnn.com"), B = "foxnews.com", C = "cnn.com")
k <- c(A = 5, B = 4, C = 3)
snapshot <- news_example$inventory
c(slots = nrow(snapshot$coverage), eligible = nrow(snapshot$articles))
```

    ##    slots eligible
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

``` r
# Show the first assignment for each reader, in input order.
first <- subset(preview$assignments, draw == 1)
knitr::kable(first[c("reader", "draw", "slot", "publisher")], row.names = FALSE)
```

| reader | draw | slot           | publisher   |
|:-------|-----:|:---------------|:------------|
| A      |    1 | 20260826233000 | foxnews.com |
| B      |    1 | 20260826201500 | foxnews.com |
| C      |    1 | 20260826120000 | cnn.com     |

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

## Inspect the shared pages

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
  out <- news_example$sample
  stopifnot(identical(preview$assignments$url, out$assignments$url))
}
c(assignments = nrow(out$assignments), pages = nrow(out$pages),
  extracted = sum(!is.na(out$pages$characters)), failures = sum(!is.na(out$pages$error)))
```

    ## assignments       pages   extracted    failures
    ##          12          11          11           0

## Save and reopen the two tables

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
