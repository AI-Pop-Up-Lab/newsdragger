# Reproducible offline load test. Uses synthetic HTML, no API requests.
library(newsdragger)
fixture <- function(url, json) {
  if (endsWith(url, "failure")) stop("Simulated outage")
  html <- paste0('<link rel="canonical" href="', url, '"><script>{"wgRevisionId":1}</script>',
    '<h2>Events</h2><ul>', paste0('<li>March ', 1:10, ' - Event ', basename(url), '</li>', collapse = ""), '</ul>')
  list(html = charToRaw(html), time = "2026-01-01T00:00:00Z")
}
plan <- wiki_url_catalogue(sprintf("https://en.wikipedia.org/wiki/%d_in_Canada", 1001:3000))
fail <- plan[1, ]
fail$page <- "failure"
plan <- rbind(plan, plan[1:100, ], fail)
directory <- tempfile()
elapsed <- system.time({
  run <- newsdragger:::wiki_batch(plan, fixture, FALSE, output_dir = directory, chunk_size = 64L)
})
stopifnot(sum(run$report$status == "collected") == 2100,
          sum(run$report$status == "download_error") == 1,
          length(readLines(run$events)) == 20000,
          length(readLines(run$duplicates)) == 1000,
          identical(readRDS(file.path(directory, "report.rds")), run$report))
print(table(run$report$status))
print(elapsed)
