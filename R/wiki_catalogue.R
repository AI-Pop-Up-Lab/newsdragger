# One closure per run. A refresh checks each distinct request once, even
# when the same English fallback is needed by several requested editions.
wiki_cache <- function(cache, resume, refresh, delay, request = wiki_request) {
  stopifnot(is.logical(resume), length(resume) == 1, !is.na(resume),
            is.logical(refresh), length(refresh) == 1, !is.na(refresh),
            length(delay) == 1, is.finite(delay), delay >= 0)
  if (!dir.exists(cache)) dir.create(cache, recursive = TRUE)
  if (!dir.exists(cache)) stop("Cannot create wiki cache.")
  last <- -Inf
  seen <- new.env(parent = emptyenv())
  cached <- function(url, json = TRUE) {
    key <- digest::digest(url, algo = "sha256", serialize = FALSE)
    path <- file.path(cache, paste0(key, ".rds"))
    if (file.exists(path) && ((resume && !refresh) || exists(key, seen, inherits = FALSE))) {
      saved <- tryCatch(readRDS(path), error = function(e) NULL)
      if (!is.null(saved)) return(saved)
    }
    # On a refresh, avoid downloading unchanged article bodies.
    if (!json && resume && refresh && file.exists(path)) {
      previous <- tryCatch(readRDS(path), error = function(e) NULL)
      if (!is.null(previous$revision)) {
        lang <- sub("^https://([^.]+).*", "\\1", url)
        title <- utils::URLdecode(sub("^.*/wiki/", "", url))
        current <- tryCatch(wiki_api(cached, lang, action = "query", prop = "info",
                                     titles = title, redirects = 1)$query$pages[[1]]$lastrevid,
                            error = function(e) NULL)
        if (identical(as.character(current), previous$revision)) {
          assign(key, TRUE, seen)
          return(previous)
        }
      }
    }
    Sys.sleep(max(0, delay - (as.numeric(Sys.time()) - last)))
    last <<- as.numeric(Sys.time())
    value <- request(url, json)
    tmp <- tempfile(tmpdir = cache)
    on.exit(unlink(tmp))
    saveRDS(value, tmp)
    if (!file.rename(tmp, path)) stop("Could not save Wikipedia response.")
    assign(key, TRUE, seen)
    value
  }
  cached
}

wiki_request <- function(url, json) {
  path <- tempfile()
  on.exit(unlink(path))
  agent <- paste0("NewsDragger/", utils::packageVersion("newsdragger"),
                  " (https://github.com/AI-Pop-Up-Lab/newsdragger)")
  status <- utils::download.file(url, path, quiet = TRUE, mode = "wb", method = "libcurl",
                                 headers = c("User-Agent" = agent))
  if (status != 0L) stop("Wikipedia download failed for ", url)
  raw <- readBin(path, "raw", n = file.size(path))
  if (!json) {
    doc <- xml2::read_html(raw, encoding = "UTF-8")
    if (!length(xml2::xml_find_all(doc, "//link[@rel='canonical']"))) stop("Missing canonical URL.")
    revision <- stringi::stri_match_first_regex(as.character(doc), '"wgRevisionId" *: *([0-9]+)')[2]
    if (is.na(revision) || revision == "0") stop("Missing revision ID.")
    return(list(html = raw, revision = revision, time = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")))
  }
  data <- jsonlite::fromJSON(rawToChar(raw), simplifyVector = FALSE)
  if (!is.null(data$error)) stop(data$error$info)
  data
}

wiki_api <- function(get, lang, ...) {
  params <- c(list(...), list(format = "json"))
  encode <- function(x) utils::URLencode(enc2utf8(as.character(x)), reserved = TRUE)
  query <- paste(names(params), vapply(params, encode, character(1)), sep = "=", collapse = "&")
  host <- if (lang == "wikidata") "www.wikidata.org" else paste0(lang, ".wikipedia.org")
  get(paste0("https://", host, "/w/api.php?", query))
}

wiki_links <- function(get, language, title) {
  item <- wiki_api(get, "wikidata", action = "wbgetentities",
                   sites = paste0(gsub("-", "_", language), "wiki"),
                   titles = title, props = "sitelinks")
  sites <- item$entities[[1]]$sitelinks
  sites <- sites[grepl("^[a-z][a-z0-9_]*wiki$", names(sites)) &
                   !names(sites) %in% c("commonswiki","specieswiki","metawiki","wikidatawiki","mediawikiwiki")]
  titles <- vapply(sites, function(site) site$title, character(1))
  names(titles) <- gsub("_", "-", sub("wiki$", "", names(sites)))
  titles[wiki_article_title(titles)]
}

# Namespace links can point at portals or categories. Spanish Anexo pages
# are often the actual annual timelines.
wiki_article_title <- function(title) {
  !grepl(":", title, fixed = TRUE) | startsWith(title, "Anexo:")
}

wiki_titles <- function(year, label, lang, country) {
  if (lang == "en") return(unique(c(wiki_english_title(year, label, country),
    paste(label, year), paste(year, label))))
  joins <- switch(lang,
    fr = c("en","au","aux","dans le","dans la"), es = "en", pt = c("no","na","em","nos"),
    pl = "w", ru = c("\u0433\u043e\u0434 \u0432","\u0432"), uk = "\u0432", sv = "i", da = "i", no = "i",
    fi = "", tr = "", id = "di", ar = "\u0641\u064a", "in")
  if (lang %in% c("ja","zh","ko"))
    return(paste0(year, switch(lang, ja = "\u5e74\u306e", zh = "\u5e74", ko = "\ub144 "), label))
  unique(wiki_clean(c(paste(year, joins, label), paste(label, year), paste(year, label))))
}

wiki_candidates <- function(get, lang, label, year, guesses, months, problems) {
  # Require a full title match. Search results about individual incidents
  # often contain the same year and country as a year article.
  aliases <- strsplit(months, "|", fixed = TRUE)
  month <- unlist(aliases)
  indices <- rep(seq_along(aliases), lengths(aliases))
  monthly <- unlist(lapply(guesses, function(title) paste(month, title)))
  expected <- stringi::stri_trans_casefold(c(guesses, monthly))
  ids <- c(rep(NA_integer_, length(guesses)), rep(indices, length(guesses)))
  output <- list()
  for (kind in c("search", "categorymembers")) {
    params <- if (kind == "search")
      list(srsearch = paste(paste0("intitle:", year), label), srnamespace = 0, srlimit = 50, srprop = "")
    else list(cmtitle = paste0("Category:", guesses[1]), cmnamespace = 0, cmlimit = 500)
    repeat {
      response <- tryCatch(do.call(wiki_api, c(list(get, lang, action = "query", list = kind), params)),
                           error = problems)
      hits <- response$query[[kind]]
      for (hit in hits) {
        i <- match(stringi::stri_trans_casefold(hit$title), expected)
        if (!is.na(i)) output[[hit$title]] <- data.frame(language = lang,
          page = hit$title, page_month = ids[i], method = kind)
      }
      token <- response$continue$cmcontinue
      if (is.null(token) || kind != "categorymembers") break
      params$cmcontinue <- token
    }
  }
  if (length(output)) do.call(rbind, output)
}

# Exact titles can exist before search indexing or Wikidata linkage.
wiki_direct <- function(get, lang, guesses) {
  reply <- wiki_api(get, lang, action = "query", prop = "info|pageprops",
                    ppprop = "disambiguation", titles = paste(guesses, collapse = "|"))
  for (page in reply$query$pages) {
    if (isTRUE(page$ns == 0) && isTRUE(page$pageid > 0) &&
        is.null(page$missing) && is.null(page$redirect) &&
        is.null(page$pageprops$disambiguation) && page$title %in% guesses)
      return(data.frame(language = lang, page = page$title,
                        page_month = NA_integer_, method = "direct"))
  }
  NULL
}

wiki_discover <- function(get, codes, labels, country, region, year, requested, all, fallback, monthly) {
  place <- wiki_place(country, region, codes)
  scope <- if (is.na(region)) country else ""
  errors <- character()
  problem <- function(e) {
    errors <<- unique(c(errors, conditionMessage(e)))
    NULL
  }
  # English is a starting point for linked editions. Missing links still
  # trigger independent searches with the language-specific place label.
  seed <- wiki_titles(year, place, "en", scope)[1]
  links <- tryCatch(wiki_links(get, "en", seed), error = problem)
  targets <- unique(c(requested, if (all) c("en", names(links))))
  pages <- list()
  for (lang in unique(c(targets, if (fallback) "en"))) {
    if (lang == "und") next
    label <- labels$label[labels$country == country & labels$language == lang]
    if (!is.na(region) || !length(label) || lang == "en") label <- place
    guesses <- wiki_titles(year, label, lang, scope)
    if (!lang %in% names(links) && lang != "en") {
      native <- tryCatch(wiki_links(get, lang, guesses[1]), error = problem)
      links <- c(links, native[!names(native) %in% names(links)])
    }
    if (monthly || !lang %in% names(links)) {
      preset <- codes$languages[codes$languages$language == lang, ]
      months <- if (monthly && nrow(preset)) unname(unlist(preset[paste0("m", 1:12)])) else character()
      hits <- wiki_candidates(get, lang, label, year, unique(c(unname(links[names(links) == lang]), guesses)),
                              months, problem)
      if (!lang %in% names(links) && !any(is.na(hits$page_month))) {
        direct <- tryCatch(wiki_direct(get, lang, guesses), error = problem)
        hits <- rbind(hits, direct)
      }
      if (!is.null(hits) && nrow(hits) > 0L) pages[[lang]] <- hits
    }
  }
  if (all) targets <- unique(c(targets, names(links)))
  if (length(links)) pages[["wikidata"]] <- data.frame(language = names(links),
    page = unname(links), page_month = NA_integer_, method = "wikidata")
  found <- do.call(rbind, pages)
  if (!is.null(found)) found <- found[!duplicated(found[c("language", "page")], fromLast = TRUE), ]
  result <- lapply(targets, function(lang) {
    actual <- lang
    available <- found$language
    supported <- lang %in% codes$languages$language[nzchar(codes$languages$section)]
    if ((!lang %in% available || !supported) && fallback && "en" %in% available)
      actual <- "en"
    if (actual %in% available) {
      rows <- found[found$language == actual, ]
      status <- "available"
    } else {
      rows <- data.frame(language = lang, page = NA_character_, page_month = NA_integer_, method = NA_character_)
      status <- if (length(errors)) "discovery_error" else "missing"
    }
    notes <- if (!supported && actual != lang) c(errors, "No language preset") else errors
    data.frame(country, region, year, requested_language = lang, rows,
               fallback_used = lang != actual, status, discovery_note = paste(notes, collapse = " | "),
               row.names = NULL)
  })
  do.call(rbind, result)
}

#' Discover Wikipedia event pages without extracting their contents
#'
#' @param countries ISO country codes.
#' @param years Gregorian years.
#' @param include_regions TRUE adds all subdivisions. A vector of full ISO
#'   subdivision codes adds only those regions. National pages are included.
#' @param languages One of local, english, selected or all. All combines
#'   local and English searches with discovered Wikipedia sitelinks.
#' @param selected Wikipedia codes for selected mode.
#' @param fallback Allow English fallback for missing local or selected editions.
#' @param monthly Search for separate month pages in addition to annual pages.
#' @param cache Directory for persistent response checkpoints.
#' @param resume Allow reuse of cached responses. FALSE ignores previous runs.
#' @param refresh TRUE (default) checks current discovery results and article
#'   revisions. With resume enabled, FALSE reuses cached responses including
#'   negative results. Uncached requests still go online. If no article is
#'   linked or indexed, discovery checks expected page titles directly.
#' @param delay Minimum seconds between requests in this call.
#' @return A data frame with one row per discovered page or unmet request.
#'   Review page titles before collection. Discovery is heuristic.
#' @seealso [collect_wiki_events()]
#' @export
wiki_catalogue <- function(countries, years, include_regions = FALSE,
                           languages = c("local","english","selected","all"), selected = NULL,
                           fallback = TRUE, monthly = TRUE,
                           cache = file.path(tempdir(), "newsdragger-wiki"),
                           resume = TRUE, refresh = TRUE, delay = 0.5) {
  get <- wiki_cache(cache, resume, refresh, delay)
  wiki_plan(countries, years, include_regions, match.arg(languages), selected,
            fallback, monthly, get)
}

wiki_plan <- function(countries, years, include_regions, languages, selected, fallback, monthly, get) {
  codes <- wiki_codes()
  labels <- codes$labels
  stopifnot(length(countries) > 0, all(countries %in% codes$countries$country),
            is.numeric(years), length(years) > 0, all(years %in% 1:9999),
            is.logical(fallback), length(fallback) == 1, !is.na(fallback),
            is.logical(monthly), length(monthly) == 1, !is.na(monthly))
  if (languages == "selected" && (!is.character(selected) || !length(selected) ||
                                   !all(grepl("^[a-z][a-z0-9-]*$", selected))))
    stop("For selected mode, supply edition codes such as selected = c('nl', 'fr').")
  regions <- codes$regions[substr(codes$regions$region, 1, 2) %in% countries, ]
  if (is.character(include_regions)) {
    stopifnot(all(include_regions %in% regions$region))
    regions <- regions[regions$region %in% include_regions, ]
  } else if (identical(include_regions, FALSE)) regions <- regions[0, ]
  else stopifnot(identical(include_regions, TRUE))
  scopes <- rbind(data.frame(country = unique(countries), region = NA_character_,
    language = codes$countries$language[match(unique(countries), codes$countries$country)]),
    data.frame(country = substr(regions$region, 1, 2), regions[c("region","language")]))
  records <- list()
  for (i in seq_len(nrow(scopes))) for (year in unique(years)) {
    requested <- switch(languages, english = "en", selected = selected, scopes$language[i])
    records[[length(records) + 1L]] <- wiki_discover(get, codes, labels, scopes$country[i],
      scopes$region[i], year, requested, languages == "all",
      fallback && languages %in% c("local","selected"), monthly)
  }
  out <- do.call(rbind, records)
  rownames(out) <- NULL
  out
}

#' Search a previously discovered Wikipedia page catalogue offline
#'
#' @param catalogue A data frame from [wiki_catalogue()] or an RDS filename.
#' @param query Optional literal substring of a page title, country name or
#'   subdivision name. Matches ignore case and accents.
#' @param countries,years Optional vectors of country codes and years.
#' @param regions Optional full subdivision codes. Include NA for national pages.
#' @param languages Optional vector of actual edition codes.
#' @param status One or more discovery statuses. Defaults to available pages.
#'   Use NULL to include missing and failed searches.
#' @param fallback Include fallback results. Set FALSE to require the requested edition.
#' @return Matching catalogue rows suitable for [collect_wiki_events()].
#'   An empty result only means no match in the supplied catalogue.
#' @examples
#' index <- system.file("wiki", "catalogue.rds", package = "newsdragger")
#' search_wiki_pages(index, "Carolina", years = 2025)
#' @export
search_wiki_pages <- function(catalogue, query = NULL, countries = NULL, years = NULL,
                              regions = NULL, languages = NULL, status = "available",
                              fallback = TRUE) {
  if (is.character(catalogue)) {
    if (length(catalogue) != 1L || !file.exists(catalogue))
      stop("Supply a catalogue data frame or the path to one saved RDS file.")
    catalogue <- readRDS(catalogue)
  }
  columns <- c("country","region","year","language","status","page","fallback_used")
  stopifnot(is.data.frame(catalogue), all(columns %in% names(catalogue)),
            is.logical(fallback), length(fallback) == 1, !is.na(fallback))
  keep <- rep(TRUE, nrow(catalogue))
  filters <- list(country = countries, region = regions, year = years,
                  language = languages, status = status)
  for (field in names(filters)) {
    if (!is.null(filters[[field]])) keep <- keep & catalogue[[field]] %in% filters[[field]]
  }
  if (!fallback) keep <- keep & !catalogue$fallback_used
  rows <- catalogue[keep, , drop = FALSE]
  if (!is.null(query)) {
    stopifnot(is.character(query), length(query) == 1, !is.na(query))
    codes <- wiki_codes()
    normalize <- function(x) stringi::stri_trans_general(
      stringi::stri_trans_casefold(x), "NFD; [:Nonspacing Mark:] Remove; NFC")
    matches <- function(x) !is.na(x) & stringi::stri_detect_fixed(normalize(x), normalize(query))
    found <- matches(rows$page) |
      matches(codes$countries$name[match(rows$country, codes$countries$country)]) |
      matches(codes$regions$name[match(rows$region, codes$regions$region)])
    rows <- rows[found, , drop = FALSE]
  }
  rows
}
