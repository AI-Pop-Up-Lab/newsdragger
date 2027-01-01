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
fields[27] <- "<OTHER>x</OTHER><PAGE_TITLE> Test title </PAGE_TITLE><OTHER>y</OTHER>"
row <- paste(fields, collapse = "\t")
# Include a different country, a malformed row and an invalid URL.
old <- setwd(cache)
writeLines(c(row, sub("<PAGE_TITLE>.*</PAGE_TITLE>", "", sub("#US#", "#CA#", row)),
             sub("Test title", "", sub("#US#", "#GB#", row)), "short", sub("https", "ftp", row)), "gkg")
utils::zip(files[1], "gkg", flags = "-q")
for (file in files[-1]) file.copy(files[1], file)
setwd(old)
all_rows <- read_gkg(file.path(cache, files[1]), NULL)
stopifnot(identical(all_rows$headline, c("Test title", NA_character_, NA_character_)),
          identical(read_gkg(file.path(cache, files[1]), "FR")$headline, character()))
daily <- build_inventory(day, cache = cache)
stopifnot(all(daily$coverage$matches == 1), nrow(daily$articles) == 1L,
          identical(daily$articles$headline, "Test title"),
          daily$articles$archive_id == "20260826000000")

# The offline example retains every candidate for these two domains.
x <- news_example$inventory
diet <- c("foxnews.com", "cnn.com")
stopifnot(identical(x$coverage$archive_id, substr(files, 1, 14)),
          sum(x$coverage$matches) == 56370,
          publishers(x, "Fox News")$count == 105,
          nrow(candidates(x, diet)) == 207)
pool <- candidates(x, diet)
stopifnot(all(nzchar(pool$headline, keepNA = TRUE)), !anyNA(pool$headline))
# A fixed top five is independent of score-vector order and draw seed.
top <- c(11, 3, 92, 81, 6)
binary <- setNames(as.numeric(seq_len(nrow(pool)) %in% top), pool$url)
for (seed in 1:10) {
  set.seed(seed)
  stopifnot(setequal(sample_articles(x, diet, 5, rev(binary))$url, pool$url[top]))
}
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
w <- setNames(as.numeric(x$articles$publisher == "cnn.com"), x$articles$url)
stopifnot(all(sample_articles(x, diet, 5, popularity_weights = w)$publisher == "cnn.com"),
          inherits(try(sample_articles(x, diet, 103, popularity_weights = w),
                       silent = TRUE), "try-error"),
          inherits(try(sample_articles(x, diet, 1, popularity_weights = w[-1]),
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
serial <- fetch_sample(group, workers = 1L, backend = "xml2")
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
          max(estimate_fetch(group, 2, workers = 1L)$ready_seconds) == 22,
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
  one <- fetch_sample(group, workers = 1L)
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

# Check the automatic limits independently of the test machine's CPU quota.
choose_workers <- getFromNamespace("worker_count", "newsdragger")
stopifnot(choose_workers("auto", 20, 32) == 8L,
          choose_workers("auto", 20, 1) == 1L,
          choose_workers("auto", 2, 32) == 2L,
          choose_workers(12, 20, 1) == 12L,
          choose_workers(12, 1, 32) == 1L)
for (bad in list(0, NA, NULL, 1.5, "two", c(1, 2))) {
  stopifnot(inherits(try(choose_workers(bad, 4), silent = TRUE), "try-error"))
}

# Automatic scheduling changes neither the draws nor their page order.
# The optional Python test rewrites the fixture HTML. Compare the two
# scheduling policies on the same current contents.
baseline <- fetch_sample(group, workers = 1L, backend = "xml2")
auto <- fetch_sample(group, backend = "xml2", timing = TRUE)
clock <- attr(auto$pages, "timing")
expected <- min(parallelly::availableCores(), length(unique(group$publisher)), 8L)
stopifnot(identical(clock$workers_requested, "auto"), clock$workers_used == expected,
          identical(auto$selections, group), identical(auto$pages$text, baseline$pages$text),
          identical(estimate_fetch(group, 2), estimate_fetch(group, 2, expected)))

# Both readers follow the same publishers. Reverse the order of the weight
# lists and counts to check that each input follows its reader ID.
both <- list(A = diet, B = diet)
counts <- c(B = 3, A = 2)
stories <- x$articles
fox <- which(stories$publisher == "foxnews.com")
cnn <- which(stories$publisher == "cnn.com")
scores <- setNames(numeric(nrow(stories)), stories$url)
a_scores <- b_scores <- scores
a_scores[fox[1:2]] <- 1
b_scores[cnn[1:3]] <- 1
weights <- list(B = b_scores, A = a_scores)
set.seed(10)
weighted <- collect_sample(day, both, counts, inventory = x,
                           popularity_weights = weights)
chosen <- weighted$selections
stopifnot(setequal(chosen$url[chosen$reader == "A"], stories$url[fox[1:2]]),
          setequal(chosen$url[chosen$reader == "B"], stories$url[cnn[1:3]]),
          identical(chosen$draw, c(1L, 2L, 1L, 2L, 3L)))
# With the same publisher, different readers can select different URLs.
a_scores <- scores
a_scores[cnn[1]] <- 1
b_scores <- scores
b_scores[cnn[2]] <- 1
same_source <- assign_articles(x, both, c(A = 1, B = 1),
                               popularity_weights = list(B = b_scores, A = a_scores))
stopifnot(identical(same_source$url, stories$url[cnn[1:2]]))

# Directly compare the seeded draw with sampling by per-URL view counts.
views <- setNames(seq_len(nrow(stories)), stories$url)
set.seed(36)
wanted <- sample.int(nrow(stories), 12, replace = FALSE, prob = views / max(views))
set.seed(36)
observed <- sample_articles(x, diet, 12, views)
stopifnot(identical(observed$url, stories$url[wanted]),
          inherits(try(assign_articles(x, both, counts, popularity_weights = weights["A"]),
                       silent = TRUE), "try-error"),
          inherits(try(sample_articles(x, diet, 5, a_scores), silent = TRUE), "try-error"))
# Explicitly uniform weights must reproduce the default pooled draw.
set.seed(26)
uniform <- sample_articles(x, diet, 5, setNames(rep(1, nrow(stories)), stories$url))
stopifnot(identical(uniform, a))

# Empty inventories retain the same shape. Reject unusable inputs before
# creating a cache or contacting GDELT.
empty <- list(articles = daily$articles[FALSE, ])
stopifnot(identical(names(publishers(empty)), c("publisher", "count")),
          nrow(publishers(empty)) == 0L,
          identical(archive_urls(as.Date(day)), archive_urls(day)),
          inherits(try(archive_urls("2025-02-29"), silent = TRUE), "try-error"),
          inherits(try(build_inventory(day, "USA", unused), silent = TRUE), "try-error"),
          !dir.exists(unused))
