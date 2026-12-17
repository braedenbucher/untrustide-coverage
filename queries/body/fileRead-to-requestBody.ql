/**
 * @name file contents sent in a request body, header or socket write
 * @description data read from a file reaches the body or a header of an outgoing
 *              request, or is written to a raw socket, so it leaves the machine
 * @kind path-problem
 * @problem.severity error
 * @id js/untrustide/fileread-to-request-body
 */

import javascript
import DataFlow::PathGraph
import BodySinks

// configuration
class FileReadToRequestBody extends TaintTracking::Configuration {
  FileReadToRequestBody() { this = "FileReadToRequestBody" }

  // same file-read source as UntrustIDE's fileRead-to-*.ql queries
  override predicate isSource(DataFlow::Node source) {
    exists(FileSystemReadAccess r | source = r.getADataNode())
  }

  override predicate isSink(DataFlow::Node sink) { sink instanceof RequestBodySink }
}

// query
from FileReadToRequestBody cfg, DataFlow::PathNode source, DataFlow::PathNode sink
where cfg.hasFlowPath(source, sink)
select sink.getNode(), source, sink,
  "Data from a $@ is sent as a " + sink.getNode().(RequestBodySink).getKind() + ".",
  source.getNode(), "file read"
