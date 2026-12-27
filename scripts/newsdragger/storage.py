"""Keep independent run files, including partial results after interruption."""

import json
from datetime import datetime, timezone


def run_paths(root, start, end):
    # Separate runs over the same archive dates with a UTC timestamp.
    # The shared name ties each output to its manifest and error log.
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    name = f"{start}_{end}_{stamp}"
    # Create the full directory tree on the first run under a new root.
    for folder in ("input", "processed", "output"):
        (root / folder).mkdir(parents=True, exist_ok=True)
    # Keep failed requests beside intermediate metadata so downstream
    # readers can treat every record in output as an extracted article.
    return (
        root / "input" / f"{name}.txt",
        root / "processed" / f"{name}.jsonl",
        root / "output" / f"{name}.jsonl",
        root / "processed" / f"{name}.errors.jsonl",
    )


def write_row(file, record):
    # JSON escapes paragraph breaks, keeping each article on one line.
    # Preserve Unicode and flush each row for readers following a long run.
    print(json.dumps(record, ensure_ascii=False), file=file, flush=True)
