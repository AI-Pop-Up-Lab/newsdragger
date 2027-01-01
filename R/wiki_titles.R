# English Wikipedia uses several names that differ from CLDR and ISO labels.
# Keep disambiguators in the article title, separate from the display name.
wiki_place <- function(country, region, codes) {
  key <- ifelse(is.na(region), country, region)
  labels <- ifelse(is.na(region),
    codes$countries$name[match(country, codes$countries$country)],
    codes$regions$name[match(region, codes$regions$region)])
  labels <- gsub(" & ", " and ", sub("^St\\. ", "Saint ", labels))
  overrides <- c(CD = "Democratic Republic of the Congo", CG = "Republic of the Congo",
    CI = "Ivory Coast", CZ = "Czech Republic", FM = "Federated States of Micronesia",
    GE = "Georgia (country)", HK = "Hong Kong", MM = "Myanmar", MO = "Macau",
    PS = "Palestine", TR = "Turkey", VI = "United States Virgin Islands",
    "US-GA" = "Georgia (U.S. state)", "US-DC" = "Washington, D.C.",
    "US-WA" = "Washington (state)", "GB-WLS" = "Wales", "ES-CT" = "Catalonia",
    "IN-MH" = "Maharashtra")
  hit <- key %in% names(overrides)
  labels[hit] <- overrides[key[hit]]
  labels
}

wiki_english_title <- function(year, place, country) {
  articles <- strsplit("US NL GB AE BS GM MV PH DO CZ CD CF MH KM VG CC CK FO FM IM MP CG SB VI", " ")[[1]]
  paste(year, ifelse(country %in% articles, "in the", "in"), place)
}

#' Match known English Wikipedia year URLs to geographic codes
#'
#' @param urls Character vector of English article URLs, for example from readLines.
#' @return One catalogue row per URL. Only exact annual title patterns for
#'   recognized countries and subdivisions are accepted. Unmatched titles
#'   stay in the result with status unmatched. Inspect these before filtering
#'   with [search_wiki_pages()]. No network requests or existence checks are made.
#' @details A supplied URL is a candidate. Historical or disputed territories
#'   without a clear code are deliberately left unmatched. Matching a title
#'   does not verify its content, current availability or article redirects.
#' @examples
#' wiki_url_catalogue("https://en.wikipedia.org/wiki/2025_in_the_Netherlands")
#' @export
wiki_url_catalogue <- function(urls) {
  stopifnot(is.character(urls), length(urls) > 0L)
  codes <- wiki_codes()
  # Only enable unambiguous or explicitly disambiguated subdivision titles.
  regions <- codes$regions$region
  regions <- regions[startsWith(regions, "US-") | regions %in%
    c("GB-ENG","GB-SCT","GB-WLS","GB-NIR","CA-QC","CA-NU","ES-CT",
      "IN-DL","IN-KL","IN-MH","IN-MN","IN-SK")]
  country <- c(codes$countries$country, substr(regions, 1, 2))
  region <- c(rep(NA_character_, nrow(codes$countries)), regions)
  place <- wiki_place(country, region, codes)
  labels <- sub("^1 in ", "", wiki_english_title(1, place, ifelse(is.na(region), country, "")))
  page <- stringi::stri_match_first_regex(trimws(urls),
    "^https?://en[.]wikipedia[.]org/wiki/([^?#]+)(?:[?#].*)?$")[, 2]
  page <- vapply(page, function(x) if (is.na(x)) NA_character_ else
    tryCatch(gsub("_", " ", utils::URLdecode(x)), error = function(e) NA_character_),
    character(1), USE.NAMES = FALSE)
  parts <- stringi::stri_match_first_regex(page, "^([1-9][0-9]{0,3}) in (.+)$")
  id <- match(parts[,3], labels)
  valid <- !is.na(id)
  data.frame(country = country[id], region = region[id], year = as.integer(parts[,2]),
             requested_language = "en", language = "en", page, page_month = NA_integer_,
             method = "supplied", fallback_used = FALSE,
             status = ifelse(valid, "available", "unmatched"),
             discovery_note = ifelse(valid, "", "Unrecognized title or geography"), url = urls)
}
