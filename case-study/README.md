# Case study: two official open-source extensions

All UntrustIDE queries plus ours were run on two Microsoft extensions, with the same CodeQL CLI (2.15.0)
and library (codeql/javascript-all 0.8.1, bundled in UntrustIDE at `e239fc4`) as the coverage tests.

## What was analysed

| Extension | Marketplace ID | Release tag | Commit | License | Workspace Trust | Source extracted |
|---|---|---|---|---|---|---|
| Live Preview | `ms-vscode.live-server` | `v0.4.20` | `5b3ce20` | MIT | `untrustedWorkspaces.supported: false` | `src/` without `src/test/`, plus `media/` (scripts injected into the preview page): 28 files |
| CMake Tools | `ms-vscode.cmake-tools` | `v1.25.10` | `9351f21` | MIT | not declared, so treated as not supported | `src/`: 87 files |

- **License:** both repositories are MIT at the analysed tag. MIT allows anyone to use, copy and modify the software, which covers static analysis.
  We analysed the GitHub source, not the Marketplace package, so the Marketplace terms do not apply.
- **Nothing from the extensions was built, installed or run.** CodeQL only parses JavaScript and TypeScript.
- **Workspace Trust:** with this setting, neither extension runs in Restricted Mode. Workspace settings and files only reach
  them after the user trusts the folder.
- **Tests excluded:** test folders are not shipped, so they were left out.

## How to reproduce

```bash
git clone --depth 1 --branch v0.4.20  https://github.com/microsoft/vscode-livepreview
git clone --depth 1 --branch v1.25.10 https://github.com/microsoft/vscode-cmake-tools
mkdir -p src-lp src-cmt
cp -r vscode-livepreview/{src,media,tsconfig.json,package.json} src-lp/ && rm -rf src-lp/src/test
cp -r vscode-cmake-tools/{src,tsconfig.json,package.json} src-cmt/
scripts/run_extension.sh src-lp  /tmp/db-livepreview  case-study/results/livepreview
scripts/run_extension.sh src-cmt /tmp/db-cmake-tools  case-study/results/cmake-tools
```

`results/<extension>/` has `counts.tsv` (rows per query) and the CSV of every query that returned rows.

## Results

**No flow query reported anything on either extension.** That covers the 26 UntrustIDE flow queries that compile (`insecure-net-res.ql`, nine
`dataflow/*-to-*.ql` and 16 `filter-file-write/*.ql`) and our 5 (env × 2, term, body, chan).
Only the listing queries returned rows:

| Listing query | Live Preview | CMake Tools |
|---|---|---|
| `ours/chan/network-channel.ql` | 3 | 1 |
| `ours/body/request-body.ql` | 0 | 3 |
| `ours/term/terminal-sendText.ql` | 0 | 4 |
| `ours/env/envVar.ql` | 0 | 38 |
| `source-and-sink/file-read.ql` | 1 | 4 |
| `source-and-sink/shell.ql` | 0 | 6 |
| `source-and-sink/routehandler.ql` | 25 | 0 |
| `source-and-sink/workspace-setting-api.ql` / `dataflow/vscode-getConfiguration-node.ql` | 2 / 3 | 33 / 46 |
| `source-and-sink/insecure-url.ql` | 3 | 0 |

## Triage of every sink our listing queries found

Every listed sink was read in the source. Each verdict says whether a flow query *should* have fired.

### Live Preview

| Sink | What reaches it | Verdict |
|---|---|---|
| WebSocket message, `media/main.js:343` | The preview page's script sends a URL-check message to the local Live Preview server | Correctly silent: no file data, and local only |
| `openExternal`, `src/utils/externalBrowserUtils.ts:12, 21` | The preview server's own URL, for "open in browser" | Correctly silent |

**File reads were missed.** `file-read.ql` lists only one file read, `HTMLInjector.ts:44`. The server actually serves workspace files with
`fs.createReadStream` (`contentLoader.ts:335`) and reads them with `fs.promises.readFile` (`pathUtil.ts:229`). Neither is a file-read
source for any query. This confirms kit gap **G5** on real code. Here the contents only go to HTTP responses for the
local preview, which is the extension's job, so nothing was missed in this case.

### CMake Tools

| Sink | What reaches it | Verdict |
|---|---|---|
| Socket write, `src/drivers/cmakeServerClient.ts:501–503` | JSON messages to `net.createConnection(pipeFile)`, a local named pipe / Unix socket to the CMake server process | Correctly silent: no file data. It is IPC, not network, but our socket model cannot tell the two apart (see below) |
| `openExternal`, `src/presets/presetsController.ts:339` | A constant documentation link | Correctly silent |
| `sendText`, `src/cmakeProject.ts:3995–4002` (CMake: Run Without Debugging) | The executable path comes from the CMake build output. The arguments come from the **`cmake.debugConfig.args` workspace setting** and are passed through the extension's own `shlex.quote` | **Missed by the TERM query (false negative).** CMake Tools reads settings as properties of the configuration object (`getConfiguration('cmake')` in `config.ts:319`, then `configData.debugConfig` in `config.ts:473`). `untrusted-to-terminal.ql` only models `getConfiguration(...).get(...)`. This is the same weakness as kit gap **G8** in UntrustIDE's own settings detection |
| `sendText`, `src/drivers/cmakeDriver.ts:568` (fallback for "Compile Active File") | The command comes from `compile_commands.json`, read in `compilationDatabase.ts:49` through the extension's promise wrapper around `fs.readFile` | **Missed (false negative).** The flow is lost through the promise wrapper, `JSON.parse` and the database's map. A code comment says this path is never reached |

Environment variables: 38 reads, but none reach a request, a socket or a file write. They are merged into the environment of child
processes, which is not a sink. So the env queries are correctly silent.

**Not a vulnerability as it stands:**
- CMake Tools is disabled in Restricted Mode. In a trusted workspace, the repository's `CMakeLists.txt` already runs arbitrary
  commands when the project is configured.
- `shlex.quote` (`src/shlex.ts:296`) is not a full shell escape: it leaves `|`, `<` and `>` unquoted, and it quotes with double
  quotes, in which POSIX shells still expand `$(...)`.
- If you write that up as a weakness, report it privately to Microsoft (MSRC) before publishing it.

## Takeaways

- **No false positives** from our flow queries on about 115 files of real extension code, and no true positives either. Both
  extensions only use the sinks we model for local or constant data.
- **Two real false negatives, both for TERM**, and both already listed as kit gaps:
  - **Settings read as properties (G8):** extending the settings source to property reads, and to `inspect()`, on the
    `getConfiguration(...)` result would cover the first.
  - **File reads through promises and wrappers (G5):** the second needs better file-read sources.
- **Possible BODY refinement:** treat `net.connect` / `net.createConnection` to a path (named pipe or Unix socket) as IPC rather than as a
  socket write, so it is not listed as network traffic.
- **Not covered:** neither extension sends an HTTP request body, header, UDP datagram, DNS lookup or TLS write, so the BODY query
  and most CHAN sinks were not exercised on real code. Testing them needs an extension that uploads data.
