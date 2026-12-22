"""Turn the records fetched from doi.org into one CSL-JSON file.

doi.org returns Crossref's metadata in a CSL-like shape, but not quite CSL:
item types use Crossref's names, some records have empty authors, and one has
no type. This script makes only the mechanical changes listed below, and
prints each one, so the changes can be checked against the raw files.

Corrections a person has checked go in a separate file, each with its reason,
so the raw records stay exactly as Crossref published them.

Usage: python3 tools/normalize.py data/raw data/bibliography.json [data/corrections.json]
"""

import json
import pathlib
import sys

# Crossref type -> CSL type. Crossref's "edited-book" is kept as a book; the
# record's own author list decides whether it reads as edited.
TYPES = {
    "journal-article": "article-journal",
    "book-chapter": "chapter",
    "edited-book": "book",
    "monograph": "book",
    "posted-content": "post-weblog",
}

# CSL variables this sample uses. Everything else in the Crossref record
# (citation counts, licences, funders, deposit dates) is left out: it is not
# CSL, and some of it changes every time the record is fetched.
KEEP = {"id", "type", "title", "author", "editor", "translator",
        "container-title", "collection-title", "publisher", "publisher-place",
        "issued", "volume", "issue", "page", "edition", "language", "DOI",
        "ISBN", "ISSN", "URL", "abstract", "note"}

# CSL expects these as single strings; Crossref sends lists.
FLATTEN = {"container-title", "ISBN", "ISSN", "title", "publisher"}


def key(item):
    """A short citation key: first author's family name and year, or the end of the DOI."""
    names = [a.get("family") for a in item.get("author", []) if a.get("family")]
    year = (item.get("issued", {}).get("date-parts") or [[None]])[0][0]
    # ASCII keys only: some tools choke on keys in other scripts.
    if names and year and names[0].isascii():
        base = f"{names[0]}{year}"
    else:
        base = item["DOI"].split("/")[-1]
    return "".join(c for c in base.lower() if c.isalnum() or c in "-_")


def main(raw_dir, out_file, corrections_file=None):
    fixes = {}
    if corrections_file:
        for c in json.loads(pathlib.Path(corrections_file).read_text(encoding="utf-8")):
            fixes[c["DOI"].lower()] = c
    items, seen = [], set()
    for path in sorted(pathlib.Path(raw_dir).glob("*.json")):
        item = json.loads(path.read_text(encoding="utf-8"))
        changes = []
        for field in list(item):
            if field not in KEEP:
                del item[field]
            elif field in FLATTEN and isinstance(item[field], list):
                if item[field]:
                    item[field] = item[field][0]
                else:
                    del item[field]
        old = item.get("type")
        if old in TYPES:
            item["type"] = TYPES[old]
            changes.append(f"type {old} -> {item['type']}")
        elif not old:
            # A record with a journal name and no type is a journal article.
            if item.get("container-title"):
                item["type"] = "article-journal"
                changes.append("missing type -> article-journal (has a journal title)")
        authors = item.get("author", [])
        kept = [a for a in authors if a.get("family") or a.get("literal")]
        if len(kept) != len(authors):
            changes.append(f"removed {len(authors) - len(kept)} empty author(s)")
            if kept:
                item["author"] = kept
            else:
                del item["author"]
        fix = fixes.pop(item.get("DOI", "").lower(), None)
        if fix:
            item.update(fix["set"])
            changes.append("corrected " + ", ".join(fix["set"]) + ": " + fix["why"])
        k = key(item)
        while k in seen:
            k += "b"
        seen.add(k)
        item["id"] = k
        items.append(item)
        print(f"{k}: " + ("; ".join(changes) if changes else "no changes"))
    for doi in fixes:
        print(f"warning: no record has DOI {doi}, correction not used")
    items.sort(key=lambda i: i["id"])
    pathlib.Path(out_file).write_text(
        json.dumps(items, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {len(items)} records to {out_file}")


if __name__ == "__main__":
    main(*sys.argv[1:4])
