Multi-persona example
================

What changes when several readers follow the same outlets? In this
**multi-persona** example, three readers share one day of news but each
has a separate diet and daily target. We pass all three to
`collect_sample()` in one call.

We’ll inspect the 12 assignments, trace them to 11 distinct pages and
see why two readers can share a page without losing either assignment.

This guide uses the bundled day of news and runs offline by default. See
[Package example
data](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/vignettes/package-example-data.md)
for a tour of `news_example` and the recorded measurements.

## Run the workflow

We’ll give `collect_sample()` two inputs keyed by reader ID. The list
`diets` sets the allowed sources and the vector `k` sets the daily
counts. We’ll check the returned assignments before examining shared
pages.

We pool distinct URLs across all 96 archives for the UTC day. Each
reader draws uniformly without replacement from their eligible URLs by
default. The `archive_id` records the first matching archive for each
URL.

### Preview a day for three readers

The snapshot contains every eligible URL for these diets across the full
UTC day. The preview returns assignments and leaves the page table
empty.

``` r
library(newsdragger)
# An optional local RDS holds the original responses, including text.
stopifnot(!(params$live && nzchar(params$recording)))
saved_run <- if (nzchar(params$recording)) readRDS(params$recording) else news_example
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

### What does the preview contain?

`collect_sample()` returns a list. With retrieval disabled, the first
element contains all assignments and the second is `NULL`. Inspect the
list before comparing the publisher mix across readers.

``` r
names(preview)
```

    ## [1] "assignments" "pages"

``` r
preview$pages
```

    ## NULL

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

### Inspect all 12 assignments

Each row records one reader’s draw. The `draw` counter restarts for each
reader. R prints the full URL column separately when it exceeds the
console width. Row names connect the columns in each part of the output.

``` r
dim(preview$assignments)
```

    ## [1] 12  5

``` r
vapply(preview$assignments, typeof, character(1))
```

    ##      reader        draw  archive_id   publisher         url
    ## "character"   "integer" "character" "character" "character"

``` r
preview$assignments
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

### Inspect the shared pages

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
  out <- saved_run$sample
  stopifnot(identical(preview$assignments$url, out$assignments$url))
}
c(assignments = nrow(out$assignments), pages = nrow(out$pages),
  extracted = sum(!is.na(out$pages$characters)), failures = sum(!is.na(out$pages$error)))
```

    ## assignments       pages   extracted    failures
    ##          12          11          11           0

### Inspect the returned list and all 11 page results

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

### Save and reopen the two tables

Save the complete list and read it back to verify that both tables
survive the round trip, including the order of the assignments.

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
saved$pages[1:2, c("characters", "error")]
```

    ##   characters error
    ## 1       7088  <NA>
    ## 2       1275  <NA>

If you already approved a preview, use
`fetch_sample(preview$assignments, workers = 2L)` to keep those exact
draws. The default of one worker avoids process startup for small jobs.
Two workers can help here because two publishers are represented. Higher
settings cannot add parallelism for this diet.

## Reproduce this guide

For all extracted paragraphs, follow the [local recording
instructions](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text).
Pass the absolute file path as `params = list(recording = path)` to
render the same responses without new publisher requests.

To regenerate this page from the repository root with newsdragger 0.1.6
or later, knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/sample-one-call.Rmd", "github_document")`.
The default run is offline. Add `params = list(live = TRUE)` to the
render call to request the 11 selected pages using the packaged
inventory.
