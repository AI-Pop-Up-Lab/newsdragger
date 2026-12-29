Single persona example, step by step
================

Follow one reader who draws five articles from Fox News and CNN on 26
August 2026. **Single persona** means the five draws belong to one
reader. **Step by step** means we call the functions behind
`collect_news()` separately, so you can check archive coverage, inspect
the eligible URLs and see how weighting changes the draw.

We finish by comparing the result with the one-call workflow and
inspecting the retrieval outcome for every selected URL.

This guide uses the bundled day of news and runs offline by default. See
[Package example
data](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/vignettes/package-example-data.md)
for a tour of `news_example` and the recorded measurements.

## Run the workflow

We’ll build one reader’s daily pool, verify the inputs, then draw five
URLs. We’ll compare two weighting choices before retrieving any pages.

We pool distinct URLs across all 96 archives for the UTC day. Each
reader draws uniformly without replacement from their eligible URLs by
default. The `archive_id` records the first matching archive for each
URL.

### 1. Define the reader and time window

Start with the two domains and check the first and last archive
filenames.

``` r
library(newsdragger)
# An optional local RDS holds the original responses, including text.
stopifnot(!(params$live && nzchar(params$recording)))
saved_run <- if (nzchar(params$recording)) readRDS(params$recording) else news_example
day <- "2026-08-26"
# The diet lists allowed domains. It sets no quota for either outlet.
reader <- list(country = "US", diet = c("foxnews.com", "cnn.com"), k = 5L)
archives <- archive_urls(day)
# Check both ends of the window before downloading anything.
basename(archives[c(1, length(archives))])
```

    ## [1] "20260826000000.gkg.csv.zip" "20260826234500.gkg.csv.zip"

### 2. Read the metadata

The next block rebuilds the example from GDELT. Enable live mode to
download about 501 MiB of compressed metadata. The first call reads all
96 archives. The second inspects one cached ZIP with the same parser.
Neither call visits publishers.

``` r
if (params$live) {
  # Choose a persistent directory so a second run can reuse completed ZIPs.
  cache <- file.path(path.expand("~"), "gdelt-cache")
  inventory <- build_inventory(day, reader$country, cache)
  first <- read_gkg(file.path(cache, basename(archives[1])), reader$country)
  # Inspect the first quarter-hour separately from the whole day.
  print(c(first_archive = nrow(first), distinct_urls = nrow(inventory$articles),
          sources = nrow(publishers(inventory))))
}
```

``` r
if (!params$live) {
  # These counts come from the original metadata run.
  news_example$inventory$coverage[1, ]
  news_example$totals
}
```

    ##       urls publishers
    ##      56370       5033

The parser takes the publisher from field 4 and the URL from field 5. It
looks for a literal `#US#` in field 11. An international page that
mentions the US can qualify. We keep the first occurrence of each URL.

For offline use the package ships all 96 match counts and **only the 207
URLs in this reader’s diet**. The offline branch leaves a live inventory
untouched.

``` r
if (!params$live) {
  # This snapshot contains no publisher text.
  inventory <- news_example$inventory
}
```

Check the first three counts from the inventory we just loaded.

``` r
head(inventory$coverage, 3)
```

    ##       archive_id matches
    ## 1 20260826000000     659
    ## 2 20260826001500     657
    ## 3 20260826003000     660

### 3. Check every archive

Compare the actual timestamps with the expected sequence, then plot the
number of matching rows per archive to see when coverage was busiest.

``` r
coverage <- inventory$coverage
# Compare timestamps in order. A count of 96 alone could hide duplicates.
stopifnot(identical(coverage$archive_id, substr(basename(archives), 1, 14)))
c(archives_checked = nrow(coverage), matching_rows = sum(coverage$matches))
```

    ## archives_checked    matching_rows
    ##               96            56370

``` r
plot((seq_along(archives) - 1) / 4, coverage$matches, type = "h",
     xlab = "Hour (UTC)", ylab = "Matching rows", col = "#176967", lwd = 2)
```

<figure>
<img src="steps_files/figure-gfm/coverage-1.png"
alt="US metadata matches per quarter-hour, before restricting publishers." />
<figcaption aria-hidden="true">US metadata matches per quarter-hour,
before restricting publishers.</figcaption>
</figure>

### 4. Inspect the reader’s choices

Find the exact domain for Fox News, then count how many distinct URLs
each source contributes to the reader’s pool.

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

### 5. Draw five URLs

Use a fixed seed so you can compare this draw with the master function.

``` r
# Set the seed immediately before the draw, as in the one-call guide.
set.seed(26)
draw <- sample_articles(inventory, reader$diet, reader$k)
stopifnot(nrow(draw) == reader$k, !anyDuplicated(draw$url))
```

#### Inspect every selected article

Each row is one draw. Check the dimensions and field types, then read
the five rows in draw order. R prints the original row names. The order
of the rows gives the draw order. Two URLs can share an archive ID.

``` r
dim(draw)
```

    ## [1] 5 3

``` r
vapply(draw, typeof, character(1))
```

    ##  archive_id   publisher         url
    ## "character" "character" "character"

``` r
draw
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

#### Compare the two ways to draw

Reset the seed before the one-call version. An exact match checks the
archive IDs, publishers, URLs and their order.

``` r
set.seed(26)
direct <- collect_news(day, reader$diet, reader$k, country = reader$country,
                       inventory = inventory)
identical(draw, direct)
```

    ## [1] TRUE

The sample contains four Fox News URLs and one CNN URL. To explore a
different assumption, give each CNN URL double weight. This optional
scenario leaves the original draw unchanged and makes no web requests.

``` r
# The first CNN probability becomes 204 / (105 + 204).
set.seed(26)
alternative <- sample_articles(inventory, reader$diet, reader$k,
                               publisher_weights = c(foxnews.com = 1, cnn.com = 2))
rbind(uniform = table(draw$publisher), weighted = table(alternative$publisher))
```

    ##          cnn.com foxnews.com
    ## uniform        1           4
    ## weighted       3           2

#### Estimate page retrieval time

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

### 6. Retrieve just the original five

The offline table uses the recorded character counts for the original
seed-26 draw. A live run measures the current pages instead.

``` r
if (params$live) {
  recorded <- fetch_articles(draw)
  recorded$characters <- nchar(recorded$text)
} else {
  # Match by address so a changed draw cannot inherit another page's outcome.
  recorded <- saved_run$individual
  position <- match(draw$url, recorded$url)
  stopifnot(!anyNA(position))
  recorded <- recorded[position, ]
}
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

### Read every field from the retrieval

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

## Reproduce this guide

For all extracted paragraphs, follow the [local recording
instructions](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text).
Pass the absolute file path as `params = list(recording = path)` to
render the same responses without new publisher requests.

To regenerate this page from the repository root with newsdragger 0.1.6
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/steps.Rmd", "github_document")`. The
default run is offline. Add `params = list(live = TRUE)` to the render
call to download missing archives and request selected pages.
