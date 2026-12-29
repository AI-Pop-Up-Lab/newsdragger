#' Match weight vectors to reader IDs
#'
#' @param weights NULL, a shared numeric vector, or a named list with one
#'   numeric vector or NULL per reader. Individual vectors are checked
#'   against that reader's eligible keys by [sample_articles()].
#' @param ids Unique reader IDs in the order of the diets.
#' @return A list in diet order with one weight specification per reader.
#' @keywords internal
reader_weights <- function(weights, ids) {
  # Index by ID so changing the order of a survey export never swaps diets.
  if (!is.list(weights)) return(rep(list(weights), length(ids)))
  if (anyDuplicated(names(weights)) || !setequal(ids, names(weights))) {
    stop("Weight lists must contain each reader ID exactly once.")
  }
  weights[ids]
}

#' Assign articles to multiple readers sharing a day and country
#'
#' @inheritParams sample_articles
#' @param diets Named list of character vectors of exact publisher domains.
#'   Each unique name is a reader ID. List order determines draw order.
#' @param k Named numeric vector of positive whole numbers, one per reader
#'   ID. The order of this vector does not matter.
#' @param popularity_weights A list named by reader ID. Each element is a
#'   numeric vector named by URL or NULL for equal URL weights. A single
#'   named numeric vector applies to all readers.
#' @return A data frame of reader, draw (within-reader position), archive_id,
#'   publisher and url. The same URL may occur for multiple readers.
#' @details Set the seed once before sampling. The random stream advances
#'   across readers. Each list must include every reader exactly once.
#'   Use comparable article view counts when available. Draw directly
#'   across each reader's URL pool as described in [sample_articles()].
#' @export
assign_articles <- function(inventory, diets, k, popularity_weights = NULL) {
  ids <- names(diets)
  # Match counts by ID so sorting a survey table cannot swap readers' diets.
  if (!is.list(diets) || !length(diets) || is.null(ids) || anyNA(ids) ||
      any(!nzchar(ids)) || anyDuplicated(ids) || !is.numeric(k) ||
      anyDuplicated(names(k)) || !setequal(ids, names(k)))
    stop("Give each diet and k value a matching, unique reader ID.")

  # Each reader can have their own article view counts. Resolve these
  # before sampling so list order never decides who gets which scores.
  urls <- reader_weights(popularity_weights, ids)

  # Index the full inventory once. For each reader we only need the row
  # numbers for their sources, sorted back into the original archive order.
  articles <- inventory$articles
  index <- split(seq_len(nrow(articles)), articles$publisher)
  assignments <- vector("list", length(ids))
  for (i in seq_along(ids)) {
    diet <- diets[[i]]
    stopifnot(is.character(diet))
    positions <- sort(unlist(index[unique(tolower(diet))], use.names = FALSE))
    subset <- list(articles = articles[positions, , drop = FALSE])
    # Each reader starts with a fresh pool. Never remove a previous
    # reader's selections, and never reset the seed inside this loop.
    selected <- sample_articles(subset, diet, k[[ids[i]]],
                                urls[[i]])
    assignments[[i]] <- data.frame(reader = ids[i], draw = seq_len(nrow(selected)),
                                   selected, row.names = NULL)
  }
  do.call(rbind, assignments)
}

#' Retrieve shared pages once across a sample of readers
#'
#' @inheritParams article_text
#' @inheritParams fetch_articles
#' @details See [fetch_articles()] for timing fields. Shared URLs have one
#'   completion time. The elapsed time includes worker startup and shutdown.
#'   With timing enabled, `workers_requested` records the input and
#'   `workers_used` records the number of processes used for retrieval.
#' @param assignments A `selections` table from [assign_articles()] or [collect_sample()].
#' @param workers Maximum number of R processes fetching pages. The default
#'   `"auto"` uses the smallest of the available CPU count reported by
#'   [parallelly::availableCores()], the number of selected publishers and
#'   eight. A positive integer overrides the CPU and eight-worker limits.
#'   Use 1 for serial retrieval. Each publisher has at most one worker
#'   at a time. That worker requests its pages one by one.
#' @return A list with `selections` (all draws, unchanged) and pages (one
#'   row per URL in first-draw order with url, text and error). Match on
#'   url to attach results to a reader. No persistent page cache is created.
#' @export
fetch_sample <- function(assignments, workers = "auto",
                         backend = c("trafilatura", "xml2"), timing = FALSE) {
  started <- as.numeric(Sys.time())
  backend <- match.arg(backend)
  requested <- workers
  plan <- page_queue(assignments, workers)
  queue <- plan$queue
  jobs <- plan$jobs
  workers <- plan$workers
  if (workers == 1L) {
    parts <- list(fetch_pages(queue["url"], backend, timing))
  } else {
    # Socket workers also work on Windows. Hand out one publisher at a
    # time so a busy source never receives simultaneous requests from us.
    # Resolve Python once before starting workers. Share its path only.
    # Each worker imports the module in its own R process.
    if (backend == "trafilatura") trafilatura_module()
    cluster <- parallel::makeCluster(workers)
    on.exit(parallel::stopCluster(cluster))
    if (backend == "trafilatura") {
      parallel::clusterCall(cluster, Sys.setenv,
                            RETICULATE_PYTHON = reticulate::py_config()$python)
    }
    parts <- parallel::parLapplyLB(cluster, jobs, fetch_pages,
                                   backend = backend, timing = timing, chunk.size = 1L)
    parallel::stopCluster(cluster)
    on.exit(NULL)
  }
  if (timing) {
    # Each worker timed its own job. Translate those local offsets to the
    # start of the sample call before matching shared URLs to readers.
    jobs_timed <- lapply(parts, attr, which = "timing")
    first <- vapply(jobs_timed, function(job) {
      (job$started_at - started) + job$setup_seconds
    }, numeric(1))
    clocks <- do.call(rbind, lapply(jobs_timed, function(job) {
      job$pages$ready_seconds <- job$pages$ready_seconds + (job$started_at - started)
      job$pages
    }))
    clocks <- clocks[match(queue$url, clocks$url), ]
    rownames(clocks) <- NULL
  }
  if (workers == 1L) {
    pages <- parts[[1L]]
  } else {
    pages <- do.call(rbind, parts)
    # Completion order must not affect the table returned to the caller.
    pages <- pages[match(queue$url, pages$url), , drop = FALSE]
  }
  rownames(pages) <- NULL
  if (timing) {
    attr(pages, "timing") <- list(started_at = started, setup_seconds = min(first),
                                 elapsed_seconds = as.numeric(Sys.time()) - started,
                                 pages = clocks, workers_requested = requested,
                                 workers_used = workers)
  }
  list(selections = assignments, pages = pages)
}

#' Collect news for a sample of readers on one UTC day and optionally retrieve shared pages
#'
#' @inheritParams assign_articles
#' @inheritParams collect_news
#' @inheritParams fetch_sample
#' @param k Named numeric vector of daily counts, one per reader ID.
#' @return A list with `selections` from [assign_articles()] and pages
#'   from [fetch_sample()]. With fetch disabled, pages is NULL.
#' @export
collect_sample <- function(day, diets, k, country = "US", fetch = FALSE,
                               workers = "auto", cache = tempdir(), popularity_weights = NULL,
                               inventory = NULL,
                               backend = c("trafilatura", "xml2"), timing = FALSE) {
  stopifnot(is.logical(fetch), length(fetch) == 1L, !is.na(fetch))
  # Parse the day's archives once for everyone with this location filter.
  inventory <- resolve_day(day, country, cache, inventory)
  assignments <- assign_articles(inventory, diets, k, popularity_weights)
  # Finish every draw before starting workers. Parallelism affects only I/O.
  if (fetch) return(fetch_sample(assignments, workers, match.arg(backend), timing))
  list(selections = assignments, pages = NULL)
}

#' Choose how many publishers can be served concurrently
#'
#' @inheritParams fetch_sample
#' @param publishers Number of distinct publishers with queued URLs.
#' @param cores CPU count available to R. Only evaluated for automatic selection.
#' @return An integer worker count, capped at one worker per publisher.
#' @keywords internal
worker_count <- function(workers, publishers, cores = parallelly::availableCores()) {
  # An explicit count lets users tune throughput for their own network.
  # Each process loads its own extractor, so limit automatic startup costs.
  if (identical(workers, "auto")) workers <- min(cores, 8L)
  if (!is.numeric(workers) || length(workers) != 1L || !is.finite(workers) ||
      workers < 1 || workers != floor(workers)) {
    stop('workers must be "auto" or a positive whole number.')
  }
  as.integer(min(workers, publishers))
}

#' Prepare the shared publisher queues
#'
#' @inheritParams fetch_sample
#' @return A list containing the distinct queue, jobs grouped by publisher
#'   and the number of workers that can be used.
#' @keywords internal
page_queue <- function(assignments, workers) {
  stopifnot(nrow(assignments) > 0L, !anyNA(assignments$publisher))
  # Remove repeats only from the download queue, never from assignments.
  queue <- assignments[!duplicated(assignments$url), c("publisher", "url")]
  jobs <- split(queue["url"], queue$publisher, drop = TRUE)
  workers <- worker_count(workers, length(jobs))
  list(queue = queue, jobs = jobs, workers = workers)
}

#' Estimate when each reader's selected pages will finish
#'
#' @param assignments A single draw from [sample_articles()] or a group
#'   from [assign_articles()]. A draw from [sample_articles()] uses serial retrieval.
#'   For a preview from [collect_news()], use `workers = 1L` to match
#'   individual retrieval.
#' @param seconds_per_page Positive average time in seconds to download
#'   and extract a page. Exclude one-time setup costs from this average.
#' @inheritParams fetch_sample
#' @return A data frame with one row per reader. `reader` identifies the
#'   reader and `pages` counts their draws. `solo_seconds` estimates how
#'   long it would take to fetch only that reader's pages in sequence.
#'   `ready_seconds` estimates when their last page finishes in the shared
#'   queue, measured from the first request. Both exclude setup.
#' @details No network requests are made. All pages are assumed to take
#'   equally long. With one or more workers, readers can wait behind other
#'   readers' requests. A shared URL finishes once for everyone who drew it.
#'   The batch function returns only after all readers finish.
#' @export
estimate_fetch <- function(assignments, seconds_per_page, workers = "auto") {
  stopifnot(is.numeric(seconds_per_page), length(seconds_per_page) == 1L,
            is.finite(seconds_per_page), seconds_per_page > 0)
  if (is.null(assignments$reader)) {
    # fetch_articles() always processes one person's pages in draw order.
    assignments$reader <- "individual"
    workers <- 1L
  }
  plan <- page_queue(assignments, workers)
  urls <- plan$queue$url
  finish <- seq_along(urls) * seconds_per_page
  if (plan$workers > 1L) {
    # Give each publisher to the next free worker. Track when each page
    # finishes, since a reader may need only the first page in a long job.
    free <- numeric(plan$workers)
    positions <- split(seq_along(urls), plan$queue$publisher, drop = TRUE)
    for (job in positions) {
      worker <- which.min(free)
      finish[job] <- free[worker] + seq_along(job) * seconds_per_page
      free[worker] <- max(finish[job])
    }
  }
  # Look up shared pages once, then take the latest finish for each reader.
  ids <- unique(assignments$reader)
  times <- finish[match(assignments$url, urls)]
  by_reader <- split(times, factor(assignments$reader, levels = ids))
  pages <- lengths(by_reader)
  data.frame(reader = ids, pages = pages, solo_seconds = pages * seconds_per_page,
             ready_seconds = vapply(by_reader, max, numeric(1)), row.names = NULL)
}
