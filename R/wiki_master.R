#' Build a reusable Wikipedia year-page inventory
#'
#' @inheritParams wiki_catalogue
#' @param countries ISO country codes or "all" for all bundled countries.
#' @param retries Number of additional attempts per failed API request.
#' @details Annual discovery is the default.
#'   Successful API responses are checkpointed in cache. Set refresh = FALSE
#'   after interruption to reuse them. No event articles are downloaded.
#' @return A catalogue compatible with [search_wiki_pages()] and [wiki_coverage()].
#' @examples
#' \dontrun{
#' index <- build_wiki_catalogue(c("NL", "JP"), 2023:2025)
#' index <- update_wiki_catalogue(index, years = 2026)
#' }
#' @export
build_wiki_catalogue <- function(countries, years, include_regions = FALSE,
                                 languages = c("all", "local", "english", "selected"),
                                 selected = NULL, fallback = FALSE, monthly = FALSE,
                                 cache = file.path("local-results", "wiki-cache"),
                                 resume = TRUE, refresh = TRUE, delay = 0.5, retries = 2L) {
  if (identical(countries, "all")) countries <- wiki_codes()$countries$country
  stopifnot(length(retries) == 1, is.numeric(retries), is.finite(retries),
            retries >= 0, retries == floor(retries))
  request <- wiki_cache(cache, resume, refresh, delay)
  get <- function(url) {
    for (attempt in 0:retries) {
      response <- tryCatch(request(url), error = function(e) e)
      if (!inherits(response, "error")) return(response)
      if (attempt == retries) stop(response)
      Sys.sleep(min(60, 2 ^ (attempt + 1)))
    }
  }
  wiki_plan(countries, years, include_regions, match.arg(languages), selected,
            fallback, monthly, get)
}

#' Update specific years in a Wikipedia inventory
#'
#' @param catalogue A catalogue data frame or saved RDS filename.
#' @param years Years to add or replace.
#' @param countries Country codes to update. Defaults to countries already present.
#' @param ... Other [build_wiki_catalogue()] arguments. Discovery defaults to all
#'   editions and national pages. Use the same settings as the original build.
#' @param refresh Requery cached responses for the requested slice.
#' @return Updated data frame. Save it explicitly to persist changes. For a
#'   partially failed lookup, retain previously discovered pages alongside
#'   the failure diagnostic. Unrequested scopes are unchanged.
#' @export
update_wiki_catalogue <- function(catalogue, years, countries = NULL, ...,
                                  refresh = TRUE) {
  old <- search_wiki_pages(catalogue, status = NULL)
  if (is.null(countries)) countries <- unique(old$country[!is.na(old$country)])
  if (!length(countries)) stop("Supply country codes to update a catalogue with no recognized places.")
  new <- build_wiki_catalogue(countries, years, ..., refresh = refresh)
  wiki_merge(old, new)
}

wiki_merge <- function(old, new) {
  key <- function(x) paste(x$country, x$region, x$year, sep = "/")
  # A URL import or a reviewed catalogue may carry extra columns. New
  # discoveries have no value for those fields, so preserve them as missing.
  for (field in setdiff(names(old), names(new))) new[[field]] <- NA
  for (field in setdiff(names(new), names(old))) old[[field]] <- NA
  old_key <- key(old)
  new_key <- key(new)
  errors <- new$status == "discovery_error" | nzchar(new$discovery_note)
  keep <- !old_key %in% new_key
  stale <- old_key %in% new_key[errors] & old$status == "available"
  if (any(stale)) {
    old$discovery_note[stale] <- "Previous result retained after incomplete refresh"
    page_key <- function(x) paste(key(x), x$language, x$page)
    keep <- keep | (stale & !page_key(old) %in% page_key(new))
  }
  out <- rbind(old[keep, , drop = FALSE], new)
  rownames(out) <- NULL
  out
}

#' Load the bundled Wikipedia discovery pilot
#'
#' @return Annual candidates and unmet requests for ten countries, 2023-2025.
#' @examples
#' search_wiki_pages(wiki_pilot(), countries = "NL", years = 2025)
#' @export
wiki_pilot <- function() {
  readRDS(system.file("wiki", "pilot.rds", package = "newsdragger", mustWork = TRUE))
}

#' Summarize and plot Wikipedia page coverage
#'
#' @param catalogue A catalogue or saved RDS filename. Defaults to [wiki_pilot()].
#' @param regions FALSE for national coverage, TRUE for subdivisions only.
#' @param x A matrix returned by wiki_coverage.
#' @param ... Additional graphical parameters for the plot window.
#' @return A character matrix of place by year. Local means a candidate in
#'   the default edition, alternative means another edition only, missing
#'   means no candidate in the searched editions, incomplete means a failed
#'   or partial search, and unchecked means no request. API errors take
#'   precedence over available candidates. The plot returns x invisibly.
#' @examples
#' coverage <- wiki_coverage()
#' print(coverage)
#' plot(coverage)
#' @export
wiki_coverage <- function(catalogue = wiki_pilot(), regions = FALSE) {
  rows <- search_wiki_pages(catalogue, status = NULL)
  if (!is.logical(regions) || length(regions) != 1L || is.na(regions))
    stop("Use regions = TRUE for subdivisions or FALSE for countries.")
  # Unmatched imports have no geographic key and cannot define matrix cells.
  rows <- rows[!is.na(rows$country) & (is.na(rows$region) != regions), , drop = FALSE]
  if (!nrow(rows)) stop("No rows for the selected geographic level.")
  codes <- wiki_codes()
  places <- if (regions) codes$regions else codes$countries
  scope <- if (regions) rows$region else rows$country
  local <- places$language[match(scope, places[[1]])]
  years <- sort(unique(rows$year))
  keys <- sort(unique(scope))
  out <- matrix("unchecked", length(keys), length(years),
                dimnames = list(keys, as.character(years)))
  index <- cbind(match(scope, keys), match(rows$year, years))
  available <- rows$status == "available"
  incomplete <- rows$status == "discovery_error" | nzchar(rows$discovery_note)
  # Apply the most informative status last so row order cannot alter the map.
  out[index] <- "missing"
  out[index[available, , drop = FALSE]] <- "alternative"
  out[index[available & rows$language == local, , drop = FALSE]] <- "local"
  out[index[incomplete, , drop = FALSE]] <- "incomplete"
  class(out) <- c("wiki_coverage", "matrix", "array")
  out
}

#' @rdname wiki_coverage
#' @export
plot.wiki_coverage <- function(x, ...) {
  colors <- c(local = "#00796B", alternative = "#F2B447", missing = "#B54948",
              incomplete = "#7566A9", unchecked = "#DDE2E5")
  nr <- nrow(x)
  nc <- ncol(x)
  old <- graphics::par(mar = c(4, 5, 5, 1))
  on.exit(graphics::par(old))
  graphics::plot.new()
  graphics::plot.window(c(0, nc), c(0, nr), xaxs = "i", yaxs = "i", ...)
  graphics::rect(col(x) - 1, nr - row(x), col(x), nr - row(x) + 1,
                 col = colors[as.vector(x)], border = "white")
  graphics::axis(1, seq_len(nc) - 0.5, colnames(x), las = 2, tick = FALSE)
  graphics::axis(2, nr - seq_len(nr) + 0.5, rownames(x), las = 2, tick = FALSE)
  graphics::title("Wikipedia page coverage", line = 3)
  graphics::legend("top", inset = c(0, -0.5 / graphics::par("pin")[2]),
                   legend = names(colors), fill = colors, horiz = TRUE,
                   bty = "n", xpd = NA, cex = 0.8)
  invisible(x)
}

#' Inspect the Wikipedia discovery and extraction benchmark offline
#'
#' @return A list with the reference inventory, held-out English page
#'   measurements, excluded topic titles (negatives), API-confirmed missing
#'   title probes (absent), and linked language editions. A missing event
#'   count means no measurement. A zero means no dated rows were returned.
#'   Links and source revisions are provided for auditing. See the repository's
#'   evaluation/README.md for sampling and interpretation.
#' @examples
#' audit <- wiki_benchmark()
#' table(audit$absent$outcome)
#' @export
wiki_benchmark <- function() {
  readRDS(system.file("wiki", "benchmark.rds", package = "newsdragger", mustWork = TRUE))
}
