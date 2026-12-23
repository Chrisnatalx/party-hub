## Servidor HTTP mínimo: solo entrega los archivos del control del celular.
## Lista blanca de rutas (sin acceso a otros archivos del proyecto).
class_name HttpServer
extends Node

const ROUTES := {
	"/": ["res://controller/index.html", "text/html; charset=utf-8"],
	"/index.html": ["res://controller/index.html", "text/html; charset=utf-8"],
	"/app.js": ["res://controller/app.js", "text/javascript; charset=utf-8"],
	"/style.css": ["res://controller/style.css", "text/css; charset=utf-8"],
	"/art/arena.webp": ["res://controller/art/arena.webp", "image/webp"],
	"/art/futbol.webp": ["res://controller/art/futbol.webp", "image/webp"],
	"/art/carreras.webp": ["res://controller/art/carreras.webp", "image/webp"],
	"/art/bosque.webp": ["res://controller/art/bosque.webp", "image/webp"],
	"/art/aventura.webp": ["res://controller/art/aventura.webp", "image/webp"],
	"/art/cine.webp": ["res://controller/art/cine.webp", "image/webp"],
}
const MAX_REQUEST := 8192
const TIMEOUT_MS := 5000

var _server := TCPServer.new()
var _pending: Array = []  # [{conn: StreamPeerTCP, buf: String, since: int}]

func listen(port: int) -> Error:
	return _server.listen(port)

func stop() -> void:
	_server.stop()

func _process(_delta: float) -> void:
	while _server.is_connection_available():
		_pending.append({"conn": _server.take_connection(), "buf": "", "since": Time.get_ticks_msec()})
	for p in _pending.duplicate():
		var conn: StreamPeerTCP = p.conn
		conn.poll()
		if conn.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_pending.erase(p)
			continue
		var n := conn.get_available_bytes()
		if n > 0:
			p.buf += conn.get_utf8_string(n)
		var complete: bool = p.buf.contains("\r\n\r\n")
		if complete or p.buf.length() > MAX_REQUEST or Time.get_ticks_msec() - p.since > TIMEOUT_MS:
			if complete:
				# put_data bloquea hasta enviar todo: los archivos de controller/ deben ser chicos (decenas de KB).
				conn.put_data(build_response(p.buf))
			conn.disconnect_from_host()
			_pending.erase(p)

static func build_response(request: String) -> PackedByteArray:
	var first := request.get_slice("\r\n", 0).split(" ")
	if first.size() < 3 or not first[2].begins_with("HTTP/"):
		return _respond(400, "Bad Request", "text/plain", "Bad Request".to_utf8_buffer())
	if first[0] != "GET":
		return _respond(405, "Method Not Allowed", "text/plain", "Method Not Allowed".to_utf8_buffer())
	var path := first[1].get_slice("?", 0)
	if not ROUTES.has(path):
		return _respond(404, "Not Found", "text/plain", "Not Found".to_utf8_buffer())
	var route: Array = ROUTES[path]
	var body := FileAccess.get_file_as_bytes(route[0])
	if body.is_empty():
		return _respond(500, "Internal Server Error", "text/plain", "Archivo faltante".to_utf8_buffer())
	return _respond(200, "OK", route[1], body)

static func _respond(code: int, reason: String, mime: String, body: PackedByteArray) -> PackedByteArray:
	var head := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [code, reason, mime, body.size()]
	var out := head.to_utf8_buffer()
	out.append_array(body)
	return out
