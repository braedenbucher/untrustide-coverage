import javascript

// data that an outgoing request carries in its body or a header, or that is written to a raw socket.
// the existing UntrustIDE queries only use a request's URL or host as a sink (ClientRequest.getUrl/getHost),
// so a file sent with req.write(), axios.post(url, data), fetch(url, {body}) or socket.write() is missed.
//
// library models used (codeql/javascript-all 0.8.1):
//   ClientRequest.getADataNode(): http/https request write() and end(), axios data/headers/params,
//   fetch body/headers, got, superagent, XMLHttpRequest send(), new net.Socket().write() ...
// our own model:
//   net.connect() and net.createConnection() sockets, which the library does not model as requests

// a socket from the Node.js net module
API::Node netSocket() {
  result = API::moduleImport("net").getMember(["connect", "createConnection"]).getReturn()
  or
  result = API::moduleImport("net").getMember("Socket").getInstance()
}

// data written to a net socket with write(data) or end(data)
predicate socketWrite(DataFlow::Node node) {
  node = netSocket().getMember(["write", "end"]).getParameter(0).asSink()
}

// `part` is `data` itself or a property value nested inside it.
// a tainted property value does not taint the object literal around it, so for
// { headers: { Authorization: secret } } the sink has to be `secret`, not the object.
predicate objectPart(DataFlow::Node data, DataFlow::Node part) {
  part = data
  or
  exists(DataFlow::ObjectLiteralNode obj |
    obj.flowsTo(data) and
    objectPart(obj.getAPropertyWrite().getRhs(), part)
  )
}

// a request's body, header or parameter value as modelled by the library.
// WebSocket send() is also a ClientRequest data node; it is left to the CHAN queries.
predicate requestData(ClientRequest r, DataFlow::Node data) {
  data = r.getADataNode() and
  not r instanceof ClientWebSocket::ClientSocket
}

class RequestBodySink extends DataFlow::Node {
  string kind;

  RequestBodySink() {
    socketWrite(this) and kind = "socket write"
    or
    not socketWrite(this) and
    exists(ClientRequest r, DataFlow::Node data |
      requestData(r, data) and
      objectPart(data, this)
    |
      if data = r.getOptionArgument(_, "headers")
      then kind = "request header"
      else
        if data = r.getOptionArgument(_, "params")
        then kind = "request parameter"
        else kind = "request body"
    )
  }

  // "request body", "request header", "request parameter" or "socket write"
  string getKind() { result = kind }
}
