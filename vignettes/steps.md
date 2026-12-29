Single persona example, step by step
================

To regenerate this page from the repository root with newsdragger 0.1.2
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/steps.Rmd", "github_document")`. The
default run is offline. Add `params = list(live = TRUE)` to the render
call to download missing archives and request selected pages.

How might a US reader who follows Fox News and CNN encounter five
stories on 26 August 2026? We model five opportunities to read. A draw
says nothing about actual readership.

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

## 1. Define the reader and time window

``` r
day <- "2026-08-26"
# The diet lists allowed domains. It sets no quota for either outlet.
reader <- list(country = "US", diet = c("foxnews.com", "cnn.com"), k = 5L)
archives <- archive_urls(day)
# Check both ends of the window before downloading anything.
basename(archives[c(1, length(archives))])
```

    ## [1] "20260826000000.gkg.csv.zip" "20260826234500.gkg.csv.zip"

## 2. Read the metadata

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

Inspect the first three archive counts and one eligible metadata row.
The snapshot keeps the match counts for every source before applying the
diet.

``` r
head(inventory$coverage, 3)
```

    ##       archive_id matches
    ## 1 20260826000000     659
    ## 2 20260826001500     657
    ## 3 20260826003000     660

``` r
first_match <- head(candidates(inventory, reader$diet), 1)
knitr::kable(first_match[c("archive_id", "publisher")], row.names = FALSE)
```

| archive_id     | publisher   |
|:---------------|:------------|
| 20260826001500 | foxnews.com |

## 3. Check every archive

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
knitr::kable(draw[c("archive_id", "publisher")], row.names = FALSE)
```

| archive_id     | publisher   |
|:---------------|:------------|
| 20260826010000 | foxnews.com |
| 20260826101500 | foxnews.com |
| 20260826210000 | foxnews.com |
| 20260826200000 | cnn.com     |
| 20260826101500 | foxnews.com |

``` r
# Inspect a selected URL without contacting the publisher.
draw$url[1]
```

    ## [1] "https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb"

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

The offline table uses the recorded character counts for the original
seed-26 draw. A live run measures the current pages instead.

``` r
if (params$live) {
  result <- fetch_articles(draw)
  characters <- nchar(result$text)
  errors <- result$error
} else {
  # Match by address so a changed draw cannot inherit another page's outcome.
  recorded <- news_example$individual
  position <- match(draw$url, recorded$url)
  stopifnot(!anyNA(position))
  characters <- recorded$characters[position]
  errors <- recorded$error[position]
}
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

A successful parse can include a paywall or unrelated paragraphs. Here
is how the same helper handles a small page offline.

``` r
# The article element takes precedence over the navigation paragraph.
page <- xml2::read_html("<p>Menu</p><article><p>First paragraph.</p></article>")
article_text(page)
```

    ## [1] "First paragraph."

``` r
# A document with no paragraphs returns missing text.
article_text(xml2::read_html("<div>Menu only</div>"))
```

    ## [1] NA
