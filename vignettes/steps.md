One persona, one UTC day, step by step
================

To regenerate this page from the repository root with newsdragger,
knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/steps.Rmd", "github_document")`. The
default run is offline. Add `params = list(live = TRUE)` to the render
call to download missing archives and request selected pages.

How might a US reader who follows Fox News and CNN encounter five
stories on 26 August 2026? We model five opportunities to read. A draw
says nothing about actual readership.

## 1. Define the reader and time window

``` r
library(newsdragger)
day <- "2026-08-26"
# The diet lists allowed domains. It sets no quota for either outlet.
reader <- list(country = "US", diet = c("foxnews.com", "cnn.com"), k = 5L)
slots <- archive_urls(day)
# Check both ends of the window before downloading anything.
basename(slots[c(1, length(slots))])
```

    ## [1] "20260826000000.gkg.csv.zip" "20260826234500.gkg.csv.zip"

## 2. Read the metadata

The next block rebuilds the example from GDELT. Enable live mode to
download about 501 MiB of compressed metadata. The first call reads all
96 slots. The second inspects one cached ZIP with the same parser.
Neither call visits publishers.

``` r
if (params$live) {
  # Choose a persistent directory so a second run can reuse completed ZIPs.
  cache <- file.path(path.expand("~"), "gdelt-cache")
  inventory <- build_inventory(day, reader$country, cache)
  first <- read_gkg(file.path(cache, basename(slots[1])), reader$country)
  # Inspect the first quarter-hour separately from the whole day.
  nrow(first)
  nrow(inventory$articles)
}
```

| Scope                             | Observed result |
|-----------------------------------|----------------:|
| 00:00 UTC, US matches             |             659 |
| Full day, distinct US URLs        |          56,370 |
| Distinct sources among those URLs |           5,033 |

The parser takes the publisher from field 4 and the URL from field 5. It
looks for a literal `#US#` in field 11. An international page that
mentions the US can qualify. We keep the first occurrence of each URL.

For offline use the package ships all 96 match counts and **only the 207
URLs in this reader’s diet**. The offline branch leaves a live inventory
untouched.

``` r
if (!params$live) {
  # This snapshot contains no publisher text.
  inventory <- readRDS(system.file("extdata", "us-day.rds", package = "newsdragger"))
}
```

## 3. Check every slot

``` r
coverage <- inventory$coverage
# Compare timestamps in order. A count of 96 alone could hide duplicates.
stopifnot(identical(coverage$slot, substr(basename(slots), 1, 14)))
sum(coverage$matches)
```

    ## [1] 56370

``` r
plot((seq_along(slots) - 1) / 4, coverage$matches, type = "h",
     xlab = "Hour (UTC)", ylab = "Matching rows", col = "#176967", lwd = 2)
```

<figure>
<img src="steps_files/figure-gfm/coverage-1.png"
alt="US metadata matches per quarter-hour, before restricting publishers." />
<figcaption aria-hidden="true">US metadata matches per quarter-hour,
before restricting publishers.</figcaption>
</figure>

## 4. Inspect the reader’s choices

``` r
# Search is forgiving. Eligibility uses the exact domain shown in the result.
publishers(inventory, "Fox News")
```

    ##     publisher count
    ## 1 foxnews.com   105

``` r
pool <- candidates(inventory, reader$diet)
table(pool$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##         102         105

Fox News supplies 105 of 207 URLs. Its chance on the first draw is
105/207, about 51%. The second draw depends on which URL left the pool.

## 5. Draw five URLs

``` r
# Set the seed immediately before the draw, as in the one-call guide.
set.seed(26)
draw <- sample_articles(inventory, reader$diet, reader$k)
stopifnot(nrow(draw) == reader$k, !anyDuplicated(draw$url))
knitr::kable(draw[c("slot", "publisher")], row.names = FALSE)
```

| slot           | publisher   |
|:---------------|:------------|
| 20260826010000 | foxnews.com |
| 20260826101500 | foxnews.com |
| 20260826210000 | foxnews.com |
| 20260826200000 | cnn.com     |
| 20260826101500 | foxnews.com |

The sample contains four Fox News URLs and one CNN URL. To explore a
different assumption, give each CNN URL double weight. This optional
scenario leaves the original draw unchanged and makes no web requests.

``` r
# The first CNN probability becomes 204 / (105 + 204).
set.seed(26)
alternative <- sample_articles(inventory, reader$diet, reader$k,
                               publisher_weights = c(foxnews.com = 1, cnn.com = 2))
table(alternative$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##           3           2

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

## 6. Retrieve just the original five

``` r
if (params$live) {
  # Review the addresses before requesting any publisher pages.
  print(draw$url)
  result <- fetch_articles(draw)
  # Keep failures in the same positions and inspect successful text manually.
  data.frame(source = result$publisher, characters = nchar(result$text), error = result$error)
  substr(result$text[1], 1, 200)
}
```

In our live run the five paragraph strings contained 5,864, 5,711,
5,005, 3,956 and 5,412 characters in draw order. Pages can change. A
successful parse can include a paywall or unrelated paragraphs. Here is
how the same helper handles a small page offline.

``` r
# The article element takes precedence over the navigation paragraph.
page <- xml2::read_html("<p>Menu</p><article><p>First paragraph.</p></article>")
article_text(page)
```

    ## [1] "First paragraph."
