/**
 * @name file contents sent over a non-HTTP network channel
 * @description data read from a file is sent as a WebSocket message, UDP datagram,
 *              DNS lookup or TLS socket write, or placed in a URL opened with
 *              vscode.env.openExternal, so it leaves the machine
 * @kind path-problem
 * @problem.severity error
 * @id js/untrustide/fileread-to-channel
 */

import javascript
import DataFlow::PathGraph
import ChannelSinks

// configuration
class FileReadToChannel extends TaintTracking::Configuration {
  FileReadToChannel() { this = "FileReadToChannel" }

  // same file-read source as UntrustIDE's fileRead-to-*.ql queries
  override predicate isSource(DataFlow::Node source) {
    exists(FileSystemReadAccess r | source = r.getADataNode())
  }

  override predicate isSink(DataFlow::Node sink) { sink instanceof NetworkChannelSink }

  // vscode.Uri.parse(text) -> the Uri, so a tainted string still taints what openExternal opens
  override predicate isAdditionalTaintStep(DataFlow::Node pred, DataFlow::Node succ) {
    vscodeUriStep(pred, succ)
  }
}

// query
from FileReadToChannel cfg, DataFlow::PathNode source, DataFlow::PathNode sink
where cfg.hasFlowPath(source, sink)
select sink.getNode(), source, sink,
  "Data from a $@ is sent as a " + sink.getNode().(NetworkChannelSink).getKind() + ".",
  source.getNode(), "file read"
