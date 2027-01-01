#' Count distinct URLs by publisher
#'
#' @param inventory A list returned by [build_inventory()].
#' @param query One literal substring of a domain. Case, spaces and
#'   punctuation are ignored. The empty string lists every publisher.
#' @return A data frame of publisher and count, largest first.
#' @export
publishers <- function(inventory, query = "") {
  stopifnot(is.character(query), length(query) == 1L, !is.na(query))
  counts <- sort(table(inventory$articles$publisher), decreasing = TRUE)
  # Search loosely here, but require exact domains when sampling.
  # Preserve both output columns even when no article matched the country.
  domains <- as.character(names(counts))
  keys <- gsub("[^a-z0-9]", "", tolower(domains))
  needle <- gsub("[^a-z0-9]", "", tolower(query))
  keep <- if (needle == "") rep(TRUE, length(keys)) else grepl(needle, keys, fixed = TRUE)
  data.frame(publisher = domains[keep], count = as.integer(counts[keep]))
}

#' Select the eligible URLs for one media diet
#'
#' @inheritParams publishers
#' @param diet Character vector of exact publisher domains, including any
#'   desired subdomains separately. Repeating a domain has no effect.
#' @return The matching rows of inventory$articles in archive order.
#'   Use headline to score articles externally and url to match scores.
#'   Older inventories may lack the headline column.
#' @export
candidates <- function(inventory, diet) {
  stopifnot(is.character(diet), length(diet) > 0L, !anyNA(diet), all(nzchar(diet)))
  # Keep the original order so reordering a diet cannot change a seeded draw.
  pool <- inventory$articles
  pool[pool$publisher %in% tolower(diet), , drop = FALSE]
}

#' Align named weights with candidate rows
#'
#' @param weights NULL for equal weights or a numeric vector with unique
#'   names covering every key. Values must be finite and nonnegative.
#' @param keys Character vector of URLs or domains in candidate order.
#' @return One numeric weight per candidate URL, in inventory order.
#' @keywords internal
align_weights <- function(weights, keys) {
  if (is.null(weights)) return(rep(1, length(keys)))
  # Name lookup prevents a sorted spreadsheet from silently changing scores.
  if (!is.numeric(weights) || !is.null(dim(weights)) || is.null(names(weights)) ||
      anyNA(names(weights)) || anyDuplicated(names(weights)) ||
      !all(keys %in% names(weights)) || any(!is.finite(weights)) || any(weights < 0))
    stop("Supply one finite nonnegative weight for every eligible key.")
  unname(weights[keys])
}

#' Draw distinct articles for one media diet
#'
#' @inheritParams candidates
#' @param k Positive whole number of distinct URLs required.
#' @param popularity_weights Optional nonnegative numeric weights named by
#'   exact URL. Use comparable article view counts when available. NULL
#'   gives each eligible URL equal weight. No audience data is inferred.
#' @details Draw URLs without replacement across the reader's entire diet.
#'   Each URL's chance on the next draw is its weight divided by the sum of
#'   all remaining URL weights. A publisher's chance is the sum of those
#'   probabilities for its remaining URLs. Supply a score for every eligible
#'   URL. Zero excludes an article. Set the seed before sampling to repeat a draw.
#'   To select exactly the top k, give those URLs weight one and all others
#'   zero. Draw order remains random. For ranked retrieval, sort [candidates()]
#'   by score and pass the first k rows directly to [fetch_articles()].
#' @return A data frame of k rows in draw order, with archive_id, publisher and url.
#' @export
sample_articles <- function(inventory, diet, k, popularity_weights = NULL) {
  stopifnot(is.numeric(k), length(k) == 1L, is.finite(k), k > 0, k == floor(k))
  pool <- candidates(inventory, diet)
  scores <- align_weights(popularity_weights, pool$url)
  if (sum(scores > 0) < k) stop("Need at least k positive-weight URLs.")

  # Divide by the maximum to keep large view counts in range. R removes
  # each selected URL and renormalises the remaining scores at every draw.
  index <- sample.int(nrow(pool), k, replace = FALSE, prob = scores / max(scores))
  # Keep headline metadata in the inventory and preserve the draw schema.
  pool[index, setdiff(names(pool), "headline"), drop = FALSE]
}
