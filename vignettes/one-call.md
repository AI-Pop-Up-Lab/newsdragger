One persona, one UTC day, one call
================

Our example reader follows Fox News and CNN. We want five distinct URLs
from the 96 quarter-hour GDELT archives for 26 August 2026 UTC.

## Run the entire workflow online

``` r
library(newsdragger)
# GDELT supplies metadata. Only the five selected pages are requested.
set.seed(26)
result <- collect_news(
  day = "2026-08-26",
  country = "US",                       # Mentioned location
  diet = c("foxnews.com", "cnn.com"),   # This reader's sources
  k = 5L,                               # Total across both sources
  cache = file.path(path.expand("~"), "gdelt-cache"),
  fetch = TRUE                          # Opt in to publisher requests
)
# Save every assignment, even when a page failed to load.
saveRDS(result, "reader-01-2026-08-26.rds")
data.frame(result[c("slot", "publisher")], characters = nchar(result$text),
           error = result$error)
```

Allow about 501 MiB for the compressed archives. Subsequent runs reuse
the ZIPs. Publisher responses are not cached. To review the sample
before contacting publishers, leave out `fetch = TRUE`.

## Reproduce the draw offline

The bundled snapshot keeps all 207 eligible URLs for this one diet and
the match counts for the whole day. It cannot answer questions about
other publishers. It contains no article text.

``` r
library(newsdragger)
# Supply the saved inventory to skip the metadata downloads.
snapshot <- readRDS(system.file("extdata", "us-day.rds", package = "newsdragger"))
set.seed(26)
draw <- collect_news("2026-08-26", c("foxnews.com", "cnn.com"), k = 5L,
                     country = "US", inventory = snapshot)
# Check that we covered the day and sampled five different URLs.
stopifnot(nrow(snapshot$coverage) == 96L, length(unique(draw$url)) == 5L)
knitr::kable(draw[c("slot", "publisher")], row.names = FALSE)
```

| slot           | publisher   |
|:---------------|:------------|
| 20260826010000 | foxnews.com |
| 20260826101500 | foxnews.com |
| 20260826210000 | foxnews.com |
| 20260826200000 | cnn.com     |
| 20260826101500 | foxnews.com |

### Estimate page retrieval time

Two seconds per page is an illustrative assumption. Replace it with
elapsed seconds divided by pages attempted in a comparable serial run.
The estimate excludes archive processing and worker startup.

``` r
# Estimate from the existing draw without making any new requests.
estimate_fetch(draw, seconds_per_page = 2)
```

    ##       reader pages solo_seconds ready_seconds
    ## 1 individual     5           10            10

Five sequential page attempts at this rate take about 10 seconds.

| Stage                                  | Observed in the live example |
|----------------------------------------|-----------------------------:|
| US metadata URLs                       |                       56,370 |
| Eligible Fox News / CNN URLs           |                    105 / 102 |
| Selected Fox News / CNN URLs           |                        4 / 1 |
| Pages requested / returning paragraphs |                        5 / 5 |

Each URL had the same initial chance. The observed four-to-one split is
a single random outcome. Changing the seed changes the sample. The
step-by-step vignette explains how to inspect the pool and adjust
weights before retrieval.
