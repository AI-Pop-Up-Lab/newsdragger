Multi-persona example, step by step
================

Build a day of news for three readers who follow different combinations
of Fox News and CNN. **Multi-persona** means each reader draws from a
fresh pool. **Step by step** means we separate building the inventory,
assigning articles and retrieving shared pages so you can inspect each
decision.

We’ll follow one article from two readers’ assignments to a single
retrieval result, then reconstruct reader B’s four draws in order.

This guide uses the bundled day of news and runs offline by default. See
[Package example
data](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/vignettes/package-example-data.md)
for a tour of `news_example` and the recorded measurements.

## Run the workflow

We’ll check the shared inventory, assign URLs independently to each
reader and count the distinct pages to retrieve. Then we’ll use the page
table to look up all four of reader B’s results.

We pool distinct URLs across all 96 archives for the UTC day. Each
reader draws uniformly without replacement from their eligible URLs by
default. The `archive_id` records the first matching archive for each
URL.

### 1. Share one day of metadata

Three readers share the US location filter on 26 August 2026 UTC. The
bundled inventory covers all 96 archives and both sources they follow.

``` r
library(newsdragger)
# An optional local RDS holds the original responses, including text.
stopifnot(!(params$live && nzchar(params$recording)))
saved_run <- if (nzchar(params$recording)) readRDS(params$recording) else news_example
day <- "2026-08-26"
inventory <- news_example$inventory
# Check that the timestamps match this exact day in archive order.
expected <- substr(basename(archive_urls(day)), 1, 14)
stopifnot(identical(inventory$coverage$archive_id, expected))
publishers(inventory)
```

    ##     publisher count
    ## 1 foxnews.com   105
    ## 2     cnn.com   102

For a new date or different sources, replace the snapshot with a single
live inventory before sampling. Run separate groups for different
countries.

``` r
if (params$live) {
  # Download GDELT metadata once for the group.
  inventory <- build_inventory(day, "US", cache = "~/gdelt-cache")
}
c(archives = nrow(inventory$coverage), matching_rows = sum(inventory$coverage$matches))
```

    ##      archives matching_rows
    ##            96         56370

### 2. Supply diets and counts by reader ID

Check the requested count against the number of eligible URLs for each
reader. Sampling without replacement requires at least that many URLs.

``` r
# A follows both sources. B and C each follow one.
diets <- list(A = c("foxnews.com", "cnn.com"), B = "foxnews.com", C = "cnn.com")
k <- c(A = 5, B = 4, C = 3)
# Inspect the number of eligible URLs before drawing.
available <- vapply(diets, function(diet) nrow(candidates(inventory, diet)), integer(1))
data.frame(available, requested = k)
```

    ##   available requested
    ## A       207         5
    ## B       105         4
    ## C       102         3

### 3. Draw independently and measure overlap

Use `assign_articles()` to generate one row per draw. Count assignments
by reader and publisher, then find URLs selected by more than one
reader.

``` r
# Set one seed for the entire group. Keep the reader order stable.
set.seed(7)
assigned <- assign_articles(inventory, diets, k)
table(assigned$reader, assigned$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##   A       2           3
    ##   B       0           4
    ##   C       3           0

``` r
# Count repeated URLs across readers without dropping any assignments.
uses <- table(assigned$url)
c(assignments = nrow(assigned), pages = length(uses))
```

    ## assignments       pages
    ##          12          11

``` r
shared <- names(uses[uses > 1])
assigned[assigned$url %in% shared, c("reader", "draw", "publisher")]
```

    ##   reader draw   publisher
    ## 1      A    1 foxnews.com
    ## 8      B    3 foxnews.com

``` r
shared
```

    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"

Seed 7 illustrates overlap. A’s first draw and B’s third draw have the
same URL. We retain all 12 assignments and queue 11 pages.

#### Inspect all 12 assignments

Each row records one reader’s draw. The `draw` counter restarts for each
reader. R prints the full URL column separately when it exceeds the
console width. Row names connect the columns in each part of the output.

``` r
dim(assigned)
```

    ## [1] 12  5

``` r
vapply(assigned, typeof, character(1))
```

    ##      reader        draw  archive_id   publisher         url
    ## "character"   "integer" "character" "character" "character"

``` r
assigned
```

    ##    reader draw     archive_id   publisher
    ## 1       A    1 20260826233000 foxnews.com
    ## 2       A    2 20260826120000 foxnews.com
    ## 3       A    3 20260826024500     cnn.com
    ## 4       A    4 20260826014500 foxnews.com
    ## 5       A    5 20260826100000     cnn.com
    ## 6       B    1 20260826201500 foxnews.com
    ## 7       B    2 20260826114500 foxnews.com
    ## 8       B    3 20260826233000 foxnews.com
    ## 9       B    4 20260826043000 foxnews.com
    ## 10      C    1 20260826120000     cnn.com
    ## 11      C    2 20260826054500     cnn.com
    ## 12      C    3 20260826054500     cnn.com
    ##                                                                                                                                         url
    ## 1                                      https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing
    ## 2                                                             https://radio.foxnews.com/2026/08/26/is-foreign-cash-influencing-influencers/
    ## 3                                                                   https://edition.cnn.com/2026/08/25/science/spacex-launch-site-louisiana
    ## 4                              https://www.foxnews.com/politics/democratic-newcomer-scores-runoff-upset-oklahoma-vows-impeach-trump-elected
    ## 5                                       https://www.cnn.com/2026/08/26/middleeast/former-israeli-hostage-evyatar-david-hamas-captivity-intl
    ## 6                                https://www.foxnews.com/us/illegal-immigrant-charged-abusing-kids-setting-fire-house-mental-health-defense
    ## 7                       https://www.foxnews.com/entertainment/dolly-parton-life-own-words-smoky-mountains-poverty-country-music-immortality
    ## 8                                      https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing
    ## 9  https://www.foxnews.com/outkick-analysis/newly-released-texts-confirm-anthony-fauci-other-experts-always-knew-mask-mandates-wouldnt-work
    ## 10                                                                           https://edition.cnn.com/science/ganges-shark-indonesia-spc-c2e
    ## 11                                                          https://us.cnn.com/2026/08/26/business/iran-sanctions-treasury-economic-outcast
    ## 12                                                        https://www.cnn.com/2026/08/25/politics/south-carolina-georgia-oklahoma-takeaways

A’s first draw and B’s third draw share a URL. Even when two rows share
an archive ID and publisher, only an exact URL match identifies a shared
page.

#### Estimate page retrieval time

Two seconds per page is an illustrative assumption. Replace it with
elapsed seconds divided by pages attempted in a comparable serial run.
The estimate excludes archive processing and worker startup.

``` r
# Estimate from the existing draw without making any new requests.
estimate_fetch(assigned, seconds_per_page = 2, workers = 2L)
```

    ##   reader pages solo_seconds ready_seconds
    ## 1      A     5           10             6
    ## 2      B     4            8            12
    ## 3      C     3            6            10

The last page for A finishes at an estimated 6 seconds, B at 12 and C at
10. The batch returns together at roughly 12 seconds. The queues share
work, so adding reader times would overstate elapsed time.

### 4. Inspect the shared pages

The package includes the measured outcome of each of the 11 requests.
The offline example checks that the new draw matches the saved
assignments. Live mode measures the pages again and also returns their
text.

``` r
if (params$live) {
  out <- fetch_sample(assigned, workers = 2L)
  out$pages$characters <- nchar(out$pages$text)
} else {
  out <- saved_run$sample
  stopifnot(identical(assigned$url, out$assignments$url))
}
c(assignments = nrow(out$assignments), pages = nrow(out$pages),
  extracted = sum(!is.na(out$pages$characters)), failures = sum(!is.na(out$pages$error)))
```

    ## assignments       pages   extracted    failures
    ##          12          11          11           0

#### Inspect the returned list and all 11 page results

`out$assignments` preserves draw order. `out$pages` has one row per
distinct URL. The bundled data includes lengths, errors and opening
paragraphs. A live fetch or full recording also includes `text`. Check
the column types and count how many assignments use each page.

``` r
names(out)
```

    ## [1] "assignments" "pages"

``` r
vapply(out$pages, typeof, character(1))
```

    ##             url           error      characters first_paragraph
    ##     "character"     "character"       "integer"     "character"

``` r
# Check that we can resolve every draw and that no URL was fetched twice.
positions <- match(out$assignments$url, out$pages$url)
stopifnot(!anyNA(positions), !anyDuplicated(out$pages$url))
# Index the counts in the same order as the page rows.
tabulate(positions, nbins = nrow(out$pages))
```

    ##  [1] 2 1 1 1 1 1 1 1 1 1 1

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
for (i in seq_len(nrow(out$pages))) {
  row <- out$pages[i, ]
  if ("text" %in% names(row)) {
    print(as.list(row[setdiff(names(row), "text")]))
    cat(row$text, "\n")
  } else {
    print(as.list(row))
  }
}
```

    ## $url
    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7088
    ##
    ## $first_paragraph
    ## [1] "Dolly Parton, the Grammy-winning singer, songwriter and philanthropist whose career spanned over six decades, has died at age 80."
    ##
    ## $url
    ## [1] "https://radio.foxnews.com/2026/08/26/is-foreign-cash-influencing-influencers/"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 1275
    ##
    ## $first_paragraph
    ## [1] "A sweeping crackdown on hidden foreign funding could soon force social media influencers to expose who is paying them to shape American politics following newly introduced House legislation.Congresswoman Anna Paulina Luna (R-FL)joins to discuss the Foreign Agents Registration Act and how overseas adversaries manufacture political polarization, why her new bill has gained strong bipartisan support, and how the Department of Justice plans to enforce compliance."
    ##
    ## $url
    ## [1] "https://edition.cnn.com/2026/08/25/science/spacex-launch-site-louisiana"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5325
    ##
    ## $first_paragraph
    ## [1] "SpaceX on Tuesday unveiled plans to construct a massive, $100 billion spaceport in Louisiana, where the company plans to launch its gargantuan Starship rocket thousands of times per year."
    ##
    ## $url
    ## [1] "https://www.foxnews.com/politics/democratic-newcomer-scores-runoff-upset-oklahoma-vows-impeach-trump-elected"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 4076
    ##
    ## $first_paragraph
    ## [1] "Rep. John James, R-Mich., joins 'Saturday in America' to discuss Michigan Senate candidate Abdul El-Sayed's controversial comments and state charges against noncitizens who voted."
    ##
    ## $url
    ## [1] "https://www.cnn.com/2026/08/26/middleeast/former-israeli-hostage-evyatar-david-hamas-captivity-intl"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5811
    ##
    ## $first_paragraph
    ## [1] "One year ago, Evyatar David appeared in a Hamas propaganda video, weak and skeletal, gripping a shovel in a concrete tunnel and digging what he said was his own grave."
    ##
    ## $url
    ## [1] "https://www.foxnews.com/us/illegal-immigrant-charged-abusing-kids-setting-fire-house-mental-health-defense"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 4937
    ##
    ## $first_paragraph
    ## [1] "Meliza Campos-Sanchez was arrested on arson, child abuse and child neglect charges after a fire at her Miami, Florida home. (Instagram / @melizacsanchez)"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/entertainment/dolly-parton-life-own-words-smoky-mountains-poverty-country-music-immortality"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 12202
    ##
    ## $first_paragraph
    ## [1] "Fox News senior national correspondent William La Jeunesse goes through the legacy of country music legend Dolly Parton on 'The Story.'"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/outkick-analysis/newly-released-texts-confirm-anthony-fauci-other-experts-always-knew-mask-mandates-wouldnt-work"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 9286
    ##
    ## $first_paragraph
    ## [1] "Newly obtained text messages from Dr. Anthony Fauci's device reveal private concerns about the safety of the COVID-19 vaccine during pregnancy, according to Sen. Ron Johnson. The documents contradict Fauci's public claims that the vaccine was safe and effective."
    ##
    ## $url
    ## [1] "https://edition.cnn.com/science/ganges-shark-indonesia-spc-c2e"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7911
    ##
    ## $first_paragraph
    ## [1] "EDITOR’S NOTE:  Call to Earth is a CNN editorial series committed to reporting on the environmental challenges facing our planet, together with the solutions. Rolex’s Perpetual Planet Initiative has partnered with CNN to drive awareness and education around key sustainability issues and to inspire positive action."
    ##
    ## $url
    ## [1] "https://us.cnn.com/2026/08/26/business/iran-sanctions-treasury-economic-outcast"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5519
    ##
    ## $first_paragraph
    ## [1] "Iran’s status as an economic outcast is nothing new. It’s been a pariah in the eyes of much of the world for literally decades."
    ##
    ## $url
    ## [1] "https://www.cnn.com/2026/08/25/politics/south-carolina-georgia-oklahoma-takeaways"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7666
    ##
    ## $first_paragraph
    ## [1] "President Donald Trump demonstrated his might with Republican primary voters Tuesday in South Carolina, as Darline Graham — the sister of the late Sen. Lindsey Graham and the president’s pick in the state’s special Senate primary runoff — claimed the GOP nomination."

The recorded result for page 1 contains 7,088 characters and serves two
assignments. An `NA` error means no extraction error was recorded. A
failed page keeps its URL and error message with a missing character
count.

### 5. Match shared results back to reader B

Select B’s assignments and use each URL to find its page. The resulting
four rows should follow B’s original draw order.

``` r
# Matching by URL preserves draw order even if some pages fail.
b <- subset(out$assignments, reader == "B")
positions <- match(b$url, out$pages$url)
b$draw
```

    ## [1] 1 2 3 4

``` r
out$pages[positions, c("url", "characters", "error")]
```

    ##                                                                                                                                        url
    ## 6                               https://www.foxnews.com/us/illegal-immigrant-charged-abusing-kids-setting-fire-house-mental-health-defense
    ## 7                      https://www.foxnews.com/entertainment/dolly-parton-life-own-words-smoky-mountains-poverty-country-music-immortality
    ## 1                                     https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing
    ## 8 https://www.foxnews.com/outkick-analysis/newly-released-texts-confirm-anthony-fauci-other-experts-always-knew-mask-mandates-wouldnt-work
    ##   characters error
    ## 6       4937  <NA>
    ## 7      12202  <NA>
    ## 1       7088  <NA>
    ## 8       9286  <NA>

B’s third draw reuses A’s first page. All 11 URLs returned paragraphs in
the recorded run. A failed request would keep its assignment and record
an error instead of a character count.

## Reproduce this guide

For all extracted paragraphs, follow the [local recording
instructions](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text).
Pass the absolute file path as `params = list(recording = path)` to
render the same responses without new publisher requests.

To regenerate this page from the repository root with newsdragger 0.1.6
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-steps.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to download missing archives and request selected pages.
