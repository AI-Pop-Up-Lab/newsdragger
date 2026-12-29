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
the five rows in draw order. The numbered links show the exact URLs. The
draw number is added for display. Two URLs can share an archive ID.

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
# Keep the original object intact and make long URLs clickable.
view <- draw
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
characters <- recorded$characters
errors <- recorded$error
knitr::kable(data.frame(draw = seq_len(nrow(draw)), source = draw$publisher,
                        characters, error = errors))
```

| draw | source      | characters | error |
|-----:|:------------|-----------:|:------|
|    1 | foxnews.com |       5864 | NA    |
|    2 | foxnews.com |       5711 | NA    |
|    3 | foxnews.com |       5005 | NA    |
|    4 | cnn.com     |       3956 | NA    |
|    5 | foxnews.com |       5412 | NA    |

### Read every field from the retrieval

Each block prints the actual field names and values for one URL.
`characters` counts the complete extraction. The bundled measurements
omit `text`. A full local recording or live run prints every paragraph
in `text`, including any boilerplate. An unsuccessful request retains
its error and missing text.

<style>pre, pre code {white-space: pre-wrap; overflow-wrap: anywhere;}</style>

``` r
# Print values directly to avoid console truncation of long strings.
for (i in seq_len(nrow(recorded))) {
  cat("\nRecord ", i, "\n", sep = "")
  for (field in names(recorded)) {
    cat(field, " = ", recorded[[field]][i], "\n", sep = "")
  }
}
```

    ##
    ## Record 1
    ## archive_id = 20260826010000
    ## publisher = foxnews.com
    ## url = https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb
    ## error = NA
    ## characters = 5864
    ##
    ## Record 2
    ## archive_id = 20260826101500
    ## publisher = foxnews.com
    ## url = https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation
    ## error = NA
    ## characters = 5711
    ##
    ## Record 3
    ## archive_id = 20260826210000
    ## publisher = foxnews.com
    ## url = https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary
    ## error = NA
    ## characters = 5005
    ##
    ## Record 4
    ## archive_id = 20260826200000
    ## publisher = cnn.com
    ## url = https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le
    ## error = NA
    ## characters = 3956
    ##
    ## Record 5
    ## archive_id = 20260826101500
    ## publisher = foxnews.com
    ## url = https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches
    ## error = NA
    ## characters = 5412

## Reproduce this guide

For all extracted paragraphs, follow the [local recording
instructions](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text).
Pass the absolute file path as `params = list(recording = path)` to
render the same responses without new publisher requests.

To regenerate this page from the repository root with newsdragger 0.1.2
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/steps.Rmd", "github_document")`. The
default run is offline. Add `params = list(live = TRUE)` to the render
call to download missing archives and request selected pages.
