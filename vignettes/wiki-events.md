Wiki-event dragging
================

Which events did Wikipedia record in March 2025 for South Carolina and
the Netherlands? We’ll collect two year pages, check which language each
used, filter by date and export the complete corpus as JSON Lines. This
workflow is independent of the news sampling functions.

Run the chunks in order with NewsDragger installed. The default uses a
bundled snapshot and needs no internet connection. Set `params$live` to
`TRUE` after setup to request the current pages. Results may change.

## Choose a country and a subdivision

``` r
library(newsdragger)
if (!exists("params")) params <- list(live = FALSE)
codes <- wiki_codes()
subset(codes$countries, country %in% c("US", "NL"))
```

    ##     country          name language
    ## 166      NL   Netherlands       nl
    ## 233      US United States       en

``` r
subset(codes$regions, region == "US-SC")
```

    ##      region           name language
    ## 4836  US-SC South Carolina       en

``` r
subset(codes$languages, language %in% c("nl", "en"),
       select = c(language, name, section, m3))
```

    ##    language    name        section    m3
    ## 18       en English         Events March
    ## 56       nl   Dutch Gebeurtenissen maart

Use the two-letter country code even when requesting a subdivision. The
regional code includes its country prefix. The language column gives the
default edition for each place. The section and month columns show what
the parser expects in March.

## Audit coverage across countries

Start with the bundled annual pilot. It contains the results of 30
country-year searches. We can check coverage without downloading any
article text. Multiple editions of one year contribute one cell.

``` r
pilot <- wiki_pilot()
coverage <- wiki_coverage(pilot)
table(as.vector(coverage))
```

    ##
    ## alternative       local
    ##          12          18

``` r
nrow(search_wiki_pages(pilot))
```

    ## [1] 136

``` r
plot(coverage)
```

<img src="wiki-events_files/figure-gfm/pilot-coverage-1.png" alt="Six countries have local pages throughout 2023 to 2025. Four have only alternative editions."  />

A local match means the default language was found. An alternative match
means only another edition was found. A missing result means no
candidate matched, incomplete flags an API failure, and unchecked means
the catalogue has no request for that cell. These categories describe
discovery only. For example, inspect the Netherlands rows across years.

``` r
matches <- search_wiki_pages(pilot, countries = "NL", status = NULL)
matches[c("year", "language", "page", "status")]
```

    ##   year language                    page    status
    ## 1 2023       nl                    <NA>   missing
    ## 2 2023       en 2023 in the Netherlands available
    ## 3 2024       nl                    <NA>   missing
    ## 4 2024       en 2024 in the Netherlands available
    ## 5 2024       fr       2024 aux Pays-Bas available
    ## 6 2025       nl                    <NA>   missing
    ## 7 2025       en 2025 in the Netherlands available
    ## 8 2025       fr       2025 aux Pays-Bas available

To build your own inventory and update only a new year, run the
following optional network example. The cache keeps successful API
responses between sessions. The bundled pilot remains unchanged.

``` r
master <- build_wiki_catalogue(c("NL", "JP"), 2023:2025)
master <- update_wiki_catalogue(master, years = 2026)
saveRDS(master, "catalogue.rds", compress = "xz")
plot(wiki_coverage(master))
```

## Use an existing URL list

``` r
known <- wiki_url_catalogue(c(
  "https://en.wikipedia.org/wiki/1840_in_Wales",
  "https://en.wikipedia.org/wiki/2025_in_the_Netherlands",
  "https://en.wikipedia.org/wiki/1951_in_Malaya"
))
known[c("page", "country", "region", "status")]
```

    ##                      page country region    status
    ## 1           1840 in Wales      GB GB-WLS available
    ## 2 2025 in the Netherlands      NL   <NA> available
    ## 3          1951 in Malaya    <NA>   <NA> unmatched

``` r
accepted <- search_wiki_pages(known)
```

With a text file, replace the vector above with
`readLines("pages.txt", encoding = "UTF-8")`. Check unmatched places
before collecting. See the [separate evaluation and replication
guide](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/evaluation/README.md)
for coverage, date checks, false positives and multilingual results.

## Find the Netherlands page before downloading events

The country code `"NL"` identifies a place. The lowercase language code
`"nl"` identifies Dutch Wikipedia. The English title contains “the” and
the Dutch title uses “Nederland”. We can inspect the same labels the
catalogue uses.

``` r
subset(codes$labels, country == "NL" & language %in% c("nl", "en", "fr"))
```

    ##      country language       label
    ## 9913      NL       en Netherlands
    ## 9918      NL       fr    Pays-Bas
    ## 9938      NL       nl   Nederland

Ask for 2025 and use `languages = "all"` to see which editions were
found. The default `include_regions = FALSE` keeps this a national
search. The live branch calls the public Wikimedia APIs without an API
key. The offline branch reads a saved inventory covering two countries.

``` r
cache <- tempfile("wiki-cache-")
if (params$live) {
  index <- wiki_catalogue("NL", 2025, languages = "all", cache = cache)
} else {
  index <- readRDS(system.file("wiki", "catalogue.rds",
                               package = "newsdragger", mustWork = TRUE))
}
nl <- search_wiki_pages(index, countries = "NL", years = 2025, status = NULL)
knitr::kable(nl[c("country", "year", "language", "page", "method", "status")],
             row.names = FALSE)
```

| country | year | language | page                    | method   | status    |
|:--------|-----:|:---------|:------------------------|:---------|:----------|
| NL      | 2025 | nl       | NA                      | NA       | missing   |
| NL      | 2025 | en       | 2025 in the Netherlands | wikidata | available |
| NL      | 2025 | fr       | 2025 aux Pays-Bas       | wikidata | available |

### How the inputs become candidates

1.  The country table supplies the English name and the default
    language. A title rule adds “in the” for NL. The catalogue asks the
    public [Wikidata
    API](https://www.wikidata.org/w/api.php?action=wbgetentities&sites=enwiki&titles=2025%20in%20the%20Netherlands&props=sitelinks&format=json)
    for the language links of `2025 in the Netherlands`. The recorded
    item linked the English title and `2025 aux Pays-Bas` in French.
2.  With no Dutch link, discovery uses the localized label and checks
    `2025 in Nederland` on Wikidata with `sites=nlwiki`. This step also
    runs when no English item was found.
3.  On `nl.wikipedia.org/w/api.php`, it calls `action=query` with
    `list=search` and `srsearch=intitle:2025 Nederland`. It also lists
    article members of `Category:2025 in Nederland` through
    `list=categorymembers`. With monthly discovery enabled it also
    searches the English and French editions for additional pages.
4.  The catalogue compares titles with expected year and month forms,
    ignoring case. A match for a specific election or sports tournament
    does not qualify just because the title contains the year and place.
    It merges duplicate candidates and records unmet requests. A missing
    Dutch result means no accepted match in this search. Check
    `discovery_note` for API failures.

### Find a newly published article

When search and Wikidata lack an annual result, the package also checks
expected titles directly with the Wikipedia API. For example, rerun this
optional query to check for a new Dutch page.

``` r
current <- wiki_catalogue("NL", 2027, languages = "all", cache = cache)
search_wiki_pages(current, languages = "nl", status = NULL)
```

`refresh = TRUE` is the default. It rechecks previous misses and
verifies article revisions before reusing HTML. Set `refresh = FALSE` to
reuse completed requests including negative results. Missing cache
entries still trigger network requests. Setting `resume = FALSE` ignores
previous runs entirely. A saved catalogue never changes until you update
it.

### Filter the inventory offline

`search_wiki_pages()` makes no web requests. Supply a data frame or the
path to one saved with `saveRDS()`. A text query matches the title or
the place name, so searching for “Netherlands” can return a French page.

``` r
saved <- tempfile(fileext = ".rds")
saveRDS(index, saved)
available <- search_wiki_pages(saved, "Netherlands", years = 2025)
available[c("language", "page")]
```

    ##   language                    page
    ## 2       en 2025 in the Netherlands
    ## 3       fr       2025 aux Pays-Bas

``` r
french <- search_wiki_pages(saved, "Pays-Bas", countries = "NL", languages = "fr")
french[c("language", "page")]
```

    ##   language              page
    ## 3       fr 2025 aux Pays-Bas

To collect just the French result, run
`collect_wiki_events(catalogue = french, cache = cache)` if it has rows.
The availability check concerns the page title. Only collection can tell
us which entries have usable dates.

## Collect the two year pages

Now switch to local mode to see the effect of fallback. In live mode, we
reuse the cached Dutch search and add South Carolina. Selecting the
region explicitly removes the US national page from this example.

``` r
if (params$live) {
  states <- wiki_catalogue("US", 2025, include_regions = "US-SC", cache = cache)
  sc <- search_wiki_pages(states, regions = "US-SC", status = NULL)
  local_nl <- wiki_catalogue("NL", 2025, languages = "local", cache = cache, refresh = FALSE)
  batch <- collect_wiki_events(catalogue = rbind(sc, local_nl), cache = cache)
  events <- batch$events
  report <- batch$report
} else {
  snapshot <- function(file) readRDS(system.file("wiki", file,
    package = "newsdragger", mustWork = TRUE))
  events <- snapshot("events-2025.rds")
  report <- snapshot("report.rds")
}
report[c("page", "status", "days", "ranges", "uncertain", "skipped")]
```

    ##                      page    status days ranges uncertain skipped
    ## 5  2025 in South Carolina collected   17      0         0       0
    ## 1 2025 in the Netherlands collected   35      2         0       0

``` r
stopifnot(inherits(events$date, "Date"), !anyNA(events$date),
          !anyDuplicated(events$event_id))
table(events$country)
```

    ##
    ## NL US
    ## 37 17

The snapshot contains 17 South Carolina entries and 37 Dutch national
entries. A country code of US here refers only to the South Carolina
collection. Add `wiki_events(2025, "US")` separately to include national
US events. The same incident can appear on both pages.

## Audit language choice and provenance

``` r
scope <- c("country", "region", "requested_language", "language", "fallback_used")
unique(events[scope])
```

    ##    country region requested_language language fallback_used
    ## 1       US  US-SC                 en       en         FALSE
    ## 18      NL   <NA>                 nl       en          TRUE

``` r
unique(events[c("country", "revision_id", "source_revision")])
```

    ##    country revision_id                                       source_revision
    ## 1       US  1387289321 https://en.wikipedia.org/w/index.php?oldid=1387289321
    ## 18      NL  1360673786 https://en.wikipedia.org/w/index.php?oldid=1360673786

The English Netherlands article had no linked Dutch edition when the
snapshot was collected. The live call warned and used English. A missing
link doesn’t rule out an independently maintained page. The offline
snapshot preserves the fallback flag. Inspect it before pooling texts
for a language-specific search.

For a live run, choose one of these alternatives. The strict call can
stop when the requested edition is unavailable, so these examples are
excluded from the default run.

``` r
wiki_events(2025, "NL", fallback = FALSE)
wiki_events(2025, "NL", language = "en")
wiki_events(2025, "NL", language = "fr", page = "2025 aux Pays-Bas")
```

An explicit page title bypasses language discovery. Check the article’s
year and geographic scope yourself. For a different heading, supply
`section`, for example `section = "Événements"`. Use `months` to supply
twelve month names in calendar order if the edition uses different
forms.

## Date and time defaults

Both collection functions default to `date_order = "auto"`. The parser
accepts named months in either order, year-first numeric dates and
numeric pairs with only one valid interpretation. It skips ambiguous
pairs such as `03/04` with a diagnostic. Set `date_order = "dmy"` for 3
April or `"mdy"` for March 4. Split sources with conflicting conventions
into separate calls. Invalid dates are rejected. Missing years use the
requested source year.

The default calendar is Gregorian. For an explicit non-Gregorian page
use `wiki_events()` with the source year, article title and
`calendar = "persian"`, `"islamic-civil"` or `"buddhist"`. Civil Islamic
dates can differ from observed ones.

A leading 12-hour or 24-hour clock in the description is recorded as
`HH:MM` or `HH:MM:SS`. Explicit UTC, GMT, Z and numeric offsets are
retained. A missing clock or zone stays missing. The parser leaves the
time in the text, makes no time-zone conversion and never infers a zone
from the country. Times embedded later in prose are not parsed.

``` r
head(events[c("date", "end_date", "precision", "time", "time_zone")], 3)
```

    ##         date   end_date precision time time_zone
    ## 1 2025-03-01 2025-03-01       day <NA>      <NA>
    ## 2 2025-03-02 2025-03-02       day <NA>      <NA>
    ## 3 2025-03-07 2025-03-07       day <NA>      <NA>

## Inspect March and trace one event

``` r
march <- subset(events, end_date >= as.Date("2025-03-01") &
                        date < as.Date("2025-04-01"))
march <- march[order(march$date), ]
knitr::kable(march[c("date", "country", "region", "text")], row.names = FALSE)
```

| date       | country | region | text                                                                                                                                                                                                           |
|:-----------|:--------|:-------|:---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| 2025-03-01 | US      | US-SC  | Grammy nominated singer songwriter Angie Stone is killed in a car accident.                                                                                                                                    |
| 2025-03-02 | US      | US-SC  | 2025 Southeastern United States wildfires                                                                                                                                                                      |
| 2025-03-06 | NL      | NA     | Around 10 structures are destroyed in a fire in Arnhem.                                                                                                                                                        |
| 2025-03-07 | US      | US-SC  | The state of South Carolina carry’s out the execution of Brad Sigmon by firing squad. This was the first execution by firing squad since 2010, when Ronnie Lee Gardner from Utah was executed by firing squad. |
| 2025-03-16 | US      | US-SC  | Grammy nominated singer songwriter Jesse Colin Young dies.                                                                                                                                                     |
| 2025-03-16 | NL      | NA     | The historic Wilhelminatoren collapses in Valkenburg aan de Geul.                                                                                                                                              |
| 2025-03-25 | US      | US-SC  | 2025 South Carolina House of Representatives District 113 special election                                                                                                                                     |
| 2025-03-27 | NL      | NA     | 2025 Amsterdam stabbing attack: A Ukrainian national injures five people in the Sint Nicolaasstraat area in the vicinity of Dam Square in central Amsterdam.                                                   |
| 2025-03-31 | NL      | NA     | The Caribbean guilder replaces the Netherlands Antillean guilder as the currency for Curaçao and Sint Maarten.                                                                                                 |

The region is missing for the national page. Geography describes the
scope of the article. An event mentioned there could have occurred
abroad.

``` r
if (nrow(march)) {
  first <- march[1, ]
  cat(first$event_id, first$text, first$source_revision, sep = "\n")
}
```

    ## ded312099bae99fe133842975d6bce966c62e55ac33c3f1a982297b3903701a4
    ## Grammy nominated singer songwriter Angie Stone is killed in a car accident.
    ## https://en.wikipedia.org/w/index.php?oldid=1387289321

Open the revision URL to check the original entry and its footnotes. The
ID stays stable when the same description, date, geography and language
recur. Editing the description changes the ID.

## Check for gaps

``` r
month <- factor(format(events$date, "%m"), levels = sprintf("%02d", 1:12))
table(month, events$country)
```

    ##
    ## month NL US
    ##    01  2  0
    ##    02  2  0
    ##    03  4  5
    ##    04  1  3
    ##    05  2  1
    ##    06  4  3
    ##    07  2  0
    ##    08  2  2
    ##    09  3  0
    ##    10  4  2
    ##    11  7  1
    ##    12  4  0

A zero can mean that the page had no entries for a month or that the
parser missed them. Two multi-day Netherlands entries have inclusive
start and end dates. Filtering for March above tests for overlap, so a
range beginning in February and ending in March would count.

``` r
subset(events, precision == "range", select = c(date, end_date, text))
```

    ##          date   end_date
    ## 32 2025-06-24 2025-06-25
    ## 50 2025-11-27 2025-12-14
    ##                                                                       text
    ## 32                                              2025 The Hague NATO summit
    ## 50 2025 World Women's Handball Championship in Germany and the Netherlands

With `uncertain = TRUE`, entries without an exact day may appear with
month or year precision. Check `source_month` and `source_year` for
context. Exact date fields remain missing in these records. Review
`report$detail` and `report$discovery_note` when investigating gaps.

## Export and verify the corpus

Use the complete year for export. The temporary filename makes this
chunk safe to rerun. To retain the file, replace `tempfile()` with a new
path in your project. The writer refuses to overwrite an existing file.

``` r
path <- tempfile(fileext = ".jsonl")
write_wiki_events(events, path)
read_events <- function(path) {
  con <- file(path, open = "rb")
  on.exit(close(con))
  jsonlite::stream_in(con, verbose = FALSE)
}
records <- read_events(path)
stopifnot(identical(records$event_id, events$event_id),
          identical(records$date, as.character(events$date)),
          identical(records$text, events$text),
          identical(records$region, events$region))
names(records)
```

    ##  [1] "date"               "end_date"           "precision"
    ##  [4] "source_year"        "source_month"       "calendar"
    ##  [7] "text"               "time"               "time_zone"
    ## [10] "country"            "region"             "requested_language"
    ## [13] "language"           "fallback_used"      "event_id"
    ## [16] "source_url"         "revision_id"        "source_revision"
    ## [19] "attribution"        "license"            "retrieved_at"
    ## [22] "schema_version"

``` r
nrow(records)
```

    ## [1] 54

Each line contains one event. Use `text` for retrieval, `event_id` as
the document key and the date, country, region and language as filters.
Preserve the source, license and revision fields for citations. The JSON
dates are strings. Convert them with `as.Date(records$date)` for date
arithmetic in R.

The bundled descriptions are adapted from English Wikipedia
contributors’ [South
Carolina](https://en.wikipedia.org/w/index.php?oldid=1387289321) and
[Netherlands](https://en.wikipedia.org/w/index.php?oldid=1360673786)
articles under [CC BY-SA
4.0](https://creativecommons.org/licenses/by-sa/4.0/). Dates were
separated, citation markers removed and whitespace normalized.

## Scale up with bounded batches

Small runs return data frames. For thousands of pages use a new
`output_dir` and a persistent cache. The example below is optional
because it downloads articles. Review the catalogue before collecting.

``` r
pages <- search_wiki_pages("catalogue.rds")
large <- collect_wiki_events(catalogue = pages, output_dir = "event-export",
                             cache = "wiki-cache", chunk_size = 64L)
table(large$report$status)
readLines(large$events, n = 1)
```

The output contains events.jsonl, duplicates.jsonl and report.rds. The
function keeps event IDs, catalogue and report in memory while writing
event descriptions in batches. The default batch size is 100 pages. The
final directory appears after a successful run. After an interruption,
rerun with the same cache and `refresh = FALSE` to reuse completed
requests. Parsing restarts from the first page.

## Render from a checkout

With knitr, rmarkdown and Pandoc installed, run the following from the
repository root. Choose `"html_vignette"` for HTML. Add
`params = list(live = TRUE)` for a fresh collection.

``` r
rmarkdown::render("vignettes/wiki-events.Rmd", "github_document",
                  envir = new.env())
```
