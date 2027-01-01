#' Collect a resumable multilingual Wikipedia event corpus
#'
#' @inheritParams wiki_catalogue
#' @inheritParams wiki_events
#' @param catalogue Optional reviewed data frame from [wiki_catalogue()].
#'   Supersedes discovery arguments. Set page, language, page_month and
#'   status (available) to supply a manually verified article.
#' @param uncertain Keep undated entries with month or year precision.
#' @param output_dir Optional new directory for streamed events.jsonl,
#'   duplicates.jsonl and report.rds. No existing directory is overwritten.
#' @param chunk_size Maximum number of catalogue rows parsed per batch.
#' @return List containing catalogue, report (one row per page/request),
#'   events (unique event IDs), and duplicates (additional source records).
#'   With output_dir, events and duplicates are file paths instead of data
#'   frames. Only the catalogue, report and seen IDs persist between chunks.
#'   Report counts precede cross-page deduplication. Use a persistent cache
#'   path to resume across sessions. Refresh rechecks all requested URLs.
#' @examples
#' \dontrun{
#' batch <- collect_wiki_events("US", 2024:2025, include_regions = "US-SC",
#'                              cache = "wiki-cache")
#' table(batch$report$status)
#' write_wiki_events(batch$events, tempfile())
#' }
#' @seealso [wiki_events()], [write_wiki_events()]
#' @export
collect_wiki_events <- function(countries = NULL, years = NULL, include_regions = FALSE,
                                languages = c("local","english","selected","all"), selected = NULL,
                                fallback = TRUE, monthly = TRUE,
                                cache = file.path(tempdir(), "newsdragger-wiki"),
                                resume = TRUE, refresh = TRUE, delay = 0.5,
                                catalogue = NULL, uncertain = FALSE,
                                date_order = c("auto", "dmy", "mdy"),
                                output_dir = NULL, chunk_size = 100L) {
  if (!is.null(output_dir) && file.exists(output_dir)) stop("Choose a new output directory.")
  date_order <- match.arg(date_order)
  get <- wiki_cache(cache, resume, refresh, delay)
  if (is.null(catalogue))
    catalogue <- wiki_plan(countries, years, include_regions, match.arg(languages),
                           selected, fallback, monthly, get)
  wiki_batch(catalogue, get, uncertain, date_order, output_dir, chunk_size)
}

wiki_batch <- function(catalogue, get, uncertain, date_order = "auto",
                       output_dir = NULL, chunk_size = 100L) {
  stopifnot(is.numeric(chunk_size), length(chunk_size) == 1, is.finite(chunk_size),
            chunk_size >= 1, chunk_size == floor(chunk_size))
  codes <- wiki_codes()
  if (!is.logical(uncertain) || length(uncertain) != 1L || is.na(uncertain))
    stop("Set uncertain to TRUE or FALSE.")
  if (!is.data.frame(catalogue) || !nrow(catalogue))
    stop("No pages to collect. Check the filters or search with status = NULL to see missing pages.")
  if (any(catalogue$status %in% "unmatched"))
    stop("Review unmatched URLs first. Use search_wiki_pages(catalogue) to keep recognized pages.")
  required <- c("country","region","year","requested_language","language","page",
                "page_month","status")
  stopifnot(is.data.frame(catalogue), nrow(catalogue) > 0,
            all(required %in% names(catalogue)), all(catalogue$country %in% codes$countries$country),
            all(catalogue$year %in% 1:9999), all(grepl("^[a-z][a-z0-9-]*$", catalogue$language)),
            all(is.na(catalogue$region) | (catalogue$region %in% codes$regions$region &
                substr(catalogue$region, 1, 2) == catalogue$country)),
            all(catalogue$status %in% c("available","missing","discovery_error")))
  available <- catalogue$status == "available"
  if (anyNA(catalogue$requested_language) ||
      any(available & (is.na(catalogue$page) | !nzchar(trimws(catalogue$page)))))
    stop("Each request needs a language and each available page needs a title.")
  disk <- !is.null(output_dir)
  if (disk) {
    if (file.exists(output_dir)) stop("Choose a new output directory.")
    parent <- dirname(output_dir)
    if (!dir.exists(parent)) dir.create(parent, recursive = TRUE)
    # Stage beside the final destination. A stopped run never advertises
    # a partial export, and the response cache survives for the next run.
    staging <- tempfile(".wiki-", tmpdir = parent)
    if (!dir.create(staging)) stop("Could not stage output files.")
    on.exit(unlink(staging, recursive = TRUE))
    paths <- c("events.jsonl", "duplicates.jsonl")
    if (!all(file.create(file.path(staging, paths)))) stop("Cannot write output files.")
    seen <- new.env(hash = TRUE, parent = emptyenv())
  }
  chunks <- split(seq_len(nrow(catalogue)), ceiling(seq_len(nrow(catalogue)) / chunk_size))
  reports <- results <- vector("list", length(chunks))
  for (j in seq_along(chunks)) {
    chunk <- wiki_chunk(catalogue[chunks[[j]], , drop = FALSE], get, codes, uncertain, date_order)
    reports[[j]] <- chunk$report
    events <- chunk$events
    if (!nrow(events)) next
    if (disk) {
      # Store only the ID across chunks. First occurrence wins in either
      # output mode, independent of how the input is split.
      duplicate <- vapply(events$event_id, function(id) {
        if (exists(id, seen, inherits = FALSE)) return(TRUE)
        assign(id, TRUE, seen)
        FALSE
      }, logical(1), USE.NAMES = FALSE)
      wiki_append(events[!duplicate, , drop = FALSE], file.path(staging, paths[1]))
      wiki_append(events[duplicate, , drop = FALSE], file.path(staging, paths[2]))
    } else results[[j]] <- events
  }
  report <- do.call(rbind, reports)
  if (disk) {
    saveRDS(report, file.path(staging, "report.rds"))
    if (file.exists(output_dir) || !file.rename(staging, output_dir))
      stop("Could not finalize output directory.")
    return(list(catalogue = catalogue, report = report, events = file.path(output_dir, paths[1]),
                duplicates = file.path(output_dir, paths[2])))
  }
  events <- do.call(rbind, results)
  if (is.null(events)) events <- wiki_empty_events()
  duplicate <- duplicated(events$event_id)
  list(catalogue = catalogue, report = report, events = events[!duplicate, , drop = FALSE],
       duplicates = events[duplicate, , drop = FALSE])
}

# Keep the schema stable when every page is missing or fails to parse.
wiki_empty_events <- function() {
  data.frame(date = as.Date(character()), end_date = as.Date(character()),
    precision = character(), source_year = integer(), source_month = integer(),
    calendar = character(), text = character(), time = character(), time_zone = character(),
    country = character(), region = character(), requested_language = character(),
    language = character(), fallback_used = logical(), event_id = character(),
    source_url = character(), revision_id = character(), source_revision = character(),
    attribution = character(), license = character(), retrieved_at = character(),
    schema_version = integer())
}

wiki_append <- function(rows, path) {
  if (!nrow(rows)) return(invisible(NULL))
  con <- file(path, "ab")
  on.exit(close(con))
  jsonlite::stream_out(rows, con, verbose = FALSE, na = "null", Date = "ISO8601")
}

wiki_chunk <- function(catalogue, get, codes, uncertain, date_order) {
  report <- catalogue
  report$fallback_used <- report$requested_language != report$language
  report$events <- report$days <- report$ranges <- report$uncertain <- report$skipped <- 0L
  report$detail <- report$source_revision <- NA_character_
  results <- vector("list", nrow(report))
  for (i in which(report$status == "available")) {
    row <- report[i, ]
    if (row$fallback_used)
      warning(row$country, " ", row$year, " requested ", row$requested_language,
              ". Falling back to ", row$language, ".", immediate. = TRUE)
    lang <- codes$languages[codes$languages$language == row$language, ]
    if (!nrow(lang) || !nzchar(lang$section)) {
      report$status[i] <- "unsupported_language"
      report$detail[i] <- "Use wiki_events with custom section and months."
      next
    }
    stage <- "download_error"
    fetch <- function(url) {
      response <- get(url, FALSE)
      stage <<- "parse_error"
      retrieved <<- response$time
      xml2::read_html(response$html, encoding = "UTF-8")
    }
    retrieved <- NA_character_
    notes <- character()
    records <- tryCatch(withCallingHandlers(
      wiki_collect(row$year, row$country, if (!is.na(row$region)) row$region,
                   row$language, page = row$page, fetch = fetch, fallback = FALSE,
                   page_month = row$page_month, uncertain = uncertain, codes = codes, date_order = date_order),
      warning = function(w) {
        notes <<- c(notes, conditionMessage(w))
        invokeRestart("muffleWarning")
      }), error = function(e) e)
    if (inherits(records, "error")) {
      report$status[i] <- stage
      report$detail[i] <- paste(c(notes, conditionMessage(records)), collapse = " | ")
      report$skipped[i] <- NA_integer_
      next
    }
    report$status[i] <- "collected"
    report$detail[i] <- paste(notes, collapse = " | ")
    report$source_revision[i] <- records$source_revision[1]
    report$events[i] <- nrow(records)
    report$skipped[i] <- sum(attr(records, "skipped"))
    report$days[i] <- sum(records$precision == "day")
    report$ranges[i] <- sum(records$precision == "range")
    report$uncertain[i] <- sum(is.na(records$date))
    records$requested_language <- row$requested_language
    records$fallback_used <- row$fallback_used
    records$retrieved_at <- retrieved
    results[[i]] <- records
  }
  events <- do.call(rbind, results)
  if (is.null(events)) events <- wiki_empty_events()
  attr(events, "skipped") <- NULL
  list(report = report, events = events)
}
