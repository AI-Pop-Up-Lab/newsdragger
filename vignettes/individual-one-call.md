Single persona example
================

What might one reader who follows Fox News and CNN encounter on 26
August 2026? Here a **single persona** means one media diet and one
daily target of five articles across both sources. We use
`collect_news()` once, inspect all five draws, then match them to the
recorded retrieval results.

In live mode we request just the first selected page so you can examine
the text returned today.

This guide uses the bundled day of news and runs offline by default. See
[Package example
data](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/vignettes/package-example-data.md)
for a tour of `news_example` and the recorded measurements.

## Run the workflow

We’ll give `collect_news()` a UTC date, the two allowed domains and a
target of five URLs. First we’ll check how many articles are available.
Then we’ll draw without replacement and inspect the returned data frame
before looking up the recorded page results.

We pool distinct URLs across all 96 archives for the UTC day. Each
reader draws uniformly without replacement from their eligible URLs by
default. The `archive_id` records the first matching archive for each
URL.

### Set the date and media diet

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

Use the packaged day to run the whole draw without a metadata download.
For a different day or diet, omit `inventory` and supply the new inputs.

``` r
inventory <- news_example$inventory
stopifnot(nrow(inventory$coverage) == 96L)
c(archives = nrow(inventory$coverage), eligible = nrow(candidates(inventory, diet)))
```

    ## archives eligible
    ##       96      207

### Draw five articles

The seed fixes the draw for this inventory. With `fetch = FALSE` the
result contains only metadata, so this call makes no publisher requests.

``` r
# Set the seed immediately before the draw. Keep the draw separate from the optional single request.
set.seed(26)
result <- collect_news(
  day = day, country = "US", diet = diet, k = 5L,
  inventory = inventory, cache = cache, fetch = FALSE
)
stopifnot(length(unique(result$url)) == 5L)
# Inspect the actual return columns and publisher mix before fetching more data.
names(result)
```

    ## [1] "archive_id" "publisher"  "url"

``` r
table(result$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##           1           4

### Inspect every selected article

Each row is one draw. Check the dimensions and field types, then read
the five rows in draw order. The numbered links show the exact URLs. The
draw number is added for display. Two URLs can share an archive ID.

``` r
dim(result)
```

    ## [1] 5 3

``` r
vapply(result, typeof, character(1))
```

    ##  archive_id   publisher         url
    ## "character" "character" "character"

``` r
# Keep the original object intact and make long URLs clickable.
view <- result
view$url <- sprintf("[Open draw %d](%s)", seq_len(nrow(view)), view$url)
knitr::kable(view, row.names = FALSE, escape = FALSE)
```

| archive_id     | publisher   | url                                                                                                                                  |
|:---------------|:------------|:-------------------------------------------------------------------------------------------------------------------------------------|
| 20260826010000 | foxnews.com | [Open draw 1](https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb) |
| 20260826101500 | foxnews.com | [Open draw 2](https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation)                                |
| 20260826210000 | foxnews.com | [Open draw 3](https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary)  |
| 20260826200000 | cnn.com     | [Open draw 4](https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le)                                   |
| 20260826101500 | foxnews.com | [Open draw 5](https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches)           |

Draws 2 and 5 both came from the 10:15 UTC archive. Their URLs differ,
so both count toward this reader’s five distinct articles.

### Observed collection results

The original run used `collect_news(..., fetch = FALSE)` followed by
`fetch_articles(result)` on the five selected rows. With `fetch = TRUE`,
the call above performs both steps. It returns one row per selected URL.
The first two counts below come from the inventory.

#### Which pages returned text?

The offline example uses the recorded lengths and errors from the five
requests. We match by URL so a different draw cannot silently inherit
another page’s result. The snapshot contains no publisher text.

``` r
recorded <- news_example$individual
position <- match(result$url, recorded$url)
stopifnot(!anyNA(position))
characters <- recorded$characters[position]
errors <- recorded$error[position]
knitr::kable(data.frame(result[c("archive_id", "publisher")], characters, error = errors),
             row.names = FALSE, format.args = list(big.mark = ","))
```

| archive_id     | publisher   | characters | error |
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
# Live mode makes just one publisher request. It leaves the saved results intact.
if (params$live) {
  one <- fetch_articles(result[1, ])
  str(one, vec.len = 1, nchar.max = 65)
  print(data.frame(error = one$error, opening = substr(one$text, 1, 200)))
}
```

#### How many URLs passed each stage?

``` r
# The offline snapshot omits unrelated sources. Use the distinct URL
# count recorded before filtering it, not the sum of quarter-hour counts.
us_urls <- unname(news_example$totals["urls"])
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

## Reproduce this guide

To regenerate this page from the repository root with newsdragger 0.1.2
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/individual-one-call.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to request just the first selected page. No archives are
downloaded.
