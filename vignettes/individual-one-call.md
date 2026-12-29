Single persona example
================

What might one reader who follows Fox News and CNN encounter on 26
August 2026? Here a **single persona** means one media diet and one
daily target of five articles across both sources. We use
`collect_news()` once, inspect all five draws, then match them to the
recorded retrieval results.

Live mode retrieves all five selected URLs and prints their full
extracted paragraphs.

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
# An optional local RDS holds the original responses, including text.
stopifnot(!(params$live && nzchar(params$recording)))
saved_run <- if (nzchar(params$recording)) readRDS(params$recording) else news_example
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
# Set the seed immediately before the draw. Fetch only after checking the draw.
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
the five rows in draw order. R prints the original row names. The order
of the rows gives the draw order. Two URLs can share an archive ID.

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
result
```

    ##         archive_id   publisher
    ## 5   20260826010000 foxnews.com
    ## 62  20260826101500 foxnews.com
    ## 183 20260826210000 foxnews.com
    ## 167 20260826200000     cnn.com
    ## 67  20260826101500 foxnews.com
    ##                                                                                                                       url
    ## 5   https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb
    ## 62                                 https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation
    ## 183  https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary
    ## 167                                   https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le
    ## 67            https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches

Draws 2 and 5 both came from the 10:15 UTC archive. Their URLs differ,
so both count toward this reader’s five distinct articles.

### What did we retrieve from the five selected URLs?

The original run used `collect_news(..., fetch = FALSE)` followed by
`fetch_articles(result)` on the five selected rows. With `fetch = TRUE`,
`collect_news()` samples the requested number of articles and extracts
their text in a single call. It returns one row per selected URL.

#### Which pages returned text?

Use a saved run to inspect earlier responses, or request the five pages
again. We match by URL to keep the reader’s draw order.

``` r
if (params$live) {
  recorded <- fetch_articles(result)
  recorded$characters <- nchar(recorded$text)
} else {
  recorded <- saved_run$individual
  position <- match(result$url, recorded$url)
  stopifnot(!anyNA(position))
  recorded <- recorded[position, ]
}
characters <- recorded$characters
names(recorded)
```

    ## [1] "archive_id"      "publisher"       "url"             "error"
    ## [5] "characters"      "first_paragraph"

``` r
recorded[c("archive_id", "publisher", "characters", "error")]
```

    ##         archive_id   publisher characters error
    ## 5   20260826010000 foxnews.com       5864  <NA>
    ## 62  20260826101500 foxnews.com       5711  <NA>
    ## 183 20260826210000 foxnews.com       5005  <NA>
    ## 167 20260826200000     cnn.com       3956  <NA>
    ## 67  20260826101500 foxnews.com       5412  <NA>

#### Read every field from the retrieval

**Extraction backend.** NewsDragger uses R’s `xml2` package and its
libxml2 parser. `fetch_articles()` reads the HTML with
`xml2::read_html()`. `article_text()` selects paragraphs inside article
elements with XPath `//article//p`. If none exist, it uses `//p` across
the page. It trims whitespace, drops empty paragraphs and joins the rest
with blank lines. JavaScript does not run. Captions and other page
content can appear in the output.

The bundled `first_paragraph` is the first paragraph returned by the
extractor for each URL. `characters` counts the complete extraction.
Live runs and [local
recordings](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text)
use `cat(row$text)` to print the full response with its paragraph
breaks.

``` r
for (i in seq_len(nrow(recorded))) {
  row <- recorded[i, ]
  if ("text" %in% names(row)) {
    print(as.list(row[setdiff(names(row), "text")]))
    cat(row$text, "\n")
  } else {
    print(as.list(row))
  }
}
```

    ## $archive_id
    ## [1] "20260826010000"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5864
    ##
    ## $first_paragraph
    ## [1] "Arizona GOP U.S. congressional candidate Dr. Zuhdi Jasser discusses the harmful rhetoric of Michigan U.S. Senate candidate Abdul El-Sayed and New York City Mayor Zohran Mamdani on ‘Life, Liberty & Levin.’"
    ##
    ## $archive_id
    ## [1] "20260826101500"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5711
    ##
    ## $first_paragraph
    ## [1] "Justine Brooke Murray joins guest host Paul Gleiser on Fox Across America to give her take on why the Democratic Party's embrace of socialist policies and ideas will ultimately hurt them in November's midterm elections. "
    ##
    ## $archive_id
    ## [1] "20260826210000"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5005
    ##
    ## $first_paragraph
    ## [1] "‘The Ambush at Abbey Gate: The Afghanistan Withdrawal’ is now streaming on Fox Nation."
    ##
    ## $archive_id
    ## [1] "20260826200000"
    ##
    ## $publisher
    ## [1] "cnn.com"
    ##
    ## $url
    ## [1] "https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 3956
    ##
    ## $first_paragraph
    ## [1] "A man arrested with a guillotine in the bed of his pickup truck near the US Capitol told officers it was “the real deal,” according to an affidavit."
    ##
    ## $archive_id
    ## [1] "20260826101500"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5412
    ##
    ## $first_paragraph
    ## [1] "Sarah Goldberger, New York-based founder and CEO of Lord Jameson, tells Fox News Digital how ingredients like blueberries create colorful canine snacks and demonstrates the quality of the products by eating one herself."

#### How many URLs passed each stage?

``` r
# The offline snapshot omits unrelated sources. Use the distinct URL
# count recorded before filtering it, not the sum of quarter-hour counts.
us_urls <- unname(news_example$totals["urls"])
pool <- candidates(inventory, diet)

# Keep the publisher order explicit so Fox News always appears first.
eligible <- table(factor(pool$publisher, levels = diet))
selected <- table(factor(result$publisher, levels = diet))
us_urls
```

    ## [1] 56370

``` r
eligible
```

    ##
    ## foxnews.com     cnn.com
    ##         105         102

``` r
selected
```

    ##
    ## foxnews.com     cnn.com
    ##           4           1

``` r
c(requested = nrow(result), with_text = sum(!is.na(characters)))
```

    ## requested with_text
    ##         5         5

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

For all extracted paragraphs, follow the [local recording
instructions](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text).
Pass the absolute file path as `params = list(recording = path)` to
render the same responses without new publisher requests.

To regenerate this page from the repository root with newsdragger 0.1.6
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/individual-one-call.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to request the five selected pages. No archives are
downloaded.
