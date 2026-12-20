#!/bin/sh
# Regenerate the PDFs of the documents in docs/ (and, with -s, the pascdb
# screenshots they include first).  usage: docs/build.sh [-s]
set -e
d=$(cd "$(dirname "$0")" && pwd)
[ "$1" = -s ] && python3 "$d/shots.py"
# only the design document has links to the source
"$d/../bin/md2pdf" "$d/design.md" "$d/design.pdf"
"$d/../bin/md2pdf" -n "$d/userguide.md" "$d/userguide.pdf"
