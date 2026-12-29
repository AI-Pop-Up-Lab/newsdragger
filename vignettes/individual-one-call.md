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

For a live run, `fetch_articles()` reads the five pages with `xml2` and
its libxml2 parser. Otherwise we match the saved records by URL.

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
```

### What did we retrieve from the five selected URLs?

``` r
print(recorded)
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
    ##     error characters
    ## 5    <NA>       5864
    ## 62   <NA>       5711
    ## 183  <NA>       5005
    ## 167  <NA>       3956
    ## 67   <NA>       5412
    ##                                                                                                                                                                                                                  first_paragraph
    ## 5                   Arizona GOP U.S. congressional candidate Dr. Zuhdi Jasser discusses the harmful rhetoric of Michigan U.S. Senate candidate Abdul El-Sayed and New York City Mayor Zohran Mamdani on ‘Life, Liberty & Levin.’
    ## 62  Justine Brooke Murray joins guest host Paul Gleiser on Fox Across America to give her take on why the Democratic Party's embrace of socialist policies and ideas will ultimately hurt them in November's midterm elections. 
    ## 183                                                                                                                                       ‘The Ambush at Abbey Gate: The Afghanistan Withdrawal’ is now streaming on Fox Nation.
    ## 167                                                                         A man arrested with a guillotine in the bed of his pickup truck near the US Capitol told officers it was “the real deal,” according to an affidavit.
    ## 67   Sarah Goldberger, New York-based founder and CEO of Lord Jameson, tells Fox News Digital how ingredients like blueberries create colorful canine snacks and demonstrates the quality of the products by eating one herself.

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
