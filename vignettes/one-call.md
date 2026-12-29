One persona, one UTC day, one call
================

To regenerate this page from the repository root with newsdragger,
knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/one-call.Rmd", "github_document")`. The
default run is offline. Add `params = list(live = TRUE)` to the render
call to download missing archives and request selected pages.

Our example reader follows Fox News and CNN. We draw five distinct URLs
from the 96 quarter-hour GDELT archives for 26 August 2026 UTC.

## Run the workflow

``` r
library(newsdragger)
day <- "2026-08-26"
diet <- c("foxnews.com", "cnn.com")
cache <- file.path(path.expand("~"), "gdelt-cache")
data.frame(day, publisher = diet)
```

    ##          day   publisher
    ## 1 2026-08-26 foxnews.com
    ## 2 2026-08-26     cnn.com

The live workflow is one call to `collect_news()`. For this walkthrough
we keep the inventory separately so we can count all eligible URLs.
Passing it to `collect_news()` skips a second download and parse. For a
standalone live call, omit `inventory` and set `fetch = TRUE`.

``` r
if (params$live) {
  # Read about 501 MiB of GDELT metadata, reusing cached archives.
  inventory <- build_inventory(day, country = "US", cache = cache)
} else {
  # All 96 match counts and all 207 URLs for the two sources are bundled.
  inventory <- readRDS(system.file("extdata", "us-day.rds", package = "newsdragger"))
}
stopifnot(nrow(inventory$coverage) == 96L)
c(slots = nrow(inventory$coverage), eligible = nrow(candidates(inventory, diet)))
```

    ##    slots eligible
    ##       96      207

``` r
# Set the seed immediately before the draw. Only the live run visits publishers.
set.seed(26)
result <- collect_news(
  day = day, country = "US", diet = diet, k = 5L,
  inventory = inventory, cache = cache, fetch = params$live
)
stopifnot(length(unique(result$url)) == 5L)
# Inspect the actual return columns and publisher mix before fetching more data.
names(result)
```

    ## [1] "slot"      "publisher" "url"

``` r
table(result$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##           1           4

## Observed collection results

The original run used `collect_news(..., fetch = FALSE)` followed by
`fetch_articles(result)` on the five selected rows. With `fetch = TRUE`,
the call above performs both steps. It returns one row per selected URL.
The first two counts below come from the inventory.

### Which pages returned text?

The offline example uses the recorded lengths and errors from the five
requests. We match by URL so a different draw cannot silently inherit
another page’s result. The snapshot contains no publisher text.

``` r
if (params$live) {
  # Failed pages remain in the result and have missing text.
  characters <- nchar(result$text)
  errors <- result$error
} else {
  # Historical observations, in the order of the original requests.
  recorded_urls <- c(
    "https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb",
    "https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation",
    "https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary",
    "https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le",
    "https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches"
  )
  position <- match(result$url, recorded_urls)
  stopifnot(!anyNA(position))
  characters <- c(5864L, 5711L, 5005L, 3956L, 5412L)[position]
  errors <- rep(NA_character_, 5L)
}
knitr::kable(data.frame(result[c("slot", "publisher")], characters, error = errors),
             row.names = FALSE, format.args = list(big.mark = ","))
```

| slot           | publisher   | characters | error |
|:---------------|:------------|-----------:|:------|
| 20260826010000 | foxnews.com |      5,864 | NA    |
| 20260826101500 | foxnews.com |      5,711 | NA    |
| 20260826210000 | foxnews.com |      5,005 | NA    |
| 20260826200000 | cnn.com     |      3,956 | NA    |
| 20260826101500 | foxnews.com |      5,412 | NA    |

An `NA` error means no error was recorded. Paragraphs can include
boilerplate. Inspect the first URL and, when available, its opening
text.

``` r
result$url[1]
```

    ## [1] "https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb"

``` r
if (params$live) print(substr(result$text[1], 1, 200))
```

### How many URLs passed each stage?

``` r
# The offline snapshot omits unrelated sources. Use the distinct URL
# count recorded before filtering it, not the sum of quarter-hour counts.
us_urls <- if (params$live) nrow(inventory$articles) else 56370L
pool <- candidates(inventory, diet)

# Keep the publisher order explicit so Fox News always appears first.
eligible <- table(factor(pool$publisher, levels = diet))
selected <- table(factor(result$publisher, levels = diet))
stages <- data.frame(
  Stage = c("Distinct US metadata URLs", "Eligible Fox News / CNN URLs",
            "Selected Fox News / CNN URLs", "Pages requested / returning paragraphs"),
  Observed = c(format(us_urls, big.mark = ","),
               paste(eligible, collapse = " / "),
               paste(selected, collapse = " / "),
               paste(nrow(result), sum(!is.na(characters)), sep = " / "))
)
knitr::kable(stages, align = c("l", "r"))
```

| Stage                                  |  Observed |
|:---------------------------------------|----------:|
| Distinct US metadata URLs              |    56,370 |
| Eligible Fox News / CNN URLs           | 105 / 102 |
| Selected Fox News / CNN URLs           |     4 / 1 |
| Pages requested / returning paragraphs |     5 / 5 |

The original run contacted only five publisher pages. Four draws came
from Fox News and one from CNN. This split arose by chance. There was no
quota per publisher.

## Estimate page retrieval time

Two seconds per page is an illustrative assumption. Replace it with
elapsed seconds divided by pages attempted in a comparable serial run.
The estimate excludes archive processing and worker startup.

``` r
# Estimate from the existing draw without making any new requests.
estimate_fetch(result, seconds_per_page = 2)
```

    ##       reader pages solo_seconds ready_seconds
    ## 1 individual     5           10            10

Five sequential page attempts at this rate take about 10 seconds.
