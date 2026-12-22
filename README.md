# Sample: a bibliography that reference managers can import

A worked sample for a proposed *Programming Historian* lesson. One CSL-JSON file becomes a formatted bibliography page in two citation styles, and every entry on the page also carries its data as a COinS span and as schema.org JSON-LD, so readers’ software can take the records back out.

```
data/raw/*.json          13 records as Crossref published them (via doi.org)
data/corrections.json    checked corrections, each with its reason
tools/normalize.py       raw records -> data/bibliography.json (CSL-JSON)
index.md                 the page: an introduction and nocite: "@*"
styles/*.csl             Chicago 18th (notes-bibliography) and APA 7th
filters/embed-data.lua   adds lang, COinS, and JSON-LD to each entry
tests/test_output.py     checks the built pages against the data
docs/                    the built pages
```

## Build

Needs Pandoc 3.1 or later and Python 3.

```sh
./build.sh                     # or: PANDOC=/path/to/pandoc ./build.sh
python3 -m unittest discover tests
```

`build.sh` runs `normalize.py`, which prints every change it makes, then renders `docs/chicago-notes-bibliography.html` and `docs/apa.html` and copies the Chicago page to `docs/index.html`.

## What the sample data shows

The records were chosen to cover several item types and languages: the *Programming Historian* Pandoc lesson in English, French, Spanish, and Portuguese; blog posts in English, French, and German; two book chapters; a book; and articles in English and Japanese. They were left as Crossref published them, so they also show what goes wrong in real metadata:

- doi.org returns Crossref’s item types (`journal-article`, `posted-content`), not CSL’s (`article-journal`, `post-weblog`), and one Japanese record has no type at all. `normalize.py` maps them.
- Without a language, a style treats a title as English. Chicago title-cased the French post as “Zotero, Remanié” until `corrections.json` gave the record `fr`.
- Both book chapters have no authors, the blog posts name the hosting platform instead of the blog, one family name is in capitals, Grafton’s article has only its first page, and Blair’s monograph is registered as an edited book. These are left in, as things a reader should learn to spot and fix in Zotero before exporting.

## What the filter adds

For each rendered entry, `embed-data.lua`:

1. sets `lang` on the entry, so browsers and screen readers handle titles in other languages;
2. appends a COinS span (an OpenURL 1.0 ContextObject), the format Zotero’s connector reads on pages without other metadata;
3. adds a schema.org object to one JSON-LD block in the page head, with DOI, authors (family name first for Japanese, Chinese, and Korean), date, language, and the journal, volume, and issue.

The filter writes no English text into the page, so a translated lesson can use it unchanged.

## Importing into Zotero

Tested on December 22, 2026 with Zotero's [translation server](https://github.com/zotero/translation-server) (commit dc641b4, translators at 474691f), which runs the same translators as the browser connector.

- **The COinS spans are what Zotero reads.** On the live page, the COinS translator offered all 13 entries. Titles, languages (including the two corrections), journals, volumes, issues, pages, ISSNs, and authors came through as they are in `data/bibliography.json`, with Japanese names split into family and given names.
- **Entries with no authors get looked up.** When a COinS span has a title but no creators, Zotero fetches the record by its DOI and fills the gaps. The two chapters came back with the book's editors as authors of the book, and the Zotero blog post came back with an author named “Collectif.”
- **Blog posts arrive as web pages.** COinS has no blog-post format, so Zotero saved them as web pages without the blog's name, except the post it looked up.
- **The JSON-LD is not read.** None of Zotero's general translators reads a schema.org JSON-LD block; only some site-specific translators do. With the COinS spans removed, Zotero fell back to finding the DOIs in the page text and fetching each record from Crossref, which drops the corrections. The JSON-LD is for search engines and other tools, not Zotero.

Not tested: the browser connector itself, other reference managers, and Zotero's handling of a page with only one entry.

## Credits

Bibliographic metadata from Crossref. Citation styles from the [Citation Style Language](https://citationstyles.org/) project, under CC BY-SA 3.0.

## Licence

The code (the build script, the normalizer, the Lua filter, and the tests) is under the MIT licence; see `LICENSE`. The two files in `styles/` keep their own licence, CC BY-SA 3.0.
