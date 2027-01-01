# Run from the checkout root with the current package installed.
library(newsdragger)
cache <- Sys.getenv("WIKI_CACHE", tempfile())
index <- rbind(
  wiki_catalogue("NL", 2025, languages = "all", cache = cache),
  wiki_catalogue("US", 2025, include_regions = "US-SC", cache = cache)
)
stopifnot(!any(index$status == "discovery_error"))
plan <- rbind(search_wiki_pages(index, regions = "US-SC"),
              wiki_catalogue("NL", 2025, cache = cache))
batch <- collect_wiki_events(catalogue = plan, cache = cache)
stopifnot(all(batch$report$status == "collected"),
          all(c("US", "NL") %in% batch$events$country))
print(batch$report)
saveRDS(index, "inst/wiki/catalogue.rds", version = 3)
saveRDS(batch$events, "inst/wiki/events-2025.rds", version = 3)
saveRDS(batch$report, "inst/wiki/report.rds", version = 3)
