A sample of readers in one call
================

To regenerate this page from the repository root with newsdragger,
knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-one-call.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to download missing archives and request selected pages.

## Preview a day for three readers

The snapshot contains every eligible URL for these diets across the full
UTC day. The example runs offline and leaves the page table empty.

``` r
library(newsdragger)
# Use the same ID in the list of diets and the vector of daily counts.
diets <- list(A = c("foxnews.com", "cnn.com"), B = "foxnews.com", C = "cnn.com")
k <- c(A = 5, B = 4, C = 3)
snapshot <- readRDS(system.file("extdata", "us-day.rds", package = "newsdragger"))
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

| Reader | Media diet       | Draws |
|--------|------------------|------:|
| A      | Fox News and CNN |     5 |
| B      | Fox News         |     4 |
| C      | CNN              |     3 |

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

## Run the full workflow online

``` r
if (params$live) {
  # Reuse one daily inventory and request each selected URL once.
  set.seed(7)
  out <- collect_sample(
    day = "2026-08-26", diets = diets, k = k, country = "US",
    cache = "~/gdelt-cache", fetch = TRUE, workers = 2L
  )
  # Save both tables to a new file without overwriting an earlier run.
  saveRDS(out, tempfile(fileext = ".rds"))
  table(is.na(out$pages$error))
}
```

If you already approved a preview, use
`fetch_sample(preview$assignments, workers = 2L)` to keep those exact
draws. The default of one worker avoids process startup for small jobs.
Two workers can help here because two publishers are represented. Higher
settings cannot add parallelism for this diet.
