Multi-persona example
================

To regenerate this page from the repository root with newsdragger 0.1.2
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-one-call.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to request the 11 selected pages using the packaged
inventory.

## Data for this exercise

Three readers follow different combinations of Fox News and CNN. We use
the same day of news, 26 August 2026 UTC, to draw five articles for
reader A, four for B and three for C.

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

## Preview a day for three readers

The snapshot contains every eligible URL for these diets across the full
UTC day. The preview returns assignments and leaves the page table
empty.

``` r
# Use the same ID in the list of diets and the vector of daily counts.
diets <- list(A = c("foxnews.com", "cnn.com"), B = "foxnews.com", C = "cnn.com")
k <- c(A = 5, B = 4, C = 3)
snapshot <- news_example$inventory
c(archives = nrow(snapshot$coverage), eligible = nrow(snapshot$articles))
```

    ## archives eligible
    ##       96      207

``` r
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

``` r
is.null(preview$pages)
```

    ## [1] TRUE

### What did each reader draw?

``` r
# A cross-tabulation shows which publishers supplied the requested draws.
table(preview$assignments$reader, preview$assignments$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##   A       2           3
    ##   B       0           4
    ##   C       3           0

``` r
# Show the first assignment for each reader, in input order.
first <- subset(preview$assignments, draw == 1)
knitr::kable(first[c("reader", "draw", "archive_id", "publisher")], row.names = FALSE)
```

| reader | draw | archive_id     | publisher   |
|:-------|-----:|:---------------|:------------|
| A      |    1 | 20260826233000 | foxnews.com |
| B      |    1 | 20260826201500 | foxnews.com |
| C      |    1 | 20260826120000 | cnn.com     |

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

## Inspect the shared pages

The package includes the measured outcome of each of the 11 requests.
The offline example checks that the new draw matches the saved
assignments. Live mode measures the pages again and also returns their
text.

``` r
if (params$live) {
  set.seed(7)
  out <- collect_sample("2026-08-26", diets, k, inventory = snapshot,
                        fetch = TRUE, workers = 2L)
  out$pages$characters <- nchar(out$pages$text)
} else {
  out <- news_example$sample
  stopifnot(identical(preview$assignments$url, out$assignments$url))
}
c(assignments = nrow(out$assignments), pages = nrow(out$pages),
  extracted = sum(!is.na(out$pages$characters)), failures = sum(!is.na(out$pages$error)))
```

    ## assignments       pages   extracted    failures
    ##          12          11          11           0

## Save and reopen the two tables

``` r
# A temporary file keeps repeated renders from overwriting research data.
path <- tempfile(fileext = ".rds")
saveRDS(out, path)
saved <- readRDS(path)
names(saved)
```

    ## [1] "assignments" "pages"

``` r
identical(saved, out)
```

    ## [1] TRUE

``` r
# Inspect the first two measured page lengths after reopening.
knitr::kable(saved$pages[1:2, c("characters", "error")], row.names = FALSE)
```

| characters | error |
|-----------:|:------|
|       7088 | NA    |
|       1275 | NA    |

If you already approved a preview, use
`fetch_sample(preview$assignments, workers = 2L)` to keep those exact
draws. The default of one worker avoids process startup for small jobs.
Two workers can help here because two publishers are represented. Higher
settings cannot add parallelism for this diet.
