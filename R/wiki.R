#' Look up Wikipedia event codes
#'
#' @details Countries use ISO 3166-1 alpha-2 and regions use ISO 3166-2.
#'   Language defaults approximate local usage using CLDR speaker shares
#'   and official status, with selected regional overrides. Language rows
#'   give Wikipedia edition codes, headings and twelve localized months.
#'   Alternatives are separated by a vertical bar.
#' @examples
#' subset(wiki_codes()$regions, region == "US-SC")
#' @seealso [wiki_events()]
#' @return A list of data frames for countries, regions, languages and
#'   localized country labels.
#'   A blank section indicates no built-in parser for that default language.
#' @export
wiki_codes <- function() {
  read <- function(name) utils::read.csv(
    system.file("wiki", paste0(name, ".csv"), package = "newsdragger", mustWork = TRUE),
    colClasses = "character", na.strings = character(), fileEncoding = "UTF-8")
  list(countries = read("countries"), regions = read("regions"), languages = read("languages"),
       labels = read("labels"))
}

wiki_download <- function(url) {
  response <- wiki_request(url, json = FALSE)
  xml2::read_html(response$html, encoding = "UTF-8")
}

wiki_article <- function(year, country, place, language, page, fetch, fallback) {
  url <- function(lang, title) paste0("https://", lang, ".wikipedia.org/wiki/",
    utils::URLencode(gsub(" ", "_", enc2utf8(title)), reserved = TRUE))
  if (!is.null(page)) return(fetch(url(language, page)))
  title <- wiki_english_title(year, place, country)
  doc <- fetch(url("en", title))
  if (language == "en") return(doc)
  link <- xml2::xml_attr(xml2::xml_find_first(doc,
    sprintf("//a[@hreflang='%s']", language)), "href")
  prefix <- paste0("https://", language, ".wikipedia.org/wiki/")
  if (is.na(link) || !startsWith(link, prefix) ||
      !wiki_article_title(utils::URLdecode(sub("^.*/wiki/", "", link)))) {
    if (fallback) {
      warning("No linked ", language, " edition for ", title, ". Falling back to English.", immediate. = TRUE)
      attr(doc, "english_fallback") <- TRUE
      return(doc)
    }
    stop("No linked ", language, " edition for ", title,
         ". Supply page or explicitly choose another language.")
  }
  fetch(link)
}

wiki_clean <- function(x) trimws(stringi::stri_replace_all_regex(x, "[\\p{Z}\\s]+", " "))

#' Collect dated events from a Wikipedia year page
#'
#' Automatic discovery follows language links from the English year article.
#' For a broader search, use [wiki_catalogue()] and [collect_wiki_events()].
#' Set page to supply the article title directly. The parser reads lists,
#' date headings, definition lists and simple date-first tables. Review
#' warnings and the original revision for unusual date formats.
#'
#' @seealso [wiki_codes()], [write_wiki_events()]
#' @param uncertain Include entries with only month or year context. Their
#'   date and end_date are missing. Review these entries for non-event text.
#' @param date_order Numeric date order. The default auto accepts year-first
#'   dates and unambiguous month/day pairs. Set dmy or mdy for ambiguous
#'   pairs. Named months are independent of this setting. Leading 12-hour
#'   and 24-hour times stay local. Missing times and zones stay missing.
#' @param calendar Source calendar. One of gregorian, persian, islamic-civil
#'   or buddhist. Supply page for other calendars. ICU converts exact dates
#'   to Gregorian dates. The civil Islamic calendar can differ from observed dates.
#' @param page_month Integer from 1 to 12 for a standalone monthly page.
#' @param year One year in the source calendar.
#' @param country ISO 3166-1 alpha-2 code.
#' @param region Optional full ISO 3166-2 code.
#' @param language Wikipedia edition code. Defaults to the local choice in
#'   [wiki_codes()]. See fallback below.
#' @param fallback Warn and use English if the local parser or linked edition
#'   is unavailable. Set FALSE to require the requested language. Explicit
#'   page titles, network failures and extraction errors never switch editions.
#' @param page Optional exact article title in the selected edition. Overrides
#'   discovery. Verify that it covers the supplied geography and year.
#' @param section Optional vector of exact level-two headings.
#' @param months Optional twelve month names in calendar order. Separate
#'   alternate spellings with a vertical bar.
#' @return Data frame with one row per distinct dated description. Geography
#'   describes page scope. Unsupported list entries are skipped with a warning.
#'   Date fields are inclusive date and end_date, precision (day, range,
#'   month or year), calendar, source_year and source_month. Clock fields are time and time_zone.
#'   Columns include country, region, text, requested_language,
#'   language and fallback_used. The event_id hashes geography, language,
#'   date and description. Source metadata includes source_url, revision_id,
#'   source_revision, attribution, license, retrieved_at and schema_version.
#' @examples
#' \dontrun{
#' events <- wiki_events(2025, "US", "US-SC")
#' write_wiki_events(events, tempfile())
#' }
#' @export
wiki_events <- function(year, country, region = NULL, language = NULL,
                        page = NULL, section = NULL, months = NULL, fallback = TRUE,
                        uncertain = FALSE, calendar = "gregorian", page_month = NA_integer_,
                        date_order = c("auto", "dmy", "mdy")) {
  wiki_collect(year, country, region, language, page, section, months, wiki_download, fallback,
               uncertain, calendar, page_month, date_order = match.arg(date_order))
}

wiki_collect <- function(year, country, region = NULL, language = NULL, page = NULL,
                         section = NULL, months = NULL, fetch, fallback = TRUE,
                         uncertain = FALSE, calendar = "gregorian", page_month = NA_integer_,
                         codes = wiki_codes(), date_order = "auto") {
  if (!is.null(page) && (!is.character(page) || length(page) != 1L ||
                         is.na(page) || !nzchar(trimws(page))))
    stop("Supply a single non-empty article title in page.")
  calendar <- match.arg(calendar, c("gregorian", "persian", "islamic-civil", "buddhist"))
  stopifnot(is.logical(uncertain), length(uncertain) == 1, !is.na(uncertain),
            length(page_month) == 1, is.na(page_month) || page_month %in% 1:12)
  if (calendar != "gregorian" && is.null(page)) stop("Specify the source calendar page title.")
  stopifnot(length(year) == 1L, is.numeric(year), year %in% 1:9999,
            length(country) == 1L, country %in% codes$countries$country)
  place <- codes$countries[codes$countries$country == country, ]
  if (!is.null(region)) {
    stopifnot(length(region) == 1L, region %in% codes$regions$region,
              startsWith(region, paste0(country, "-")))
    place <- codes$regions[codes$regions$region == region, ]
  }
  place$name <- wiki_place(country, if (is.null(region)) NA_character_ else region, codes)
  if (is.null(language)) language <- place$language
  stopifnot(length(language) == 1L, grepl("^[a-z][a-z0-9-]*$", language))
  stopifnot(is.logical(fallback), length(fallback) == 1L, !is.na(fallback))
  requested <- language
  lang <- codes$languages[codes$languages$language == language, ]
  if ((!nrow(lang) || !nzchar(lang$section)) && (is.null(section) || is.null(months))) {
    if (!fallback || !is.null(page))
      stop("Supply section and months for ", language, " or choose another language.")
    warning("No built-in parser for ", language, ". Falling back to English.", immediate. = TRUE)
    language <- "en"
  }
  doc <- wiki_article(year, if (is.null(region)) country else "", place$name,
                      language, page, fetch, fallback)
  source <- xml2::xml_attr(xml2::xml_find_first(doc, "//link[@rel='canonical']"), "href")
  revision <- stringi::stri_match_first_regex(as.character(doc), '"wgRevisionId" *: *([0-9]+)')[2]
  if (is.na(source) || is.na(revision) || revision == "0")
    stop("Cannot identify the Wikipedia source revision.")
  if (isTRUE(attr(doc, "english_fallback"))) language <- "en"
  if (!startsWith(source, paste0("https://", language, ".wikipedia.org/wiki/")))
    stop("Unexpected Wikipedia edition.")
  if (language != requested) section <- months <- NULL
  lang <- codes$languages[codes$languages$language == language, ]
  if (is.null(section)) section <- unlist(strsplit(lang$section, "|", fixed = TRUE))
  if (is.null(months) && calendar != "gregorian")
    months <- stringi::stri_datetime_symbols(locale = paste0(language, "@calendar=", calendar))$Month
  if (is.null(months)) months <- unname(unlist(lang[paste0("m", 1:12)]))
  if (!is.character(section) || !length(section) || anyNA(section) || !all(nzchar(section)))
    stop("Supply one or more non-empty section headings.")
  if (!is.character(months) || length(months) != 12L || anyNA(months) || !all(nzchar(months)))
    stop("Supply twelve month names in calendar order.")
  rows <- wiki_parse(doc, year, section, months, calendar, uncertain, page_month, date_order)
  skipped <- attr(rows, "skipped")
  rows$country <- country
  rows$region <- if (is.null(region)) NA_character_ else region
  rows$requested_language <- requested
  rows$language <- language
  rows$fallback_used <- requested != language
  # IDs follow the description and date, not the revision or fetch time.
  # Include both endpoints when two events start together but end differently.
  when <- ifelse(rows$precision == "day", as.character(rows$date),
    paste(calendar, year, rows$source_month, rows$precision, rows$date, rows$end_date, sep = "/"))
  rows$event_id <- vapply(paste(country, rows$region, language, when, rows$text, sep = "|"),
    function(x) digest::digest(enc2utf8(x), algo = "sha256", serialize = FALSE), character(1),
    USE.NAMES = FALSE)
  rows$source_url <- source
  rows$revision_id <- revision
  rows$source_revision <- paste0("https://", language, ".wikipedia.org/w/index.php?oldid=", revision)
  rows$attribution <- paste(language, "Wikipedia contributors")
  rows$license <- "https://creativecommons.org/licenses/by-sa/4.0/"
  rows$retrieved_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  rows$schema_version <- 3L
  rows <- rows[order(rows$date), ]
  attr(rows, "skipped") <- skipped
  rows
}

#' Export Wikipedia events as UTF-8 JSON Lines
#'
#' Dates use YYYY-MM-DD. A missing region becomes JSON null. Retain the
#' attribution, source revision and license when sharing adapted text.
#' @examples
#' path <- system.file("wiki", "events-2025.rds", package = "newsdragger")
#' events <- readRDS(path)
#' write_wiki_events(events, tempfile(fileext = ".jsonl"))
#' @seealso [wiki_events()]
#' @param events Data frame from [wiki_events()] or several combined with rbind.
#' @param path New output filename. Existing files are refused.
#' @return Output path invisibly. Repeated event IDs keep their first row.
#' @export
write_wiki_events <- function(events, path) {
  stopifnot(is.data.frame(events), nrow(events) > 0, "event_id" %in% names(events),
            !anyNA(events$event_id), length(path) == 1L, !file.exists(path))
  con <- file(path, "wb")
  on.exit(close(con))
  jsonlite::stream_out(events[!duplicated(events$event_id), ], con,
                       verbose = FALSE, na = "null", Date = "ISO8601")
  invisible(path)
}
