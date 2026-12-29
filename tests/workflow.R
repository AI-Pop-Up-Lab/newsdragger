library(newsdragger)

# Give every quarter-hour a real ZIP with a tiny synthetic GKG member.
# The same URL in every archive makes cross-archive deduplication observable.
cache <- tempfile()
dir.create(cache)
day <- "2026-08-26"
files <- basename(archive_urls(day))
stopifnot(length(files) == 96L, startsWith(files[96], "20260826234500"))
fields <- rep("", 27)
fields[c(4, 5, 11)] <- c("Example.org", "https://example.org/a", "1#Boston#US#MA")
fields[27] <- "end"
row <- paste(fields, collapse = "\t")
# Include a different country, a malformed row and an invalid URL.
old <- setwd(cache)
writeLines(c(row, sub("#US#", "#CA#", row), "short", sub("https", "ftp", row)), "gkg")
utils::zip(files[1], "gkg", flags = "-q")
for (file in files[-1]) file.copy(files[1], file)
setwd(old)
stopifnot(nrow(read_gkg(file.path(cache, files[1]), NULL)) == 2L)
daily <- build_inventory(day, cache = cache)
stopifnot(all(daily$coverage$matches == 1), nrow(daily$articles) == 1L,
          daily$articles$archive_id == "20260826000000")

# The offline example retains every candidate for these two domains.
x <- news_example$inventory
diet <- c("foxnews.com", "cnn.com")
stopifnot(identical(x$coverage$archive_id, substr(files, 1, 14)),
          sum(x$coverage$matches) == 56370,
          publishers(x, "Fox News")$count == 105,
          nrow(candidates(x, diet)) == 207)
# Both entry points must consume random numbers in the same order.
set.seed(26)
a <- sample_articles(x, diet, 5)
set.seed(26)
b <- collect_news(day, diet, 5, inventory = x)
# A one-reader sample and a single persona should be interchangeable.
set.seed(26)
single <- collect_sample(day, list(individual = diet), c(individual = 5), inventory = x)
stopifnot(identical(names(b), c("selections", "pages")),
          identical(single, b), is.null(b$pages), !anyDuplicated(a$url),
          identical(b$selections, news_example$individual$selections))

# Reassign all eligible URLs to one archive without changing row order.
# The same random stream must give the same draw regardless of grouping.
regrouped <- x
regrouped$articles$archive_id[] <- substr(files[1], 1, 14)
set.seed(26)
same_draw <- sample_articles(regrouped, diet, 5)
stopifnot(identical(a$url, same_draw$url), length(unique(a$archive_id)) > 1L,
          identical(a$archive_id, news_example$individual$selections$archive_id))

# A zero excludes every URL from a publisher. Missing scores must fail.
w <- c(foxnews.com = 0, cnn.com = 1)
stopifnot(all(sample_articles(x, diet, 5, publisher_weights = w)$publisher == "cnn.com"),
          inherits(try(sample_articles(x, diet, 103, publisher_weights = w),
                       silent = TRUE), "try-error"),
          inherits(try(sample_articles(x, diet, 1, popularity_weights = w),
                       silent = TRUE), "try-error"))
# Test paragraph extraction without sending requests to publishers.
page <- xml2::read_html("<p>Menu</p><article><p>A</p><p>B</p></article>")
stopifnot(article_text(page, "xml2") == "A\n\nB", is.na(article_text(xml2::read_html("<div/>"), "xml2")))

# Readers A and B share one selected URL with this seed. Counts are
# deliberately listed in a different order to check ID-based matching.
diets <- list(A = diet, B = "foxnews.com", C = "cnn.com")
k <- c(C = 3, A = 5, B = 4)
set.seed(7)
group <- assign_articles(x, diets, k)
set.seed(7)
batch <- collect_sample(day, diets, k, inventory = x)
stopifnot(identical(group, batch$selections), is.null(batch$pages),
          nrow(group) == 12L, length(unique(group$url)) == 11L,
          all(group$publisher[group$reader == "B"] == "foxnews.com"),
          all(group$publisher[group$reader == "C"] == "cnn.com"))

# Replace web addresses with local HTML files to exercise actual worker
# processes offline. A repeated address points to the same file.
urls <- unique(group$url)
paths <- file.path(cache, paste0(seq_along(urls), ".html"))
for (i in seq_along(paths)) writeLines(sprintf("<p>Page %d</p>", i), paths[i])
group$url <- paths[match(group$url, urls)]
serial <- fetch_sample(group, backend = "xml2")
concurrent <- fetch_sample(group, workers = 2L, backend = "xml2")
stopifnot(identical(serial, concurrent), identical(serial$selections, group),
          identical(serial$pages$text, paste("Page", seq_along(paths))))

# Exercise both master functions on the same local files. Reusing the
# preview must preserve the draw keys and the order of the text.
local_day <- x
local_day$articles$url <- file.path(cache, paste0("local", seq_len(nrow(x$articles)), ".html"))
for (path in local_day$articles$url) writeLines("<p>Test page</p>", path)
set.seed(26)
person <- collect_news(day, diet, 5, inventory = local_day, fetch = TRUE, backend = "xml2")
set.seed(26)
shared <- collect_sample(day, list(individual = diet), c(individual = 5),
                         inventory = local_day, fetch = TRUE, backend = "xml2")
stopifnot(identical(names(person), c("selections", "pages")),
          identical(person, shared),
          identical(person, fetch_articles(person$selections, backend = "xml2")),
          identical(person$selections$url, person$pages$url))
repeated <- fetch_articles(person$selections[c(1, 2, 1), ], backend = "xml2", timing = TRUE)
stopifnot(nrow(repeated$selections) == 3L, nrow(repeated$pages) == 2L,
          identical(attr(repeated$pages, "timing")$pages$url, repeated$pages$url))

# Two seconds is an illustrative input. Verify the last completion time
# under both scheduling policies, including the shared page.
stopifnot(estimate_fetch(a, 2)$ready_seconds == 10,
          max(estimate_fetch(group, 2)$ready_seconds) == 22,
          identical(estimate_fetch(group, 2, 2)$ready_seconds, c(6, 12, 10)))

# The entire group can reuse the same 96 cached ZIPs. Once an inventory
# is supplied, even a nonexistent cache is unnecessary.
reuse <- collect_sample(day, list(A = "example.org", B = "example.org"),
                            c(A = 1, B = 1), cache = cache)
unused <- tempfile()
again <- collect_sample(day, list(A = "example.org", B = "example.org"),
                            c(A = 1, B = 1), cache = unused, inventory = daily)
stopifnot(identical(reuse, again), !dir.exists(unused))

# Recreate both bundled draws and ensure every stored page belongs to
# the selected addresses. Compare with the real retrieval schema.
stopifnot(identical(a$url, news_example$individual$selections$url),
          identical(batch$selections$url, news_example$sample$selections$url),
          identical(batch$selections$archive_id, news_example$sample$selections$archive_id),
          identical(unique(batch$selections$url), news_example$sample$pages$url),
          identical(names(news_example$individual$pages), names(serial$pages)),
          identical(names(news_example$sample$pages), names(serial$pages)))
for (records in list(news_example$individual$pages, news_example$sample$pages)) {
  stopifnot(identical(is.na(records$text), !is.na(records$error)))
}

# Opt in to Python provisioning for integration checks. The usual offline
# test suite should never need to download an interpreter or dependencies.
if (identical(Sys.getenv("NEWSDRAGGER_TEST_PYTHON"), "true")) {
  # Two paragraphs make altered whitespace and Unicode conversion visible.
  body <- c("First line with a long sentence about science and our caf\u00e9.",
            "Second paragraph with \u6771\u4eac and enough words to read.")
  html <- paste0("<article><p>", paste(body, collapse = "</p><p>"), "</p></article>")
  bytes <- charToRaw(enc2utf8(html))
  stopifnot(identical(article_text(bytes), paste(body, collapse = "\n")),
            is.na(article_text("<div/>")))
  for (path in paths) writeBin(bytes, path)
  one <- fetch_sample(group)
  two <- fetch_sample(group, workers = 2L)
  stopifnot(identical(one, two), all(one$pages$text == article_text(bytes)),
            all(is.na(one$pages$error)))
}

# A worker may finish early, but no reader can finish after the batch.
# Each distinct URL must have exactly one timing in result order.
timed <- fetch_sample(group, workers = 2L, backend = "xml2", timing = TRUE)
for (tab in list(timed$pages, news_example$individual$pages, news_example$sample$pages)) {
  clock <- attr(tab, "timing")
  stopifnot(identical(clock$pages$url, tab$url),
            clock$setup_seconds >= 0,
            all(clock$pages$ready_seconds >= clock$setup_seconds),
            all(clock$pages$ready_seconds <= clock$elapsed_seconds),
            all(clock$pages$download_seconds >= 0),
            all(clock$pages$extract_seconds >= 0))
}
