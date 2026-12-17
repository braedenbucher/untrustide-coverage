#!/bin/bash
# usage: scripts/run_extension.sh <source-dir> <database-dir> <results-dir>
#
# identical to run.sh but builds the database from an extension's source instead of tests/
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
CODEQL_HOME="${CODEQL_HOME:-$HOME/codeql}"
UI="${UI:-$HOME/UntrustIDE}"
export PATH="$CODEQL_HOME:$PATH"
AP="$UI/ql/javascript/ql:$UI/ql/shared"

[ $# -eq 3 ] || { echo "usage: scripts/run_extension.sh <source-dir> <database-dir> <results-dir>"; exit 1; }
SRC="$(cd "$1" && pwd)" || exit 1 # functionally the only change here
mkdir -p "$3" "$(dirname "$2")"
OUT="$(cd "$3" && pwd)"
DB="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
codeql version > "$OUT/run.log" 2>&1

codeql database create "$DB" --language=javascript --source-root="$SRC" --overwrite \
  > "$OUT/create-database.log" 2>&1 || { echo "Database build failed: see $OUT/create-database.log"; exit 1; }

rm -rf "$UI/queries/ours"
cp -r "$HERE/queries" "$UI/queries/ours"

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

rm -rf "$UI/queries/ours"
echo "Done. Rows per query: $OUT/counts.tsv"
