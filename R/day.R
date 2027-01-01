# Both new downloads and reused inventories accept the same UTC day input.
gkg_date <- function(day) {
  stopifnot(length(day) == 1L, !is.na(day),
            inherits(day, "Date") ||
              (is.character(day) && grepl("^\\d{4}-\\d{2}-\\d{2}$", day)))
  date <- as.Date(day, format = "%Y-%m-%d")
  if (is.na(date) || !is.finite(date)) stop("day must be a valid calendar date in YYYY-MM-DD format.")
  date
}

#' List the expected quarter-hour archives for one UTC day
#'
#' @param day One Date or a string in YYYY-MM-DD format.
#' @return A character vector of 96 HTTPS addresses in chronological order.
#'   This calendar does not test availability.
#' @examples
#' head(archive_urls("2026-08-26"))
#' @export
archive_urls <- function(day) {
  date <- gkg_date(day)
  stamp <- format(date, "%Y%m%d")
  # Count from midnight in minutes. This avoids local daylight-saving shifts.
  minutes <- seq(0, 1439, 15)
  sprintf("https://data.gdeltproject.org/gdeltv2/%s%02d%02d00.gkg.csv.zip",
          stamp, minutes %/% 60, minutes %% 60)
}

# Validate before a network request as well as when reading a local archive.
check_gkg_country <- function(country) {
  if (!is.null(country) && !(is.character(country) && length(country) == 1L &&
                             !is.na(country) && grepl("^[A-Z]{2}$", country)))
    stop("Use two uppercase GDELT country letters, or NULL for all locations.")
}

#' Read one standard Global Knowledge Graph archive
#'
#' @param path Local path to a single-member GKG ZIP named with its
#'   14-digit UTC timestamp, as returned by basename(archive_urls(day)).
#' @param country Two uppercase GDELT country letters to match literally
#'   between hash marks in V2Locations. Use NULL for all locations.
#' @return A data frame with character columns archive_id (14-digit UTC
#'   timestamp from the archive filename),
#'   publisher (lowercase SourceCommonName), url (DocumentIdentifier)
#'   and headline (trimmed PAGE_TITLE from Extras, NA if missing or blank).
#'   Keeps repeated URLs. Skips malformed rows and non-web identifiers.
#' @export
read_gkg <- function(path, country = "US") {
  check_gkg_country(country)
  archive_id <- substr(basename(path), 1, 14)
  member <- utils::unzip(path, list = TRUE)
  stopifnot(grepl("^[0-9]{14}$", archive_id), nrow(member) == 1L, member$Length > 0)
  con <- unz(path, member$Name, open = "rb")
  on.exit(close(con))
  # ZIP connections cannot rewind. Read once and check for truncated data.
  bytes <- readBin(con, "raw", n = member$Length)
  if (length(bytes) != member$Length) stop("Incomplete archive ", path)
  lines <- strsplit(rawToChar(bytes), "\n", fixed = TRUE, useBytes = TRUE)[[1]]
  # A sentinel preserves empty final fields when splitting on tabs.
  fields <- strsplit(paste0(iconv(lines, "UTF-8", "UTF-8", sub = "?"), "\t."),
                     "\t", fixed = TRUE)
  rows <- fields[lengths(fields) == 28L]
  if (!length(rows)) stop("No 27-field GKG records in ", path)
  # GKG columns 4 and 5 identify the source and page. Use the reported
  # source even if the URL starts with a different subdomain.
  urls <- vapply(rows, `[[`, "", 5L)
  sources <- tolower(vapply(rows, `[[`, "", 4L))
  keep <- grepl("^https?://", urls) & nzchar(sources)
  if (!is.null(country)) {
    # Column 11 can name many places. A single matching country suffices.
    locations <- vapply(rows, `[[`, "", 11L)
    keep <- keep & grepl(paste0("#", country, "#"), locations, fixed = TRUE)
  }
  # Extras may contain many unrelated tags. Keep the first complete title.
  extras <- vapply(rows[keep], `[[`, "", 27L)
  match <- regexec("<PAGE_TITLE>(.*?)</PAGE_TITLE>", extras, perl = TRUE)
  headline <- trimws(vapply(regmatches(extras, match), `[`, "", 2L))
  headline[headline == ""] <- NA_character_
  data.frame(archive_id = rep(archive_id, sum(keep)), publisher = sources[keep],
             url = urls[keep], headline = headline)
}

#' Build a complete daily inventory
#'
#' @param cache Directory for original ZIPs. Existing files are reused.
#'   Delete a corrupt file to download it again.
#' @inheritParams archive_urls
#' @inheritParams read_gkg
#' @return A list with day (Date), country, coverage (archive_id and matching
#'   row count before deduplication) and articles (the first row per exact
#'   URL in archive order, with the columns described by [read_gkg()]).
#'   Missing downloads or unreadable archives stop the run.
#' @export
build_inventory <- function(day, country = "US", cache = tempdir()) {
  check_gkg_country(country)
  urls <- archive_urls(day)
  dir.create(cache, recursive = TRUE, showWarnings = FALSE)
  chunks <- vector("list", length(urls))
  for (i in seq_along(urls)) {
    path <- file.path(cache, basename(urls[i]))
    if (!file.exists(path)) {
      # Give the ZIP its final name only after the transfer succeeds.
      # An interrupted transfer will never be mistaken for a cached day.
      tmp <- tempfile(tmpdir = cache)
      status <- utils::download.file(urls[i], tmp, mode = "wb", quiet = TRUE)
      if (status != 0 || !file.rename(tmp, path)) stop("Cannot save ", path)
    }
    chunks[[i]] <- read_gkg(path, country)
  }
  articles <- do.call(rbind, chunks)
  # Count before deduplication so even an archive with no new URLs is visible.
  coverage <- data.frame(archive_id = substr(basename(urls), 1, 14),
                         matches = vapply(chunks, nrow, integer(1)))
  # The first occurrence supplies the timestamp, publisher and headline for each URL.
  list(day = as.Date(day), country = country, coverage = coverage,
       articles = articles[!duplicated(articles$url), ])
}
