#' Extract paragraphs from a single page
#'
#' @details The xml2 package uses libxml2 to parse static HTML. Select
#'   paragraphs inside article elements, falling back to all paragraphs
#'   if there are none. JavaScript is not executed.
#' @param page An HTML document parsed by xml2::read_html().
#' @return One string with paragraphs separated by blank lines, or NA
#'   when the page contains no nonempty paragraphs.
#' @export
article_text <- function(page) {
  # Prefer the article body to avoid menus and footers on semantic pages.
  paragraphs <- xml2::xml_find_all(page, "//article//p")
  if (!length(paragraphs)) paragraphs <- xml2::xml_find_all(page, "//p")
  lines <- trimws(xml2::xml_text(paragraphs))
  lines <- lines[nzchar(lines)]
  if (!length(lines)) return(NA_character_)
  paste(lines, collapse = "\n\n")
}

#' Retrieve selected pages while keeping failed draws
#'
#' @param articles A data frame from [sample_articles()] with a url column.
#' @return The same rows with text and error columns. A failed request or
#'   empty extraction has missing text and an explanation in error.
#' @export
fetch_articles <- function(articles) {
  # Keep a row even if a publisher blocks access. Replacing failed pages
  # would change the sampled diet in favour of accessible sites.
  articles$text <- articles$error <- rep(NA_character_, nrow(articles))
  for (i in seq_len(nrow(articles))) {
    result <- tryCatch({
      page <- xml2::read_html(articles$url[i], options = c("RECOVER", "NONET"))
      article_text(page)
    }, error = identity)
    if (inherits(result, "error")) {
      articles$error[i] <- conditionMessage(result)
    } else if (is.na(result)) {
      articles$error[i] <- "No paragraphs found"
    } else {
      articles$text[i] <- result
    }
  }
  articles
}

#' Sample a day of news in one call
#'
#' @inheritParams build_inventory
#' @inheritParams sample_articles
#' @param fetch Logical. TRUE requests selected pages. FALSE returns metadata.
#' @param inventory Optional prebuilt inventory for the same day and country.
#'   When supplied, skips all archive downloads and ignores cache.
#' @return A data frame from [sample_articles()] or, with fetch enabled,
#'   [fetch_articles()]. The inventory is not attached to the result.
#' @examples
#' \dontrun{
#' set.seed(26)
#' collect_news("2026-08-26", c("foxnews.com", "cnn.com"), k = 5)
#' }
#' @export
collect_news <- function(day, diet, k, country = "US", fetch = FALSE,
                         cache = tempdir(), popularity_weights = NULL,
                         publisher_weights = NULL, inventory = NULL) {
  stopifnot(is.logical(fetch), length(fetch) == 1L, !is.na(fetch))
  inventory <- resolve_day(day, country, cache, inventory)
  selected <- sample_articles(inventory, diet, k, popularity_weights, publisher_weights)
  # This is the only point where the workflow can contact publishers.
  if (fetch) fetch_articles(selected) else selected
}

#' Obtain or validate the shared inventory
#'
#' @inheritParams collect_news
#' @return A daily inventory for the requested date and location filter.
#' @keywords internal
resolve_day <- function(day, country, cache, inventory) {
  # Reuse a day across many diets, but guard against stale dates or filters.
  if (is.null(inventory)) {
    inventory <- build_inventory(day, country, cache)
  } else {
    stopifnot(identical(inventory$day, as.Date(day)),
              identical(inventory$country, country))
  }
  inventory
}
