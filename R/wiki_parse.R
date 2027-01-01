wiki_digits <- function(x) {
  # Arabic-Indic, Persian, Bengali, Devanagari, fullwidth and Thai.
  zeros <- c(0x660, 0x6f0, 0x9e6, 0x966, 0xff10, 0xe50)
  digits <- intToUtf8(unlist(lapply(zeros, function(z) z + 0:9)))
  chartr(digits, strrep("0123456789", length(zeros)), x)
}

wiki_day <- function(year, month, day, calendar) {
  label <- sprintf("%04d-%02d-%02d", as.integer(year), as.integer(month), as.integer(day))
  if (calendar == "gregorian") return(as.Date(label, "%Y-%m-%d"))
  as.Date(stringi::stri_datetime_parse(label, "yyyy-MM-dd", lenient = FALSE,
    locale = paste0("en@calendar=", calendar), tz = "UTC"), tz = "UTC")
}

# Compile month aliases once per article. Keep ranges distinct from prose
# beginning with a quantity ("March 4 - 11 people ...").
wiki_dates <- function(months, year, calendar, date_order = "auto") {
  if (identical(months[1], "\u4e00\u6708"))
    months <- paste(months, paste0(1:12, "\u6708"), sep = "|")
  if (identical(months[1], "\u05d9\u05e0\u05d5\u05d0\u05e8"))
    months <- paste(months, paste0("\u05d1", months), sep = "|")
  aliases <- strsplit(wiki_digits(months), "|", fixed = TRUE)
  keys <- stringi::stri_trans_casefold(unlist(aliases))
  numbers <- rep(seq_along(aliases), lengths(aliases))
  month_id <- function(x) numbers[match(stringi::stri_trans_casefold(x), keys)]
  mon <- paste0("(", paste0("\\Q", unlist(aliases), "\\E", collapse = "|"), ")")
  day <- "([0-9]{1,2})(?:st|nd|rd|th|er|\u00ba|\u65e5|\uc77c|\\.)?"
  sep <- " *(?:[-\u2013\u2014]|to|au|bis|al|a) *"
  boundary <- "(?=$|[ :\uff1a\uff0c\u2013\u2014,\\-])"
  forms <- c(
    paste0(day, " +", mon, sep, day, " +", mon),
    paste0(mon, " *", day, sep, mon, " *", day),
    paste0(day, sep, day, " +", mon),
    paste0(mon, " *", day, sep, day, "(?!:[0-9])(?= *($|[\u2013\u2014:]|- ))"),
    paste0(day, " +(?:de +)?", mon),
    paste0(mon, " *", day),
    paste0(day, "(?= *($|[\u2013\u2014:]|- ))"))
  forms <- paste0("(?i)^", forms, boundary)
  parse <- function(x, month = NA_integer_) {
    # French and English timelines sometimes include a weekday and year.
    x <- stringi::stri_replace_first_regex(x, paste0(
      "(?i)^(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|",
      "monday|tuesday|wednesday|thursday|friday|saturday|sunday),? +(?=[0-9])"), "")
    original <- x
    x <- wiki_digits(x)
    if (grepl("^[0-9]{1,4}[-./][0-9]", x) &&
        !stringi::stri_detect_regex(x, paste0("(?i)^[0-9]{1,2}-[0-9]{1,2} +", mon, boundary))) {
      numeric_date <- wiki_numeric_date(original, x, year, calendar, date_order)
      if (!is.null(numeric_date)) return(numeric_date)
    }
    for (i in seq_along(forms)) {
      if (i == 7 && is.na(month)) break
      m <- stringi::stri_match_first_regex(x, forms[i])
      if (is.na(m[1])) next
      parts <- switch(i,
        c(month_id(m[3]), m[2], month_id(m[5]), m[4]),
        c(month_id(m[2]), m[3], month_id(m[4]), m[5]),
        c(month_id(m[4]), m[2], month_id(m[4]), m[3]),
        c(month_id(m[2]), m[3], month_id(m[2]), m[4]),
        c(month_id(m[3]), m[2]), c(month_id(m[2]), m[3]), c(month, m[2]))
      start <- wiki_day(year, parts[1], parts[2], calendar)
      end <- if (i <= 4) wiki_day(year, parts[3], parts[4], calendar) else start
      if (is.na(start) || is.na(end) || end < start) return(list(invalid = TRUE))
      rest <- substring(original, nchar(m[1]) + 1L)
      rest <- sub(paste0("^,? +", year, "(?= *[-\u2013\u2014:]|$)"), "", rest, perl = TRUE)
      return(list(date = start, end_date = end, month = as.integer(parts[1]),
                  precision = if (i <= 4) "range" else "day",
                  text = sub("^ *[-\u2013\u2014:\uff1a\uff0c,]? *", "", rest)))
    }
    NULL
  }
  month_context <- function(x) {
    m <- stringi::stri_match_first_regex(wiki_digits(x), paste0("(?i)^", mon, " *[-\u2013\u2014:\uff1a] +"))
    month_id(m[2])
  }
  list(parse = parse, month = function(x) month_id(wiki_digits(x)), context = month_context)
}

wiki_parse <- function(doc, year, sections, months, calendar = "gregorian",
                       uncertain = FALSE, page_month = NA_integer_, date_order = "auto") {
  xml2::xml_remove(xml2::xml_find_all(doc, paste(
    "//sup[contains(@class,'reference')] | //span[contains(@class,'mw-editsection')]",
    "| //table[contains(@class,'navbox') or contains(@class,'infobox')]")))
  content <- xml2::xml_find_first(doc, "//*[@id='mw-content-text']")
  if (inherits(content, "xml_missing")) content <- doc
  nodes <- xml2::xml_find_all(content, paste(
    ".//h2 | .//h3 | .//h4 | .//h5 | .//li[not(ancestor::li or ancestor::table)]",
    "| .//tr[not(ancestor::tr)] | .//dt[not(ancestor::li)] | .//dd[not(ancestor::li)]"))
  dates <- wiki_dates(months, year, calendar, date_order)
  sections <- stringi::stri_trans_casefold(sections)
  active <- !is.na(page_month)
  month <- page_month
  heading <- NULL
  detached <- NULL
  rows <- list()
  missed <- character()
  skip <- function(reason) missed <<- c(missed, reason)
  visit <- function(node, inherited = NULL, context = "", value = NULL) {
    children <- xml2::xml_find_all(node, "./ul/li | ./ol/li")
    if (is.null(value)) {
      parts <- xml2::xml_find_all(node, "./node()[not(self::ul or self::ol or self::comment())]")
      value <- wiki_clean(paste0(xml2::xml_text(parts), collapse = ""))
    }
    parsed <- if (is.null(inherited)) dates$parse(value, month) else NULL
    if (isTRUE(inherited$ambiguous) || isTRUE(parsed$ambiguous)) return(skip("ambiguous_date"))
    if (isTRUE(inherited$invalid) || isTRUE(parsed$invalid)) return(skip("invalid_date"))
    if (!is.null(parsed)) {
      value <- parsed$text
      inherited <- parsed
    }
    value <- trimws(paste(context, value))
    # A figure can split a dated bullet and its nested list into two
    # sibling lists. Carry the date only to the matching empty wrapper.
    if (!length(children) && !nzchar(value) && !is.null(parsed)) {
      wrapper <- xml2::xml_find_first(node, paste0(
        "self::li[not(following-sibling::li)]/../following-sibling::*[not(self::figure)][1]",
        "[self::ul or self::ol]/li[1][ul or ol][not(normalize-space(text()))]"))
      if (!inherits(wrapper, "xml_missing")) {
        detached <<- list(node = wrapper, date = parsed)
        return(invisible(NULL))
      }
    }
    if (length(children)) {
      for (child in children) visit(child, inherited, value)
      return(invisible(NULL))
    }
    if (!nzchar(value)) return(skip("empty_text"))
    if (is.null(inherited)) {
      if (!uncertain) return(skip("unrecognized_date"))
      explicit <- dates$context(value)
      if (!is.na(explicit)) month <- explicit
      inherited <- list(date = as.Date(NA), end_date = as.Date(NA), month = month,
                        precision = if (is.na(month)) "year" else "month")
    }
    rows[[length(rows) + 1L]] <<- data.frame(date = inherited$date,
      end_date = inherited$end_date, precision = inherited$precision,
      source_year = year, source_month = inherited$month, calendar = calendar, text = value)
  }
  for (node in nodes) {
    tag <- xml2::xml_name(node)
    if (tag %in% c("h2", "h3", "h4", "h5", "dt")) {
      label <- wiki_clean(xml2::xml_text(node))
      index <- dates$month(label)
      if (tag == "h2") {
        month <- page_month
        active <- stringi::stri_trans_casefold(label) %in% sections || !is.na(index) ||
          (!is.na(page_month) && !is.null(dates$parse(label, page_month)))
      }
      if (!active) next
      if (!is.na(index)) month <- index
      if (tolower(label) %in% c("unknown date", "date unknown", "undated", "unknown"))
        month <- NA_integer_
      heading <- dates$parse(label, month)
      next
    }
    if (!active) next
    if (tag == "tr") {
      cells <- xml2::xml_find_all(node, "./td|./th")
      if (!length(xml2::xml_find_all(node, "./td")) || length(cells) < 2) next
      values <- wiki_clean(xml2::xml_text(cells))
      visit(node, value = paste(values, collapse = " \u2013 "))
    } else if (!is.null(detached) && identical(detached$node, node)) {
      visit(node, detached$date)
      detached <- NULL
    } else visit(node, heading)
  }
  if (!length(rows)) stop("No events found. Check headings and dates. ",
                          paste(names(table(missed)), table(missed), collapse = ", "))
  if (length(missed)) warning(length(missed), " entries skipped: ",
    paste(names(table(missed)), table(missed), collapse = ", "))
  result <- unique(do.call(rbind, rows))
  result <- cbind(result, wiki_clock(result$text))
  attr(result, "skipped") <- table(missed)
  result
}
