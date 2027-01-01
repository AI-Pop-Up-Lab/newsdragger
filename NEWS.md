# NewsDragger 0.5.0

* Discover Wikipedia year and month pages by country, subdivision, year
  and language. Search saved catalogues offline or import English year URLs.
* Collect dated events with inclusive ranges, time and location fields,
  source revisions and language fallback indicators. Export JSON Lines
  in memory or write batches to disk with duplicate and coverage reports.
* Discovery checks for updates by default. Set `refresh = FALSE` to reuse
  cached lookups, including previous misses.
* Follow the [Wiki-event guide](vignettes/wiki-events.md) or inspect the
  [evaluation and replication instructions](evaluation/README.md).
* News inventories now validate country codes before downloading. Empty
  publisher searches retain both columns. Existing news workflows still
  use the same sampling model.
