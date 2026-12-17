# UntrustIDE extension: coverage tests and results

This folder holds our new CodeQL queries for UntrustIDE, the test cases they run on, and the results table
(`coverage_results.xlsx`). For each gap we address, the table shows two things: the existing UntrustIDE
queries stay silent on our test cases, and our query fires.

It is a trimmed version of the "UntrustIDE coverage kit". The kit audited all 38 UntrustIDE queries and listed
14 candidate gaps (G1–G14). We keep three of those gaps plus one new one. The other gaps are listed as out of
scope on the Gaps sheet, and the kit has the evidence for them.

## Naming

Each gap has a code. The same code names its case IDs, its test file and its query folder.

| Gap | Kit gap | What the existing queries miss | Test file | Cases | Queries |
|---|---|---|---|---|---|
| `BODY` | G1 | Data in a request body, header or socket write | `tests/body.test.js` | BODY-01 … 10 | `queries/body/` |
| `ENV` | G2 | Environment variables as a source | `tests/env.test.js` | ENV-01 … 14 | `queries/env/` |
| `CHAN` | G14 | Other network channels: WebSocket, dgram, dns, tls, `vscode.env.openExternal` | `tests/chan.test.js` | CHAN-01 … 10 | `queries/chan/` |
| `TERM` | new | `terminal.sendText()` runs shell commands without `child_process` | `tests/term.test.js` | TERM-01 … 09 | `queries/term/` |

Within each gap, cases come in this order: cases our query should catch, then cases where nothing should fire, then controls.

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
- `coverage_results.xlsx`: the results table (Results sheet), the gaps (Gaps sheet) and setup notes (Notes sheet).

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

- **New case:** add a function with a `// CASE` marker to the gap's test file, using the next free number. Then add a row to the Results sheet.
- **New query:** put the `.ql` file in `queries/<gap>/`. `run.sh` copies the whole `queries/` folder into the UntrustIDE clone,
  so imports of `javascript`, and of `.qll` files next to the query, resolve the same way they do for the original queries.
- **Listing queries:** if a new query only lists locations instead of reporting flows, add its name to `CATALOGUE` in
  `which_fired.py`. A query at `queries/<gap>/<name>.ql` appears there as `ours_<gap>_<name>`.
- **New gap:** pick a code, create `tests/<code>.test.js` and `queries/<code>/`, and add the code to `GAP_ORDER` in `which_fired.py`.
