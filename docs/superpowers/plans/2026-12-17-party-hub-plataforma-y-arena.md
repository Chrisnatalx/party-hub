# Party Hub: Plataforma + Arena. Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un proyecto Godot 4.8 que muestra un lobby con QR en la tele, acepta hasta 8 celulares como joystick (página web servida por la propia PC) y corre el juego Arena (sumo 3D).

**Architecture:** Godot hace todo. `HttpServer` entrega la página del control (puerto 8080), `WsServer` recibe los mensajes (8081) y `Session` concentra la lógica de sala y partida sin saber nada de red, para poder testearla sin red. Cada juego extiende `PartyGame`. `main.gd` conecta las piezas.

**Tech Stack:** Godot 4.8 estable (GDScript), HTML/CSS/JS sin frameworks en el celular, addon MIT `kenyoni qr_code` 2.0.0 para el QR, y Node 22 + Playwright solo para las pruebas de integración en desarrollo.

Spec: `docs/superpowers/specs/2026-12-17-party-hub-design.md`

---

## Convenciones

- `godot` es el ejecutable de Godot 4.8. En el entorno de desarrollo es `/tmp/claude-0/s/959188292020/bin/godot`, y antes de cada comando hay que exportar `export PATH=/tmp/claude-0/s/959188292020/bin:$PATH`.
- Todos los comandos se corren desde la raíz del proyecto `/home/user/party-hub`.
- **Antes de correr tests hay que importar el proyecto** (registra los `class_name`): `godot --headless --path . --import`. Hay que repetirlo cada vez que se agrega un archivo con `class_name`.
- Tests: `godot --headless --path . -s res://tests/run_tests.gd`. Sale con código 0 si todo pasa y 1 si algo falla.
- Código y comentarios en español. Cada archivo empieza con un comentario `##` que dice para qué existe.

## Mapa de archivos

| Archivo | Responsabilidad |
|---|---|
| `project.godot`, `main.tscn`, `.gitignore` | Proyecto Godot |
| `main.gd` | Conecta red + sesión + lobby + juegos; teclas Enter/Esc/Tab/F11 |
| `core/protocol.gd` (`Protocol`) | Validar mensajes entrantes y serializar los salientes |
| `core/net_info.gd` (`NetInfo`) | Elegir la IP local para el QR |
| `core/player_registry.gd` (`PlayerRegistry`) | Slots, colores, tokens, host, reconexión |
| `core/party_game.gd` (`PartyGame`) | Contrato base de todo juego |
| `core/session.gd` (`Session`) | Lobby/partida: enruta join/start/input/desconexión |
| `net/http_server.gd` (`HttpServer`) | Sirve `controller/*` por HTTP |
| `net/ws_server.gd` (`WsServer`) | WebSocket: peers, mensajes, desconexiones |
| `controller/index.html`, `app.js`, `style.css` | Página del celular |
| `ui/lobby_view.gd` (`LobbyView`) | Pantalla de lobby en la tele (QR, URL, slots) |
| `games/arena/arena_rules.gd` (`ArenaRules`) | Reglas puras: rondas, eliminaciones, ranking |
| `games/arena/arena.gd` | Escena 3D del Arena (física, cámara, HUD) |
| `addons/kenyoni/qr_code/` | Addon QR (MIT, copiado del repositorio de origen) |
| `tests/run_tests.gd`, `tests/test_case.gd` | Runner de tests sin dependencias |
| `tests/unit/test_*.gd`, `tests/fakes/fake_game.gd` | Tests |
| `tools/sim_phones.mjs` | Simula 9 celulares por WebSocket |
| `tools/check_controller.cjs` | Prueba la página en iPhone/Pixel emulados (Playwright) |
| `README.md` | Cómo correrlo en Windows/Mac y checklist de prueba manual |

---

### Task 1: Esqueleto del proyecto + runner de tests

**Files:**
- Create: `project.godot`, `main.tscn`, `main.gd`, `.gitignore`
- Create: `tests/test_case.gd`, `tests/run_tests.gd`, `tests/unit/test_smoke.gd`

- [ ] **Step 1: Crear `project.godot`**

```ini
config_version=5

[application]

config/name="Party Hub"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.8", "Forward Plus")

[display]

window/size/viewport_width=1920
window/size/viewport_height=1080
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
```

- [ ] **Step 2: Crear `main.tscn` y un `main.gd` provisorio**

`main.tscn`:
```
[gd_scene format=3]

[ext_resource type="Script" path="res://main.gd" id="1"]

[node name="Main" type="Node"]
script = ExtResource("1")
```

`main.gd`:
```gdscript
## Punto de entrada. Provisorio: se completa en la Task 10.
extends Node

func _ready() -> void:
	print("Party Hub arrancó")
```

`.gitignore`:
```
.godot/
```

- [ ] **Step 3: Crear la base de tests `tests/test_case.gd`**

```gdscript
## Base de todos los tests. Cada método que empieza con test_ es un caso.
## Es un Node para que los tests puedan usar el árbol (física, frames).
class_name TestCase
extends Node

var _errors: Array[String] = []

func assert_eq(actual, expected, msg := "") -> void:
	if typeof(actual) != typeof(expected) and not (_is_number(actual) and _is_number(expected)):
		_errors.append("%s esperado %s (%s), obtenido %s (%s)" % [msg, expected, type_string(typeof(expected)), actual, type_string(typeof(actual))])
	elif actual != expected:
		_errors.append("%s esperado %s, obtenido %s" % [msg, expected, actual])

func assert_true(cond: bool, msg := "") -> void:
	if not cond:
		_errors.append("%s se esperaba verdadero" % msg)

func assert_false(cond: bool, msg := "") -> void:
	if cond:
		_errors.append("%s se esperaba falso" % msg)

func _is_number(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
```

- [ ] **Step 4: Crear el runner `tests/run_tests.gd`**

```gdscript
## Runner de tests sin dependencias.
## Uso: godot --headless --path . -s res://tests/run_tests.gd
extends SceneTree

const TEST_DIR := "res://tests/unit/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var passed := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	for file in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TEST_DIR + file)
		var seen := {}
		for m in script.get_script_method_list():
			var method: String = m.name
			if not method.begins_with("test_") or seen.has(method):
				continue
			seen[method] = true
			var t: TestCase = script.new()
			root.add_child(t)
			await t.call(method)
			if t._errors.is_empty():
				passed += 1
				print("  ok   %s :: %s" % [file, method])
			else:
				failed += 1
				print("  FAIL %s :: %s" % [file, method])
				for e in t._errors:
					print("         " + e)
			t.queue_free()
			await process_frame
	print("\n%d ok, %d fallaron" % [passed, failed])
	quit(1 if failed > 0 else 0)
```

- [ ] **Step 5: Test de humo `tests/unit/test_smoke.gd`**

```gdscript
## Verifica que el runner funciona.
extends TestCase

func test_suma() -> void:
	assert_eq(1 + 1, 2)
```

- [ ] **Step 6: Importar y correr**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `ok   test_smoke.gd :: test_suma` y `1 ok, 0 fallaron`, con código de salida 0.

Para confirmar que el runner detecta fallas, cambiar temporalmente `2` por `3`, verificar `1 fallaron` con código 1, y volver a `2`.

- [ ] **Step 7: Commit**

```bash
git add -A && git commit -m "chore: esqueleto Godot 4.8 + runner de tests"
```

---

### Task 2: Protocol (validación de mensajes)

**Files:**
- Create: `core/protocol.gd`
- Test: `tests/unit/test_protocol.gd`

- [ ] **Step 1: Test que falla**

```gdscript
## Tests de Protocol: lo que llega del celular se valida y normaliza.
extends TestCase

func test_join_valido() -> void:
	assert_eq(Protocol.parse('{"t":"join","name":"Ana","token":"abc"}'), {"t": "join", "name": "Ana", "token": "abc"})

func test_join_sin_token_usa_vacio() -> void:
	assert_eq(Protocol.parse('{"t":"join","name":"Ana"}'), {"t": "join", "name": "Ana", "token": ""})

func test_join_token_largo_es_invalido() -> void:
	assert_eq(Protocol.parse('{"t":"join","name":"Ana","token":"%s"}' % "x".repeat(65)), {})

func test_json_roto_es_invalido() -> void:
	assert_eq(Protocol.parse("{no es json"), {})

func test_no_objeto_es_invalido() -> void:
	assert_eq(Protocol.parse("[1,2]"), {})

func test_tipo_desconocido_es_invalido() -> void:
	assert_eq(Protocol.parse('{"t":"hackear"}'), {})

func test_input_se_recorta_a_menos1_y_1() -> void:
	assert_eq(Protocol.parse('{"t":"input","x":5,"y":-3,"a":true}'), {"t": "input", "x": 1.0, "y": -1.0, "a": true})

func test_input_campos_faltantes_o_raros() -> void:
	assert_eq(Protocol.parse('{"t":"input","x":"mucho","a":"si"}'), {"t": "input", "x": 0.0, "y": 0.0, "a": false})

func test_start_requiere_juego() -> void:
	assert_eq(Protocol.parse('{"t":"start"}'), {})
	assert_eq(Protocol.parse('{"t":"start","game":"arena"}'), {"t": "start", "game": "arena"})

func test_ping() -> void:
	assert_eq(Protocol.parse('{"t":"ping"}'), {"t": "ping"})

func test_texto_demasiado_largo_es_invalido() -> void:
	assert_eq(Protocol.parse('{"t":"ping","x":"%s"}' % "x".repeat(3000)), {})

func test_encode() -> void:
	assert_eq(Protocol.encode({"t": "pong"}), '{"t":"pong"}')
```

- [ ] **Step 2: Correr y ver que falla**

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: error de parseo o FAIL porque `Protocol` no existe.

- [ ] **Step 3: Implementar `core/protocol.gd`**

```gdscript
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
			return {"t": "input", "x": _axis(data.get("x", 0)), "y": _axis(data.get("y", 0)), "a": typeof(a) == TYPE_BOOL and a}
		"start":
			var game = data.get("game", "")
			if typeof(game) != TYPE_STRING or game.is_empty():
				return {}
			return {"t": "start", "game": game}
		"ping":
			return {"t": "ping"}
	return {}

static func encode(msg: Dictionary) -> String:
	return JSON.stringify(msg)

static func _axis(v) -> float:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return 0.0
	return clampf(float(v), -1.0, 1.0)
```

- [ ] **Step 4: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: todos los tests de `test_protocol.gd` dan ok y `0 fallaron`.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: Protocol valida y serializa mensajes"
```

---

### Task 3: NetInfo (qué IP mostrar en el QR)

**Files:**
- Create: `core/net_info.gd`
- Test: `tests/unit/test_net_info.gd`

- [ ] **Step 1: Test que falla**

```gdscript
## Tests de NetInfo: elegir la IP privada más probable.
extends TestCase

func test_ordena_por_probabilidad_y_descarta_loopback_ipv6_y_linklocal() -> void:
	var ips := ["fe80::1", "127.0.0.1", "172.20.1.5", "10.0.0.4", "192.168.1.20", "169.254.3.3", "8.8.4.4"]
	assert_eq(NetInfo.candidates(ips), ["192.168.1.20", "10.0.0.4", "172.20.1.5", "8.8.4.4"])

func test_172_fuera_de_rango_privado_va_al_final() -> void:
	assert_eq(NetInfo.candidates(["172.32.0.1", "172.16.0.9"]), ["172.16.0.9", "172.32.0.1"])

func test_sin_red_devuelve_localhost() -> void:
	assert_eq(NetInfo.candidates(["127.0.0.1", "::1"]), ["127.0.0.1"])

func test_url_del_control() -> void:
	assert_eq(NetInfo.controller_url("192.168.1.20", 8080), "http://192.168.1.20:8080/")
```

- [ ] **Step 2: Correr y ver que falla**

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: falla porque `NetInfo` no existe.

- [ ] **Step 3: Implementar `core/net_info.gd`**

```gdscript
## Elige qué IP local mostrar en el QR. Ordena de más a menos probable
## para una red hogareña: 192.168.x, 10.x, 172.16-31.x, otras IPv4.
class_name NetInfo
extends RefCounted

static func candidates(addresses: Array) -> Array:
	var buckets := [[], [], [], []]
	for a in addresses:
		var ip := str(a)
		if not _is_ipv4(ip) or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168."):
			buckets[0].append(ip)
		elif ip.begins_with("10."):
			buckets[1].append(ip)
		elif _is_172_private(ip):
			buckets[2].append(ip)
		else:
			buckets[3].append(ip)
	var out := []
	for b in buckets:
		out.append_array(b)
	if out.is_empty():
		out.append("127.0.0.1")
	return out

static func controller_url(ip: String, port: int) -> String:
	return "http://%s:%d/" % [ip, port]

static func _is_ipv4(ip: String) -> bool:
	return ip.is_valid_ip_address() and not ip.contains(":")

static func _is_172_private(ip: String) -> bool:
	var parts := ip.split(".")
	return parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) <= 31
```

- [ ] **Step 4: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: NetInfo elige la IP local para el QR"
```

---

### Task 4: PlayerRegistry

**Files:**
- Create: `core/player_registry.gd`
- Test: `tests/unit/test_player_registry.gd`

- [ ] **Step 1: Test que falla**

```gdscript
## Tests de PlayerRegistry: slots, host, reconexión, nombres.
extends TestCase

var reg: PlayerRegistry

func _init() -> void:
	reg = PlayerRegistry.new()

func test_primer_jugador_ocupa_slot_1_con_su_color() -> void:
	var r := reg.join(100, "Ana", "")
	assert_eq(r.status, "new")
	assert_eq(r.player.id, 1)
	assert_eq(r.player.color, PlayerRegistry.COLORS[0])
	assert_eq(r.player.token.length(), 32)

func test_noveno_jugador_recibe_full() -> void:
	for i in 8:
		assert_eq(reg.join(100 + i, "J%d" % i, "").status, "new")
	assert_eq(reg.join(200, "Nueve", "").status, "full")

func test_nombre_saneado() -> void:
	assert_eq(PlayerRegistry.sanitize_name("  <b>Ana</b>  "), "bAna/b")
	assert_eq(PlayerRegistry.sanitize_name(""), "Jugador")
	assert_eq(PlayerRegistry.sanitize_name("Maximiliano Gonzalez"), "Maximiliano ")

func test_reconexion_con_token_conserva_slot() -> void:
	var p: Dictionary = reg.join(100, "Ana", "").player
	reg.disconnect_peer(100)
	var r := reg.join(101, "Otro nombre", p.token)
	assert_eq(r.status, "reconnected")
	assert_eq(r.player.id, 1)
	assert_eq(r.player.name, "Ana")
	assert_true(r.player.connected)
	assert_eq(reg.get_by_peer(101).id, 1)

func test_desconexion_de_peer_viejo_tras_reconectar_no_afecta() -> void:
	var p: Dictionary = reg.join(100, "Ana", "").player
	reg.join(101, "Ana", p.token)  # reconecta sin que el viejo haya cerrado
	assert_eq(reg.disconnect_peer(100), -1)
	assert_true(reg.get_player(1).connected)

func test_host_es_el_menor_slot_conectado() -> void:
	reg.join(100, "Ana", "")
	reg.join(101, "Beto", "")
	assert_eq(reg.host_id(), 1)
	reg.disconnect_peer(100)
	assert_eq(reg.host_id(), 2)
	reg.disconnect_peer(101)
	assert_eq(reg.host_id(), -1)

func test_sala_llena_libera_slots_desconectados_fuera_de_partida() -> void:
	for i in 8:
		reg.join(100 + i, "J%d" % i, "")
	reg.disconnect_peer(103)
	var r := reg.join(200, "Nuevo", "")
	assert_eq(r.status, "new")
	assert_eq(r.player.id, 4)

func test_desconectado_en_partida_no_se_libera() -> void:
	for i in 8:
		reg.join(100 + i, "J%d" % i, "")
	reg.get_player(4).in_match = true
	reg.disconnect_peer(103)
	assert_eq(reg.join(200, "Nuevo", "").status, "full")

func test_all_ordenado_por_slot() -> void:
	reg.join(100, "Ana", "")
	reg.join(101, "Beto", "")
	var ids := []
	for p in reg.all():
		ids.append(p.id)
	assert_eq(ids, [1, 2])
```

- [ ] **Step 2: Correr y ver que falla**

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: falla porque `PlayerRegistry` no existe.

- [ ] **Step 3: Implementar `core/player_registry.gd`**

```gdscript
## Jugadores de la sala: hasta 8 slots con color fijo, token de reconexión y host.
## Un jugador es un Dictionary: {id, name, color, token, peer_id, connected, in_match}.
class_name PlayerRegistry
extends RefCounted

const MAX_PLAYERS := 8
const MAX_NAME := 12
const COLORS := ["#e63946", "#3a86ff", "#ffbe0b", "#2ec4b6", "#9b5de5", "#fb5607", "#8ac926", "#ff70a6"]

var _players := {}  # id (1..8) -> Dictionary

## Entra un celular. Con token conocido recupera su slot (aunque siga marcado conectado:
## el celular pudo reconectar antes de que se cerrara el socket viejo).
## Devuelve {status: "new" | "reconnected" | "full", player: Dictionary}.
func join(peer_id: int, raw_name: String, token: String) -> Dictionary:
	if not token.is_empty():
		for p in _players.values():
			if p.token == token:
				p.peer_id = peer_id
				p.connected = true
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
	return {"status": "new", "player": p}

## Marca desconectado al jugador de ese peer. Devuelve su id o -1 si no había ninguno.
func disconnect_peer(peer_id: int) -> int:
	for p in _players.values():
		if p.connected and p.peer_id == peer_id:
			p.connected = false
			p.peer_id = -1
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
	for p in all():
		if p.connected:
			return p.id
	return -1

## Libera los slots de desconectados que no están en una partida en curso.
func prune_disconnected() -> void:
	for id in _players.keys():
		var p: Dictionary = _players[id]
		if not p.connected and not p.in_match:
			_players.erase(id)

static func sanitize_name(raw: String) -> String:
	var clean := ""
	for c in raw.strip_edges():
		if c.unicode_at(0) >= 32 and not c in ["<", ">", "\"", "&"]:
			clean += c
	clean = clean.substr(0, MAX_NAME)
	return clean if not clean.strip_edges().is_empty() else "Jugador"

func _free_slot() -> int:
	for i in range(1, MAX_PLAYERS + 1):
		if not _players.has(i):
			return i
	return -1
```

Nota: `sanitize_name("Maximiliano Gonzalez")` da `"Maximiliano "` (12 caracteres con el espacio). El test lo fija a propósito para que el corte quede documentado.

- [ ] **Step 4: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: PlayerRegistry con slots, host y reconexión"
```

---

### Task 5: HttpServer

**Files:**
- Create: `net/http_server.gd`
- Create (provisorios, se reemplazan en la Task 8): `controller/index.html`, `controller/app.js`, `controller/style.css`
- Test: `tests/unit/test_http_server.gd`

- [ ] **Step 1: Archivos provisorios del control**

`controller/index.html`:
```html
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>Party Hub</title></head><body>provisorio</body></html>
```
`controller/app.js`: `// provisorio`
`controller/style.css`: `/* provisorio */`

- [ ] **Step 2: Test que falla**

```gdscript
## Tests de HttpServer: rutas permitidas y respuestas de error.
extends TestCase

func _resp(req: String) -> String:
	return HttpServer.build_response(req).get_string_from_utf8()

func test_raiz_devuelve_html() -> void:
	var r := _resp("GET / HTTP/1.1\r\nHost: x\r\n\r\n")
	assert_true(r.begins_with("HTTP/1.1 200 OK"), "status")
	assert_true(r.contains("Content-Type: text/html; charset=utf-8"), "mime")
	assert_true(r.contains("<!DOCTYPE html>"), "body")

func test_query_string_se_ignora() -> void:
	assert_true(_resp("GET /?v=2 HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 200"))

func test_js_y_css() -> void:
	assert_true(_resp("GET /app.js HTTP/1.1\r\n\r\n").contains("text/javascript"))
	assert_true(_resp("GET /style.css HTTP/1.1\r\n\r\n").contains("text/css"))

func test_ruta_desconocida_o_traversal_da_404() -> void:
	assert_true(_resp("GET /../project.godot HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 404"))
	assert_true(_resp("GET /main.gd HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 404"))

func test_post_da_405() -> void:
	assert_true(_resp("POST / HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 405"))

func test_basura_da_400() -> void:
	assert_true(_resp("hola\r\n\r\n").begins_with("HTTP/1.1 400"))

func test_servidor_real_responde() -> void:
	var server := HttpServer.new()
	add_child(server)
	assert_eq(server.listen(18080), OK)
	var client := StreamPeerTCP.new()
	client.connect_to_host("127.0.0.1", 18080)
	var got := ""
	var sent := false
	for i in 120:
		await get_tree().process_frame
		client.poll()
		if client.get_status() == StreamPeerTCP.STATUS_CONNECTED and not sent:
			client.put_data("GET / HTTP/1.1\r\n\r\n".to_utf8_buffer())
			sent = true
		if client.get_available_bytes() > 0:
			got += client.get_utf8_string(client.get_available_bytes())
		if got.contains("</html>"):
			break
	assert_true(got.begins_with("HTTP/1.1 200"), "respuesta real")
	server.stop()
```

- [ ] **Step 3: Correr y ver que falla**

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: falla porque `HttpServer` no existe.

- [ ] **Step 4: Implementar `net/http_server.gd`**

```gdscript
## Servidor HTTP mínimo: solo entrega los archivos del control del celular.
## Lista blanca de rutas (sin acceso a otros archivos del proyecto).
class_name HttpServer
extends Node

const ROUTES := {
	"/": ["res://controller/index.html", "text/html; charset=utf-8"],
	"/index.html": ["res://controller/index.html", "text/html; charset=utf-8"],
	"/app.js": ["res://controller/app.js", "text/javascript; charset=utf-8"],
	"/style.css": ["res://controller/style.css", "text/css; charset=utf-8"],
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
```

- [ ] **Step 5: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: HttpServer sirve la página del control"
```

---

### Task 6: WsServer

**Files:**
- Create: `net/ws_server.gd`
- Test: `tests/unit/test_ws_server.gd`

- [ ] **Step 1: Test que falla**

```gdscript
## Tests de WsServer con un cliente WebSocket real dentro de Godot.
extends TestCase

func test_recibe_valida_responde_y_detecta_cierre() -> void:
	var server := WsServer.new()
	add_child(server)
	assert_eq(server.listen(18081), OK)
	var received := []
	var closed := []
	server.message_received.connect(func(peer_id, msg): received.append([peer_id, msg]))
	server.peer_disconnected.connect(func(peer_id): closed.append(peer_id))

	var client := WebSocketPeer.new()
	client.connect_to_url("ws://127.0.0.1:18081")
	var sent := false
	var reply := ""
	for i in 300:
		await get_tree().process_frame
		client.poll()
		if client.get_ready_state() == WebSocketPeer.STATE_OPEN and not sent:
			client.send_text("{basura")
			client.send_text('{"t":"ping"}')
			sent = true
		if received.size() == 1 and reply.is_empty():
			server.send(received[0][0], {"t": "pong"})
		while client.get_available_packet_count() > 0:
			reply = client.get_packet().get_string_from_utf8()
		if not reply.is_empty():
			break
	assert_eq(received.size(), 1, "solo el mensaje válido")
	assert_eq(received[0][1], {"t": "ping"})
	assert_eq(reply, '{"t":"pong"}')

	client.close()
	for i in 300:
		await get_tree().process_frame
		client.poll()
		if not closed.is_empty():
			break
	assert_eq(closed, [received[0][0]])
	server.stop()
```

- [ ] **Step 2: Correr y ver que falla**

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: falla porque `WsServer` no existe.

- [ ] **Step 3: Implementar `net/ws_server.gd`**

```gdscript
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
```

- [ ] **Step 4: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`. Va a aparecer un `WARNING: Mensaje inválido del peer 1`, y es esperado.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: WsServer recibe mensajes de los celulares"
```

---

### Task 7: PartyGame + Session

**Files:**
- Create: `core/party_game.gd`, `core/session.gd`
- Create: `tests/fakes/fake_game.gd`
- Test: `tests/unit/test_session.gd`

- [ ] **Step 1: Contrato `core/party_game.gd`**

```gdscript
## Contrato que cumple todo juego. Session lo crea, lo agrega al árbol,
## llama a start() y le reenvía inputs. El juego avisa el final con `finished`.
class_name PartyGame
extends Node3D

## results: [{id: int, place: int, ...}] ordenado del 1.º al último.
signal finished(results: Array)

var players: Array = []  # [{id, name, color}]
var send: Callable = Callable()  # (player_id: int, msg: Dictionary) -> void

func controller_layout() -> String:
	return "joystick_button"

func start(p_players: Array) -> void:
	players = p_players

func on_input(_player_id: int, _input: Dictionary) -> void:
	pass

func on_player_disconnected(_player_id: int) -> void:
	pass

func on_player_reconnected(_player_id: int) -> void:
	pass

func send_to_player(player_id: int, msg: Dictionary) -> void:
	if send.is_valid():
		send.call(player_id, msg)
```

- [ ] **Step 2: Juego falso para tests `tests/fakes/fake_game.gd`**

```gdscript
## Juego falso que registra lo que Session le manda.
extends PartyGame

var inputs: Array = []
var disconnected: Array = []
var reconnected: Array = []

func on_input(player_id: int, input: Dictionary) -> void:
	inputs.append([player_id, input])

func on_player_disconnected(player_id: int) -> void:
	disconnected.append(player_id)

func on_player_reconnected(player_id: int) -> void:
	reconnected.append(player_id)
```

- [ ] **Step 3: Test que falla `tests/unit/test_session.gd`**

```gdscript
## Tests de Session: lobby, host, inicio, inputs, desconexiones y fin de partida.
extends TestCase

const FakeGame := preload("res://tests/fakes/fake_game.gd")

var session: Session
var sent: Array = []  # [[peer_id, msg]]
var game: PartyGame

func _init() -> void:
	session = Session.new()
	session.send_peer = func(peer_id: int, msg: Dictionary) -> void: sent.append([peer_id, msg])
	session.register_game("fake", "Falso", func() -> PartyGame:
		game = FakeGame.new()
		return game)

func _msgs(peer_id: int, t: String) -> Array:
	var out := []
	for s in sent:
		if s[0] == peer_id and s[1].t == t:
			out.append(s[1])
	return out

func _join(peer_id: int, name: String, token := "") -> void:
	session.handle_message(peer_id, {"t": "join", "name": name, "token": token})

func test_join_envia_welcome_y_lobby_con_host() -> void:
	_join(10, "Ana")
	var w: Dictionary = _msgs(10, "welcome")[0]
	assert_eq(w.id, 1)
	assert_eq(w.name, "Ana")
	var lobby: Dictionary = _msgs(10, "lobby").back()
	assert_true(lobby.host)
	assert_eq(lobby.games, [{"id": "fake", "name": "Falso"}])
	assert_eq(lobby.players.size(), 1)

func test_segundo_no_es_host_y_todos_reciben_lobby() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	assert_false(_msgs(11, "lobby").back().host)
	assert_eq(_msgs(10, "lobby").back().players.size(), 2)

func test_noveno_recibe_full() -> void:
	for i in 8:
		_join(10 + i, "J%d" % i)
	_join(99, "Nueve")
	assert_eq(_msgs(99, "full").size(), 1)

func test_start_solo_del_host() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	session.handle_message(11, {"t": "start", "game": "fake"})
	assert_eq(session.state, Session.State.LOBBY)
	session.handle_message(10, {"t": "start", "game": "fake"})
	assert_eq(session.state, Session.State.PLAYING)
	assert_eq(_msgs(10, "layout")[0].name, "joystick_button")
	assert_eq(_msgs(11, "layout").size(), 1)
	assert_eq(game.players.size(), 2)

func test_juego_desconocido_no_arranca() -> void:
	_join(10, "Ana")
	assert_false(session.start_game("nope"))
	assert_eq(session.state, Session.State.LOBBY)

func test_input_llega_al_juego_con_id_de_jugador() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	session.handle_message(10, {"t": "input", "x": 0.5, "y": -1.0, "a": true})
	assert_eq(game.inputs, [[1, {"x": 0.5, "y": -1.0, "a": true}]])

func test_quien_entra_en_partida_espera_y_su_input_se_ignora() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	_join(11, "Tarde")
	assert_eq(_msgs(11, "wait_next").size(), 1)
	session.handle_message(11, {"t": "input", "x": 1.0, "y": 0.0, "a": false})
	assert_eq(game.inputs.size(), 0)

func test_desconexion_y_reconexion_en_partida() -> void:
	_join(10, "Ana")
	var token: String = _msgs(10, "welcome")[0].token
	session.start_game("fake")
	session.handle_disconnect(10)
	assert_eq(game.disconnected, [1])
	_join(20, "Ana", token)
	assert_eq(game.reconnected, [1])
	assert_eq(_msgs(20, "welcome")[0].id, 1)
	assert_eq(_msgs(20, "layout").size(), 1)

func test_fin_de_partida_envia_resultados_y_vuelve_al_lobby() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	_join(12, "Caro")
	session.start_game("fake")
	session.handle_disconnect(12)
	var finished := []
	session.game_finished.connect(func(r): finished.append(r))
	game.finished.emit([{"id": 2, "place": 1}, {"id": 1, "place": 2}, {"id": 3, "place": 3}])
	assert_eq(_msgs(11, "result")[0], {"t": "result", "place": 1, "of": 3})
	assert_eq(_msgs(10, "result")[0], {"t": "result", "place": 2, "of": 3})
	assert_eq(session.state, Session.State.LOBBY)
	assert_eq(finished.size(), 1)
	assert_eq(session.registry.get_player(3), {}, "desconectado liberado al terminar")
	assert_eq(_msgs(10, "lobby").back().players.size(), 2)

func test_abortar_vuelve_al_lobby() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	session.abort_game()
	assert_eq(session.state, Session.State.LOBBY)
	game.finished.emit([{"id": 1, "place": 1}])
	assert_eq(_msgs(10, "result").size(), 0, "el juego abortado ya no reporta")

func test_ping_pong() -> void:
	session.handle_message(10, {"t": "ping"})
	assert_eq(_msgs(10, "pong").size(), 1)

func test_si_el_host_se_va_el_siguiente_es_host() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	session.handle_disconnect(10)
	assert_true(_msgs(11, "lobby").back().host)
```

- [ ] **Step 4: Correr y ver que falla**

Run: `godot --headless --path . --import; godot --headless --path . -s res://tests/run_tests.gd`
Expected: falla porque `Session` no existe.

- [ ] **Step 5: Implementar `core/session.gd`**

```gdscript
## Cerebro de la sala: jugadores, lobby y partida actual.
## No sabe nada de red: recibe mensajes ya validados (handle_message) y
## responde por `send_peer`. Por eso se testea sin sockets.
class_name Session
extends Node

signal lobby_changed
signal game_started(game: PartyGame)  # main lo agrega al árbol
signal game_finished(results: Array)  # main lo libera

enum State { LOBBY, PLAYING }

var registry := PlayerRegistry.new()
var state := State.LOBBY
var current_game: PartyGame = null
var send_peer: Callable = Callable()  # (peer_id: int, msg: Dictionary) -> void
var _games := {}  # id -> {name: String, factory: Callable}
var _game_order: Array = []

func register_game(id: String, display_name: String, factory: Callable) -> void:
	_games[id] = {"name": display_name, "factory": factory}
	_game_order.append(id)

func handle_message(peer_id: int, msg: Dictionary) -> void:
	match msg.t:
		"join":
			_on_join(peer_id, msg)
		"start":
			var p := registry.get_by_peer(peer_id)
			if not p.is_empty() and p.id == registry.host_id():
				start_game(msg.game)
		"input":
			var p := registry.get_by_peer(peer_id)
			if state == State.PLAYING and not p.is_empty() and p.in_match:
				current_game.on_input(p.id, {"x": msg.x, "y": msg.y, "a": msg.a})
		"ping":
			_send(peer_id, {"t": "pong"})

func handle_disconnect(peer_id: int) -> void:
	var id := registry.disconnect_peer(peer_id)
	if id == -1:
		return
	if state == State.PLAYING and registry.get_player(id).in_match:
		current_game.on_player_disconnected(id)
	_broadcast_lobby()
	lobby_changed.emit()

func start_game(game_id: String) -> bool:
	if state != State.LOBBY or not _games.has(game_id):
		return false
	var match_players := []
	for p in registry.all():
		p.in_match = p.connected
		if p.connected:
			match_players.append({"id": p.id, "name": p.name, "color": p.color})
	if match_players.is_empty():
		return false
	var game: PartyGame = _games[game_id].factory.call()
	game.send = send_to_player
	game.finished.connect(_on_game_finished)
	current_game = game
	state = State.PLAYING
	game_started.emit(game)
	game.start(match_players)
	var layout := game.controller_layout()
	for p in registry.all():
		if p.in_match:
			_send(p.peer_id, {"t": "layout", "name": layout})
	return true

func abort_game() -> void:
	if state == State.PLAYING:
		_end_game([])

func send_to_player(player_id: int, msg: Dictionary) -> void:
	var p := registry.get_player(player_id)
	if not p.is_empty() and p.connected:
		_send(p.peer_id, msg)

func _on_join(peer_id: int, msg: Dictionary) -> void:
	var r := registry.join(peer_id, msg.name, msg.token)
	if r.status == "full":
		_send(peer_id, {"t": "full"})
		return
	var p: Dictionary = r.player
	_send(peer_id, {"t": "welcome", "id": p.id, "token": p.token, "color": p.color, "name": p.name})
	if state == State.PLAYING:
		if p.in_match:
			_send(peer_id, {"t": "layout", "name": current_game.controller_layout()})
			current_game.on_player_reconnected(p.id)
		else:
			_send(peer_id, {"t": "wait_next"})
	_broadcast_lobby()
	lobby_changed.emit()

func _on_game_finished(results: Array) -> void:
	for r in results:
		send_to_player(r.id, {"t": "result", "place": r.place, "of": results.size()})
	_end_game(results)

func _end_game(results: Array) -> void:
	var game := current_game
	if game.finished.is_connected(_on_game_finished):
		game.finished.disconnect(_on_game_finished)
	current_game = null
	state = State.LOBBY
	for p in registry.all():
		p.in_match = false
	registry.prune_disconnected()
	game_finished.emit(results)
	_broadcast_lobby()
	lobby_changed.emit()

func _broadcast_lobby() -> void:
	if state != State.LOBBY:
		return
	var host := registry.host_id()
	var games := []
	for id in _game_order:
		games.append({"id": id, "name": _games[id].name})
	var players := []
	for p in registry.all():
		players.append({"id": p.id, "name": p.name, "color": p.color, "connected": p.connected})
	for p in registry.all():
		if p.connected:
			_send(p.peer_id, {"t": "lobby", "host": p.id == host, "games": games, "players": players})

func _send(peer_id: int, msg: Dictionary) -> void:
	if send_peer.is_valid():
		send_peer.call(peer_id, msg)
```

- [ ] **Step 6: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

- [ ] **Step 7: Corregir el spec**

En `docs/superpowers/specs/2026-12-17-party-hub-design.md`, sección 3.2, reemplazar el `welcome` por `{"t":"welcome","id":3,"token":"...","color":"#e63946","name":"Ana"}` y agregar debajo: "El rol de host viaja en el mensaje `lobby` (`host: true/false`), porque cambia cuando el host se va." También cambiar `{"t":"lobby","host":true,"games":[...]}` por `{"t":"lobby","host":true,"games":[...],"players":[{"id":1,"name":"Ana","color":"#e63946","connected":true}]}`.

- [ ] **Step 8: Commit**

```bash
git add -A && git commit -m "feat: Session (lobby, host, partida) y contrato PartyGame"
```

---

### Task 8: Página del control (celular)

**Files:**
- Modify (reemplazo completo): `controller/index.html`, `controller/style.css`, `controller/app.js`

- [ ] **Step 1: `controller/index.html`**

```html
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover">
  <meta name="apple-mobile-web-app-capable" content="yes">
  <meta name="theme-color" content="#14162b">
  <title>Party Hub</title>
  <link rel="stylesheet" href="style.css">
</head>
<body>
  <div id="status" hidden></div>

  <section id="view-join" class="view" hidden>
    <h1>Party Hub</h1>
    <form id="join-form">
      <input id="name" maxlength="12" placeholder="Tu nombre" autocomplete="off" required>
      <button id="join-btn" type="submit">Entrar</button>
    </form>
  </section>

  <section id="view-waiting" class="view" hidden>
    <div class="me-badge"><span class="dot"></span><span id="me-name"></span></div>
    <p id="waiting-text">Esperando a que el anfitrión elija un juego…</p>
    <div id="host-controls" hidden>
      <p>Sos el anfitrión ★ Elegí un juego:</p>
      <div id="game-list"></div>
    </div>
    <ul id="player-list"></ul>
  </section>

  <section id="view-pad" class="view" hidden>
    <div id="pad-left"><div id="stick-base" hidden><div id="stick-knob"></div></div><span class="hint">Mové acá</span></div>
    <div id="pad-msg"></div>
    <div id="pad-right"><button id="btn-a">A</button></div>
  </section>

  <section id="view-result" class="view" hidden>
    <h1 id="result-text"></h1>
  </section>

  <section id="view-full" class="view" hidden>
    <h1>Sala llena</h1>
    <p>Ya hay 8 jugadores. Esperá a que alguien salga.</p>
  </section>

  <section id="view-wait-next" class="view" hidden>
    <h1>Partida en curso</h1>
    <p>Entrás en la próxima.</p>
  </section>

  <div id="rotate">Girá el celular ↻</div>
  <script src="app.js"></script>
</body>
</html>
```

- [ ] **Step 2: `controller/style.css`**

```css
/* Estilos del control del celular. --me es el color del jugador. */
:root { --me: #888; --bg: #14162b; --fg: #f1f1f1; }
* { box-sizing: border-box; -webkit-user-select: none; user-select: none; -webkit-tap-highlight-color: transparent; }
html, body { margin: 0; height: 100%; background: var(--bg); color: var(--fg);
  font-family: system-ui, -apple-system, sans-serif; overflow: hidden; touch-action: none; overscroll-behavior: none; }
.view { position: fixed; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center;
  padding: env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left); text-align: center; gap: 16px; }
.view[hidden] { display: none; }
h1 { margin: 0; font-size: 2rem; }
input, button { font-size: 1.3rem; padding: 14px 18px; border-radius: 14px; border: 0; }
input { width: 70vw; max-width: 320px; -webkit-user-select: text; user-select: text; }
button { background: var(--me); color: #fff; font-weight: 700; }
#join-form { display: flex; flex-direction: column; gap: 12px; align-items: center; }
#join-btn { background: #3a86ff; }
#status { position: fixed; top: 0; left: 0; right: 0; z-index: 10; background: #e63946; text-align: center; padding: 6px; }
.me-badge { display: flex; align-items: center; gap: 10px; font-size: 1.6rem; font-weight: 700; }
.dot { width: 28px; height: 28px; border-radius: 50%; background: var(--me); display: inline-block; }
#game-list { display: flex; flex-direction: column; gap: 10px; }
#player-list { list-style: none; padding: 0; margin: 0; display: flex; flex-wrap: wrap; gap: 8px; justify-content: center; }
#player-list li { padding: 4px 10px; border-radius: 10px; font-size: 0.9rem; }
#player-list li.off { opacity: 0.4; }
#view-pad { flex-direction: row; justify-content: space-between; padding: 0; }
#pad-left { position: relative; width: 55%; height: 100%; display: flex; align-items: center; justify-content: center; }
#pad-left .hint { opacity: 0.3; }
#pad-right { width: 45%; height: 100%; display: flex; align-items: center; justify-content: center; }
#btn-a { width: 38vmin; height: 38vmin; border-radius: 50%; font-size: 3rem; box-shadow: 0 6px 0 rgba(0,0,0,.35); }
#btn-a.down { transform: translateY(4px); box-shadow: 0 2px 0 rgba(0,0,0,.35); }
#stick-base { position: absolute; width: 140px; height: 140px; margin: -70px 0 0 -70px; border-radius: 50%;
  border: 3px solid rgba(255,255,255,.3); pointer-events: none; }
#stick-knob { position: absolute; left: 40px; top: 40px; width: 60px; height: 60px; border-radius: 50%; background: var(--me); }
#pad-msg { position: absolute; top: 12px; left: 0; right: 0; text-align: center; font-size: 1.5rem; font-weight: 700; pointer-events: none; }
#rotate { display: none; position: fixed; inset: 0; z-index: 20; background: var(--bg); align-items: center; justify-content: center; font-size: 1.6rem; }
@media (orientation: portrait) { body.pad-mode #rotate { display: flex; } }
```

- [ ] **Step 3: `controller/app.js`**

```js
// Control del celular: se conecta por WebSocket a la PC (mismo host, puerto 8081),
// muestra la vista que corresponde y manda joystick + botón. Sin dependencias.
'use strict';
const WS_PORT = 8081;
const STICK_RADIUS = 60; // px de recorrido máximo del joystick
const SEND_EVERY_MS = 33; // ~30 mensajes por segundo como máximo
const VIEWS = ['join', 'waiting', 'pad', 'result', 'full', 'wait-next'];
const $ = (id) => document.getElementById(id);

let ws = null;
let retryMs = 500;
let lastLobby = null;
let resultUntil = 0;
const input = { x: 0, y: 0, a: false };
let lastSent = 0;
let sendTimer = null;

function show(view) {
  for (const v of VIEWS) $('view-' + v).hidden = v !== view;
  document.body.classList.toggle('pad-mode', view === 'pad');
}

function setStatus(text) {
  $('status').textContent = text;
  $('status').hidden = !text;
}

function connect() {
  ws = new WebSocket(`ws://${location.hostname}:${WS_PORT}`);
  ws.onopen = () => {
    retryMs = 500;
    setStatus('');
    const name = localStorage.getItem('ph_name');
    if (name) join(name); else show('join');
  };
  ws.onmessage = (e) => handle(JSON.parse(e.data));
  ws.onclose = () => {
    setStatus('Reconectando…');
    setTimeout(connect, retryMs);
    retryMs = Math.min(retryMs * 2, 5000);
  };
}

function send(msg) {
  if (ws && ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(msg));
}

function join(name) {
  send({ t: 'join', name, token: localStorage.getItem('ph_token') || '' });
}

function handle(msg) {
  switch (msg.t) {
    case 'welcome':
      localStorage.setItem('ph_token', msg.token);
      document.documentElement.style.setProperty('--me', msg.color);
      $('me-name').textContent = msg.name;
      break;
    case 'full': show('full'); break;
    case 'wait_next': show('wait-next'); break;
    case 'lobby':
      lastLobby = msg;
      if (Date.now() >= resultUntil) renderLobby();
      break;
    case 'layout':
      resetInput();
      $('pad-msg').textContent = '';
      show('pad');
      break;
    case 'state':
      $('pad-msg').textContent = msg.text || '';
      if (msg.vibrate && navigator.vibrate) navigator.vibrate(200);
      break;
    case 'result':
      resultUntil = Date.now() + 4000;
      $('result-text').textContent = msg.place === 1 ? '¡Ganaste! 🏆' : `Puesto ${msg.place} de ${msg.of}`;
      show('result');
      setTimeout(() => { if (lastLobby) renderLobby(); }, 4000);
      break;
  }
}

function renderLobby() {
  const msg = lastLobby;
  show('waiting');
  $('host-controls').hidden = !msg.host;
  $('waiting-text').hidden = msg.host;
  const list = $('game-list');
  list.replaceChildren();
  for (const g of msg.games) {
    const b = document.createElement('button');
    b.textContent = g.name;
    b.addEventListener('click', () => send({ t: 'start', game: g.id }));
    list.appendChild(b);
  }
  const players = $('player-list');
  players.replaceChildren();
  for (const p of msg.players) {
    const li = document.createElement('li');
    li.textContent = p.name;
    li.style.background = p.color;
    if (!p.connected) li.className = 'off';
    players.appendChild(li);
  }
}

// --- Envío de input con límite de frecuencia ---
function queueSend() {
  const wait = SEND_EVERY_MS - (Date.now() - lastSent);
  if (wait <= 0) flush();
  else if (!sendTimer) sendTimer = setTimeout(flush, wait);
}
function flush() {
  sendTimer = null;
  lastSent = Date.now();
  send({ t: 'input', x: +input.x.toFixed(2), y: +input.y.toFixed(2), a: input.a });
}
function resetInput() {
  input.x = 0; input.y = 0; input.a = false;
  $('stick-base').hidden = true;
  $('btn-a').classList.remove('down');
}

// --- Joystick: aparece donde apoyás el dedo en la mitad izquierda ---
const stick = { id: null, ox: 0, oy: 0 };
const padLeft = $('pad-left');
padLeft.addEventListener('pointerdown', (e) => {
  stick.id = e.pointerId; stick.ox = e.clientX; stick.oy = e.clientY;
  padLeft.setPointerCapture(e.pointerId);
  const r = padLeft.getBoundingClientRect();
  const base = $('stick-base');
  base.style.left = (e.clientX - r.left) + 'px';
  base.style.top = (e.clientY - r.top) + 'px';
  base.hidden = false;
  moveStick(e);
});
padLeft.addEventListener('pointermove', (e) => { if (e.pointerId === stick.id) moveStick(e); });
const endStick = (e) => {
  if (e.pointerId !== stick.id) return;
  stick.id = null; input.x = 0; input.y = 0;
  $('stick-base').hidden = true;
  queueSend();
};
padLeft.addEventListener('pointerup', endStick);
padLeft.addEventListener('pointercancel', endStick);

function moveStick(e) {
  let dx = e.clientX - stick.ox, dy = e.clientY - stick.oy;
  const len = Math.hypot(dx, dy);
  if (len > STICK_RADIUS) { dx *= STICK_RADIUS / len; dy *= STICK_RADIUS / len; }
  $('stick-knob').style.transform = `translate(${dx}px, ${dy}px)`;
  input.x = dx / STICK_RADIUS; input.y = dy / STICK_RADIUS;
  queueSend();
}

// --- Botón A ---
const btn = $('btn-a');
const press = (down) => (e) => {
  e.preventDefault();
  input.a = down;
  btn.classList.toggle('down', down);
  queueSend();
};
btn.addEventListener('pointerdown', press(true));
btn.addEventListener('pointerup', press(false));
btn.addEventListener('pointercancel', press(false));
btn.addEventListener('pointerleave', press(false));

// --- Unirse ---
$('join-form').addEventListener('submit', (e) => {
  e.preventDefault();
  const name = $('name').value.trim();
  if (!name) return;
  localStorage.setItem('ph_name', name);
  join(name);
  show('waiting');
});

// Evitar zoom y gestos del navegador (iOS ignora user-scalable)
document.addEventListener('gesturestart', (e) => e.preventDefault());
document.addEventListener('dblclick', (e) => e.preventDefault());

setInterval(() => send({ t: 'ping' }), 5000);
setStatus('Conectando…');
connect();
```

- [ ] **Step 4: Verificar que los tests siguen pasando** (HttpServer sirve el nuevo HTML)

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: página del control (joystick, botón, lobby, reconexión)"
```

---

### Task 9: Addon QR + LobbyView

**Files:**
- Create: `addons/kenyoni/qr_code/*` (copiado del repositorio de origen), `addons/kenyoni/qr_code/LICENSE.md`
- Create: `ui/lobby_view.gd`
- Test: `tests/unit/test_qr.gd`

- [ ] **Step 1: Copiar el addon (MIT), fijando el commit**

```bash
git clone -q https://github.com/kenyoni-software/godot-addons.git /tmp/claude-0/s/959188292020/qr-src
git -C /tmp/claude-0/s/959188292020/qr-src checkout -q 3d92d1bab93c0a8cb58951c039ddb17acd70a449
mkdir -p addons/kenyoni
cp -r /tmp/claude-0/s/959188292020/qr-src/addons/kenyoni/qr_code addons/kenyoni/
cp /tmp/claude-0/s/959188292020/qr-src/LICENSE.md addons/kenyoni/qr_code/LICENSE.md
```

- [ ] **Step 2: Test del QR en Godot 4.8**

La documentación del addon declara compatibilidad hasta 4.7, así que este test confirma que funciona en 4.8. Revisa la estructura del QR: es cuadrado, tiene zona de silencio blanca y patrón de esquina negro. No decodifica el contenido; eso se confirma con un celular real (checklist del README).

`tests/unit/test_qr.gd`:
```gdscript
## El addon QR genera una imagen con estructura de QR válida en Godot 4.8.
extends TestCase

const QRCode := preload("res://addons/kenyoni/qr_code/qr_code.gd")

func test_genera_imagen_qr() -> void:
	var qr := QRCode.new(QRCode.ErrorCorrection.MEDIUM)
	qr.put_byte("http://192.168.1.20:8080/".to_utf8_buffer())
	var img: Image = QRCode.generate_image(qr.encode(), 1)
	assert_eq(img.get_width(), img.get_height(), "cuadrado")
	assert_true(img.get_width() >= 21 + 8, "tamaño mínimo QR v1 + zona de silencio")
	assert_eq(img.get_pixel(0, 0), Color.WHITE, "zona de silencio")
	assert_eq(img.get_pixel(4, 4), Color.BLACK, "esquina del patrón de posición")
```

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

**Si falla en 4.8:** no hay que parchear el addon a ciegas. Se borra `addons/kenyoni`, `LobbyView.set_url` muestra solo la URL en texto grande (sin QR) y se avisa al usuario. Es el plan B que ya está en el spec.

- [ ] **Step 3: `ui/lobby_view.gd`**

```gdscript
## Pantalla de lobby en la tele: QR + URL, 8 lugares de jugador, ayuda y errores.
class_name LobbyView
extends Control

const QRCode := preload("res://addons/kenyoni/qr_code/qr_code.gd")
const SLOT_COUNT := 8

var _qr := TextureRect.new()
var _url := Label.new()
var _slots: Array = []  # [{panel: PanelContainer, label: Label}]
var _error := Label.new()
var _ip_hint := Label.new()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color("#14162b")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 80)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(left)
	left.add_child(_title("Party Hub", 96))
	left.add_child(_title("Escaneá el QR con el celular", 40))
	_qr.custom_minimum_size = Vector2(480, 480)
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(_qr)
	_url.add_theme_font_size_override("font_size", 44)
	_url.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_url)
	_ip_hint.add_theme_font_size_override("font_size", 24)
	_ip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ip_hint.modulate = Color(1, 1, 1, 0.6)
	left.add_child(_ip_hint)

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 14)
	root.add_child(right)
	right.add_child(_title("Jugadores", 56))
	for i in SLOT_COUNT:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(520, 72)
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 40)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel.add_child(label)
		right.add_child(panel)
		_slots.append({"panel": panel, "label": label})
	right.add_child(_title("★ = anfitrión: elige el juego desde el celular  ·  Enter = empezar", 24))

	_error.add_theme_font_size_override("font_size", 36)
	_error.add_theme_color_override("font_color", Color("#ff6b6b"))
	_error.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.position.y -= 60
	add_child(_error)
	set_players([], -1)

func set_url(url: String, has_other_ips: bool) -> void:
	_url.text = url
	_ip_hint.text = "¿No conecta? Tab = probar otra dirección" if has_other_ips else ""
	var qr := QRCode.new(QRCode.ErrorCorrection.MEDIUM)
	qr.put_byte(url.to_utf8_buffer())
	_qr.texture = ImageTexture.create_from_image(QRCode.generate_image(qr.encode(), 1))

func set_players(players: Array, host_id: int) -> void:
	for i in SLOT_COUNT:
		var slot: Dictionary = _slots[i]
		var p: Dictionary = {}
		for candidate in players:
			if candidate.id == i + 1:
				p = candidate
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(14)
		style.content_margin_left = 24
		if p.is_empty():
			style.bg_color = Color(1, 1, 1, 0.06)
			slot.label.text = "—"
			slot.label.modulate = Color(1, 1, 1, 0.3)
		else:
			style.bg_color = Color(p.color)
			slot.label.text = ("★ " if p.id == host_id else "") + p.name
			slot.label.modulate = Color(1, 1, 1, 1.0 if p.connected else 0.45)
		slot.panel.add_theme_stylebox_override("panel", style)

func show_error(text: String) -> void:
	_error.text = text

func _title(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
```

- [ ] **Step 4: Importar y verificar que parsea**

Run: `godot --headless --path . --import 2>&1 | grep -iE "error|parse" ; godot --headless --path . -s res://tests/run_tests.gd`
Expected: sin errores de parseo en `ui/lobby_view.gd` y `0 fallaron`.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: LobbyView con QR (addon kenyoni MIT)"
```

---

### Task 10: main.gd + pruebas de integración (9 celulares simulados y navegador)

**Files:**
- Modify (reemplazo completo): `main.gd`
- Create: `tools/sim_phones.mjs`, `tools/check_controller.cjs`
- Nota: `games/arena/arena.gd` todavía no existe. En esta task `main.gd` registra el juego `fake` y se cambia a Arena en la Task 12.

- [ ] **Step 1: `main.gd`**

```gdscript
## Punto de entrada: conecta red (HTTP + WebSocket), Session, lobby y juegos.
## Teclas: Enter = empezar Arena · Esc = cortar partida · Tab = otra IP · F11 = pantalla completa.
extends Node

const HTTP_PORT := 8080
const WS_PORT := 8081
const DEFAULT_GAME := "fake"  # pasa a "arena" en la Task 12
const FakeGame := preload("res://tests/fakes/fake_game.gd")  # se quita en la Task 12

var http := HttpServer.new()
var ws := WsServer.new()
var session := Session.new()
var lobby := LobbyView.new()
var _ips: Array = []
var _ip_index := 0

func _ready() -> void:
	add_child(http)
	add_child(ws)
	add_child(session)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(lobby)

	session.send_peer = ws.send
	ws.message_received.connect(session.handle_message)
	ws.peer_disconnected.connect(session.handle_disconnect)
	session.lobby_changed.connect(_refresh_lobby)
	session.game_started.connect(_on_game_started)
	session.game_finished.connect(_on_game_finished)
	session.register_game("fake", "Prueba", func() -> PartyGame: return FakeGame.new())

	var errors := []
	if http.listen(HTTP_PORT) != OK:
		errors.append("No pude abrir el puerto %d. ¿Hay otro programa usándolo?" % HTTP_PORT)
	if ws.listen(WS_PORT) != OK:
		errors.append("No pude abrir el puerto %d. ¿Hay otro programa usándolo?" % WS_PORT)
	lobby.show_error("\n".join(errors))

	_ips = NetInfo.candidates(IP.get_local_addresses())
	_update_url()
	_refresh_lobby()
	print("Party Hub listo en ", NetInfo.controller_url(_ips[0], HTTP_PORT))

func _update_url() -> void:
	lobby.set_url(NetInfo.controller_url(_ips[_ip_index], HTTP_PORT), _ips.size() > 1)

func _refresh_lobby() -> void:
	lobby.set_players(session.registry.all(), session.registry.host_id())

func _on_game_started(game: PartyGame) -> void:
	lobby.visible = false
	add_child(game)

func _on_game_finished(_results: Array) -> void:
	for child in get_children():
		if child is PartyGame:
			child.queue_free()
	lobby.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if session.state == Session.State.LOBBY:
				session.start_game(DEFAULT_GAME)
		KEY_ESCAPE:
			session.abort_game()
		KEY_TAB:
			_ip_index = (_ip_index + 1) % _ips.size()
			_update_url()
		KEY_F11:
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
```

- [ ] **Step 2: `tools/sim_phones.mjs`**

```js
// Simula 9 celulares contra el juego corriendo (godot --headless --path .).
// Uso: node tools/sim_phones.mjs [host]   (Node 22+, sin dependencias)
const host = process.argv[2] ?? '127.0.0.1';
const URL = `ws://${host}:8081`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function phone(name, token = '') {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(URL);
    const p = { name, ws, msgs: [], send: (m) => ws.send(JSON.stringify(m)) };
    p.waitFor = async (t, ms = 3000) => {
      const start = Date.now();
      while (Date.now() - start < ms) {
        const i = p.msgs.findIndex((m) => m.t === t);
        if (i >= 0) return p.msgs.splice(i, 1)[0];
        await sleep(20);
      }
      throw new Error(`${name}: no llegó "${t}" en ${ms} ms. Recibido: ${JSON.stringify(p.msgs)}`);
    };
    ws.onmessage = (e) => p.msgs.push(JSON.parse(e.data));
    ws.onopen = () => { p.send({ t: 'join', name, token }); resolve(p); };
    ws.onerror = () => reject(new Error(`${name}: no pude conectar a ${URL}`));
  });
}

function check(cond, msg) {
  if (!cond) throw new Error('FALLÓ: ' + msg);
  console.log('  ok  ' + msg);
}

const phones = [];
for (let i = 1; i <= 8; i++) phones.push(await phone(`Jugador${i}`));
const welcomes = await Promise.all(phones.map((p) => p.waitFor('welcome')));
check(new Set(welcomes.map((w) => w.id)).size === 8, '8 jugadores con id distinto');

const ninth = await phone('Noveno');
await ninth.waitFor('full');
check(true, 'el 9.º recibe "full"');

await sleep(300);
const hostLobby = phones[0].msgs.filter((m) => m.t === 'lobby').at(-1);
const otherLobby = phones[1].msgs.filter((m) => m.t === 'lobby').at(-1);
check(hostLobby.host === true && otherLobby.host === false, 'el primero es host y el segundo no');

phones[1].send({ t: 'start', game: hostLobby.games[0].id });
await sleep(400);
check(!phones[1].msgs.some((m) => m.t === 'layout'), 'un no-host no puede arrancar');

phones[0].send({ t: 'start', game: hostLobby.games[0].id });
const layouts = await Promise.all(phones.map((p) => p.waitFor('layout')));
check(layouts.every((l) => l.name === 'joystick_button'), 'los 8 reciben layout joystick_button');

for (let k = 0; k < 30; k++) {
  for (const p of phones) p.send({ t: 'input', x: Math.random() * 2 - 1, y: Math.random() * 2 - 1, a: k % 10 === 0 });
  await sleep(33);
}
check(true, '30 rondas de input de 8 celulares sin errores');

const token3 = welcomes[2].token;
phones[2].ws.close();
await sleep(300);
const again = await phone('Jugador3', token3);
const w3 = await again.waitFor('welcome');
check(w3.id === welcomes[2].id, 'reconexión con token conserva el slot');
await again.waitFor('layout');
check(true, 'el reconectado vuelve al control del juego');

for (const p of [...phones, ninth, again]) p.ws.close();
console.log('\nTODO OK');
process.exit(0);
```

- [ ] **Step 3: Correr el juego headless + simulador**

```bash
godot --headless --path . > /tmp/claude-0/s/959188292020/godot.log 2>&1 &
GODOT_PID=$!
sleep 2
node tools/sim_phones.mjs; RESULT=$?
kill $GODOT_PID
cat /tmp/claude-0/s/959188292020/godot.log | grep -iE "error|script" || true
exit $RESULT
```
Expected: todas las líneas `ok` y `TODO OK`, sin `SCRIPT ERROR` en el log.

- [ ] **Step 4: `tools/check_controller.cjs` (navegador emulado)**

```js
// Abre la página del control como iPhone 13 (host) y Pixel 7, se une y arranca la partida.
// Requiere el juego corriendo (godot --headless --path .). Uso: node tools/check_controller.cjs
const { chromium, devices } = require('playwright');
const BASE = 'http://127.0.0.1:8080/';
const OUT = process.env.SHOTS_DIR || '.';

(async () => {
  const browser = await chromium.launch();
  const ctxA = await browser.newContext({ ...devices['iPhone 13'] });
  const ctxB = await browser.newContext({ ...devices['Pixel 7'] });
  const a = await ctxA.newPage();
  const b = await ctxB.newPage();
  for (const [page, name] of [[a, 'Ana'], [b, 'Beto']]) {
    await page.goto(BASE);
    await page.fill('#name', name);
    await page.click('#join-btn');
    await page.waitForSelector('#view-waiting:not([hidden])');
  }
  await a.waitForSelector('#host-controls:not([hidden])');
  console.log('  ok  iPhone es host y ve los juegos');
  if (await b.isVisible('#host-controls')) throw new Error('Pixel no debería ser host');
  console.log('  ok  Pixel no es host');
  await a.screenshot({ path: `${OUT}/ctrl-lobby-iphone.png` });
  await a.click('#game-list button');
  await a.waitForSelector('#view-pad:not([hidden])');
  await b.waitForSelector('#view-pad:not([hidden])');
  console.log('  ok  ambos pasan al joystick');
  await a.setViewportSize({ width: 844, height: 390 });
  await a.screenshot({ path: `${OUT}/ctrl-pad-iphone.png` });
  await browser.close();
  console.log('\nTODO OK');
})().catch((e) => { console.error(e); process.exit(1); });
```

- [ ] **Step 5: Correr el navegador emulado**

```bash
godot --headless --path . > /tmp/claude-0/s/959188292020/godot.log 2>&1 &
GODOT_PID=$!
sleep 2
SHOTS_DIR=/tmp/claude-0/s/959188292020 node tools/check_controller.cjs; RESULT=$?
kill $GODOT_PID
exit $RESULT
```
Expected: `TODO OK`. Revisar las capturas `ctrl-lobby-iphone.png` y `ctrl-pad-iphone.png` en el scratchpad: el pad horizontal debe mostrar el joystick a la izquierda y el botón A a la derecha.

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: main conecta todo + simulador de celulares y prueba en navegador"
```

---

### Task 11: ArenaRules

**Files:**
- Create: `games/arena/arena_rules.gd`
- Test: `tests/unit/test_arena_rules.gd`

- [ ] **Step 1: Test que falla**

```gdscript
## Tests de las reglas del Arena (sin física).
extends TestCase

func test_ultimo_en_pie_gana_la_ronda() -> void:
	var r := ArenaRules.new([1, 2, 3])
	r.start_round()
	r.eliminate(1)
	assert_false(r.round_over)
	r.eliminate(3)
	assert_true(r.round_over)
	assert_eq(r.last_round_winner, 2)
	assert_eq(r.scores[2], 1)

func test_eliminar_tras_fin_de_ronda_se_ignora() -> void:
	var r := ArenaRules.new([1, 2])
	r.start_round()
	r.eliminate(1)
	r.eliminate(2)
	assert_eq(r.scores[2], 1)
	assert_eq(r.rounds_played, 1)

func test_partida_termina_al_llegar_a_3() -> void:
	var r := ArenaRules.new([1, 2])
	for i in 3:
		assert_false(r.is_match_over())
		r.start_round()
		r.eliminate(1)
	assert_true(r.is_match_over())

func test_ranking_con_empates_comparte_puesto() -> void:
	var r := ArenaRules.new([1, 2, 3])
	r.scores = {1: 1, 2: 3, 3: 1}
	assert_eq(r.ranking(), [
		{"id": 2, "place": 1, "score": 3},
		{"id": 1, "place": 2, "score": 1},
		{"id": 3, "place": 2, "score": 1},
	])

func test_tiempo_agotado_es_empate_sin_puntos() -> void:
	var r := ArenaRules.new([1, 2])
	r.start_round()
	r.timeout_round()
	assert_true(r.round_over)
	assert_eq(r.last_round_winner, -1)
	assert_eq(r.scores, {1: 0, 2: 0})

func test_practica_un_jugador_termina_tras_3_caidas() -> void:
	var r := ArenaRules.new([1])
	assert_true(r.practice)
	for i in 3:
		assert_false(r.is_match_over())
		r.start_round()
		r.eliminate(1)
		assert_true(r.round_over)
	assert_true(r.is_match_over())

func test_limite_de_rondas_evita_partida_infinita() -> void:
	var r := ArenaRules.new([1, 2])
	for i in ArenaRules.MAX_ROUNDS:
		r.start_round()
		r.timeout_round()
	assert_true(r.is_match_over())
```

- [ ] **Step 2: Correr y ver que falla**

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: falla porque `ArenaRules` no existe.

- [ ] **Step 3: Implementar `games/arena/arena_rules.gd`**

```gdscript
## Reglas del Arena sin física: rondas, eliminaciones, puntaje y ranking.
## Gana la ronda el último en pie y la partida el primero en llegar a 3.
## Con 1 jugador es práctica: 3 caídas y termina.
class_name ArenaRules
extends RefCounted

const PRACTICE_ROUNDS := 3
const MAX_ROUNDS := 9

var player_ids: Array
var rounds_to_win: int
var practice: bool
var scores := {}  # id -> int
var alive: Array = []
var rounds_played := 0
var round_over := false
var last_round_winner := -1

func _init(ids: Array, p_rounds_to_win := 3) -> void:
	player_ids = ids.duplicate()
	rounds_to_win = p_rounds_to_win
	practice = ids.size() == 1
	for id in ids:
		scores[id] = 0

func start_round() -> void:
	alive = player_ids.duplicate()
	round_over = false
	last_round_winner = -1

func eliminate(id: int) -> void:
	if round_over or not alive.has(id):
		return
	alive.erase(id)
	if practice:
		if alive.is_empty():
			_finish_round(-1)
	elif alive.size() <= 1:
		_finish_round(alive[0] if alive.size() == 1 else -1)

func timeout_round() -> void:
	if not round_over:
		_finish_round(-1)

func is_match_over() -> bool:
	if rounds_played >= MAX_ROUNDS:
		return true
	if practice:
		return rounds_played >= PRACTICE_ROUNDS
	for id in scores:
		if scores[id] >= rounds_to_win:
			return true
	return false

## [{id, place, score}] de mayor a menor puntaje. Empates comparten puesto.
func ranking() -> Array:
	var ids := player_ids.duplicate()
	ids.sort_custom(func(a, b): return scores[a] > scores[b] or (scores[a] == scores[b] and a < b))
	var out := []
	var place := 0
	var prev := -1
	for i in ids.size():
		var s: int = scores[ids[i]]
		if s != prev:
			place = i + 1
			prev = s
		out.append({"id": ids[i], "place": place, "score": s})
	return out

func _finish_round(winner: int) -> void:
	round_over = true
	rounds_played += 1
	last_round_winner = winner
	if winner != -1:
		scores[winner] += 1
```

- [ ] **Step 4: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: reglas del Arena"
```

---

### Task 12: Escena 3D del Arena + conectarla a main

**Files:**
- Create: `games/arena/arena.gd`
- Modify: `main.gd` (registrar Arena y quitar FakeGame)
- Test: `tests/unit/test_arena.gd`

- [ ] **Step 1: Test que falla (física real, headless)**

```gdscript
## El Arena con física real: empujar a un jugador hacia afuera lo elimina.
## Tarda ~5 s porque la física corre en tiempo real (cuenta 3-2-1 incluida).
extends TestCase

const Arena := preload("res://games/arena/arena.gd")

func test_empujado_afuera_queda_eliminado_y_el_otro_gana_la_ronda() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	var sent := []
	arena.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	# El jugador 1 aparece en +X; empujarlo hacia +X lo saca de la plataforma.
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": false})
	for i in 60 * 12:
		await get_tree().physics_frame
		if arena.rules.round_over:
			break
	assert_true(arena.rules.round_over, "la ronda terminó")
	assert_eq(arena.rules.last_round_winner, 2)
	var eliminated := sent.filter(func(s): return s[0] == 1 and s[1].t == "state" and s[1].text == "¡Eliminado!")
	assert_eq(eliminated.size(), 1, "avisó al celular del eliminado")

func test_desconectado_se_ve_gris() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.on_player_disconnected(2)
	assert_true(arena.labels[2].modulate.a < 1.0)
	arena.on_player_reconnected(2)
	assert_eq(arena.labels[2].modulate.a, 1.0)
```

- [ ] **Step 2: Correr y ver que falla**

Run: `godot --headless --path . -s res://tests/run_tests.gd`
Expected: falla al cargar `res://games/arena/arena.gd`.

- [ ] **Step 3: Implementar `games/arena/arena.gd`**

```gdscript
## Juego Arena (sumo 3D): bolitas con física sobre una plataforma circular.
## Joystick = fuerza con inercia (tolera la latencia de la tele). A = embiste con recarga.
## Fases: cuenta regresiva → juego → pausa con marcador → (siguiente ronda | fin).
extends PartyGame

const PLATFORM_RADIUS := 9.0
const SPAWN_RADIUS := 5.0
const BALL_RADIUS := 0.6
const MOVE_FORCE := 14.0
const DASH_IMPULSE := 9.0
const DASH_COOLDOWN := 1.5
const FALL_Y := -6.0
const COUNTDOWN := 3.0
const ROUND_END_PAUSE := 3.0
const ROUND_TIME_LIMIT := 60.0

enum Phase { COUNTDOWN, PLAYING, ROUND_END, DONE }

var rules: ArenaRules
var phase := Phase.COUNTDOWN
var phase_time := 0.0
var balls := {}   # id -> RigidBody3D
var labels := {}  # id -> Label3D
var inputs := {}  # id -> {dir: Vector2, a: bool, dash: bool, cooldown: float}
var _names := {}  # id -> String
var _hud := Label.new()
var _score := Label.new()

func start(p_players: Array) -> void:
	super.start(p_players)
	_build_world()
	var ids := []
	for p in players:
		ids.append(p.id)
		_names[p.id] = p.name
		_spawn_ball(p)
	rules = ArenaRules.new(ids)
	_begin_round()

func on_input(player_id: int, input: Dictionary) -> void:
	if not inputs.has(player_id):
		return
	var st: Dictionary = inputs[player_id]
	st.dir = Vector2(input.x, input.y).limit_length(1.0)
	if input.a and not st.a:
		st.dash = true
	st.a = input.a

func on_player_disconnected(player_id: int) -> void:
	if labels.has(player_id):
		labels[player_id].modulate = Color(1, 1, 1, 0.35)
		inputs[player_id].dir = Vector2.ZERO
		inputs[player_id].a = false

func on_player_reconnected(player_id: int) -> void:
	if labels.has(player_id):
		labels[player_id].modulate = Color(1, 1, 1, 1)

func _physics_process(delta: float) -> void:
	if rules == null:
		return
	phase_time += delta
	match phase:
		Phase.COUNTDOWN:
			_hud.text = str(ceili(COUNTDOWN - phase_time))
			if phase_time >= COUNTDOWN:
				_set_phase(Phase.PLAYING)
				_hud.text = "¡YA!"
				for id in rules.alive:
					balls[id].freeze = false
		Phase.PLAYING:
			if phase_time > 0.8:
				_hud.text = ""
			for id in rules.alive.duplicate():
				_drive(id, delta)
				if balls[id].global_position.y < FALL_Y:
					_eliminate(id)
			if phase_time >= ROUND_TIME_LIMIT:
				rules.timeout_round()
			if rules.round_over:
				_end_round()
		Phase.ROUND_END:
			if phase_time >= ROUND_END_PAUSE:
				if rules.is_match_over():
					_set_phase(Phase.DONE)
					finished.emit(rules.ranking())
				else:
					_begin_round()

func _drive(id: int, delta: float) -> void:
	var st: Dictionary = inputs[id]
	var ball: RigidBody3D = balls[id]
	ball.apply_central_force(Vector3(st.dir.x, 0, st.dir.y) * MOVE_FORCE)
	st.cooldown = maxf(st.cooldown - delta, 0.0)
	if st.dash:
		st.dash = false
		if st.cooldown <= 0.0:
			var d: Vector2 = st.dir
			if d.length() < 0.1:
				d = Vector2(ball.linear_velocity.x, ball.linear_velocity.z)
			if d.length() > 0.01:
				ball.apply_central_impulse(Vector3(d.x, 0, d.y).normalized() * DASH_IMPULSE)
				st.cooldown = DASH_COOLDOWN

func _eliminate(id: int) -> void:
	rules.eliminate(id)
	balls[id].freeze = true
	balls[id].visible = false
	send_to_player(id, {"t": "state", "text": "¡Eliminado!", "vibrate": true})

func _begin_round() -> void:
	rules.start_round()
	var n := players.size()
	for i in n:
		var id: int = players[i].id
		var angle := TAU * i / n
		var ball: RigidBody3D = balls[id]
		ball.freeze = true
		ball.visible = true
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
		ball.global_position = Vector3(cos(angle) * SPAWN_RADIUS, BALL_RADIUS, sin(angle) * SPAWN_RADIUS)
		inputs[id].dash = false
		inputs[id].cooldown = 0.0
		send_to_player(id, {"t": "state", "text": ""})
	_update_score()
	_set_phase(Phase.COUNTDOWN)

func _end_round() -> void:
	_set_phase(Phase.ROUND_END)
	var w := rules.last_round_winner
	_hud.text = "¡Gana %s!" % _names[w] if w != -1 else ("¡Te caíste!" if rules.practice else "Empate")
	if rules.is_match_over() and not rules.practice:
		_hud.text = "¡%s gana la partida!" % _names[rules.ranking()[0].id]
	if w != -1:
		send_to_player(w, {"t": "state", "text": "¡Ganaste la ronda!"})
	_update_score()

func _update_score() -> void:
	var lines := []
	for r in rules.ranking():
		lines.append("%s  %d" % [_names[r.id], r.score])
	_score.text = "\n".join(lines)

func _set_phase(p: Phase) -> void:
	phase = p
	phase_time = 0.0

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#14162b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.65, 0.75)
	env.ambient_light_energy = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)

	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 16, 14)
	cam.look_at(Vector3.ZERO)
	cam.current = true

	var platform := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = PLATFORM_RADIUS
	cyl.height = 1.0
	shape.shape = cyl
	platform.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.top_radius = PLATFORM_RADIUS
	cyl_mesh.bottom_radius = PLATFORM_RADIUS
	cyl_mesh.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#3d405b")
	cyl_mesh.material = mat
	mesh.mesh = cyl_mesh
	platform.add_child(mesh)
	platform.position.y = -0.5
	add_child(platform)

	var hud_layer := CanvasLayer.new()
	add_child(hud_layer)
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud.add_theme_font_size_override("font_size", 120)
	_hud.add_theme_constant_override("outline_size", 16)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud_layer.add_child(_hud)
	_score.position = Vector2(40, 30)
	_score.add_theme_font_size_override("font_size", 36)
	hud_layer.add_child(_score)

func _spawn_ball(p: Dictionary) -> void:
	var ball := RigidBody3D.new()
	ball.mass = 1.0
	ball.linear_damp = 0.5
	ball.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.6
	phys.friction = 0.4
	ball.physics_material_override = phys
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	shape.shape = sphere
	ball.add_child(shape)
	var mesh := MeshInstance3D.new()
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = BALL_RADIUS
	sphere_mesh.height = BALL_RADIUS * 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(p.color)
	sphere_mesh.material = mat
	mesh.mesh = sphere_mesh
	ball.add_child(mesh)
	add_child(ball)

	var label := Label3D.new()
	label.text = p.name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.outline_size = 12
	label.top_level = true
	add_child(label)
	balls[p.id] = ball
	labels[p.id] = label
	inputs[p.id] = {"dir": Vector2.ZERO, "a": false, "dash": false, "cooldown": 0.0}

func _process(_delta: float) -> void:
	# El nombre sigue a la bolita sin girar con ella.
	for id in labels:
		labels[id].global_position = balls[id].global_position + Vector3(0, 1.3, 0)
		labels[id].visible = balls[id].visible
```

- [ ] **Step 4: Importar, correr y ver que pasa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`. El test de física tarda varios segundos.

Si `test_empujado_afuera...` no termina la ronda en 12 s, hay que revisar que la bolita se descongele (`freeze = false` al pasar a PLAYING) y que la fuerza se aplique en `_drive`. No se suben las constantes para que el test pase sin entender por qué.

- [ ] **Step 5: Registrar Arena en `main.gd`**

Reemplazar en `main.gd`:
```gdscript
const DEFAULT_GAME := "fake"  # pasa a "arena" en la Task 12
const FakeGame := preload("res://tests/fakes/fake_game.gd")  # se quita en la Task 12
```
por:
```gdscript
const DEFAULT_GAME := "arena"
const ArenaGame := preload("res://games/arena/arena.gd")
```
Y reemplazar:
```gdscript
	session.register_game("fake", "Prueba", func() -> PartyGame: return FakeGame.new())
```
por:
```gdscript
	session.register_game("arena", "Arena", func() -> PartyGame: return ArenaGame.new())
```

- [ ] **Step 6: Volver a correr la integración con Arena**

Correr el Step 3 y el Step 5 de la Task 10 otra vez (simulador + navegador).
Expected: `TODO OK` en los dos y ningún `SCRIPT ERROR` en el log de Godot.

- [ ] **Step 7: Commit**

```bash
git add -A && git commit -m "feat: juego Arena (sumo 3D) conectado a la plataforma"
```

---

### Task 13: README + checklist de prueba manual

**Files:**
- Create: `README.md`

- [ ] **Step 1: `README.md`**

````markdown
# Party Hub

Juegos para la tele con los celulares como joystick. La PC corre el juego (Godot) y los celulares se conectan por WiFi escaneando un QR. No hay que instalar nada en los celulares.

## Qué necesitás
- **Godot 4.8** (versión estándar, no la .NET): https://godotengine.org/download. Es gratis (licencia MIT).
- PC y celulares en **el mismo WiFi**. Algunas redes de invitados bloquean la conexión entre dispositivos; si no conecta, probá con la red principal.

## Cómo jugar
1. Abrí Godot, tocá **Import** y elegí el archivo `project.godot` de esta carpeta.
2. Apretá **F5** (o el botón ▶). La primera vez:
   - **Windows**: va a aparecer un aviso del Firewall. Marcá **Redes privadas** y aceptá.
   - **Mac**: aceptá "permitir conexiones entrantes".
3. Pasá la ventana a la tele (por HDMI o con la proyección inalámbrica) y apretá **F11** para pantalla completa.
4. Cada invitado escanea el QR con la cámara del celular y escribe su nombre.
5. El primero en entrar (★) elige el juego desde su celular. También se puede arrancar con **Enter** en la PC.

| Tecla en la PC | Acción |
|---|---|
| Enter | Empezar Arena |
| Esc | Cortar la partida y volver al lobby |
| Tab | Probar otra dirección IP (si el QR no conecta) |
| F11 | Pantalla completa |

## Juegos
- **Arena**: empujá a los demás fuera de la plataforma. Joystick para moverte y **A** para embestir. Gana el primero en llegar a 3 rondas.

## Checklist de la primera prueba en casa
- [ ] El QR abre la página en un **iPhone**.
- [ ] El QR abre la página en un **Android**.
- [ ] El joystick mueve la bolita correcta y el botón A embiste.
- [ ] Bloqueo el celular 10 s, lo desbloqueo y vuelvo a mi bolita.
- [ ] Con la tele por HDMI el juego se siente bien.
- [ ] Con proyección inalámbrica el juego se siente bien (anotar si el retraso molesta).
- [ ] El rendimiento en la PC es fluido con 8 bolitas.

## Para desarrollo
```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```
Integración (con el juego corriendo en otra terminal con `godot --headless --path .`):
```bash
node tools/sim_phones.mjs
node tools/check_controller.cjs
```

## Licencias
- Código del proyecto: del autor.
- `addons/kenyoni/qr_code`: MIT, © Iceflower S (ver `addons/kenyoni/qr_code/LICENSE.md`).
````

- [ ] **Step 2: Corrida final completa**

Run: `godot --headless --path . --import && godot --headless --path . -s res://tests/run_tests.gd`
Expected: `0 fallaron`.

- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "docs: README con cómo jugar y checklist de prueba"
```

---

## Fuera de este plan
- **Fútbol**: va en un plan aparte después de que el Arena se pruebe en casa (spec, sección 4b).
- **Exportar un ejecutable**: cuando se exporte, hay que agregar `*.html,*.js,*.css` al filtro de archivos no-recurso del preset de exportación. Si no, la página del control no se empaqueta.
