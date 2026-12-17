#!/usr/bin/env python3
"""Say, for every test case, which queries reported it.

usage: python3 scripts/which_fired.py <results-dir> <tests-dir>

Reads the CSVs written by run.sh and the "// CASE ..." markers in the test files, for example
    // CASE ENV-01 ours=FIRE existing=SILENT kit=A5: environment variable in an https URL
A case runs from its marker line to the line before the next marker in the same file. Each result row is
attributed to the case that contains the first code location in the row.

Prints one line per case and writes <results-dir>/fired.csv. Its rows are in the same order as the Results
sheet (BODY, ENV, CHAN, TERM, then case number), and its columns C to I match the sheet's columns G to M:
existing expected, existing actual, ours expected, ours actual, existing flow queries that fired,
our queries that fired, catalogue listings. Paste C:I over G:M.
"""
import csv
import re
import sys
from collections import defaultdict
from pathlib import Path

results, tests = Path(sys.argv[1]), Path(sys.argv[2])

GAP_ORDER = ["BODY", "ENV", "CHAN", "TERM", "CLIP"]      # add new gap codes here

# Queries that only list locations (no source-to-sink flow). They do not count as "firing".
CATALOGUE = {
    "source-and-sink_eval", "source-and-sink_file-read", "source-and-sink_filewrite", "source-and-sink_shell",
    "source-and-sink_routehandler", "source-and-sink_insecure-url", "source-and-sink_workspace-setting-api",
    "dataflow_vscode-getConfiguration-node",
    # our own listing queries (queries/<gap>/<name>.ql becomes ours_<gap>_<name>)
    "ours_env_envVar", "ours_term_terminal-sendText",
    "ours_body_request-body", "ours_chan_network-channel",
}

# ours=PROBE: no expected value, the outcome is only recorded (scored like N/A).
# An optional GAP tag after the ours value marks a known gap (CLIP); it does not change scoring.
MARK = re.compile(r"^\s*// CASE (([A-Z]+)-(\d+)) ours=(FIRE|SILENT|N/A|PROBE)(?: GAP)? existing=(FIRE|SILENT)(?: kit=(\S+))?: (.*)$")
URL = re.compile(r"file://\S*?/([^/\s\"]+\.js):(\d+):(\d+):(\d+):(\d+)")

# 1. cases from the markers
cases, ranges = {}, defaultdict(list)
for f in sorted(tests.glob("*.js")):
    lines = f.read_text().splitlines()
    for i, l in enumerate(lines):
        if re.match(r"^\s*// CASE ", l) and not MARK.match(l):
            print(f"warning: {f.name}:{i + 1}: CASE marker not understood, case skipped: {l.strip()}")
    marks = [(i + 1, MARK.match(l)) for i, l in enumerate(lines) if MARK.match(l)]
    for k, (ln, m) in enumerate(marks):
        end = marks[k + 1][0] - 1 if k + 1 < len(marks) else len(lines)
        cid, gap, num, ours, existing, kit, desc = m.groups()
        cases[cid] = dict(file=f.name, gap=gap, num=int(num), ours=ours, existing=existing, kit=kit, desc=desc)
        ranges[f.name].append((ln, end, cid))


def case_at(fname, line):
    for start, end, cid in ranges.get(fname, []):
        if start <= line <= end:
            return cid
    return None


# 2. result rows -> cases
csvs = [p for p in sorted(results.glob("*.csv")) if p.name != "fired.csv"]
if not csvs:
    sys.exit(f"No result CSVs in {results}. Run scripts/run.sh first.")
ours_ran = any(p.stem.startswith("ours_") for p in csvs)
hits = defaultdict(lambda: defaultdict(int))   # case -> query -> rows
unassigned = defaultdict(int)
for path in csvs:
    with open(path, newline="") as fh:
        reader = csv.reader(fh)
        next(reader, None)
        for row in reader:
            m = next((URL.search(c) for c in row if URL.search(c)), None)
            cid = case_at(m.group(1), int(m.group(2))) if m else None
            if cid:
                hits[cid][path.stem] += 1
            else:
                unassigned[path.stem] += 1


def fmt(qs):
    return ", ".join(f"{q.replace('ours_', '')} ({n})" for q, n in sorted(qs.items())) or "-"


def order(cid):
    c = cases[cid]
    g = GAP_ORDER.index(c["gap"]) if c["gap"] in GAP_ORDER else len(GAP_ORDER)
    return (g, c["gap"], c["num"])


# 3. report, in the Results sheet's row order
out = []
for cid in sorted(cases, key=order):
    c = cases[cid]
    h = hits.get(cid, {})
    existing = {q: n for q, n in h.items() if q not in CATALOGUE and not q.startswith("ours_")}
    ours = {q: n for q, n in h.items() if q not in CATALOGUE and q.startswith("ours_")}
    listed = {q: n for q, n in h.items() if q in CATALOGUE}
    e_act = "FIRE" if existing else "SILENT"
    o_act = ("FIRE" if ours else "SILENT") if ours_ran else ""   # blank: none of our queries ran
    out.append([cid, c["gap"], c["existing"], e_act, c["ours"], o_act, fmt(existing), fmt(ours), fmt(listed)])
    e_ok = "ok" if e_act == c["existing"] else "MISMATCH"
    o_ok = "ok" if c["ours"] in ("N/A", "PROBE", o_act) else ("not run" if not o_act else "MISMATCH")
    print(f"{cid:<8} existing {e_act:<6} {e_ok:<8}  ours {o_act or '-':<6} {o_ok:<8}  {c['file']}")

with open(results / "fired.csv", "w", newline="") as fh:
    w = csv.writer(fh)
    w.writerow(["case", "gap", "existing expected", "existing actual", "ours expected", "ours actual",
                "existing flow queries that fired", "our queries that fired", "catalogue listings"])
    w.writerows(out)

print(f"\n{len(cases)} cases. Wrote {results / 'fired.csv'}")
for q, n in sorted(unassigned.items()):
    print(f"note: {n} row(s) of {q} point outside every case (for example a top-level require)")
