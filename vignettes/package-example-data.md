Package example data
================

The four workflow guides use the same dataset, `news_example`. This
guide shows what is saved in each part, how the archive records became a
pool of eligible articles, and how two readers can share a page. You can
run the entire guide offline.

## Load the example and inspect the totals

The example covers 26 August 2026 UTC. It includes a single reader who
draws five articles and a separate sample of three readers who draw
five, four and three articles respectively.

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

## Inventory for the day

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

## How the draw works

The `archive_id` comes from the archive filename. For example,
`20260826001500.gkg.csv.zip` identifies the 00:15 UTC archive on 26
August 2026. Each URL keeps its first matching archive ID. The timestamp
records archive inclusion, not publication time.

**We sample distinct URLs across the entire day.** We combine the
location matches from all 96 archives, remove duplicate URLs and apply
each reader’s diet. We never draw archives or impose a quota per
archive. By default, each eligible URL has the same chance on each draw
while it remains in the pool. Each reader starts with a fresh pool.

## Individual results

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

## Sample assignments and pages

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

## Reproduce this guide

With newsdragger 0.1.2 or later, knitr, rmarkdown and Pandoc installed,
run
`rmarkdown::render("vignettes/package-example-data.Rmd", "github_document")`
from the repository root.
