Single persona example
================

To regenerate this page from the repository root with newsdragger 0.1.2
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/one-call.Rmd", "github_document")`. The
default run is offline. Add `params = list(live = TRUE)` to the render
call to request just the first selected page. No archives are
downloaded.

Our example reader follows Fox News and CNN. We draw five distinct URLs
from the 96 quarter-hour GDELT archives for 26 August 2026 UTC.

## Data for this exercise

We start with 207 URLs from Fox News and CNN that GDELT flagged as
mentioning the US. We’ll draw five and compare them with the recorded
results for the same reader.

The package includes the day’s inventory and recorded results in
`news_example`. After `library(newsdragger)`, you can inspect the data
offline. Run `?news_example` for the dataset documentation.

``` r
library(newsdragger)
# Inspect the four parts of the bundled list before choosing one.
names(news_example)
```

    ## [1] "inventory"  "totals"     "individual" "sample"

``` r
news_example$totals
```

    ##       urls publishers
    ##      56370       5033

The [data preparation
script](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/data-raw/news_example.R)
uses `build_inventory()` to read all 96 quarter-hour GDELT archives for
26 August 2026 UTC. It counts URLs mentioning the US, then keeps the
URLs from Fox News and CNN for these examples.

| Component    | What the package stores                                                  |
|--------------|--------------------------------------------------------------------------|
| `inventory`  | Date, country, 96 archive match counts and 207 URLs from the two outlets |
| `totals`     | 56,370 distinct URLs across 5,033 sources before restricting the outlets |
| `individual` | Five selected URLs with measured character counts and extraction errors  |
| `sample`     | Twelve reader assignments and retrieval results for eleven distinct URLs |

### Inventory for the day

``` r
names(news_example$inventory)
```

    ## [1] "day"      "country"  "coverage" "articles"

``` r
news_example$inventory[c("day", "country")]
```

    ## $day
    ## [1] "2026-08-26"
    ##
    ## $country
    ## [1] "US"

``` r
head(news_example$inventory$coverage, 1)
```

    ##       archive_id matches
    ## 1 20260826000000     659

``` r
# Print the first article as a list so the full URL fits on its own line.
as.list(news_example$inventory$articles[1, ])
```

    ## $archive_id
    ## [1] "20260826001500"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/entertainment/dolly-parton-all-american-heart-country-icon-forged-special-bond-us-military"

`coverage` counts all US matches in each archive. The first quarter-hour
had 659 matches. The first URL from either selected outlet appears in
the next archive, at 00:15 UTC.

### How the draw works

The `archive_id` comes from the archive filename. For example,
`20260826001500.gkg.csv.zip` identifies the 00:15 UTC archive on 26
August 2026. Each URL keeps its first matching archive ID. The timestamp
records archive inclusion, not publication time.

**We sample distinct URLs across the entire day.** We combine the
location matches from all 96 archives, remove duplicate URLs and apply
each reader’s diet. We never draw archives or impose a quota per
archive. By default, each eligible URL has the same chance on each draw
while it remains in the pool. Each reader starts with a fresh pool.

### Individual results

Each row of `individual` represents one draw. The package records the
number of characters extracted and any error. It omits article bodies.
Here is the first row with all five fields.

``` r
as.list(news_example$individual[1, ])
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

### Sample assignments and pages

The sample stores two tables linked by `url`. Select the first page and
find every reader who drew it.

``` r
group <- news_example$sample
names(group)
```

    ## [1] "assignments" "pages"

``` r
page <- group$pages[1, ]
assigned <- group$assignments[group$assignments$url == page$url, ]
# Print the shared URL once so the other columns fit side by side.
unique(assigned$url)
```

    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"

``` r
knitr::kable(assigned[c("reader", "draw", "archive_id", "publisher")], row.names = FALSE)
```

| reader | draw | archive_id     | publisher   |
|:-------|-----:|:---------------|:------------|
| A      |    1 | 20260826233000 | foxnews.com |
| B      |    3 | 20260826233000 | foxnews.com |

The two assignments point to one row in `pages`.

``` r
as.list(page)
```

    ## $url
    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7088

Reader A drew this page first and reader B drew it third. Both share the
same retrieval result of 7,088 characters. An `NA` in `error` means the
extraction returned paragraphs.

## Run the workflow

``` r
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
  print(data.frame(error = one$error, opening = substr(one$text, 1, 200)))
}
```

### How many URLs passed each stage?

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
