# Each R process owns its Python objects. Keep the module here so that
# subsequent URLs skip dependency resolution and interpreter setup.
extractor_cache <- new.env(parent = emptyenv())

#' Prepare the local Trafilatura extractor
#'
#' @details A first extraction may download Python and packages. An existing
#'   interpreter selected by the user must provide Trafilatura 2.4.0.
#' @return The imported Python module for use within this R process.
#' @keywords internal
trafilatura_module <- function() {
  if (!is.null(extractor_cache$module)) return(extractor_cache$module)
  # Declare requirements only when text is needed. An already running
  # interpreter cannot safely be swapped out midway through an R session.
  tryCatch({
    # Trafilatura imports urllib3's SOCKS support on startup.
    reticulate::py_require(c("trafilatura==2.4.0", "PySocks"),
                           python_version = ">=3.10")
    module <- reticulate::import("trafilatura")
    if (!identical(module[["__version__"]], "2.4.0")) {
      stop("Expected Trafilatura 2.4.0, found ", module[["__version__"]])
    }
    extractor_cache$module <- module
    module
  }, error = function(e) {
    stop("Cannot load Trafilatura. Restart R and set ",
         "Sys.setenv(RETICULATE_PYTHON = 'managed') before using Python, ",
         "or select backend = 'xml2'. ", conditionMessage(e), call. = FALSE)
  })
}

#' Extract the main text from one HTML document
#'
#' @param page Raw HTML bytes (preferred), one HTML string or an xml2
#'   document. A parsed document has already undergone HTML normalization.
#' @param backend Extraction method. The default, "trafilatura", calls Python
#'   locally through reticulate with comments disabled. "xml2" uses the
#'   previous article-paragraph rule and requires no Python installation.
#' @param url Optional original page address passed to Trafilatura as context.
#'   This function never requests that address.
#' @return The complete extracted string, or NA if no text was extracted.
#' @export
article_text <- function(page, backend = c("trafilatura", "xml2"), url = NULL) {
  backend <- match.arg(backend)
  if (backend == "trafilatura") {
    module <- trafilatura_module()
    # Pass unmodified bytes to Python so Trafilatura can detect the encoding.
    # A Python bytes object also preserves embedded zeros in the input.
    if (is.raw(page)) {
      page <- reticulate::import_builtins(convert = FALSE)$bytes(page)
    } else {
      page <- enc2utf8(as.character(page))
    }
    # Keep every character returned by extract(), including whitespace.
    result <- module$extract(page, url = url, include_comments = FALSE)
    if (is.null(result) || !nzchar(result)) return(NA_character_)
    return(result)
  }

  # The legacy method prefers article paragraphs over other page content.
  if (!inherits(page, "xml_document")) {
    page <- xml2::read_html(page, options = c("RECOVER", "NONET"))
  }
  paragraphs <- xml2::xml_find_all(page, "//article//p")
  if (!length(paragraphs)) paragraphs <- xml2::xml_find_all(page, "//p")
  lines <- trimws(xml2::xml_text(paragraphs))
  lines <- lines[nzchar(lines)]
  if (!length(lines)) return(NA_character_)
  paste(lines, collapse = "\n\n")
}

#' Read a publisher response as bytes
#'
#' @param url A publisher HTTP(S) URL or a path to a saved HTML file.
#' @return A raw vector containing the entire response body.
#' @keywords internal
page_bytes <- function(url) {
  # Use a binary transfer to preserve the original character encoding.
  path <- url
  if (grepl("^https?://", url, ignore.case = TRUE)) {
    path <- tempfile()
    on.exit(unlink(path))
    status <- utils::download.file(url, path, mode = "wb", quiet = TRUE)
    if (status != 0L) stop("Publisher download failed")
  }
  readBin(path, "raw", n = file.size(path))
}

#' Retrieve selected pages while keeping failed draws
#'
#' @param articles A data frame from [sample_articles()] with a url column.
#' @inheritParams article_text
#' @return The same rows with text and error columns. A failed request or
#'   empty extraction has missing text and an explanation in error.
#' @export
fetch_articles <- function(articles, backend = c("trafilatura", "xml2")) {
  backend <- match.arg(backend)
  # Fail once before contacting any publisher if Python is unavailable.
  if (nrow(articles) && backend == "trafilatura") trafilatura_module()
  articles$text <- articles$error <- rep(NA_character_, nrow(articles))
  for (i in seq_len(nrow(articles))) {
    # Never substitute a different URL when a page is unavailable.
    result <- tryCatch({
      url <- as.character(articles$url[i])
      article_text(page_bytes(url), backend, url)
    }, error = identity)
    if (inherits(result, "error")) {
      articles$error[i] <- conditionMessage(result)
    } else if (is.na(result)) {
      articles$error[i] <- "No article text found"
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
#' @inheritParams article_text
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
                         publisher_weights = NULL, inventory = NULL,
                         backend = c("trafilatura", "xml2")) {
  stopifnot(is.logical(fetch), length(fetch) == 1L, !is.na(fetch))
  inventory <- resolve_day(day, country, cache, inventory)
  selected <- sample_articles(inventory, diet, k, popularity_weights, publisher_weights)
  # This is the only point where the workflow can contact publishers.
  if (fetch) fetch_articles(selected, match.arg(backend)) else selected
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
