"""Keep independent run files, including partial results after interruption."""

import json
from datetime import datetime, timezone


def run_paths(root, start, end):
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    name = f"{start}_{end}_{stamp}"
    for folder in ("input", "processed", "output"):
        (root / folder).mkdir(parents=True, exist_ok=True)
    return (
        root / "input" / f"{name}.txt",
        root / "processed" / f"{name}.jsonl",
        root / "output" / f"{name}.jsonl",
        root / "processed" / f"{name}.errors.jsonl",
    )


def write_row(file, record):
    print(json.dumps(record, ensure_ascii=False), file=file, flush=True)
