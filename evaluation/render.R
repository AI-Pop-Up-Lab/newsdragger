# Run from the repository root. No network calls.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 0L || identical(args, "live"))
live <- length(args) == 1L
snapshot <- if (live) "local-results/wiki-evaluation/benchmark.rds" else "inst/wiki/benchmark.rds"
snapshot <- normalizePath(snapshot, mustWork = TRUE)
rmarkdown::render("evaluation/README.Rmd", output_format = "github_document",
  output_dir = if (live) "local-results/wiki-evaluation" else "evaluation",
  params = list(snapshot = snapshot), envir = new.env(),
  quiet = TRUE)
