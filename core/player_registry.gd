## Jugadores de la sala: hasta 8 slots con color fijo, token de reconexión y host.
## El host sigue siendo host hasta que se desconecta; recién ahí pasa al menor slot conectado.
## Un jugador es un Dictionary: {id, name, color, token, peer_id, connected, in_match}.
## Ojo: los Dictionary que devuelven join/get_by_peer/get_player/all son los internos,
## no copias. Mutarlos muta el registro (Session depende de eso, p. ej. in_match).
class_name PlayerRegistry
extends RefCounted

const MAX_PLAYERS := 8
const MAX_NAME := 12
const COLORS := ["#e63946", "#3a86ff", "#ffbe0b", "#2ec4b6", "#9b5de5", "#fb5607", "#8ac926", "#ff70a6"]

var _players := {}  # id (1..8) -> Dictionary
var _host_id := -1

## Entra un celular. Con token conocido recupera su slot (aunque siga marcado conectado:
## el celular pudo reconectar antes de que se cerrara el socket viejo).
## Devuelve {status: "new" | "reconnected" | "full", player: Dictionary}.
func join(peer_id: int, raw_name: String, token: String) -> Dictionary:
	var existing := get_by_peer(peer_id)
	if not existing.is_empty():
		return {"status": "reconnected", "player": existing}
	if not token.is_empty():
		for p in _players.values():
			if p.token == token:
				p.peer_id = peer_id
				p.connected = true
				_update_host()
				return {"status": "reconnected", "player": p}
	var slot := _free_slot()
	if slot == -1:
		prune_disconnected()
		slot = _free_slot()
	if slot == -1:
		return {"status": "full", "player": {}}
	var p := {
		"id": slot,
		"name": sanitize_name(raw_name),
		"color": COLORS[slot - 1],
		"token": Crypto.new().generate_random_bytes(16).hex_encode(),
		"peer_id": peer_id,
		"connected": true,
		"in_match": false,
	}
	_players[slot] = p
	_update_host()
	return {"status": "new", "player": p}

## Marca desconectado al jugador de ese peer. Devuelve su id o -1 si no había ninguno.
func disconnect_peer(peer_id: int) -> int:
	for p in _players.values():
		if p.connected and p.peer_id == peer_id:
			p.connected = false
			p.peer_id = -1
			_update_host()
			return p.id
	return -1

func get_by_peer(peer_id: int) -> Dictionary:
	for p in _players.values():
		if p.connected and p.peer_id == peer_id:
			return p
	return {}

func get_player(id: int) -> Dictionary:
	return _players.get(id, {})

func all() -> Array:
	var ids := _players.keys()
	ids.sort()
	var out := []
	for id in ids:
		out.append(_players[id])
	return out

func host_id() -> int:
	_update_host()
	return _host_id

## Mantiene al host mientras siga conectado; si no, elige el menor slot conectado.
func _update_host() -> void:
	var current := get_player(_host_id)
	if not current.is_empty() and current.connected:
		return
	_host_id = -1
	for p in all():
		if p.connected:
			_host_id = p.id
			return

## Libera los slots de desconectados que no están en una partida en curso.
func prune_disconnected() -> void:
	for id in _players.keys():
		var p: Dictionary = _players[id]
		if not p.connected and not p.in_match:
			_players.erase(id)

static func sanitize_name(raw: String) -> String:
	var clean := ""
	for c in raw.strip_edges():
		if not _is_forbidden_char(c.unicode_at(0)) and not c in ["<", ">", "\"", "&"]:
			clean += c
	clean = clean.substr(0, MAX_NAME)
	return clean if not clean.strip_edges().is_empty() else "Jugador"

## Controles, invisibles y marcas de dirección de texto.
static func _is_forbidden_char(code: int) -> bool:
	return code < 32 \
		or (code >= 0x7F and code <= 0x9F) \
		or (code >= 0x200B and code <= 0x200F) \
		or (code >= 0x202A and code <= 0x202E) \
		or (code >= 0x2066 and code <= 0x2069)

func _free_slot() -> int:
	for i in range(1, MAX_PLAYERS + 1):
		if not _players.has(i):
			return i
	return -1
