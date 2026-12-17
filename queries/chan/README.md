# CHAN queries (kit gap G14)

Network channels other than HTTP requests: WebSocket, dgram, dns, tls and `vscode.env.openExternal`.
Tests: `tests/chan.test.js`.

| File | Kind | What it does |
|---|---|---|
| `ChannelSinks.qll` | library | `NetworkChannelSink`: the sink definition, plus the `vscode.Uri.parse` taint step. Imported with `import ChannelSinks` |
| `fileRead-to-channel.ql` | path-problem | Reports file contents (`FileSystemReadAccess.getADataNode()`, the same source as UntrustIDE's `fileRead-to-*.ql`) reaching a `NetworkChannelSink` |
| `network-channel.ql` | problem (listing) | Lists every `NetworkChannelSink`. It is in `CATALOGUE` in `which_fired.py`, so it never counts as firing |

## Sink definition (`ChannelSinks.qll`)

| Kind | Sink | Case |
|---|---|---|
| WebSocket message | `ClientWebSocket::ClientSocket.getADataNode()`, the `send()` argument of a ws, browser `WebSocket` or SockJS client. The library models these clients (`WebSocket.qll`), but no UntrustIDE query uses the data they send. | CHAN-01 |
| UDP datagram | `dgram.createSocket(...).send(msg, ...)` argument 0 | CHAN-02 |
| DNS lookup | argument 0 (the host name) of `lookup` and the `resolve*` functions on `dns`, `dns.promises`, `dns/promises` and `Resolver` instances | CHAN-03 |
| TLS socket write | `write(data)` / `end(data)` on `tls.connect(...)` or `new tls.TLSSocket(...)` | CHAN-04 |
| URL opened with vscode.env.openExternal | argument 0 of `vscode.env.openExternal`. The browser requests the URL, so anything in it is sent | CHAN-05 |

The library has no model for `vscode`, so `fileRead-to-channel.ql` adds a taint step from the string passed to
`vscode.Uri.parse()` to the `Uri` it returns. The other steps CHAN-03 and CHAN-05 need (`Buffer.from`,
`toString`, `slice`, `encodeURIComponent`, string concatenation) are already in the library.

A file read used only in the WebSocket URL (CHAN-10) is not one of these sinks: `insecure-net-res.ql` already
reports it through `getUrl()`.
