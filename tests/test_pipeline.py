import json
import tempfile
import unittest
from io import BytesIO
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

from requests import Response

from newsdragger.cli import main
from newsdragger.gdelt import MASTER

# Use the first and last archive times of a seven-day UTC window.
BASE = MASTER.rsplit("/", 1)[0]
FIRST = BASE + "/20250428000000.gkg.csv.zip"
LAST = BASE + "/20250504234500.gkg.csv.zip"
URL = "https://nos.nl/story"
TEXT = "The city council voted on Monday to open a new library near the central station."


def row(source="nos.nl", country="US", url=URL):
    # Preserve empty GKG columns to exercise the real positional parser.
    fields = [""] * 27
    fields[3:5] = [source, url]
    fields[10] = f"1#Country#{country}#"
    fields[15] = "1,2,3,4,5,6,70"
    return "\t".join(fields)


def archive(*rows):
    # Build a real ZIP in memory so decompression is covered offline.
    data = BytesIO()
    with ZipFile(data, "w") as bundle:
        bundle.writestr("records.csv", "\n".join(rows))
    return data.getvalue()


def response(url, **kwargs):
    # Only HTTP is simulated. The collector still parses the master list,
    # opens archives and runs Trafilatura on the sample HTML.
    result = Response()
    result.url = url
    result.status_code = 200
    if url == MASTER:
        # Include one archive outside each boundary to catch off-by-one errors.
        lines = [FIRST, LAST, LAST.replace("0504", "0505"), FIRST.replace("0428", "0427")]
        result._content = "\n".join("1 hash " + link for link in lines).encode()
    elif url == FIRST:
        # Two rows fail different filters. The remaining pair tests deduplication.
        result._content = archive(row("other.org"), row(country="NL"), row(), row())
    elif url == LAST:
        # Repeat the earlier story across archives and add a broken URL.
        result._content = archive(row(), row(url=URL + "2"))
    elif url == URL:
        result._content = f"<html><body><article><p>{TEXT}</p></article></body></html>".encode()
    elif url == URL + "2":
        result.status_code = 404
        result._content = b""
    else:
        raise AssertionError(url)
    # Tell requests to stream from the prepared bytes instead of a socket.
    result._content_consumed = True
    return result


class PipelineTest(unittest.TestCase):
    def setUp(self):
        # Isolate each run so no test reads or overwrites a real collection.
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.args = ["--end", "2025-05-04", "--country", "us", "--domain", ".nl",
                     "--data-dir", tmp.name]

    @patch("requests.Session.get", side_effect=response)
    def test_week(self, get):
        # One failure must produce exit code 1 while retaining the first story.
        self.assertEqual(main(self.args + ["--days", "7"]), 1)
        self.assertEqual([call.args[0] for call in get.call_args_list],
                         [MASTER, FIRST, URL, LAST, URL + "2"])
        item = json.loads(next(self.root.glob("output/*")).read_text())
        self.assertEqual(item["text"], TEXT)
        self.assertEqual(item["tone"]["word_count"], 70)
        error = json.loads(next(self.root.glob("processed/*.errors.jsonl")).read_text())
        self.assertEqual(error["url"], URL + "2")

    @patch("requests.Session.get", side_effect=response)
    def test_daily_limit(self, get):
        # With the default one-day window only LAST qualifies. The limit
        # must stop requests before the second URL returns its simulated 404.
        self.assertEqual(main(self.args + ["--limit", "1"]), 0)
        self.assertEqual([call.args[0] for call in get.call_args_list], [MASTER, LAST, URL])
