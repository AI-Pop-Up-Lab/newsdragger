# Recreate the bundled evaluation from the supplied URL list. Requires network
# access on first use. Page text stays in the local cache, outside the package.
library(newsdragger)
library(xml2)
cache <- Sys.getenv("WIKI_BENCH_CACHE", "local-results/wiki-evaluation")
# Retry transient failures and cache successful HTTP responses.
cached <- function(path) {
  request <- newsdragger:::wiki_cache(path, TRUE, FALSE, 0.65)
  function(url, json = TRUE) {
    for (attempt in 1:3) {
      response <- tryCatch(request(url, json), error = function(e) e)
      if (!inherits(response, "error")) return(response)
      if (attempt < 3) Sys.sleep(2^attempt)
    }
    stop(response)
  }
}
get <- cached(cache)
get_api <- cached(Sys.getenv("WIKI_BENCH_API", cache))
urls <- unique(trimws(readLines("wikipedia_event_page_urls.txt", encoding = "UTF-8")))
stopifnot(length(urls) >= 250L, all(startsWith(urls, "https://en.wikipedia.org/wiki/")))
labels <- wiki_url_catalogue(urls)
codes <- wiki_codes()
rank <- order(vapply(paste0("newsdragger-eval-1:", urls), digest::digest,
                     "", algo = "sha256", serialize = FALSE), method = "radix")
title <- function(url) gsub("_", " ", utils::URLdecode(sub("^.*/wiki/", "", url)))
# A page-level extraction control. Interpret only simple English date labels
# independently of the parser. Require the same date and opening text.
anchors <- function(d, year, result) {
  items <- xml_find_all(d, paste0("//*[@id='mw-content-text']//li[not(ancestor::li or ancestor::table)",
     " and not(./ul or ./ol) and preceding::h2[1][@id='Events']]"))
  values <- newsdragger:::wiki_clean(xml_text(items))
  mon <- paste0("(", paste(month.name, collapse = "|"), ")")
  rx <- paste0("^(?:", mon, " ([0-9]{1,2})|([0-9]{1,2}) ", mon, ") +[-–—:] +(.{12,})$")
  m <- stringi::stri_match_first_regex(values, rx)
  m <- m[!is.na(m[,1]), , drop = FALSE]
  if (!nrow(m)) return(c(0L, 0L))
  month <- match(ifelse(is.na(m[,2]), m[,5], m[,2]), month.name)
  day <- as.integer(ifelse(is.na(m[,3]), m[,4], m[,3]))
  dates <- sprintf("%04d-%02d-%02d", year, month, day)
  prefix <- substr(m[,6], 1, 12)
  matched <- vapply(seq_along(dates), function(j)
    any(as.character(result$date) == dates[j] & startsWith(result$text, prefix[j])), TRUE)
  c(length(dates), sum(matched))
}
# Keep only birth and death sections, preserving their headings and nested lists.
negative_sections <- function(d, year) {
  nodes <- xml_find_all(d, paste0("//*[@id='mw-content-text']//*[self::li or self::h3 or self::h4]",
    "[not(ancestor::li or ancestor::table) and preceding::h2[1][@id='Births' or @id='Deaths']]"))
  if (!any(xml_name(nodes) == "li")) return(NA)
  control <- read_html(paste0("<h2>Births</h2>",paste(as.character(nodes), collapse = "")))
  !is.null(parse(control, year, "en"))
}
parse <- function(d, year, language) {
  preset <- codes$languages[codes$languages$language == language, ]
  if (!nrow(preset) || !nzchar(preset$section)) return(NULL)
  months <- unname(unlist(preset[paste0("m", 1:12)]))
  sections <- strsplit(preset$section, "|", fixed = TRUE)[[1]]
  tryCatch(suppressWarnings(newsdragger:::wiki_parse(d, year, sections, months)),
    error = function(e) {
      if (!startsWith(conditionMessage(e), "No events found")) stop(e)
      NULL
    })
}
fetch <- function(url) get(url, FALSE)
foreign <- list()
negatives <- character()
english <- lapply(51:250, function(i) {
  row <- labels[rank[i], ]
  response <- fetch(row$url)
  stopifnot(!is.null(response))
  d <- read_html(response$html, encoding = "UTF-8")
  # Wikidata's sitelinks are compared with the English page's rendered links.
  links <- newsdragger:::wiki_links(get_api, "en", row$page)
  a <- xml_find_all(d, "//a[@hreflang]")
  url <- xml_attr(a, "href")
  lang <- xml_attr(a, "hreflang")
  valid <- lang != "en" & startsWith(url, paste0("https://",lang,".wikipedia.org/wiki/"))
  if (any(valid)) {
    targets <- vapply(url[valid], title, "", USE.NAMES = FALSE)
    article <- !grepl(":", targets, fixed = TRUE) | startsWith(targets, "Anexo:")
    foreign[[i]] <<- data.frame(parent = i, year = row$year, language = lang[valid],
       url = url[valid], article, linked = lang[valid] %in% names(links) &
         unname(links[lang[valid]]) == targets)
  }
  candidates <- xml_attr(xml_find_all(d, "//*[@id='mw-content-text']//a[@title and not(contains(@class,'new'))]"), "title")
  topics <- paste0("^[0-9]{3,4} .*(election|football|Olympics|basketball|cricket|in sports|",
    "in music|in film|in literature|in art|in poetry|in science|referendum|in tennis|",
    "in television|World Cup|baseball|in aviation|in politics|in athletics|in rugby|",
    "in cycling|in chess|in golf|in soccer|in architecture)")
  negatives <<- union(negatives, candidates[grepl(topics, candidates)])
  excluded <- negative_sections(d, row$year)
  # Parsing removes elements. Use an independent DOM for the control labels.
  result <- parse(d, row$year, "en")
  reference <- read_html(response$html, encoding = "UTF-8")
  xml_remove(xml_find_all(reference, "//sup[contains(@class,'reference')]"))
  checks <- anchors(reference, row$year, result)
  data.frame(id = i, url = row$url, revision = response$revision, year = row$year,
     matched = row$status == "available", sitelink = "en" %in% names(links) && links[["en"]] == row$page,
     events = NROW(result), controls = checks[1], recovered = checks[2], leaked = excluded)
})
english <- do.call(rbind, english)
foreign <- unique(do.call(rbind, foreign))
foreign$sampled <- ave(foreign$parent, foreign$language, FUN = seq_along) <= 12
foreign$events <- NA_integer_
foreign$revision <- NA_character_
foreign$preset <- foreign$language %in% subset(codes$languages, nzchar(section))$language
for (i in which(foreign$sampled & foreign$article)) {
  response <- fetch(foreign$url[i])
  d <- read_html(response$html, encoding = "UTF-8")
  foreign$revision[i] <- response$revision
  foreign$events[i] <- NROW(parse(d, foreign$year[i], foreign$language[i]))
}
controls <- wiki_url_catalogue(paste0("https://en.wikipedia.org/wiki/", gsub(" ", "_", negatives)))
# Near misses: the year immediately before each country's first supplied
# title. Absence from the input list alone is not evidence of non-existence.
national <- subset(labels, status == "available" & is.na(region))
prior <- aggregate(year ~ country, national, min)
prior$year <- prior$year - 1L
prior <- prior[order(vapply(prior$country,digest::digest,"",algo="sha256",serialize=FALSE),
                     method = "radix"), ][1:60,]
prior$page <- sub("^[0-9]+ ", "", national$page[match(prior$country,national$country)])
prior$page <- paste(prior$year, prior$page)
missing <- unlist(lapply(split(prior$page, ceiling(seq_len(nrow(prior)) / 20)), function(group) {
  pages <- newsdragger:::wiki_api(get_api, "en", action="query", titles=paste(group,collapse="|"),
                                 prop="info", redirects=1)$query$pages
  vapply(pages[vapply(pages,function(x)!is.null(x$missing),TRUE)], function(x)x$title,"")
}), use.names=FALSE)
prior <- prior[prior$page %in% missing, ]
prior$outcome <- vapply(seq_len(nrow(prior)), function(i) {
  result <- newsdragger:::wiki_plan(prior$country[i], prior$year[i], FALSE,
                                      "english", NULL, FALSE, FALSE, get_api)
  if (any(nzchar(result$discovery_note))) "incomplete" else if (any(result$status=="available"))
    "candidate" else "rejected"
}, "")

bench <- list(absent = prior, english = english, editions = foreign, negatives = controls[c("url","status")],
              inventory = data.frame(place = sub("^[0-9]+ in ", "", labels$page),
                                     year = labels$year, matched = labels$status == "available"))
output <- "local-results/wiki-evaluation"
dir.create(output, recursive = TRUE, showWarnings = FALSE)
saveRDS(bench, file.path(output, "benchmark.rds"), compress = "xz")
writeLines(capture.output(sessionInfo()), file.path(output, "session.txt"))
message("Saved the fresh benchmark to ", output)
