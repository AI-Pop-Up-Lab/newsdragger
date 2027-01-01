library(newsdragger)
codes <- wiki_codes()
stopifnot("NA" %in% codes$countries$country,
          all(codes$regions$language %in% codes$languages$language),
          !anyDuplicated(codes$regions$region))
collect <- newsdragger:::wiki_collect
fixture <- function(url, body) xml2::read_html(paste0(
  '<html><head><link rel="canonical" href="', url,
  '"><script>{"wgRevisionId":123}</script></head><body>', body, '</body></html>'),
  encoding = "UTF-8")
fetch <- function(url) {
  if (startsWith(url, "https://nl.")) {
    stopifnot(endsWith(url, "2024_in_Nederland"))
    return(fixture(url, "<h2>Gebeurtenissen</h2><ul><li>29 februari – Café</li></ul>"))
  }
  stopifnot(endsWith(url, "2024_in_the_Netherlands") || endsWith(url, "2024_in_South_Carolina"))
  fixture(url, paste0(
    '<h2>Events</h2><h3>March</h3><ul><li>March 4 – 11 people arrive</li>',
    '<li>February 29<ul><li>One<sup class="reference">[2]</sup></li>',
    '<li>Two</li></ul></li><li>3 March - 24-year-old</li></ul>',
    '<h2>Deaths</h2><ul><li>March 1 - Ignore</li></ul>'))
}
messages <- character()
events <- withCallingHandlers(collect(2024, "NL", fetch = fetch), warning = function(w) {
  messages <<- c(messages, conditionMessage(w))
  invokeRestart("muffleWarning")
})
stopifnot(length(messages) == 1, grepl("Falling back to English", messages),
          all(events$requested_language == "nl"), all(events$language == "en"),
          all(events$fallback_used), identical(events$text, c("One", "Two", "24-year-old", "11 people arrive")),
          all(events$date[1:2] == as.Date("2024-02-29")),
          inherits(try(collect(2024, "NL", fetch = fetch, fallback = FALSE), silent = TRUE), "try-error"),
          inherits(try(collect(2024, "NL", "US-SC", fetch = fetch), silent = TRUE), "try-error"))
en <- collect(2024, "NL", language = "en", fetch = fetch)
sc <- collect(2024, "US", "US-SC", fetch = fetch)
stopifnot(identical(en$event_id, events$event_id), !any(en$fallback_used),
          all(sc$region == "US-SC"), !any(sc$event_id %in% en$event_id))
linked <- function(url) {
  if (startsWith(url, "https://en.")) return(fixture(url,
    '<a hreflang="nl" href="https://nl.wikipedia.org/wiki/2024_in_Nederland">NL</a>'))
  fetch(url)
}
nl <- collect(2024, "NL", fetch = linked)
stopifnot(nl$text == "Café", !nl$fallback_used, nl$language == "nl")
path <- tempfile()
write_wiki_events(rbind(events, en, nl), path)
out <- jsonlite::stream_in(file(path), verbose = FALSE)
stopifnot(nrow(out) == 5, all(is.na(out$region)), out$text[5] == "Café",
          out$date[1] == "2024-02-29", out$revision_id[1] == "123")
unlink(path)

# Month and day headings, definition lists, ranges, tables and precision.
mixed <- function(url) fixture(url, paste0(
  "<h2>Events</h2><h3>March</h3><ul><li>1 – Open</li>",
  "<li>Undated</li><li>March 4–6 – Meeting</li></ul>",
  "<h4>March 8</h4><ul><li>Launch</li></ul>",
  "<dl><dt>March 10</dt><dd>Report</dd></dl>",
  "<table><tr><th>Date</th><th>Event</th></tr>",
  "<tr><td>12 March–2 April</td><td>Tour</td></tr></table>",
  "<h2>Deaths</h2><ul><li>March 9 - ignored</li></ul>"))
items <- collect(2024, "US", fetch = mixed, uncertain = TRUE)
stopifnot(nrow(items) == 6L, sum(items$precision == "range") == 2,
          is.na(items$date[items$text == "Undated"]),
          items$precision[items$text == "Undated"] == "month",
          items$end_date[items$text == "Tour"] == as.Date("2024-04-02"))
persian <- collect(1403, "IR", language = "fa", page = "Example",
  calendar = "persian", fetch = function(url) fixture(url,
    "<h2>رویدادها</h2><ul><li>۱ فروردین – Test</li></ul>"))
stopifnot(persian$date == as.Date("2024-03-20"))
monthly <- collect(2024, "US", page_month = 2L, page = "February",
  fetch = function(url) fixture(url, "<h2>29</h2><ul><li>Leap</li></ul>"))
stopifnot(monthly$date == as.Date("2024-02-29"))

index <- system.file("wiki", "catalogue.rds", package = "newsdragger")
stopifnot(nrow(search_wiki_pages(index, "Netherlands")) == 2,
          nrow(search_wiki_pages(index, "pays-bas")) == 1,
          nrow(search_wiki_pages(index, countries = "NL", status = "missing")) == 1,
          nrow(search_wiki_pages(index, regions = "US-SC", years = 2025)) == 1,
          nrow(search_wiki_pages(index, years = 1999)) == 0)
api <- function(url, json = TRUE) {
  if (grepl("wikidata", url))
    return(list(entities = list(list(sitelinks = list()))))
  if (grepl("nl.wikipedia.org", url) && grepl("search", url))
    return(list(query = list(search = list(list(title = "2024 in Nederland"),
      list(title = "2024 in Nederland in sport")))))
  if (grepl("categorymembers", url))
    return(list(query = list(categorymembers = list(list(title = "maart 2024 in Nederland")))))
  list(query = list())
}
plan <- newsdragger:::wiki_plan("NL", 2024, FALSE, "local", NULL, FALSE, TRUE, api)
stopifnot(nrow(plan) == 2, all(plan$language == "nl"), plan$page_month[2] == 3)
body <- function(url, json) {
  html <- fixture(url, "<h2>Gebeurtenissen</h2><ul><li>1 maart – Test</li></ul>")
  list(html = charToRaw(enc2utf8(as.character(html))), time = "2025-01-03T00:00:00Z")
}
batch <- newsdragger:::wiki_batch(plan, body, FALSE)
stopifnot(nrow(batch$events) == 1, nrow(batch$duplicates) == 1,
          all(batch$report$status == "collected"), all(batch$report$days == 1))
failed <- newsdragger:::wiki_batch(plan, function(...) stop("offline"), FALSE)
stopifnot(!nrow(failed$events), all(failed$report$status == "download_error"))
# Cached requests survive a new session. Refresh checks the revision first.
cache <- tempfile()
url <- "https://en.wikipedia.org/wiki/Test"
request <- function(url, json) {
  if (json) return(list(query = list(pages = list(list(lastrevid = 123)))))
  list(revision = "123")
}
cached <- newsdragger:::wiki_cache(cache, TRUE, FALSE, 0, request)
stopifnot(cached(url, FALSE)$revision == "123")
again <- newsdragger:::wiki_cache(cache, TRUE, FALSE, 0, function(...) stop("offline"))
stopifnot(again(url, FALSE)$revision == "123")
check <- newsdragger:::wiki_cache(cache, TRUE, TRUE, 0, function(url,json) {
  stopifnot(json)
  request(url,json)
})
stopifnot(check(url, FALSE)$revision == "123")

# False matches, aliases, regional scope and time defaults.
paths <- c("2025_in_the_Czech_Republic", "1800_in_Wales", "2024_in_the_United_States",
           "2024_in_music", "2024_in_United_States_sports", "2024_in_Georgia")
index <- wiki_url_catalogue(paste0("https://en.wikipedia.org/wiki/", paths))
stopifnot(identical(index$country[1:3], c("CZ", "GB", "US")), index$region[2] == "GB-WLS",
          all(index$status[4:6] == "unmatched"), nrow(search_wiki_pages(index)) == 3)
stopifnot(identical(newsdragger:::wiki_article_title(c("Portal:Japan/2024","Category:2024",
             "Anexo:2024", "2024 in Canada")), c(FALSE, FALSE, TRUE, TRUE)))
dates <- function(url) fixture(url, paste0(
  "<h2>Events</h2><ul><li>2024-01-05T13:02:15Z Announcement</li>",
  "<li>13/02/2024 – 9:05 p.m. UTC Meeting</li>",
  "<li>March 4 – 12:00 Opening</li><li>03/04 – Ambiguous</li>",
  "<li>02/30 – Impossible</li><li>٢٠٢٤-٠٣-٢٢ – 06:30+02:00 Broadcast</li>",
  "<li>4 May - 11 people arrive</li><li>2023-10-10 – Different year</li></ul>"))
items <- suppressWarnings(collect(2024,"US",fetch=dates))
stopifnot(nrow(items) == 5, identical(items$time,c("13:02:15","21:05","12:00","06:30",NA_character_)),
          identical(items$time_zone,c("Z","UTC",NA_character_,"+02:00",NA_character_)),
          all(items$precision=="day"))
for (order in c("dmy","mdy")) {
  items <- suppressWarnings(collect(2024,"US",fetch=dates,date_order=order))
  stopifnot(items$date[items$text=="Ambiguous"] == as.Date(if (order=="dmy") "2024-04-03" else "2024-03-04"))
}

# Duplicates across chunk boundaries, a failed request and a final partial chunk.
many <- rbind(plan, plan, plan[1, ])
many$page[3] <- "failed"
mock <- function(url, json) {
  if (endsWith(url, "failed")) stop("offline")
  body(url,json)
}
mem <- newsdragger:::wiki_batch(many, mock, FALSE)
outdir <- tempfile()
disk <- newsdragger:::wiki_batch(many, mock, FALSE, output_dir = outdir, chunk_size = 2L)
stopifnot(identical(mem$report, disk$report), identical(readRDS(file.path(outdir,"report.rds")), mem$report),
          nrow(mem$events) == 1, nrow(mem$duplicates) == 3,
          identical(jsonlite::fromJSON(readLines(disk$events))$event_id, mem$events$event_id),
          length(readLines(disk$duplicates)) == nrow(mem$duplicates),
          inherits(try(collect_wiki_events(catalogue = many, output_dir = outdir), silent = TRUE), "try-error"))

# Localized headings, numeral forms and punctuation. Births remain excluded.
examples <- list(
  c("he","אירועים בולטים","5 בינואר – Test","01-05"),
  c("zh","大事時序","3月2日，Test","03-02"),
  c("bn","ঘটনাবলী","১০ জানুয়ারি - Test","01-10"),
  c("fr","Évènement","25 mai : Test","05-25"),
  c("ka","ღონისძიებები","21 იანვარი — Test","01-21"),
  c("ha","Abubuwan da suka faru","17 ga Yuli - Test","07-17"),
  c("pnb","واقعات","4 جنوری: Test","01-04"),
  c("ps","پېښې","۱۱ جنوري – Test","01-11")
)
for (item in examples) {
  article <- paste0("<h2>", item[2], "</h2><ul><li>", item[3],
                    "</li></ul><h2>Births</h2><ul><li>", item[3], "</li></ul>")
  parsed <- collect(2024, "US", language = item[1], page = "Fixture",
                    fetch = function(url) fixture(url, article))
  stopifnot(nrow(parsed) == 1, parsed$text == "Test",
            parsed$date == as.Date(paste0("2024-", item[4])))
}
detached <- collect(2024,"US",fetch = function(url) fixture(url, paste0(
  "<h2>Events</h2><ul><li>April 3</li></ul><figure></figure>",
  "<ul><li><ul><li>Split</li></ul></li></ul>",
  "<ul><li>April 7 – Other</li></ul>")))
stopifnot(identical(detached$text, c("Split","Other")),
          identical(detached$date, as.Date(c("2024-04-03","2024-04-07"))))

stopifnot(identical(names(failed$events), names(batch$events)),
          inherits(failed$events$date, "Date"),
          inherits(try(collect_wiki_events(catalogue = plan[FALSE, ]), silent = TRUE), "try-error"))
