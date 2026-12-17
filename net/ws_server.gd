## Servidor WebSocket: acepta celulares, entrega mensajes ya validados por Protocol
## y avisa cuando un celular se desconecta. No conoce reglas de juego.
class_name WsServer
extends Node

signal message_received(peer_id: int, msg: Dictionary)
signal peer_disconnected(peer_id: int)

const HEARTBEAT_SECONDS := 5.0
const HANDSHAKE_TIMEOUT_MS := 5000
const MAX_LOGGED_INVALID := 5
const MAX_INVALID := 50

## Ajustables (los tests los acortan).
var heartbeat_seconds := HEARTBEAT_SECONDS
var handshake_timeout_ms := HANDSHAKE_TIMEOUT_MS

var _server := TCPServer.new()
var _peers := {}  # peer_id -> WebSocketPeer
var _accepted_at := {}  # peer_id -> ms en que se aceptó el TCP
var _opened := {}  # peer_id -> true cuando completó el handshake (es un peer real)
var _invalid := {}  # peer_id -> cantidad de mensajes inválidos
var _next_id := 1

func listen(port: int) -> Error:
	return _server.listen(port)

func stop() -> void:
	for ws in _peers.values():
		ws.close()
	_peers.clear()
	_accepted_at.clear()
	_opened.clear()
	_invalid.clear()
	_server.stop()

func send(peer_id: int, msg: Dictionary) -> void:
	var ws: WebSocketPeer = _peers.get(peer_id)
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(Protocol.encode(msg))

func _forget(id: int) -> void:
	_peers.erase(id)
	_accepted_at.erase(id)
	_opened.erase(id)
	_invalid.erase(id)

func _count_invalid(id: int, ws: WebSocketPeer, why: String) -> void:
	var n: int = _invalid.get(id, 0) + 1
	_invalid[id] = n
	if n <= MAX_LOGGED_INVALID:
		push_warning("%s del peer %d" % [why, id])
	if n >= MAX_INVALID:
		ws.close()

func _process(_delta: float) -> void:
	while _server.is_connection_available():
		var ws := WebSocketPeer.new()
		# Detecta celulares que desaparecen sin cerrar (sin batería, sin WiFi).
		ws.heartbeat_interval = heartbeat_seconds
		if ws.accept_stream(_server.take_connection()) == OK:
			_peers[_next_id] = ws
			_accepted_at[_next_id] = Time.get_ticks_msec()
			_next_id += 1
	for id in _peers.keys():
		if not _peers.has(id):  # un handler pudo llamar a stop()
			continue
		var ws: WebSocketPeer = _peers[id]
		ws.poll()
		var state := ws.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			_opened[id] = true
		elif state == WebSocketPeer.STATE_CONNECTING:
			if Time.get_ticks_msec() - _accepted_at[id] > handshake_timeout_ms:
				# Nunca fue un peer real: se descarta sin avisar.
				ws.close()
				_forget(id)
			continue
		while _peers.has(id) and ws.get_available_packet_count() > 0:
			var raw := ws.get_packet()
			if not ws.was_string_packet():
				_count_invalid(id, ws, "Frame binario")
				continue
			var msg := Protocol.parse(raw.get_string_from_utf8())
			if msg.is_empty():
				_count_invalid(id, ws, "Mensaje inválido")
			else:
				message_received.emit(id, msg)
		if not _peers.has(id):
			continue
		if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			var was_open: bool = _opened.has(id)
			_forget(id)
			if was_open:
				peer_disconnected.emit(id)
