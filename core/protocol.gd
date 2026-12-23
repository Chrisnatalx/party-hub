## Mensajes entre el celular y la PC: valida lo que llega y serializa lo que sale.
## Lo inválido devuelve {} y quien llama lo descarta; nunca rompe el servidor.
class_name Protocol
extends RefCounted

const MAX_TEXT := 2048
const MAX_TOKEN := 64

static func parse(text: String) -> Dictionary:
	if text.length() > MAX_TEXT:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var data = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var t = data.get("t")
	if typeof(t) != TYPE_STRING:
		return {}
	match t:
		"join":
			var name = data.get("name", "")
			var token = data.get("token", "")
			if typeof(name) != TYPE_STRING or typeof(token) != TYPE_STRING or token.length() > MAX_TOKEN:
				return {}
			return {"t": "join", "name": name, "token": token}
		"input":
			var a = data.get("a", false)
			var b = data.get("b", false)
			return {"t": "input", "x": _axis(data.get("x", 0)), "y": _axis(data.get("y", 0)),
				"a": typeof(a) == TYPE_BOOL and a, "b": typeof(b) == TYPE_BOOL and b}
		"start":
			var game = data.get("game", "")
			if typeof(game) != TYPE_STRING or game.is_empty():
				return {}
			return {"t": "start", "game": game}
		"pause":
			return {"t": "pause"}
		"menu":
			var what = data.get("do", "")
			if typeof(what) != TYPE_STRING or not what in ["resume", "restart", "leave"]:
				return {}
			return {"t": "menu", "do": what}
		"ping":
			return {"t": "ping"}
	return {}

static func encode(msg: Dictionary) -> String:
	return JSON.stringify(msg)

static func _axis(v) -> float:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return 0.0
	return clampf(float(v), -1.0, 1.0)
