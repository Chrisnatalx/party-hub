## Servidor WebSocket: acepta celulares, entrega mensajes ya validados por Protocol
## y avisa cuando un celular se desconecta. No conoce reglas de juego.
class_name WsServer
extends Node

signal message_received(peer_id: int, msg: Dictionary)
signal peer_disconnected(peer_id: int)

var _server := TCPServer.new()
var _peers := {}  # peer_id -> WebSocketPeer
var _next_id := 1

func listen(port: int) -> Error:
	return _server.listen(port)

func stop() -> void:
	for ws in _peers.values():
		ws.close()
	_peers.clear()
	_server.stop()

func send(peer_id: int, msg: Dictionary) -> void:
	var ws: WebSocketPeer = _peers.get(peer_id)
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(Protocol.encode(msg))

func _process(_delta: float) -> void:
	while _server.is_connection_available():
		var ws := WebSocketPeer.new()
		if ws.accept_stream(_server.take_connection()) == OK:
			_peers[_next_id] = ws
			_next_id += 1
	for id in _peers.keys():
		var ws: WebSocketPeer = _peers[id]
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var msg := Protocol.parse(ws.get_packet().get_string_from_utf8())
			if msg.is_empty():
				push_warning("Mensaje inválido del peer %d" % id)
			else:
				message_received.emit(id, msg)
		if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_peers.erase(id)
			peer_disconnected.emit(id)
