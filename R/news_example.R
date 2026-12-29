#' A day of US news and extraction results for two reader workflows
#'
#' A compact example from all 96 standard GDELT GKG archives for 26 August
#' 2026 UTC. Use it directly after loading newsdragger. No download is needed.
#' @format A list with four elements.
#' \describe{
#'   \item{inventory}{A [build_inventory()] result with all US coverage
#'   counts and the 207 eligible URLs for foxnews.com and cnn.com only.}
#'   \item{totals}{Distinct URL and publisher counts before applying the diet.}
#'   \item{individual}{Five rows selected with seed 26, with archive_id, publisher,
#'   URL, error and the full extracted text from [fetch_articles()].}
#'   \item{sample}{A list of 12 assignments and 11 distinct pages from
#'   seed 7. A draws five from both sources, B four from Fox News and C
#'   three from CNN. Pages contain url, error and text from [fetch_sample()].}
#' }
#' @details The recorded data frames preserve the fields and values from
#' the live calls using Trafilatura 2.4.0 with comments disabled. Pages can change between requests.
#' Both page tables have a timing attribute from the same requests. See
#' [fetch_articles()] for the fields and units.
#' @source GDELT Global Knowledge Graph and text extracted from the selected
#' publisher URLs. The repository includes data-raw/news_example.R to refresh them.
#' @examples
#' publishers(news_example$inventory)
#' news_example$individual[c("publisher", "error")]
#' table(news_example$sample$assignments$reader)
"news_example"
