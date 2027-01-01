# Numeric dates must be anchored and delimited. Never use the machine locale.
wiki_numeric_date <- function(original, normalized, year, calendar, date_order) {
  match <- stringi::stri_match_first_regex(normalized, paste0(
    "^([0-9]{1,4})([-./])([0-9]{1,2})(?:\\2([0-9]{1,4}))?",
    "(?=$|T[0-9]|[ :\u2013\u2014])"))
  if (is.na(match[1])) return(NULL)
  a <- as.integer(match[2])
  b <- as.integer(match[4])
  third <- as.integer(match[5])
  if (nchar(match[2]) == 4L) {
    if (a != year || is.na(third) || nchar(match[5]) > 2L) return(list(invalid = TRUE))
    month <- b
    day <- third
  } else {
    if (nchar(match[2]) > 2L || (!is.na(third) && third != year)) return(list(invalid = TRUE))
    if (date_order == "auto") {
      if (a <= 12 && b <= 12 && a != b) return(list(ambiguous = TRUE))
      date_order <- if (a > 12) "dmy" else "mdy"
    }
    month <- if (date_order == "dmy") b else a
    day <- if (date_order == "dmy") a else b
  }
  date <- wiki_day(year, month, day, calendar)
  if (is.na(date)) return(list(invalid = TRUE))
  rest <- substring(original, nchar(match[1]) + 1L)
  rest <- sub("^T(?=[0-9])", "", rest, perl = TRUE)
  list(date = date, end_date = date, precision = "day", month = month,
       text = sub("^ *[-\u2013\u2014:\uff1a,]? *", "", rest))
}

# Preserve the original time in text for auditing and ID stability.
wiki_clock <- function(text) {
  value <- wiki_digits(text)
  m <- stringi::stri_match_first_regex(value, paste0(
    "(?i)^(?:at +)?([0-9]{1,2})(?::([0-5][0-9])(?::([0-5][0-9]))?)?",
    " *(a\\.?m\\.?|p\\.?m\\.?)? *(Z|(?:UTC|GMT)?[+-](?:0[0-9]|1[0-4]):?[0-5][0-9]|UTC|GMT)?",
    "(?=$|[ ,;:()\\-\u2013\u2014])"))
  hour <- as.integer(m[,2])
  meridian <- tolower(substr(m[,5], 1, 1))
  valid <- !is.na(hour) & ((!is.na(meridian) & hour >= 1 & hour <= 12) |
    (is.na(meridian) & hour <= 23 & !is.na(m[,3])))
  pm <- !is.na(meridian)
  hour[pm] <- hour[pm] %% 12L + 12L * (meridian[pm] == "p")
  clock <- sprintf("%02d:%s", hour, ifelse(is.na(m[,3]), "00", m[,3]))
  seconds <- !is.na(m[,4])
  clock[seconds] <- paste0(clock[seconds], ":", m[seconds,4])
  data.frame(time = ifelse(valid, clock, NA_character_),
             time_zone = ifelse(valid, toupper(m[,6]), NA_character_))
}
