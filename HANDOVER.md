# NewsDragger handover · 30 December 2026

**Decision for v0.4.2.** Researchers supply their own article scores. Keep uniform sampling as the default. The inventory and `candidates()` expose GDELT headlines. The individual guide covers ranking and top K retrieval. The earlier weighting research below is historical and needs no further implementation.

## Historical notes · 29 December 2026

## Released baseline

- [GitHub release v0.4.1](https://github.com/AI-Pop-Up-Lab/newsdragger/releases/tag/v0.4.1), commit `ea9acda`, branch `main`. The source tarball and SHA-256 checksum were published. The working tree matched origin before this handover.
- R package, R >= 4.1. The last package check passed with zero errors and warnings and one note for 15 marked UTF-8 strings in the real article data. Preserve their encoding.
- Exactly three guides remain. Keep both the executable Rmd and generated GitHub Markdown for [example data](vignettes/package-example-data.md), [individual](vignettes/individual.md) and [sample](vignettes/sample.md). The old step-by-step guides and one-call filenames were deliberately removed.
- Keep the logo, citation near the top of the README, installed citation in `inst/CITATION`, roxygen help for every function and argument, and `manual.pdf`. Use “sample” for groups. Prefer concise prose, tables and diagrams. Comment R code for human inspection.
- This handover is for maintainers and is excluded from R builds. No new release is required for it.

## What works today

| File | Behaviour to preserve |
|---|---|
| [R/day.R](R/day.R) | Build one inventory per UTC day and country filter from 96 public quarter-hour GKG ZIPs. Cache ZIPs, pool URLs across archives and retain the first occurrence of each exact URL. The US filter means a US location mention, not US readership. `archive_id` is an archive timestamp. |
| [R/sample.R](R/sample.R) | Filter the reader’s publisher diet. Draw distinct URLs without replacement. `popularity_weights` accepts nonnegative finite numbers named by exact URL. Cover all eligible URLs. Zero excludes a URL. Require at least k positive candidates. |
| [R/readers.R](R/readers.R) | `assign_articles()` and `collect_sample()` take named diets and named counts k. Weights can be one shared URL vector or a named list keyed by every reader ID, with NULL allowed per reader. Each reader starts with a fresh pool. Seed once before the group draw. |
| [R/collect.R](R/collect.R) | `collect_news()` and `fetch_articles()` serve one persona. R downloads HTML and calls Trafilatura 2.4.0 locally through reticulate with reader comments disabled. Python setup is lazy. Explicit `backend = "xml2"` is available. |
| [R/readers.R](R/readers.R) | `fetch_sample()` retrieves each distinct URL once after all draws. At most one active worker per publisher. Automatic limit is the minimum of available CPUs, selected publishers and eight. A positive integer overrides the CPU and eight-worker limits. Individuals fetch serially. |

Both collection workflows return `selections` (reader, draw, archive_id, publisher, url) and `pages` (url, error, text). Join by URL. Metadata previews have NULL pages. Keep failures and never redraw to replace them. With `timing = TRUE`, measurements are in `attr(result$pages, "timing")`. Sample timings include requested and effective workers. `estimate_fetch()` excludes setup. The bundled run used two explicit workers before automatic scheduling was introduced.

## Reproduce the baseline offline

With the current package installed, this exercises the actual sample interface without any downloads.

```r
library(newsdragger)
inv <- news_example$inventory
diet <- c("foxnews.com", "cnn.com")
diets <- list(A = diet, B = "foxnews.com", C = "cnn.com")
k <- c(A = 5, B = 4, C = 3)

set.seed(26)
one <- collect_news("2026-08-26", diet, 5, inventory = inv)
set.seed(7)
many <- collect_sample("2026-08-26", diets, k, inventory = inv)
stopifnot(identical(one$selections, news_example$individual$selections),
          identical(many$selections, news_example$sample$selections),
          is.null(one$pages), is.null(many$pages))
```

The example day has 56,370 distinct US-filtered URLs across 5,033 sources. The bundled inventory keeps all 96 coverage rows and 207 URLs for the two outlets (105 Fox News, 102 CNN). One persona drew five pages. The sample drew 12 articles sharing 11 pages. The two runs used 16 distinct URLs in total. Original elapsed times were 6.69 s and 8.59 s including setup, excluding GDELT processing.

**Do not fetch all 56,370 articles.** Reuse the metadata. Only fetch selected URLs for intentional live tests. The saved full text, errors and timings are genuine. Preserve them unless deliberately refreshing. Print the complete page tables once in each relevant guide using ordinary R output. Keep extraction details at the bottom and one Retrieval time section. The [data refresh script](data-raw/news_example.R) contacts publishers and overwrites the bundled dataset. Avoid running it just to explore metadata.

## Remaining research question

The user wants a proxy for **probability of being read**. Given a fixed K, the package models which article the reader chooses next, conditional on another read. It does not estimate whether someone reads news at all or the probability of finishing an article.

The user explicitly removed publisher weights. Keep one pool of eligible URLs per reader. On each draw an article’s probability is its weight divided by the sum of weights still available to that reader. Default weights are all one. With N URLs the first-draw probability is 1/N and the chance of appearing in the full uniform draw is K/N. A publisher’s share emerges from its articles. Never draw publishers first or impose publisher quotas.

Comparable URL-level viewership is the preferred input where available. Align audience, geography, time window and counting method. Distinguish missing observations from genuine zeros. Neither the GKG nor Trafilatura supplies readership. The package already accepts external weights. The unresolved issue is how to obtain or approximate them credibly.

### Evidence collected for 26 August 2026 UTC

| Source | Finding | Implication |
|---|---|---|
| [GDELT Frontpage Graph](https://blog.gdeltproject.org/announcing-gdelt-global-frontpage-graph-gfg/) | The six fields are DATE, FromFrontPageURL, LinkID, LinkPercentMaxID, ToLinkURL and LinkText. All 24 hourly files for this day returned 45-byte gzip archives with zero decompressed rows. | Missing coverage. Do not assign zero visibility. Check other dates before making broader claims. Link order is HTML order, not measured visual attention. |
| [GKG 2.1 codebook](https://data.gdeltproject.org/documentation/GDELT-Global_Knowledge_Graph_Codebook-V2.1.pdf) and [Extras documentation](https://blog.gdeltproject.org/new-gkg-2-0-article-metadata-fields/) | The current parser uses columns 4, 5 and 11. Column 27 contains extra tags. Of the 207 eligible first records, 207 had PAGE_TITLE, 204 PAGE_PRECISEPUBTIMESTAMP, 199 PAGE_LINKS, 104 PAGE_AUTHORS and 97 PAGE_ALTURL_AMP. | These are available in raw ZIPs. The bundled inventory does not retain them. PAGE_LINKS contains outgoing links. A missing timestamp requires an explicit policy. |
| [Incoming link method](https://blog.gdeltproject.org/using-the-gkg-to-compile-the-top-cdc-who-pages-linked-to-in-the-news/) | Searching all 96 archives across all sources before the US filter, 49 of 207 target URLs had at least one exact incoming link from another document. 47 had a link from outside the two outlets. 158 had none observed. Maximum 556 distinct referring URLs. | Sparse, highly skewed visibility signal. Investigate syndication, repeated templates and URL aliases. Counts are not clicks. Avoid automatically excluding the 158. |
| Publisher HTML and external data | No reliable public article view counter was found in the 16 saved pages. [GA4](https://developers.google.com/analytics/devguides/reporting/data/v1/api-schema) or [Chartbeat](https://docs.chartbeat.com/cbp/api/historical-api/getting-started-with-our-historical-api) require publisher access. [Semrush Web Activity Feed](https://enterprise.semrush.com/data-products/web-activity-feed/) is a potential licensed panel source. [Similarweb Popular Pages](https://developers.similarweb.com/reference/popular-pages-total) aggregates across longer windows. | No audience dataset or licence has been obtained. Panel visits, unique visitors, page views, clicks and completed reads measure different things. |

### Recommended next session

1. Reproduce the audit from cached ZIPs. In this workspace `/tmp/ndday` held the 96 original archives. `/tmp/gfgcheck/check.py` and `inbound.py` were exploratory scripts. These paths are temporary and may disappear. If absent, use the public archives from `archive_urls("2026-08-26")` and cache them once. For GFG use `https://data.gdeltproject.org/gdeltv3/gfg/alpha/YYYYMMDDHH0000.LINKS.TXT.gz`.
2. For the 207 targets, parse the first qualifying record’s Extras. For inbound links, scan **all** referring records, split PAGE_LINKS on semicolons, match exact destination URLs, exclude self-links and deduplicate source–destination pairs. Count distinct referring URLs and distinct referring publishers separately. Inspect the largest counts. Avoid additional article requests.
3. Compare the uniform baseline with availability during the day and a damped incoming-link score with a positive baseline. Report coverage, concentration, publisher shares and sensitivity across seeds. Check timestamps for articles published before or after the simulated window. For within-day simulation avoid using evidence observed after the simulated read. Decide whether the target is retrospective daily selection or time-specific exposure.
4. Discuss the evidence with the user before adopting a proxy. Homepage visibility, links and topic affinity are hypotheses. No formula, coefficient, missing-data rule or additional dependency is approved. Keep uniform sampling as the fallback. If no proxy validates well, retaining external URL weights plus a documented uniform baseline is a valid conclusion.
5. If agreed, implement the smallest R-native addition that produces named URL weights for the existing interface. Test differing diets, k and URL scores, duplicate links, zero and missing scores, article availability, and unchanged seeded defaults. Keep sample retrieval separate from selection. Avoid a new vignette or a broader SynthFrame integration unless requested.

## Checks and release workflow

Use the [README maintenance instructions](README.md#regenerate-the-package-artifacts). This environment used a temporary R library at `/tmp/nd018/lib` and `R_RD4PDF=times,hyper` because the default LaTeX font was missing. Install dependencies from DESCRIPTION if needed. Do not hard-code workspace paths in package code.

- Run `tests/workflow.R` against the installed package. Set `NEWSDRAGGER_TEST_PYTHON=true` to include Trafilatura integration. Socket worker tests need local socket access.
- Regenerate roxygen documentation and the PDF manual when relevant. Install the updated package before rendering. Run all three Rmd files top to bottom with `github_document`, repeat and verify unchanged Markdown. Preserve normal full R output.
- Build the tarball and run `R CMD check`. Review notes, warnings and errors. Keep scratch files and caches out of the repo.
- For a substantive package change, update version references, citation and guides together, then publish the tested GitHub release with source tarball and SHA-256 checksum as in v0.4.1. No release for this handover.
