# BODY queries (kit gap G1)

Data in a request body, header or socket write. Tests: `tests/body.test.js`.

The existing UntrustIDE queries only use a request's URL or host as a sink (`ClientRequest.getUrl()` / `getHost()`),
so a file sent with `req.write()`, `axios.post(url, data)`, `fetch(url, { body })`, a request header or
`socket.write()` is not reported.

| File | Kind | What it does |
|---|---|---|
| `BodySinks.qll` | library | `RequestBodySink`: the sink definition, imported by both queries with `import BodySinks` |
| `fileRead-to-requestBody.ql` | path-problem | Reports file contents (`FileSystemReadAccess.getADataNode()`, the same source as UntrustIDE's `fileRead-to-*.ql`) reaching a `RequestBodySink` |
| `request-body.ql` | problem (listing) | Lists every `RequestBodySink`. It is in `CATALOGUE` in `which_fired.py`, so it never counts as firing |

## Sink definition (`BodySinks.qll`)

- **Library-modelled request data:** `ClientRequest.getADataNode()`. In codeql/javascript-all 0.8.1 this covers
  http/https `request().write()` and `end()`, axios `data`/`headers`/`params` and the post/put body argument,
  fetch `body`/`headers`, got, superagent, `XMLHttpRequest.send()` and `new net.Socket().write()` (BODY-01, 02, 03, 06).
  WebSocket clients are also `ClientRequest`s, but they are excluded here so that CHAN reports them.
- **Property values inside the data:** a tainted property value does not taint the object literal around it
  (the library's heap taint steps only cover computed property names and spreads). So for
  `{ headers: { Authorization: secret } }` the sink has to be `secret` itself, not the object. `objectPart`
  walks nested object literals to reach those values (BODY-04).
- **`net.connect()` / `net.createConnection()` sockets:** the library does not model these as requests, so
  `netSocket()` models them with API graphs, plus `new net.Socket()`, with `write(data)` and `end(data)` as
  sinks (BODY-05).

Each sink has a kind (`request body`, `request header`, `request parameter` or `socket write`) that is used in
the alert message.
