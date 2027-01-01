Wiki-event dragging evaluation
================

[Package README](../README.md#wiki-event-dragging) · [Usage
vignette](../vignettes/wiki-events.md) · [Report source](README.Rmd) ·
[Collection code](collect.R) · [Scale test](scale.R)

This report evaluates title matching, retrieval of dated event records,
false positives and multilingual coverage. Each check has a separate
denominator. A discovered article can contain no exact dates.

## Replicate the evaluation

Clone the repository and run the commands below from its root. Use R 4.1
or later and Pandoc. Install the report dependencies once.

``` r
install.packages(c("knitr", "rmarkdown"))
```

**Recompute the published tables offline** from the [bundled
measurements](../inst/wiki/benchmark.rds) and [previous
measurements](baseline.rds). This step needs no API calls or installed
copy of NewsDragger.

``` sh
Rscript evaluation/render.R
```

**Repeat the article collection** with the checked-out package code.
Install the dependencies listed in [DESCRIPTION](../DESCRIPTION) first.
For example, use the following commands in R.

``` r
install.packages("remotes")
remotes::install_local(".", upgrade = "never", dependencies = NA)
```

Then run the following in a terminal.

``` sh
Rscript evaluation/collect.R
Rscript evaluation/render.R live
```

The live run uses the [reference URL
file](../wikipedia_event_page_urls.txt) and public Wikipedia and
Wikidata endpoints. Expect hundreds of requests. Results, a copy of the
R session information and the new report are saved under
`local-results/wiki-evaluation/`. The published data remain unchanged.
Successful requests are cached. Choose a new `WIKI_BENCH_CACHE`
directory for a fresh run. The same selection rule is reproducible, but
current revisions, category memberships and language links can change.
Article HTML is kept only in the local cache. The frozen measurements
support rescoring, not a byte-for-byte reconstruction of the live web.

## English reference inventory

All 14,227 distinct supplied URLs were used to assess geographic
matching. The labels informed the geography rules. Treat the results as
fit to this inventory. Unsupported historical names remain unmatched to
avoid assigning modern borders without evidence.

``` r
with(audit$inventory, c(urls = length(place), labels = length(unique(place)),
                        earliest = min(year), latest = max(year),
                        matched = sum(matched), unmatched = sum(!matched)))
```

    ##      urls    labels  earliest    latest   matched unmatched
    ##     14227       336       301      2028     13762       465

## How often does a page yield dated events?

We ranked the URLs by a SHA-256 digest of a fixed prefix and the URL.
The prefix is `newsdragger-eval-1:`. The first 50 pages were reserved
for development. The next 200 form the English evaluation sample. Each
URL has equal weight regardless of page length. We fetched these pages
directly, including ones whose place could not be assigned a current ISO
code. The bundled results retain the URLs and revision IDs. The
following calculations run offline.

``` r
en <- audit$english
stopifnot(nrow(en) == 200L, !anyDuplicated(en$url))
range(en$year)
```

    ## [1] 1113 2027

``` r
interval <- function(x) {
  observed <- x[!is.na(x)]
  n <- length(observed)
  hits <- sum(observed)
  ci <- binom.test(hits, n)$conf.int
  data.frame(hits, tested = n, percent = round(100 * hits / n, 1),
             lower = round(100 * ci[1], 1), upper = round(100 * ci[2], 1))
}
rbind(geography = interval(en$matched),
      exact_english_sitelink = interval(en$sitelink),
      dated_output = interval(en$events > 0))
```

    ##                        hits tested percent lower upper
    ## geography               196    200      98  95.0  99.5
    ## exact_english_sitelink  200    200     100  98.2 100.0
    ## dated_output            162    200      81  74.9  86.2

``` r
sum(en$events)
```

    ## [1] 2413

The 95% binomial intervals are exact under independent Bernoulli
sampling and approximate guides for similar page samples. They do not
account for shared country templates. An English sitelink check starts
from the known title. It does not test whether a country code alone
would find the page. A page may contain no explicit day, so zero dated
records can be correct.

For an extraction check, a second, narrower pattern reads simple English
day-month and month-day labels in flat Events bullets. A hit requires
the same date and the first 12 description characters. This checks
consistency on an automatically selected subset. It does not measure
recall for all historic events or verify factual accuracy.

``` r
c(checked = sum(en$controls), recovered = sum(en$recovered),
  percent = round(100 * sum(en$recovered) / sum(en$controls), 1))
```

    ##   checked recovered   percent
    ##    1546.0    1536.0      99.4

``` r
subset(en, recovered < controls, select = c(id, year, controls, recovered))
```

    ##      id year controls recovered
    ## 6    56 2017       15        14
    ## 48   98 2022        2         1
    ## 75  125 2026        4         2
    ## 92  142 1917        8         6
    ## 193 243 2017       13        11
    ## 199 249 1955        6         4

## How often do we accept the wrong thing?

The original list has no known negatives. We therefore check three
different failure modes. Each row below reports false accepts, so
smaller is better.

- For 60 countries, probe the year before the earliest supplied page.
  Keep only exact titles the Wikipedia API confirmed missing after
  following redirects. Run English annual discovery and flag any
  suggested candidate for review. An alternative title could be valid.
- Check the offline URL matcher against distinct linked topic titles,
  including elections, sports and culture.
- Isolate birth and death lists from the sampled pages. Check whether
  the event parser admits any entries from these controls.

``` r
table(audit$absent$outcome)
```

    ##
    ## rejected
    ##       53

``` r
completed <- subset(audit$absent, outcome != "incomplete")
rbind(missing_title = interval(completed$outcome == "candidate"),
      topic_title = interval(audit$negatives$status == "available"),
      excluded_section = interval(en$leaked))
```

    ##                  hits tested percent lower upper
    ## missing_title       0     53       0     0   6.7
    ## topic_title         0    160       0     0   2.3
    ## excluded_section    0    152       0     0   2.4

Even zero observed mistakes leaves uncertainty. These are targeted
controls. Their frequencies and intervals cannot establish precision on
the entire web, so we do not combine them into a single F1 score.

## Which other editions can we find and parse?

The English pages supplied links to other Wikipedia editions. Compare
those rendered links against Wikidata sitelinks, excluding non-article
namespaces like categories and portals. Spanish annual pages in the
Anexo namespace are retained. The two sources share underlying data, so
agreement is a consistency check. Unlinked articles remain invisible to
this comparison.

``` r
links <- subset(audit$editions, article)
table(links$linked)
```

    ##
    ## TRUE
    ##  300

``` r
tested <- subset(links, sampled)
tested$dated <- as.integer(tested$events > 0)
tested$downloaded <- as.integer(!is.na(tested$events))
tested$pages <- 1L
tested$dated[is.na(tested$dated)] <- 0L
by_language <- aggregate(cbind(pages, downloaded, dated) ~ language + preset,
                         data = tested, FUN = sum)
knitr::kable(by_language[order(by_language$language), ], row.names = FALSE)
```

| language | preset | pages | downloaded | dated |
|:---------|:-------|------:|-----------:|------:|
| ar       | TRUE   |    12 |         12 |     2 |
| azb      | FALSE  |    12 |         12 |     0 |
| bn       | TRUE   |     1 |          1 |     1 |
| ckb      | TRUE   |     3 |          3 |     0 |
| cy       | TRUE   |     1 |          1 |     1 |
| es       | TRUE   |     9 |          9 |     8 |
| fa       | TRUE   |     3 |          3 |     2 |
| fr       | TRUE   |    12 |         12 |    12 |
| ha       | TRUE   |     1 |          1 |     1 |
| he       | TRUE   |     9 |          9 |     8 |
| hy       | TRUE   |     2 |          2 |     2 |
| id       | TRUE   |     1 |          1 |     1 |
| ja       | TRUE   |     4 |          4 |     4 |
| ka       | TRUE   |    12 |         12 |    12 |
| ko       | TRUE   |     1 |          1 |     1 |
| lv       | TRUE   |     1 |          1 |     1 |
| pnb      | TRUE   |     1 |          1 |     1 |
| ps       | TRUE   |     1 |          1 |     1 |
| pt       | TRUE   |     8 |          8 |     8 |
| ru       | TRUE   |     3 |          3 |     3 |
| sq       | TRUE   |     1 |          1 |     0 |
| ta       | TRUE   |     2 |          2 |     0 |
| th       | TRUE   |     2 |          2 |     2 |
| tr       | TRUE   |     1 |          1 |     1 |
| ur       | TRUE   |     9 |          9 |     4 |
| vi       | TRUE   |     2 |          2 |     2 |
| zh       | TRUE   |     5 |          5 |     5 |

``` r
colSums(tested[c("pages", "downloaded", "dated")])
```

    ##      pages downloaded      dated
    ##        119        119         83

To limit requests, we sampled the first 12 links per edition in the
hashed page order, then excluded non-article targets. A preset means the
package has built-in headings and month names for the edition. Missing
presets count as zero output. This diagnostic sample helped improve
language rules. Many editions have very few examples, and some articles
contain only undated material. Avoid ranking languages by these figures.
For a missed page, inspect the URL and source revision before trying
custom headings, months or calendar settings.

## Compare parser revisions

Pair by URL, English parent and Wikipedia revision, so a change in the
source is not counted as an improvement. The baseline predates the new
heading variants, month forms, punctuation rules and split-list
handling. The comparison is a development check. We inspected
multilingual misses while developing the changes. A page counts as
successful if at least one dated item was returned. This does not
certify every returned item.

``` r
paired <- merge(subset(baseline$editions, sampled & article & !is.na(revision)),
                subset(audit$editions, sampled & article & !is.na(revision)),
                by = c("parent", "url", "revision", "language"),
                suffixes = c("_before", "_after"))
with(paired, c(same_revision = nrow(paired), before = sum(events_before > 0),
               after = sum(events_after > 0),
               gained = sum(events_before == 0 & events_after > 0),
               lost = sum(events_before > 0 & events_after == 0)))
```

    ## same_revision        before         after        gained          lost
    ##           119            66            83            17             0

``` r
table(subset(paired, events_before == 0 & events_after > 0)$language)
```

    ##
    ##  bn  fr  ha  he  hy  ka pnb  ps  zh
    ##   1   1   1   7   1   1   1   1   3

Some remaining pages contain only incumbents, births, deaths or undated
material. Others have no built-in language preset or use layouts that
the parser misses. Review the stored URLs and revision IDs to
distinguish those cases. Do not interpret the change as out-of-sample
accuracy.

## Small and large collections

Run the offline checks from the repository root with this version of
NewsDragger installed.

``` sh
Rscript tests/wiki.R
Rscript evaluation/scale.R
```

The [small fixtures](../tests/wiki.R) compare in-memory and streamed
results, including dates, duplicate IDs and a simulated failure. The
[load test](scale.R) supplies generated HTML for 2,101 requests in
batches of 64. It asserts 20,000 distinct event rows, 1,000 duplicate
rows and one reported download failure. It prints the elapsed time on
your machine. This tests processing and export, not live API throughput.
