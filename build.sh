#!/bin/sh
# Build the sample page in two citation styles from one data file.
# Needs Pandoc 3.1 or later. Set PANDOC to use a copy that isn't on your PATH.
set -eu
PANDOC=${PANDOC:-pandoc}
cd "$(dirname "$0")"

python3 tools/normalize.py data/raw data/bibliography.json data/corrections.json

for style in chicago-notes-bibliography apa; do
  out=docs/$style.html
  "$PANDOC" index.md \
    --standalone \
    --citeproc \
    --csl "styles/$style.csl" \
    --lua-filter filters/embed-data.lua \
    --metadata pagetitle="Sample bibliography ($style)" \
    --output "$out"
  echo "wrote $out"
done
cp docs/chicago-notes-bibliography.html docs/index.html
