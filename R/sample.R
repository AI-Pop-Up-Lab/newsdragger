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
  domains <- names(counts)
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
#' @return One numeric multiplier per candidate, including repeated domains.
#' @keywords internal
align_weights <- function(weights, keys) {
  if (is.null(weights)) return(rep(1, length(keys)))
  # Name lookup prevents a sorted spreadsheet from silently changing scores.
  if (!is.numeric(weights) || anyDuplicated(names(weights)) ||
      !all(keys %in% names(weights)) || any(!is.finite(weights)) || any(weights < 0))
    stop("Supply one finite nonnegative weight for every eligible key.")
  unname(weights[keys])
}

#' Draw distinct articles for one media diet
#'
#' @inheritParams candidates
#' @param k Positive whole number of distinct URLs required.
#' @param popularity_weights Named numeric vector keyed by exact URL, or NULL.
#' @param publisher_weights Named numeric vector keyed by lowercase domain,
#'   or NULL. Each eligible article receives its publisher's multiplier.
#' @details Pool distinct eligible URLs across the entire UTC day. Archives
#'   are never sampled. By default each remaining URL is equally likely.
#'   Each supplied vector must cover every eligible key. On each
#'   draw, probability is proportional to the product of the two weights
#'   among remaining URLs. NULL contributes one. Zero removes eligibility.
#'   Use set.seed() immediately before calling to repeat a draw.
#' @return A data frame of k rows in draw order, with archive_id, publisher and url.
#' @export
sample_articles <- function(inventory, diet, k, popularity_weights = NULL,
                            publisher_weights = NULL) {
  stopifnot(is.numeric(k), length(k) == 1L, is.finite(k), k > 0, k == floor(k))
  pool <- candidates(inventory, diet)
  # Pool first. A large publisher already has more chances through its volume.
  weights <- align_weights(popularity_weights, pool$url) *
    align_weights(publisher_weights, pool$publisher)
  if (any(!is.finite(weights)) || sum(weights > 0) < k)
    stop("Check weight products and ensure at least k positive candidates.")
  # sample.int draws row positions, including when there is only one row.
  index <- sample.int(nrow(pool), k, replace = FALSE, prob = weights / max(weights))
  pool[index, , drop = FALSE]
}
