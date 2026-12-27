"""Discover and filter GDELT 2.0 Global Knowledge Graph records."""

from io import BytesIO, TextIOWrapper
from zipfile import ZipFile

MASTER = "https://data.gdeltproject.org/gdeltv2/masterfilelist.txt"
FIELDS = {
    0: "id", 1: "date", 3: "source", 4: "url", 8: "themes",
    10: "locations", 12: "persons", 14: "organizations", 15: "tone",
    18: "image", 22: "quotations",
}
TONE = ("overall", "positive", "negative", "polarity", "activity", "self_ref", "word_count")


def archives(session, start, end):
    first, last = start.strftime("%Y%m%d"), end.strftime("%Y%m%d")
    with session.get(MASTER, stream=True, timeout=60) as response:
        response.raise_for_status()
        for line in response.iter_lines(chunk_size=65536):
            parts = line.decode().split()
            if len(parts) != 3:
                continue
            name = parts[2].rsplit("/", 1)[-1]
            if (name.endswith(".gkg.csv.zip") and name.removesuffix(".gkg.csv.zip").isdigit()
                    and first <= name[:8] <= last):
                yield MASTER.rsplit("/", 1)[0] + "/" + name


def records(session, archive, country=None, domain=None):
    response = session.get(archive, timeout=60)
    response.raise_for_status()
    with ZipFile(BytesIO(response.content)) as bundle:
        with TextIOWrapper(bundle.open(bundle.namelist()[0]), errors="replace",
                           encoding="utf-8") as rows:
            for line in rows:
                row = line.rstrip("\r\n").split("\t")
                if len(row) != 27 or not row[4].startswith(("http://", "https://")):
                    continue
                source = row[3].lower()
                if domain and source != domain and not source.endswith("." + domain):
                    continue
                if country and f"#{country}#" not in row[10]:
                    continue
                item = {key: row[i] for i, key in FIELDS.items()}
                item["tone"] = {}
                for key, value in zip(TONE, row[15].split(",")):
                    try:
                        item["tone"][key] = float(value)
                    except ValueError:
                        item["tone"][key] = None
                yield item
