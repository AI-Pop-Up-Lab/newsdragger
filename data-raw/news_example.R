# Run from the repository root with newsdragger installed. This refreshes
# the recorded responses, which may change as publisher pages change.
library(newsdragger)
day <- "2026-08-26"
diet <- c("foxnews.com", "cnn.com")
diets <- list(A = diet, B = "foxnews.com", C = "cnn.com")
counts <- c(A = 5, B = 4, C = 3)

# Parse the day once. Keep the full counts but only the two outlets' URLs.
inventory <- build_inventory(day, "US", Sys.getenv("GDELT_CACHE", "~/gdelt-cache"))
totals <- c(urls = nrow(inventory$articles), publishers = nrow(publishers(inventory)))
inventory$articles <- candidates(inventory, diet)
rownames(inventory$articles) <- NULL
stopifnot(nrow(inventory$coverage) == 96L, nrow(inventory$articles) == 207L)

# Check the request budget before making any publisher requests.
set.seed(26)
draw <- sample_articles(inventory, diet, 5L)
set.seed(7)
assigned <- assign_articles(inventory, diets, counts)
stopifnot(length(unique(assigned$url)) == 11L, !any(draw$url %in% assigned$url))
individual <- fetch_articles(draw, timing = TRUE)
batch <- fetch_sample(assigned, workers = 2L, timing = TRUE)

# Preserve the exact data frames returned by the two retrieval calls.
news_example <- list(inventory = inventory, totals = totals,
                     individual = individual, sample = batch)
save(news_example, file = "data/news_example.rda", version = 2, compress = "xz")
