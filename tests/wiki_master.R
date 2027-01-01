library(newsdragger)
pilot <- wiki_pilot()
matrix <- wiki_coverage(pilot)
stopifnot(identical(dim(matrix), c(10L, 3L)), matrix["NL", "2025"] == "alternative",
          matrix["US", "2024"] == "local", nrow(search_wiki_pages(pilot)) == 136)
old <- pilot[pilot$country == "US" & pilot$year == 2025, ]
missing <- pilot[pilot$country == "NL" & pilot$year == 2024 & pilot$language == "nl", ]
partial <- missing
partial$country <- "US"
partial$year <- 2025
partial$status <- "discovery_error"
partial$discovery_note <- "timeout"
merged <- newsdragger:::wiki_merge(rbind(old, missing), partial)
result <- wiki_coverage(merged)
stopifnot(nrow(merged) == nrow(old) + 2, result["US", "2025"] == "incomplete",
          result["NL", "2024"] == "missing", result["US", "2024"] == "unchecked")
fixed <- newsdragger:::wiki_merge(merged, old)
stopifnot(nrow(fixed) == nrow(old) + 1, wiki_coverage(fixed)["US","2025"] == "local")
regional <- readRDS(system.file("wiki", "catalogue.rds", package = "newsdragger"))
stopifnot(wiki_coverage(regional, regions = TRUE)["US-SC", "2025"] == "local")

# A public build and update using cached API responses with no network.
cache <- tempfile()
get <- newsdragger:::wiki_cache(cache, TRUE, FALSE, 0,
  function(url, json) {
    year <- if (grepl("2025", url)) 2025 else 2024
    list(entities = list(list(sitelinks = list(enwiki = list(
      title = paste(year, "in the United States"))))))
  })
for (year in 2024:2025) invisible(newsdragger:::wiki_links(get, "en", paste(year, "in the United States")))
index <- build_wiki_catalogue("US", 2024, cache = cache, refresh = FALSE)
index <- update_wiki_catalogue(index, 2025, cache = cache, refresh = FALSE)
stopifnot(nrow(index) == 2, all(wiki_coverage(index) == "local"))

# Re-score offline title checks to catch regressions against the pilot.
audit <- wiki_benchmark()
stopifnot(nrow(audit$english) == 200L, !anyDuplicated(audit$english$url),
          all(audit$english$recovered <= audit$english$controls),
          all(wiki_url_catalogue(audit$negatives$url)$status == "unmatched"),
          all((wiki_url_catalogue(audit$english$url)$status == "available") == audit$english$matched))

# A new title can be visible through direct lookup before search indexing.
published <- FALSE
api <- function(url, json) {
  if (grepl("wikidata", url)) return(list(entities = list(list(sitelinks = list()))))
  if (grepl("nl.wikipedia.org", url) && grepl("ppprop=", url) && published) {
    return(list(query = list(pages = list(list(ns = 0L, pageid = 123L,
      title = "2027 in Nederland")))))
  }
  list(query = list())
}
directory <- tempfile()
for (fn in list(wiki_catalogue, build_wiki_catalogue, update_wiki_catalogue, collect_wiki_events))
  stopifnot(identical(formals(fn)$refresh, TRUE))
check_nl <- function(refresh = formals(wiki_catalogue)$refresh) {
  get <- newsdragger:::wiki_cache(directory, TRUE, refresh, 0, api)
  newsdragger:::wiki_plan("NL", 2027, FALSE, "local", NULL, FALSE, FALSE, get)
}
stopifnot(check_nl(FALSE)$status == "missing")
published <- TRUE
stopifnot(check_nl(FALSE)$status == "missing")
latest <- check_nl()
stopifnot(latest$status == "available", latest$page == "2027 in Nederland",
          latest$method == "direct", latest$language == "nl", !latest$fallback_used)

# Imports carry a source URL column that online discovery does not produce.
imports <- wiki_url_catalogue(c("https://en.wikipedia.org/wiki/2025_in_the_Netherlands",
                                "https://en.wikipedia.org/wiki/1951_in_Malaya"))
stopifnot(identical(colnames(wiki_coverage(imports)), "2025"))
combined <- newsdragger:::wiki_merge(imports, old)
stopifnot(nrow(combined) == nrow(imports) + nrow(old),
          all(is.na(combined$url[combined$country %in% "US"])))
