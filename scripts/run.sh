#!/bin/bash
# usage: scripts/run.sh <database-dir> <results-dir>
# then optionally after: python3 scripts/which_fired.py <results-dir> tests
# set these two first or edit the defaults:
# CODEQL_HOME is the folder that contains the codeql executable (CodeQL CLI 2.15.0 was used by the original kit)
# UI is the clone of https://github.com/s3c2/UntrustIDE at commit e239fc4
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
CODEQL_HOME="${CODEQL_HOME:-$HOME/codeql}"
UI="${UI:-$HOME/UntrustIDE}"
export PATH="$CODEQL_HOME:$PATH"
AP="$UI/ql/javascript/ql:$UI/ql/shared"     # library bundled in the UntrustIDE repo

[ $# -eq 2 ] || { echo "usage: scripts/run.sh <database-dir> <results-dir>"; exit 1; }
mkdir -p "$2" "$(dirname "$1")"
OUT="$(cd "$2" && pwd)"
DB="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
codeql version > "$OUT/run.log" 2>&1

# build the codeql database from the tests. The run_extension script takes a source repository's .ts/.js files to build the database instead
codeql database create "$DB" --language=javascript --source-root="$HERE/tests" --overwrite \
  > "$OUT/create-database.log" 2>&1 || { echo "Database build failed: see $OUT/create-database.log"; exit 1; }

# our queries go next to the originals
rm -rf "$UI/queries/ours"
cp -r "$HERE/queries" "$UI/queries/ours"

# run everything except the three config-to-* templates (weird case since they do not compile as shipped) and example.ql
cd "$UI"
QS=$(find queries -name '*.ql' ! -name 'config-to-*' ! -name 'example.ql' | sort)
codeql database run-queries --threads=2 --additional-packs="$AP" --rerun -- "$DB" $QS >> "$OUT/run.log" 2>&1
echo "run-queries exit code: $?" >> "$OUT/run.log"

: > "$OUT/counts.tsv"
for q in $QS; do
  rel=${q#queries/}
  bqrs="$DB/results/getting-started/codeql-extra-queries-javascript/${rel%.ql}.bqrs"
  name=$(echo "${rel%.ql}" | tr '/' '_')
  if [ -f "$bqrs" ]; then
    codeql bqrs decode --format=csv --entities=string,url "$bqrs" > "$OUT/$name.csv" 2> "$OUT/$name.err"
    echo -e "$rel\t$(($(wc -l < "$OUT/$name.csv") - 1))" >> "$OUT/counts.tsv"
  else
    echo -e "$rel\tNO RESULTS FILE (did it compile? see run.log)" >> "$OUT/counts.tsv"
  fi
done

# tidy up
rm -rf "$UI/queries/ours"
echo "Done. Rows per query: $OUT/counts.tsv"
