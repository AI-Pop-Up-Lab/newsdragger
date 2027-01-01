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

#' Label one reader's draws
#'
#' @param articles Rows from [sample_articles()] or the `selections` table
#'   from [collect_news()]. A supplied reader ID and draw numbers are kept.
#' @return An assignment table in draw order with reader and draw columns.
#' @keywords internal
individual_assignments <- function(articles) {
  stopifnot(is.data.frame(articles), "url" %in% names(articles))
  # A preview already has identifiers. Keep them when fetching a subset.
  if (!"reader" %in% names(articles)) articles$reader <- rep("individual", nrow(articles))
  if (!"draw" %in% names(articles)) articles$draw <- seq_len(nrow(articles))
  if (length(unique(articles$reader)) > 1L) stop("Use fetch_sample() for multiple readers.")
  ids <- c("reader", "draw")
  articles <- articles[c(ids, setdiff(names(articles), ids))]
  rownames(articles) <- NULL
  articles
}

#' Retrieve selected pages for one reader
#'
#' @inheritParams individual_assignments
#' @inheritParams article_text
#' @param timing Logical. If TRUE, attach a timing list to the returned
#'   page table. Use `attr(result$pages, "timing")` for either workflow.
#'   Defaults to FALSE.
#' @details Timing uses wall-clock seconds from the start of retrieval,
#'   excluding inventory construction and sampling. The timing list contains
#'   started_at (Unix seconds), setup_seconds (time until the first request,
#'   including any Python and worker startup), elapsed_seconds (whole call)
#'   and pages in result order. Each page records its URL, download_seconds
#'   (including reading bytes), extract_seconds (NA if download failed) and
#'   ready_seconds (when the attempt finished, including failed attempts).
#' @return A list with `selections` (one row per draw, default reader ID
#'   "individual") and pages (url, error and text for each distinct URL in
#'   first-draw order). Match the tables by url. A failed request or
#'   empty extraction has missing text and an explanation in error.
#' @export
fetch_articles <- function(articles, backend = c("trafilatura", "xml2"), timing = FALSE) {
  assignments <- individual_assignments(articles)
  # Keep all assignments but request each address only once.
  queue <- assignments[!duplicated(assignments$url), "url", drop = FALSE]
  rownames(queue) <- NULL
  pages <- fetch_pages(queue, match.arg(backend), timing)
  list(selections = assignments, pages = pages)
}

#' Download and extract one ordered queue of distinct pages
#'
#' @param articles A data frame containing one url column.
#' @inheritParams fetch_articles
#' @return A page table with url, error and text, optionally with a timing
#'   attribute. Both individual and sample retrieval use this worker.
#' @keywords internal
fetch_pages <- function(articles, backend, timing) {
  started <- as.numeric(Sys.time())
  stopifnot(is.logical(timing), length(timing) == 1L, !is.na(timing))
  # Fail once before contacting any publisher if Python is unavailable.
  if (nrow(articles) && backend == "trafilatura") trafilatura_module()
  articles$text <- articles$error <- rep(NA_character_, nrow(articles))
  if (timing) {
    # Use a common wall clock so local socket workers can report completion
    # times relative to the same start, even when jobs overlap.
    download <- extraction <- ready <- rep(NA_real_, nrow(articles))
    setup <- as.numeric(Sys.time()) - started
  }
  for (i in seq_len(nrow(articles))) {
    if (timing) {
      before <- as.numeric(Sys.time())
      received <- NA_real_
    }
    # Never substitute a different URL when a page is unavailable.
    result <- tryCatch({
      url <- as.character(articles$url[i])
      bytes <- page_bytes(url)
      if (timing) received <- as.numeric(Sys.time())
      article_text(bytes, backend, url)
    }, error = identity)
    if (timing) {
      finished <- as.numeric(Sys.time())
      ready[i] <- finished - started
      # Record the time spent on a failed transfer without inventing an
      # extraction time for an article that never arrived.
      if (is.na(received)) {
        download[i] <- finished - before
      } else {
        download[i] <- received - before
        extraction[i] <- finished - received
      }
    }
    if (inherits(result, "error")) {
      articles$error[i] <- conditionMessage(result)
    } else if (is.na(result)) {
      articles$error[i] <- "No article text found"
    } else {
      articles$text[i] <- result
    }
  }
  if (timing) {
    pages <- data.frame(url = articles$url, download_seconds = download,
                        extract_seconds = extraction, ready_seconds = ready)
    attr(articles, "timing") <- list(started_at = started, setup_seconds = setup,
                                    elapsed_seconds = as.numeric(Sys.time()) - started,
                                    pages = pages)
  }
  articles
}

#' Sample a day of news in one call
#'
#' @inheritParams build_inventory
#' @inheritParams sample_articles
#' @inheritParams fetch_articles
#' @inheritParams article_text
#' @param fetch Logical. TRUE requests selected pages. FALSE returns metadata.
#' @param inventory Optional prebuilt inventory for the same day and country.
#'   When supplied, skips all archive downloads and ignores cache.
#' @return A list with `selections` (reader, draw, archive_id, publisher and
#'   url) and pages. The reader ID is "individual". Pages is NULL until
#'   retrieval is requested, then contains the page table from [fetch_articles()].
#' @examples
#' \dontrun{
#' set.seed(26)
#' collect_news("2026-08-26", c("foxnews.com", "cnn.com"), k = 5)
#' }
#' @export
collect_news <- function(day, diet, k, country = "US", fetch = FALSE,
                         cache = tempdir(), popularity_weights = NULL,
                         inventory = NULL,
                         backend = c("trafilatura", "xml2"), timing = FALSE) {
  stopifnot(is.logical(fetch), length(fetch) == 1L, !is.na(fetch))
  inventory <- resolve_day(day, country, cache, inventory)
  selected <- sample_articles(inventory, diet, k, popularity_weights)
  # This is the only point where the workflow can contact publishers.
  if (fetch) return(fetch_articles(selected, match.arg(backend), timing))
  list(selections = individual_assignments(selected), pages = NULL)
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
    check_gkg_country(country)
    if (!identical(inventory$day, gkg_date(day)) || !identical(inventory$country, country))
      stop("The inventory date and country must match the requested day and country.")
  }
  inventory
}
