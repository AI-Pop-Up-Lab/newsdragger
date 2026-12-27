# NewsDragger <img src="man/figures/logo.png" align="right" width="180" alt="NewsDragger logo, a robot pulling a trolley full of newspapers">

NewsDragger is a package in development for collecting a day or a week of news and saving the full text of each article.

## Overview

NewsDragger will supply recent reporting to language model personas so they can draw on current events. It belongs to the same AI Pop-Up Lab project family as [SynthFrame](https://github.com/AI-Pop-Up-Lab/synthframe).

## Quick start

Use Python 3.10 or newer. From the repository root, install in a virtual environment and try five articles from yesterday (UTC).

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install -e .
newsdragger --domain nos.nl --limit 5
```

The same command is available through `python scripts/run.py`. For a week of coverage ending on 4 May 2025, including both 28 April and 4 May, run

```bash
newsdragger --days 7 --end 2025-05-04 --country US --limit 20
```

- Dates refer to GDELT archive timestamps. The default window is yesterday. Use `--days 7` for the preceding seven complete UTC days.
- Supply at least one filter. Use `--country US` for a location mention, `--domain nl` for Dutch domains, or both for their intersection. Domain matching includes subdomains.
- The collector reads the GDELT master list and scans matching archives chronologically. It keeps the first record for each exact URL per run. The limit counts unique URLs attempted, including failures. Omitting it can trigger many downloads.
- Trafilatura extracts the main text from publisher HTML. Some sites may block requests or return incomplete text. Review the results before use.

## Run files

Each run uses its date range and a UTC timestamp in its filenames. The input manifest lists all selected archive URLs, including any skipped after reaching the limit. The processed JSON Lines file records each attempted URL with its GDELT metadata. The output JSON Lines file adds `text` for successful extractions. Each line is a separate JSON object.

Archive download and article extraction failures go to `data/processed/*.errors.jsonl`. A run with failures exits with status 1 and retains successful results. Runs are independent. There is no built-in schedule or deduplication across runs.

## Repository layout

| Directory | Contents |
| --- | --- |
| [newsdragger/](newsdragger/) | Discovery, article extraction, storage and command orchestration |
| [scripts/run.py](scripts/run.py) | Command-line entry point |
| [Original prototypes](scripts/prototype-jonaitis/) | Unmodified Python script and notebook |
| [data/input/](data/input/) | GDELT archive URL manifests |
| [data/processed/](data/processed/) | Candidate metadata and failure logs |
| [data/output/](data/output/) | Daily or weekly article collections for downstream use |

Git ignores the contents of the three data directories so local downloads and generated collections stay out of version control.

Run the offline tests with `python -m unittest discover -s tests`.

## License

[MIT License](LICENSE)
