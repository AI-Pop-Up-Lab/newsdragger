"""Discover and filter GDELT 2.0 Global Knowledge Graph records."""

from io import BytesIO, TextIOWrapper
from zipfile import ZipFile

MASTER = "https://data.gdeltproject.org/gdeltv2/masterfilelist.txt"
# GKG rows have no header. Map zero-based column positions to the
# shorter keys used in the metadata and output JSON records.
FIELDS = {
    0: "id", 1: "date", 3: "source", 4: "url", 8: "themes",
    10: "locations", 12: "persons", 14: "organizations", 15: "tone",
    18: "image", 22: "quotations",
}
# V2Tone packs seven measures into one comma-separated field.
TONE = ("overall", "positive", "negative", "polarity", "activity", "self_ref", "word_count")


def archives(session, start, end):
    # Fixed-width YYYYMMDD strings sort in calendar order, so we can
    # compare the date prefix without parsing each archive timestamp.
    first, last = start.strftime("%Y%m%d"), end.strftime("%Y%m%d")
    # Stream the large master list and retain only matching URLs.
    with session.get(MASTER, stream=True, timeout=60) as response:
        response.raise_for_status()
        for line in response.iter_lines(chunk_size=65536):
            # Each entry contains a size, a checksum and a download URL.
            parts = line.decode().split()
            if len(parts) != 3:
                continue
            name = parts[2].rsplit("/", 1)[-1]
            # Require a numeric timestamp to exclude other feeds such as
            # translation archives that also end in .gkg.csv.zip.
            if (name.endswith(".gkg.csv.zip") and name.removesuffix(".gkg.csv.zip").isdigit()
                    and first <= name[:8] <= last):
                # Use the HTTPS master list host for each archive download.
                yield MASTER.rsplit("/", 1)[0] + "/" + name


def records(session, archive, country=None, domain=None):
    response = session.get(archive, timeout=60)
    response.raise_for_status()
    # ZIP needs a seekable buffer. Hold one compressed archive in memory
    # and decode its first member line by line, replacing invalid UTF-8.
    with ZipFile(BytesIO(response.content)) as bundle:
        with TextIOWrapper(bundle.open(bundle.namelist()[0]), errors="replace",
                           encoding="utf-8") as rows:
            for line in rows:
                # Despite the .csv filename, GKG uses tabs. Preserve trailing empty
                # columns so the 27-field check still works.
                row = line.rstrip("\r\n").split("\t")
                if len(row) != 27 or not row[4].startswith(("http://", "https://")):
                    continue
                source = row[3].lower()
                # A dot boundary admits www.nos.nl but excludes othernos.nl.
                if domain and source != domain and not source.endswith("." + domain):
                    continue
                # Check the location field independently of the publisher domain.
                # Both checks must pass when both filters are supplied.
                if country and f"#{country}#" not in row[10]:
                    continue
                item = {key: row[i] for i, key in FIELDS.items()}
                item["tone"] = {}
                # Keep the article even if an individual measure is unusable.
                # None becomes JSON null and leaves the other measures intact.
                for key, value in zip(TONE, row[15].split(",")):
                    try:
                        item["tone"][key] = float(value)
                    except ValueError:
                        item["tone"][key] = None
                yield item
