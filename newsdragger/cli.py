"""Orchestrate one daily or weekly collection."""

import argparse
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from zipfile import BadZipFile

import requests

from .articles import article_text
from .gdelt import archives, records
from .storage import run_paths, write_row


def collect(session, start, end, root, country=None, domain=None, limit=None):
    urls = sorted(set(archives(session, start, end)))
    if not urls:
        raise ValueError(f"No GDELT archives listed for {start} through {end}")

    manifest, metadata, output, errors = run_paths(root, start, end)
    manifest.write_text("\n".join(urls) + "\n", encoding="utf-8")
    seen = set()
    saved = failures = 0
    with (
        metadata.open("x", encoding="utf-8") as candidates,
        output.open("x", encoding="utf-8") as articles,
        errors.open("x", encoding="utf-8") as log,
    ):
        for archive in urls:
            try:
                for item in records(session, archive, country, domain):
                    url = item["url"]
                    if url in seen:
                        continue
                    seen.add(url)
                    write_row(candidates, item)
                    try:
                        text = article_text(session, url)
                    except (requests.RequestException, ValueError) as exc:
                        write_row(log, {"url": url, "error": str(exc)})
                        failures += 1
                    else:
                        write_row(articles, {**item, "text": text})
                        saved += 1
                    if len(seen) == limit:
                        break
            except (requests.RequestException, BadZipFile) as exc:
                write_row(log, {"archive": archive, "error": str(exc)})
                failures += 1
            if len(seen) == limit:
                break

    print(f"Saved {saved} of {len(seen)} article attempts to {output}")
    if failures:
        print(f"{failures} failures logged in {errors}")
    return int(bool(failures))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--end", type=date.fromisoformat, help="Last UTC day (default yesterday)")
    parser.add_argument("--days", type=int, choices=(1, 7), default=1)
    parser.add_argument("--country", type=str.upper, help="GDELT location code, e.g. US")
    parser.add_argument("--domain", type=str.lower, help="Publisher domain or suffix, e.g. nos.nl or nl")
    parser.add_argument("--limit", type=int, help="Maximum unique article URLs to attempt")
    parser.add_argument("--data-dir", type=Path, default=Path("data"))
    args = parser.parse_args(argv)
    if args.limit is not None and args.limit < 1:
        parser.error("--limit must be positive")
    domain = args.domain.lstrip(".") if args.domain else None
    if not (args.country or domain):
        parser.error("Provide --country or --domain to select news")
    end = args.end or datetime.now(timezone.utc).date() - timedelta(days=1)
    start = end - timedelta(days=args.days - 1)
    with requests.Session() as session:
        session.headers["User-Agent"] = "NewsDragger/0.1"
        try:
            return collect(session, start, end, args.data_dir, args.country, domain, args.limit)
        except (requests.RequestException, ValueError) as exc:
            parser.exit(1, f"{exc}\n")
