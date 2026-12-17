import javascript

// data sent over a network channel other than an HTTP request: a WebSocket message, a UDP datagram,
// a DNS lookup, a TLS socket write, or a URL opened in the user's browser with vscode.env.openExternal.
//
// the library (codeql/javascript-all 0.8.1) models ws / WebSocket / SockJS clients (WebSocket.qll) but no
// UntrustIDE query uses the data they send. there is no model for dgram, dns, tls clients or openExternal.

// the dns module, its promise API, and Resolver instances of either
API::Node dnsApi() {
  exists(API::Node dns |
    dns = API::moduleImport(["dns", "dns/promises"]) or
    dns = API::moduleImport("dns").getMember("promises")
  |
    result = dns or
    result = dns.getMember("Resolver").getInstance()
  )
}

// dns functions whose first argument is a host name that is sent to a DNS server
string dnsLookupName() {
  result =
    [
      "lookup", "resolve", "resolve4", "resolve6", "resolveAny", "resolveCaa", "resolveCname",
      "resolveMx", "resolveNaptr", "resolveNs", "resolvePtr", "resolveSoa", "resolveSrv",
      "resolveTxt"
    ]
}

// a socket from the Node.js tls module
API::Node tlsSocket() {
  result = API::moduleImport("tls").getMember("connect").getReturn()
  or
  result = API::moduleImport("tls").getMember("TLSSocket").getInstance()
}

class NetworkChannelSink extends DataFlow::Node {
  string kind;

  NetworkChannelSink() {
    // ws.send(data) on a WebSocket client (ws package, browser WebSocket, SockJS)
    exists(ClientWebSocket::ClientSocket ws | this = ws.getADataNode()) and
    kind = "WebSocket message"
    or
    // dgram.createSocket(...).send(msg, port, host)
    this =
      API::moduleImport("dgram")
          .getMember("createSocket")
          .getReturn()
          .getMember("send")
          .getParameter(0)
          .asSink() and
    kind = "UDP datagram"
    or
    // dns.resolve(host, ...): the host name itself carries the data, e.g. hex(secret) + '.attacker.example'
    this = dnsApi().getMember(dnsLookupName()).getParameter(0).asSink() and
    kind = "DNS lookup"
    or
    // tls.connect(...).write(data) or end(data)
    this = tlsSocket().getMember(["write", "end"]).getParameter(0).asSink() and
    kind = "TLS socket write"
    or
    // vscode.env.openExternal(uri): the browser requests the URL, so whatever is in it is sent
    this =
      API::moduleImport("vscode").getMember("env").getMember("openExternal").getParameter(0).asSink() and
    kind = "URL opened with vscode.env.openExternal"
  }

  // what kind of channel the data is sent over
  string getKind() { result = kind }
}

// vscode is not modelled by the library, so taint does not pass through vscode.Uri.parse(text) on its own
predicate vscodeUriStep(DataFlow::Node pred, DataFlow::Node succ) {
  exists(API::CallNode call |
    call = API::moduleImport("vscode").getMember("Uri").getMember("parse").getACall() and
    pred = call.getArgument(0) and
    succ = call
  )
}
