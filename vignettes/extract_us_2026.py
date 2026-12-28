import json
from itertools import islice
from pathlib import Path
from unittest.mock import Mock

import requests
from trafilatura import bare_extraction
from newsdragger.gdelt import records

# Replay only the first cached archive. Select before attempting downloads.
manifest = Path("vignettes/outputs/us_2026_08_26_to_09_01.txt")
archive_url = manifest.read_text().splitlines()[0]
archive = Path("data/input") / Path(archive_url).name
cached = Mock()
cached.get.return_value.content = archive.read_bytes()
sample = list(islice(records(cached, archive_url, country="US"), 12))

# Keep failed attempts in the denominator and full text in local storage.
output = Path("data/output/us_20260826_first12.jsonl")
print("| Match | Publisher | HTTP | Words | Result |")
print("| ---: | --- | ---: | ---: | --- |")
with output.open("x", encoding="utf-8") as file:
    for n, item in enumerate(sample, 1):
        row = {key: item[key] for key in ("id", "source", "url")}
        row.update(status=None, words=0, result="No text")
        try:
            page = requests.get(item["url"], timeout=30)
            row.update(status=page.status_code, final_url=page.url)
            page.raise_for_status()
            doc = bare_extraction(page.content, url=page.url,
                                  include_comments=False, with_metadata=True)
            if doc and doc.text:
                row.update(title=doc.title, author=doc.author, date=doc.date,
                           text=doc.text, words=len(doc.text.split()), result="Text")
        except requests.RequestException as error:
            row.update(result=type(error).__name__, error=str(error))
        print(json.dumps(row, ensure_ascii=False), file=file, flush=True)
        print(f'| {n} | [{item["source"]}]({item["url"]}) | '
              f'{row["status"] or "—"} | {row["words"]} | {row["result"]} |')
