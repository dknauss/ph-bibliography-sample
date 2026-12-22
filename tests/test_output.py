"""Check that the built pages carry every record's data, unchanged.

Run after build.sh:  python3 -m unittest discover tests
Uses only Python's standard library.
"""

import html.parser
import json
import pathlib
import unittest
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = json.loads((ROOT / "data" / "bibliography.json").read_text(encoding="utf-8"))
PAGES = ["docs/chicago-notes-bibliography.html", "docs/apa.html"]


class Page(html.parser.HTMLParser):
    """Collects JSON-LD blocks, COinS spans, and the lang of each entry."""

    def __init__(self):
        super().__init__()
        self.jsonld, self.coins, self.entry_lang = [], [], {}
        self._in_ld = False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "script" and a.get("type") == "application/ld+json":
            self._in_ld = True
            self.jsonld.append("")
        if tag == "span" and a.get("class") == "Z3988":
            self.coins.append(urllib.parse.parse_qs(a["title"]))
        if tag == "div" and (a.get("id") or "").startswith("ref-"):
            self.entry_lang[a["id"][4:]] = a.get("lang")

    def handle_endtag(self, tag):
        if tag == "script":
            self._in_ld = False

    def handle_data(self, data):
        if self._in_ld:
            self.jsonld[-1] += data


def parse(path):
    p = Page()
    p.feed((ROOT / path).read_text(encoding="utf-8"))
    return p


class OutputTest(unittest.TestCase):
    def test_every_record_is_embedded_once(self):
        for path in PAGES:
            with self.subTest(path=path):
                p = parse(path)
                self.assertEqual(len(p.jsonld), 1)
                graph = json.loads(p.jsonld[0])["@graph"]
                self.assertEqual(len(graph), len(DATA))
                self.assertEqual(len(p.coins), len(DATA))
                self.assertEqual(
                    sorted(g["@id"] for g in graph),
                    sorted("https://doi.org/" + r["DOI"] for r in DATA))

    def test_titles_survive_in_every_script(self):
        """Titles, Japanese and accented ones included, come through exactly."""
        for path in PAGES:
            p = parse(path)
            names = {g["name"] for g in json.loads(p.jsonld[0])["@graph"]}
            coins_titles = set()
            for c in p.coins:
                for k in ("rft.atitle", "rft.btitle", "rft.title"):
                    coins_titles.update(c.get(k, []))
            for r in DATA:
                with self.subTest(path=path, id=r["id"]):
                    self.assertIn(r["title"], names)
                    self.assertIn(r["title"], coins_titles)

    def test_entries_are_marked_with_their_language(self):
        p = parse(PAGES[0])
        for r in DATA:
            with self.subTest(id=r["id"]):
                self.assertEqual(p.entry_lang.get(r["id"]), r.get("language"))

    def test_japanese_names_are_family_name_first(self):
        p = parse(PAGES[0])
        graph = json.loads(p.jsonld[0])["@graph"]
        for r in DATA:
            if r.get("language") != "ja":
                continue
            g = next(x for x in graph if x["@id"].endswith(r["DOI"]))
            for want, got in zip(r.get("author", []), g.get("author", [])):
                if not want["family"].isascii():
                    self.assertEqual(got["name"], want["family"] + want["given"])

    def test_coins_identify_each_doi(self):
        p = parse(PAGES[0])
        ids = {i for c in p.coins for i in c.get("rft_id", [])}
        for r in DATA:
            self.assertIn("info:doi/" + r["DOI"], ids)


if __name__ == "__main__":
    unittest.main()
