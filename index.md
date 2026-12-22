---
title: "Sample: a bibliography that reference managers can import"
lang: en
bibliography: data/bibliography.json
nocite: "@*"
link-citations: true
header-includes: |
  <style>
  /* Georgia for Latin text, a matching serif for Japanese, so entries
     marked lang="ja" don't switch to the browser's sans-serif default. */
  body, #refs [lang] { font-family: Georgia, "Hiragino Mincho ProN", "Yu Mincho", "Noto Serif CJK JP", serif; }
  </style>
---

This page is built from one data file, `data/bibliography.json`, by Pandoc and a citation style. Every entry below also carries its data in two machine-readable forms: a COinS span, which Zotero’s browser connector reads, and a schema.org JSON-LD block in the page head, which search engines read.

The records came from Crossref through the DOI system, as Crossref publishes them, with only the changes that `tools/normalize.py` prints. They include entries in English, French, Spanish, Portuguese, German, and Japanese; journal articles, a book, book chapters, and blog posts; and some of the errors that published metadata carries, such as chapters without authors and a monograph that Crossref registers as an edited book.

# Bibliography
