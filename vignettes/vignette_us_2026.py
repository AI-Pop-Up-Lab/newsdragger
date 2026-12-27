"""US news, 26 August to 1 September 2026. Run from the repository root."""

from collections import Counter
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

import requests

from newsdragger.gdelt import archives

START = date(2026, 8, 26)
END = date(2026, 9, 1)
MANIFEST = Path("data/input/us_2026_08_26_to_09_01.txt")


def inventory():
    """Use the package's live index reader without fetching the archives."""
    with requests.Session() as session:
        session.headers["User-Agent"] = "NewsDragger/0.1"
        # Mirror collect() so the inspected order matches the normal CLI run.
        urls = sorted(set(archives(session, START, END)))
    if not urls:
        raise RuntimeError("No matching archives. Check the index and dates.")

    # Keep the inspected input stable if GDELT revises its historical index.
    content = "\n".join(urls) + "\n"
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    if MANIFEST.exists():
        if MANIFEST.read_text(encoding="utf-8") != content:
            raise RuntimeError("Index changed. Review the existing manifest before replacing it.")
    else:
        MANIFEST.write_text(content, encoding="utf-8")


def audit():
    """Check individual timestamps because a daily total can hide a gap."""
    urls = MANIFEST.read_text(encoding="utf-8").splitlines()
    stamps = [Path(url).name.removesuffix(".gkg.csv.zip") for url in urls]
    counts = Counter(stamp[:8] for stamp in stamps)
    expected = set()
    for offset in range((END - START).days + 1):
        day = START + timedelta(days=offset)
        prefix = day.strftime("%Y%m%d")
        print(day, counts[prefix], "of 96")
        for hour in range(24):
            for minute in (0, 15, 30, 45):
                expected.add(f"{prefix}{hour:02}{minute:02}00")

    print("First", urls[0], "\nLast", urls[-1])
    print("Listed", len(urls), "Expected", len(expected))
    print("Missing", sorted(expected - set(stamps)))
    print("Unexpected", sorted(set(stamps) - expected))
    print("Duplicates", len(stamps) - len(set(stamps)))
    print("Chronological", stamps == sorted(stamps))


if __name__ == "__main__":
    # Stop after the first checkpoint. No GKG ZIP or publisher requests.
    print("Index check (UTC)", datetime.now(timezone.utc).isoformat())
    inventory()
    audit()
