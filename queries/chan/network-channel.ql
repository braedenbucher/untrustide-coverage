/**
 * @name network channel other than HTTP
 * @description lists every value sent as a WebSocket message, UDP datagram, DNS lookup,
 *              TLS socket write or URL opened with vscode.env.openExternal
 * @kind problem
 * @problem.severity recommendation
 * @id js/untrustide/network-channel
 */

import javascript
import ChannelSinks

from NetworkChannelSink sink
select sink, "value sent as a " + sink.getKind()
