## Carteles de Bosque encantado: camino recorrido, jefe, estado de cada persona y nombres.
class_name BosqueHud
extends Control

var sim: BosqueSim
var camera: Camera3D
var banner := ""
var banner_sub := ""
var final: Array = []  # tabla del final (vacía mientras se juega)
var won := false
var _t := 0.0
var _banner_t := 9.0
var _final_t := 0.0
var _note := ""
var _note_c := Color.WHITE
var _note_t := 9.0

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Aviso chico, arriba: no tapa la pelea.
func note(text: String, c: Color) -> void:
	_note = text
	_note_c = c
	_note_t = 0.0

func say(text: String, sub := "") -> void:
	banner = text
	banner_sub = sub
	_banner_t = 0.0

func _process(dt: float) -> void:
	_t += dt
	_banner_t += dt
	_note_t += dt
	if not final.is_empty():
		_final_t += dt
	queue_redraw()

func _bar(r: Rect2, v: float, c: Color, back := Color(0.02, 0.03, 0.09, 0.8)) -> void:
	draw_rect(r.grow(3), back)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y * 0.35)), Color(1, 1, 1, 0.22))

func _draw() -> void:
	if sim == null:
		return
	var u := minf(size.x / 1920.0, size.y / 1080.0)
	_edges(u)
	for h in sim.heroes:
		_tag(h, u)
	if sim.boss_on:
		_boss(u)
	else:
		_road(u)
	_team(u)
	if _banner_t < 2.6 and final.is_empty():
		var a := minf(1.0, (2.6 - _banner_t) * 3.0)
		var z := 1.0 + 0.5 * pow(maxf(0.0, 1.0 - _banner_t * 5.0), 2.0)
		RaceHud.text(self, Vector2(size.x * 0.5, 300 * u), banner, int(92 * u * z), Color(Color("fff3cf"), a), HORIZONTAL_ALIGNMENT_CENTER)
		if banner_sub != "":
			RaceHud.text(self, Vector2(size.x * 0.5, 358 * u), banner_sub, int(36 * u), Color(Color("cfe0ff"), a), HORIZONTAL_ALIGNMENT_CENTER)
	if _note_t < 2.2 and final.is_empty():
		RaceHud.text(self, Vector2(size.x * 0.5, 172 * u), _note, int(40 * u), Color(_note_c, minf(1.0, (2.2 - _note_t) * 3.0)), HORIZONTAL_ALIGNMENT_CENTER)
	if not final.is_empty():
		_board(u)

## Bordes oscuros; se ponen rojos si queda una sola persona en pie.
func _edges(_u: float) -> void:
	var alone := sim.heroes.size() > 1 and sim.standing().size() == 1 and final.is_empty()
	var c := Color(0.5, 0.02, 0.06, 0.45 + 0.2 * sin(_t * 6.0)) if alone else Color(0.01, 0.01, 0.05, 0.5)
	var w := size.x * 0.13
	var h := size.y * 0.16
	var z := Color(c, 0.0)
	for q in [[Vector2.ZERO, Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y), [c, z, z, c]], [Vector2(size.x - w, 0), Vector2(size.x, 0), size, Vector2(size.x - w, size.y), [z, c, c, z]],
		[Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h), [c, c, z, z]], [Vector2(0, size.y - h), Vector2(size.x, size.y - h), size, Vector2(0, size.y), [z, z, c, c]]]:
		draw_polygon(PackedVector2Array([q[0], q[1], q[2], q[3]]), PackedColorArray(q[4]))

func _road(u: float) -> void:
	var w := 900.0 * u
	var o := Vector2(size.x * 0.5 - w * 0.5, 48 * u)
	_bar(Rect2(o, Vector2(w, 14 * u)), sim.progress(), Color("ffc24a"))
	for i in BosqueSim.STOPS.size():
		var p := o + Vector2(w * BosqueSim.STOPS[i], 7 * u)
		var done: bool = sim.stops_done > i
		draw_circle(p, 17 * u, Color(0.02, 0.03, 0.09, 0.95))
		draw_circle(p, 12 * u, Color("ffc24a") if done else Color("5a6290"))
	var e := o + Vector2(w, 7 * u)  # el jefe al final: dos ojos y mandíbulas
	draw_circle(e, 27 * u, Color(0.02, 0.03, 0.09, 0.95))
	draw_circle(e, 22 * u, Color("8c1f5c"))
	for sg in [-1.0, 1.0]:
		draw_circle(e + Vector2(sg * 8, -4) * u, 5 * u, Color("ffd23a"))
		draw_line(e + Vector2(sg * 12, 8) * u, e + Vector2(sg * 3, 16) * u, Color("fff3cf"), 4 * u)
	var here := o + Vector2(w * sim.progress(), 7 * u)
	draw_circle(here, (15 + 2 * sin(_t * 5.0)) * u, Color("fff3cf"))
	draw_circle(here, 9 * u, Color("ff9a2e"))
	if sim.stop_left > 0.0:
		RaceHud.text(self, Vector2(size.x * 0.5, 112 * u), "¡Aguanten! %d" % int(ceil(sim.stop_left)), int(42 * u), Color("ff9a7a"), HORIZONTAL_ALIGNMENT_CENTER)
	_level(o + Vector2(-190 * u, 7 * u), u)

func _level(at: Vector2, u: float) -> void:
	RaceHud.text(self, at + Vector2(0, 12 * u), "Nivel %d" % sim.level, int(32 * u), Color("8dffd0"), HORIZONTAL_ALIGNMENT_LEFT)
	_bar(Rect2(at + Vector2(0, 22 * u), Vector2(130, 7) * u), sim.xp / sim.need(), Color("8dffd0"))

func _boss(u: float) -> void:
	var b := sim.boss_index()
	var v := maxf(0.0, sim.hp[b]) / sim.boss_max if b >= 0 else 0.0
	var w := 1000.0 * u
	RaceHud.text(self, Vector2(size.x * 0.5, 52 * u), "Rey Tronco", int(40 * u), Color("ff8fc8"), HORIZONTAL_ALIGNMENT_CENTER)
	_bar(Rect2(size.x * 0.5 - w * 0.5, 66 * u, w, 24 * u), v, Color("ff3f8a"))
	_level(Vector2(size.x * 0.5 - w * 0.5 - 190 * u, 72 * u), u)

## Fichas de abajo: vida, poder especial y puntos.
func _team(u: float) -> void:
	var m := sim.heroes.size()
	var w := minf(330.0, 1860.0 / m - 14.0) * u
	var h := 92.0 * u
	for i in m:
		var q: BosqueSim.Hero = sim.heroes[i]
		var o := Vector2(size.x * 0.5 + (i - (m - 1) * 0.5) * (w + 14 * u) - w * 0.5, size.y - h - 18 * u)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(q.color.darkened(0.6), 0.86) if not q.down else Color(0.25, 0.02, 0.05, 0.9)
		s.set_corner_radius_all(int(18 * u))
		s.set_border_width_all(int(3 * u))
		s.border_color = q.color if not q.down else Color(1, 0.25, 0.3, 0.6 + 0.4 * sin(_t * 8.0))
		draw_style_box(s, Rect2(o, Vector2(w, h)))
		var name := q.name
		var px := int(27 * u)
		while name.length() > 2 and RaceHud.font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 92 * u:
			name = name.left(-1)
		RaceHud.text(self, o + Vector2(14, 34) * u, name, px, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		RaceHud.text(self, o + Vector2(w - 14 * u, 34 * u), str(q.score), int(28 * u), Color("ffd04a"), HORIZONTAL_ALIGNMENT_RIGHT)
		var life := q.hp / BosqueSim.HERO_HP
		_bar(Rect2(o + Vector2(14, 46) * u, Vector2(w - 28 * u, 13 * u)), life if not q.down else q.revive, (Color("ff5a5a").lerp(Color("6dff8a"), smoothstep(0.25, 0.6, life))) if not q.down else Color("9affc0"))
		var full := q.charge >= 1.0
		_bar(Rect2(o + Vector2(14, 70) * u, Vector2(w - 28 * u, 8 * u)), q.charge, Color("ffd04a").lerp(Color.WHITE, 0.4 + 0.4 * sin(_t * 9.0)) if full else Color("5a9aff"))

## Sobre cada personaje: nombre, y si cayó, el círculo de rescate.
func _tag(h: BosqueSim.Hero, u: float) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var at := camera.unproject_position(BosqueView.v3(h.p, 0.0)) + Vector2(0, 38 * u)
	if h.down:
		var c := at - Vector2(0, 66 * u)
		draw_circle(c, 44 * u, Color(0.25, 0.0, 0.04, 0.55))
		draw_arc(c, 44 * u, 0, TAU, 48, Color(1, 0.3, 0.35, 0.6 + 0.4 * sin(_t * 8.0)), 5 * u, true)
		draw_arc(c, 44 * u, -PI * 0.5, -PI * 0.5 + TAU * h.revive, 48, Color("9affc0"), 11 * u, true)
		RaceHud.text(self, c + Vector2(0, -54 * u), "¡AYUDA!" if h.spare == 0 else "¡Arriba!", int(30 * u), Color("ffb0b0"), HORIZONTAL_ALIGNMENT_CENTER)
	RaceHud.text(self, at, h.name, int(24 * u), h.color.lightened(0.45), HORIZONTAL_ALIGNMENT_CENTER)
	if h.p.distance_to(sim.light) > BosqueSim.LIGHT_R and not h.down:
		RaceHud.text(self, at - Vector2(0, 128 * u), "¡Volvé a la luz!", int(28 * u), Color("ffcf6a"), HORIZONTAL_ALIGNMENT_CENTER)

func _board(u: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.07, minf(0.72, _final_t)))
	RaceHud.text(self, Vector2(size.x * 0.5, 170 * u), "¡Salvaron el bosque!" if won else "El bosque los venció", int(96 * u), Color("ffe07a") if won else Color("ff9a9a"), HORIZONTAL_ALIGNMENT_CENTER)
	if not won:
		RaceHud.text(self, Vector2(size.x * 0.5, 232 * u), "Llegaron al %d%% del camino" % int(sim.progress() * 100.0), int(38 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	var w := 1120.0 * u
	for i in final.size():
		if _final_t < 0.5 + i * 0.12:
			break
		var q: Dictionary = final[i]
		var o := Vector2(size.x * 0.5 - w * 0.5, (270 + i * 88) * u)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(q.color.darkened(0.5), 0.92)
		s.set_corner_radius_all(int(18 * u))
		s.set_border_width_all(int(3 * u))
		s.border_color = Color("ffd04a") if i == 0 else q.color
		draw_style_box(s, Rect2(o, Vector2(w, 76 * u)))
		RaceHud.text(self, o + Vector2(30, 52) * u, "%d.º" % (i + 1), int(42 * u), Color("ffd04a"), HORIZONTAL_ALIGNMENT_LEFT)
		RaceHud.text(self, o + Vector2(140, 52) * u, q.name, int(40 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		RaceHud.text(self, o + Vector2(w - 330 * u, 50 * u), "%d bichos · %d rescates" % [q.kills, q.saves], int(26 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
		RaceHud.text(self, o + Vector2(w - 30 * u, 52 * u), str(q.score), int(44 * u), Color("ffd04a"), HORIZONTAL_ALIGNMENT_RIGHT)
