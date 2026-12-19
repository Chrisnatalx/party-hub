## Capa 2D del Fútbol con los nombres de los humanos y las marcas de borde.
## La ubicación (layout) es pura y testeable: recibe, por humano, dónde cae en
## pantalla (ya proyectado) y devuelve qué nombres se dibujan y dónde van las
## marcas, sin que nada se pise entre sí ni con los obstáculos (el marcador).
## - Nombre: sobre la cabeza, adentro de la pantalla; si pisa a otro de más
##   prioridad (el que tiene la pelota, después los más cerca de ella), a una
##   marca o al marcador, no se dibuja (visible_names).
## - Marca de borde: un humano conectado cuyo cuerpo está fuera de cuadro o
##   tapado por el marcador. Círculo de su color con la inicial, flecha hacia
##   donde está y el nombre al lado. Las de un mismo borde se separan de forma
##   continua (spread) y nunca salen del rectángulo interior.
class_name FutbolOverlay
extends Control

const NAME_FONT := 34
const MARK_FONT := 26
const INITIAL_FONT := 30
const EDGE_MARGIN := 46.0     # centro de la marca: a esto del borde
const OFF_MARGIN := 4.0       # fuera de cuadro: el cuerpo a menos de esto del borde
const MARK_R := 24.0
const MARK_GAP := MARK_R * 2.0 + 16.0
## Por encima de la cabeza del muñeco: chevron (HUD) y después el nombre.
const NAME_ABOVE_HEAD := 1.15
const CHEVRON_MID_ABOVE_HEAD := 0.65

var camera: Camera3D
var ball: Node3D
var humans: Array = []          # Footballer
var obstacles: Array = []       # Control (el panel del marcador): nada se dibuja encima

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

# --- Puro ---

## Qué nombres se muestran: de mayor a menor prioridad, uno se muestra si su
## rectángulo (en pantalla) no pisa a ninguno ya mostrado. Empates: el primero.
static func visible_names(screen_rects: Array, priority: Array) -> Array[bool]:
	var order := range(screen_rects.size())
	order.sort_custom(func(a, b): return priority[a] > priority[b] or (priority[a] == priority[b] and a < b))
	var out: Array[bool] = []
	out.resize(screen_rects.size())
	out.fill(false)
	var shown: Array[Rect2] = []
	for i in order:
		var r: Rect2 = screen_rects[i]
		var ok := true
		for s in shown:
			if r.intersects(s):
				ok = false
				break
		if ok:
			shown.append(r)
			out[i] = true
	return out

## Separa valores sobre una recta: mantiene el orden, deja al menos gap entre
## vecinos y queda dentro de [lo, hi]. Es continua: mover un poco la entrada
## mueve un poco la salida (no salta). Si no entran todos, se reparten parejo.
static func spread(values: Array, gap: float, lo: float, hi: float) -> Array:
	var n := values.size()
	var order := range(n)
	order.sort_custom(func(a, b): return values[a] < values[b] or (values[a] == values[b] and a < b))
	var t := []
	for i in order:
		t.append(clampf(values[i], lo, hi))
	if n > 1 and gap * (n - 1) > hi - lo:
		gap = (hi - lo) / (n - 1)
	for k in range(1, n):
		t[k] = maxf(t[k], t[k - 1] + gap)
	if n > 0:
		t[n - 1] = minf(t[n - 1], hi)
	for k in range(n - 2, -1, -1):
		t[k] = minf(t[k], t[k + 1] - gap)
	if n > 0:
		t[0] = maxf(t[0], lo)
	var out := []
	out.resize(n)
	for k in n:
		out[order[k]] = t[k]
	return out

## entries: [{text, color, body: Vector2, head: Vector2, chev: Vector2,
## top: Vector2, in_front: bool, connected: bool, priority: float}]
## (posiciones en pantalla: cuerpo, cabeza, centro del chevron y altura del
## nombre). obstacle_rects: Array[Rect2].
## Devuelve {names: [{text, color, rect}], marks: [{text, color, p, n, rect}]}.
static func layout(entries: Array, view: Vector2, obstacle_rects: Array, font: Font = null) -> Dictionary:
	if font == null:
		font = ThemeDB.fallback_font
	var inner := Rect2(Vector2(EDGE_MARGIN, EDGE_MARGIN), view - Vector2(EDGE_MARGIN, EDGE_MARGIN) * 2.0)
	var visible_area := Rect2(Vector2(OFF_MARGIN, OFF_MARGIN), view - Vector2(OFF_MARGIN, OFF_MARGIN) * 2.0)
	var name_rects := []
	var name_prio := []
	var name_entries := []
	var marks := []
	for e in entries:
		# Tapado: el cuerpo o el chevron quedan bajo el marcador (cuenta como fuera de cuadro).
		var hidden := false
		for o in obstacle_rects:
			if (o as Rect2).has_point(e.body) or (o as Rect2).has_point(e.get("chev", e.body)):
				hidden = true
		# in_front: siempre verdadero con esta cámara (mira la cancha desde
		# arriba); se deja como chequeo por si cambia: detrás no se dibuja nada.
		if not e.in_front:
			continue
		if hidden or not visible_area.has_point(e.body):
			if e.connected:  # un desconectado no tiene marca (la IA lo maneja)
				marks.append(_edge_point(e, view, inner))
			continue
		var size := font.get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT)
		var pos := Vector2(e.head.x - size.x / 2.0, e.top.y - size.y)
		pos.x = clampf(pos.x, 6.0, view.x - size.x - 6.0)
		pos.y = clampf(pos.y, 6.0, view.y - size.y - 6.0)
		name_rects.append(Rect2(pos, size))
		name_prio.append(e.priority)
		name_entries.append(e)
	_place_marks(marks, inner, obstacle_rects, font, view)
	# Marcas y marcador siempre se quedan: un nombre que los pisa no se dibuja.
	var fixed := []
	for m in marks:
		fixed.append(m.rect)
	fixed.append_array(obstacle_rects)
	var free := []
	for r in name_rects:
		free.append(not fixed.any(func(o): return (r as Rect2).intersects(o)))
	var cand := []
	var cand_prio := []
	var cand_idx := []
	for i in name_rects.size():
		if free[i]:
			cand.append(name_rects[i])
			cand_prio.append(name_prio[i])
			cand_idx.append(i)
	var shown := visible_names(cand, cand_prio)
	var vis := []
	vis.resize(name_rects.size())
	vis.fill(false)
	for k in cand_idx.size():
		vis[cand_idx[k]] = shown[k]
	var names := []
	for i in name_entries.size():
		if vis[i]:
			names.append({"text": name_entries[i].text, "color": name_entries[i].color, "rect": name_rects[i]})
	return {"names": names, "marks": marks}

## Punto del borde interior en la dirección del humano, y de qué borde es.
static func _edge_point(e: Dictionary, view: Vector2, inner: Rect2) -> Dictionary:
	var center := view / 2.0
	var dir: Vector2 = e.body - center
	if dir.length() < 1.0:
		dir = Vector2.UP  # tapado por el marcador justo en el centro
	var tx := (inner.size.x / 2.0) / maxf(absf(dir.x), 0.001)
	var ty := (inner.size.y / 2.0) / maxf(absf(dir.y), 0.001)
	var side := tx <= ty  # true: borde izquierdo o derecho
	return {"text": e.text, "color": e.color, "p": center + dir * minf(tx, ty), "n": dir.normalized(),
		"edge": ("L" if dir.x < 0.0 else "R") if side else ("T" if dir.y < 0.0 else "B")}

## Separa las marcas de cada borde (spread), las saca de los obstáculos (bajan
## por debajo del marcador) y calcula el rectángulo que ocupan.
static func _place_marks(marks: Array, inner: Rect2, obstacle_rects: Array, font: Font, view: Vector2) -> void:
	for edge in ["L", "R", "T", "B"]:
		var group := marks.filter(func(m): return m.edge == edge)
		if group.is_empty():
			continue
		var vertical: bool = edge == "L" or edge == "R"
		var vals := group.map(func(m): return m.p.y if vertical else m.p.x)
		var lo := inner.position.y if vertical else inner.position.x
		var hi := inner.end.y if vertical else inner.end.x
		var out := spread(vals, MARK_GAP, lo, hi)
		for k in group.size():
			var q: Vector2 = group[k].p
			if vertical:
				q.y = out[k]
			else:
				q.x = out[k]
			group[k].p = q
	for m in marks:
		_mark_rect(m, font, view)
		for o in obstacle_rects:
			var r: Rect2 = o
			if (m.rect as Rect2).intersects(r.grow(4.0)):
				m.p = Vector2(m.p.x, r.end.y + MARK_R + 24.0)  # abajo del marcador
				_mark_rect(m, font, view)

## Nombre al lado del círculo, del lado de adentro según el borde, y el
## rectángulo que ocupan los dos.
static func _mark_rect(m: Dictionary, font: Font, view: Vector2) -> void:
	var nsz := font.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT)
	var p: Vector2 = m.p
	var np: Vector2
	match m.edge:
		"L":
			np = Vector2(p.x + MARK_R + 10.0, p.y + font.get_ascent(MARK_FONT) / 2.0 - 2.0)
		"R":
			np = Vector2(p.x - MARK_R - 10.0 - nsz.x, p.y + font.get_ascent(MARK_FONT) / 2.0 - 2.0)
		"T":
			np = Vector2(p.x - nsz.x / 2.0, p.y + MARK_R + 6.0 + font.get_ascent(MARK_FONT))
		_:
			np = Vector2(p.x - nsz.x / 2.0, p.y - MARK_R - 10.0)
	np.x = clampf(np.x, 8.0, view.x - nsz.x - 8.0)
	m["name_pos"] = np
	var circle := Rect2(p - Vector2(MARK_R + 18.0, MARK_R + 18.0), Vector2(MARK_R + 18.0, MARK_R + 18.0) * 2.0)
	m["rect"] = circle.merge(Rect2(np - Vector2(0.0, font.get_ascent(MARK_FONT)), nsz))

# --- Dibujo ---

## Entradas proyectadas con la cámara de verdad.
func _entries() -> Array:
	var out := []
	var owner = ball.get("owner_player") if is_instance_valid(ball) else null
	var bp := ball.global_position if is_instance_valid(ball) else Vector3.ZERO
	for f in humans:
		var p: Vector3 = f.global_position
		var head_h: float = f.model.head_height()
		var body := Vector3(p.x, head_h * 0.5, p.z)
		out.append({
			"text": f.display_name,
			"color": f.model.ring_color(),
			"body": camera.unproject_position(body),
			"head": camera.unproject_position(Vector3(p.x, head_h, p.z)),
			"chev": camera.unproject_position(Vector3(p.x, head_h + CHEVRON_MID_ABOVE_HEAD, p.z)),
			"top": camera.unproject_position(Vector3(p.x, head_h + NAME_ABOVE_HEAD, p.z)),
			"in_front": not camera.is_position_behind(body),
			"connected": f.human_connected,
			"priority": 1000.0 if f == owner else -Vector2(p.x - bp.x, p.z - bp.z).length(),
		})
	return out

func obstacle_rects() -> Array:
	var out := []
	for c in obstacles:
		if is_instance_valid(c) and c.visible:
			out.append((c as Control).get_global_rect())
	return out

func _draw() -> void:
	if camera == null or humans.is_empty():
		return
	var font := get_theme_default_font()
	var l := layout(_entries(), get_rect().size, obstacle_rects(), font)
	for m in l.marks:
		_draw_mark(m, font)
	for nm in l.names:
		var r: Rect2 = nm.rect
		var base := Vector2(r.position.x, r.position.y + font.get_ascent(NAME_FONT))
		var c: Color = (nm.color as Color).lerp(Color.WHITE, 0.3)
		draw_string_outline(font, base, nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT, 10, Color(0, 0, 0, 0.9))
		draw_string(font, base, nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT, c)

func _draw_mark(m: Dictionary, font: Font) -> void:
	var p: Vector2 = m.p
	var n: Vector2 = m.n
	var c: Color = m.color
	var r := MARK_R
	var tip := p + n * (r + 16.0)
	var side := Vector2(-n.y, n.x) * 13.0
	draw_colored_polygon(PackedVector2Array([tip, p + n * (r - 2.0) + side, p + n * (r - 2.0) - side]), Color.BLACK)
	draw_colored_polygon(PackedVector2Array([tip - n * 4.0, p + n * r + side * 0.7, p + n * r - side * 0.7]), c)
	draw_circle(p, r + 4.0, Color.BLACK)
	draw_circle(p, r, c)
	var initial: String = (m.text as String).substr(0, 1).to_upper()
	var isz := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, INITIAL_FONT)
	var ib := p + Vector2(-isz.x / 2.0, font.get_ascent(INITIAL_FONT) / 2.0 - 2.0)
	draw_string_outline(font, ib, initial, HORIZONTAL_ALIGNMENT_LEFT, -1, INITIAL_FONT, 6, Color.BLACK)
	draw_string(font, ib, initial, HORIZONTAL_ALIGNMENT_LEFT, -1, INITIAL_FONT, Color.WHITE)
	draw_string_outline(font, m.name_pos, m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT, 8, Color.BLACK)
	draw_string(font, m.name_pos, m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT, c.lerp(Color.WHITE, 0.3))
