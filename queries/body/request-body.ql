/**
 * @name request body, header or socket write
 * @description lists every value sent in the body or a header of an outgoing request,
 *              or written to a raw socket
 * @kind problem
 * @problem.severity recommendation
 * @id js/untrustide/request-body
 */

import javascript
import BodySinks

from RequestBodySink sink
select sink, "value sent as a " + sink.getKind()
