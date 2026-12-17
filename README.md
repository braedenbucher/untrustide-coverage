# UntrustIDE extension: coverage tests and results

This folder holds our CodeQL queries for UntrustIDE, the test cases they run on, and the results tables generated from their build scripts. 

## Layout

- `queries/<gap>/`: our queries. The env queries and the terminal addon are the group's files, unchanged.
  The terminal addon's own README is in `queries/term/`; only its file paths were updated.
- `tests/<gap>.test.js`: the test cases (43 in total). Each case starts with a marker line:

  ```
  // CASE ENV-01 ours=FIRE existing=SILENT kit=A5: what the code does
  ```

  - `ours`: what our query for that gap should do. `FIRE` means it reports the case and `SILENT` means it reports nothing.
    `N/A` (controls only) means either result is fine.
  - `existing`: what the existing UntrustIDE flow queries should do. Their catalogue queries only list locations
    such as every file read, so they don't count as firing.
  - `kit=`: the case's ID in the coverage kit, for cases copied from it. They are copied verbatim, so the kit's results still apply.
  - The env and terminal groups' test functions keep their code unchanged. They were merged into `env.test.js` and `term.test.js`.
- `scripts/run.sh`: builds the database from `tests/` and runs every existing query plus ours.
- `scripts/which_fired.py`: works out which queries reported each case and writes `fired.csv`, whose columns match the table.

## Running it

You need the CodeQL CLI (the kit used 2.15.0) and a clone of https://github.com/s3c2/UntrustIDE at commit `e239fc4`.

```bash
export CODEQL_HOME=/path/to/folder/with/codeql     # the folder, not the binary
export UI=/path/to/UntrustIDE
scripts/run.sh /tmp/coverage-db results
python3 scripts/which_fired.py results tests
```

`which_fired.py` prints `MISMATCH` next to any case whose result differs from its marker. Its `results/fired.csv`
has the same rows, in the same order, as the Results sheet. Paste its columns C–I over the sheet's columns G–M and the
two check columns update by themselves. If you added cases, check that the Case column still lines up.

## Adding a case, a query or a gap

New case, add a function with a `// CASE` marker to the gap's test file, using the next free number. Then add a row to the Results sheet.
New query, put the `.ql` file in `queries/<gap>/`. `run.sh` copies the whole `queries/` folder into the UntrustIDE clone,
  so imports of `javascript`, and of `.qll` files next to the query, resolve the same way they do for the original queries.
List queries by adding its name to `CATALOGUE` in
  `which_fired.py`. A query at `queries/<gap>/<name>.ql` appears there as `ours_<gap>_<name>`.
For a new set, pick a code, create `tests/<code>.test.js` and `queries/<code>/`, and add the code to `GAP_ORDER` in `which_fired.py`.
