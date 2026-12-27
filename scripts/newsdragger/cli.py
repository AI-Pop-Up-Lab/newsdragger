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
    # Archive filenames start with timestamps. Sorting the unique URLs
    # makes the first matching record for a story predictable.
    urls = sorted(set(archives(session, start, end)))
    if not urls:
        raise ValueError(f"No GDELT archives listed for {start} through {end}")

    manifest, metadata, output, errors = run_paths(root, start, end)
    # Record the entire window before a limit can cut the scan short.
    manifest.write_text("\n".join(urls) + "\n", encoding="utf-8")
    # Keep only URLs in memory between records. Failed attempts also
    # belong here so duplicate links cannot consume another slot.
    seen = set()
    saved = failures = 0
    # Exclusive creation protects earlier results if run names collide.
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
                    # Save metadata first so failed extractions can be investigated.
                    write_row(candidates, item)
                    try:
                        text = article_text(session, url)
                    except (requests.RequestException, ValueError) as exc:
                        # A blocked page or empty extraction affects only this URL.
                        write_row(log, {"url": url, "error": str(exc)})
                        failures += 1
                    else:
                        write_row(articles, {**item, "text": text})
                        saved += 1
                    # Stop both loops at the attempt limit to avoid downloading
                    # another archive. With no limit, the count never equals None.
                    if len(seen) == limit:
                        break
            except (requests.RequestException, BadZipFile) as exc:
                # A failed archive can hide many records. Count it separately
                # from article attempts and continue to the next archive.
                write_row(log, {"archive": archive, "error": str(exc)})
                failures += 1
            if len(seen) == limit:
                break

    print(f"Saved {saved} of {len(seen)} article attempts to {output}")
    if failures:
        print(f"{failures} failures logged in {errors}")
    # Signal partial failure to a scheduler while keeping successful rows.
    return int(bool(failures))


def main(argv=None):
    # Both entry points share this parser. Tests pass argv explicitly.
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
    # Accept both .nl and nl. Strip leading dots before checking that
    # at least one usable filter remains.
    domain = args.domain.lstrip(".") if args.domain else None
    if not (args.country or domain):
        parser.error("Provide --country or --domain to select news")
    # Yesterday is the last complete UTC day. Both endpoints count, so
    # a seven-day window starts six calendar days before its end.
    end = args.end or datetime.now(timezone.utc).date() - timedelta(days=1)
    start = end - timedelta(days=args.days - 1)
    # Reuse connections across archive downloads and publisher requests.
    with requests.Session() as session:
        session.headers["User-Agent"] = "NewsDragger/0.1"
        try:
            return collect(session, start, end, args.data_dir, args.country, domain, args.limit)
        except (requests.RequestException, ValueError) as exc:
            parser.exit(1, f"{exc}\n")
