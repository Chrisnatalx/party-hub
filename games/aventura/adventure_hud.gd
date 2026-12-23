## Carteles de la aventura: historia, misión y avance, corazones, aire, flecha y tabla final.
class_name AdventureHud
extends Control

var sim: AdventureBase
var chapter: Dictionary  # renglón de AdventureChapters
var number := 1
var more := false  # hay otro capítulo para seguir
var camera: Camera3D
var final: Array = []
var bars := 0.0  # franjas de cine
var story := ""
var _story_t := 0.0
var _big := ""
var _small := ""
var _msg_t := 99.0
var _msg_len := 6.0
var _note := ""
var _note_t := 99.0
var _note_c := Color.WHITE
var _bump := 0.0
var _last := 0
var _t := 0.0
var flash := 0.0  # destello blanco al cambiar de lugar

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func say(big: String, small := "", secs := 6.0) -> void:
	_big = big
	_small = small
	_msg_t = 0.0
	_msg_len = secs

func note(s: String, c := Color.WHITE) -> void:
	_note = s
	_note_c = c
	_note_t = 0.0

func tell(s: String) -> void:
	if s != story:
		story = s
		_story_t = 0.0

func _process(dt: float) -> void:
	_t += dt
	flash = maxf(0.0, flash - dt * 0.9)
	_msg_t += dt
	_note_t += dt
	_story_t += dt
	var want := 1.0 if story != "" else 0.0
	bars = lerpf(bars, want, 1.0 - exp(-4.0 * dt))
	if sim != null and sim.done_count() != _last:
		_last = sim.done_count()
		_bump = 1.0
	_bump = maxf(0.0, _bump - dt * 3.0)
	queue_redraw()

func _u() -> float:
	return minf(size.x / 1920.0, size.y / 1080.0)

func _panel(r: Rect2, c: Color, round := 22.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(round * _u()))
	draw_style_box(s, r)

func _star(at: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at + Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, c)

func _heart(at: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 22:
		var a := TAU * i / 22.0
		pts.append(at + Vector2(pow(sin(a), 3.0) * 1.0, -(0.82 * cos(a) - 0.32 * cos(2.0 * a) - 0.12 * cos(3.0 * a) - 0.06 * cos(4.0 * a))) * r)
	draw_colored_polygon(pts, c)

func _draw() -> void:
	var u := _u()
	if bars > 0.01:
		var h := 130.0 * u * bars
		draw_rect(Rect2(0, 0, size.x, h), Color(0.01, 0.01, 0.04, 0.94))
		draw_rect(Rect2(0, size.y - h, size.x, h), Color(0.01, 0.01, 0.04, 0.94))
		if story != "":
			var fade := smoothstep(0.0, 0.7, _story_t)
			RaceHud.text(self, Vector2(size.x * 0.5, size.y - 50 * u), story, int(42 * u), Color(1.0, 0.95, 0.80, fade), HORIZONTAL_ALIGNMENT_CENTER)
	if sim == null or camera == null or story != "":
		return
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.98, 0.92, smoothstep(0.0, 0.9, flash)))
	if not final.is_empty():
		_draw_final(u)
		return
	_draw_mission(u)
	if sim.flying():
		_draw_route(u)
	else:
		_draw_arrow(u)
	_draw_people(u)
	if _msg_t < _msg_len:
		var a := smoothstep(0.0, 0.35, _msg_t) * smoothstep(_msg_len, _msg_len - 0.6, _msg_t)
		var pop := 1.0 + 0.25 * exp(-_msg_t * 8.0)
		draw_rect(Rect2(0, size.y * 0.27, size.x, 178 * u), Color(0.02, 0.03, 0.10, 0.42 * a))
		RaceHud.text(self, Vector2(size.x * 0.5, size.y * 0.27 + 88 * u), _big, int(80 * u * pop), Color(1.0, 0.94, 0.78, a), HORIZONTAL_ALIGNMENT_CENTER)
		RaceHud.text(self, Vector2(size.x * 0.5, size.y * 0.27 + 146 * u), _small, int(35 * u), Color(0.85, 0.92, 1.0, a), HORIZONTAL_ALIGNMENT_CENTER)
	if _note_t < 3.0:
		RaceHud.text(self, Vector2(size.x * 0.5, ((176 if sim.boss_bar().is_empty() else 240) + (0 if sim.hint().is_empty() else 48)) * u), _note, int(34 * u), Color(_note_c, smoothstep(3.0, 2.4, _note_t)), HORIZONTAL_ALIGNMENT_CENTER)

func _draw_mission(u: float) -> void:
	var w := 640.0 * u
	var r := Rect2(size.x * 0.5 - w * 0.5, 22 * u, w, 100 * u)
	_panel(r, Color(0.03, 0.05, 0.15, 0.62))
	RaceHud.text(self, Vector2(size.x * 0.5, 64 * u), chapter.titles[sim.step], int(36 * u), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	if sim.flying():
		var past := sim.rings.filter(func(q): return q[0] <= sim.dist)
		RaceHud.text(self, Vector2(size.x * 0.5, 104 * u), "Aros: %d de %d" % [past.filter(func(q): return q[2]).size(), sim.rings.size()], int(27 * u), Color("ffd94a"), HORIZONTAL_ALIGNMENT_CENTER)
	elif chapter.dots[sim.step]:
		var n := sim.shown_count()
		var m := sim.goal()
		var step := minf(38.0 * u, (w - 60 * u) / m)
		for i in m:
			var at := Vector2(size.x * 0.5 + (i - (m - 1) * 0.5) * step, 96 * u)
			var on := i < n
			draw_circle(at, 11.0 * u, Color(1, 1, 1, 0.18), true, -1, true)
			if on:
				draw_circle(at, (10.0 + (7.0 * _bump if i == n - 1 else 0.0)) * u, Color("ff7ad8") if sim.in_arena() else Color("ffd94a"), true, -1, true)
	var boss := sim.boss_bar()
	if not boss.is_empty():
		var bar := Rect2(size.x * 0.5 - 260 * u, 136 * u, 520 * u, 16 * u)
		_panel(bar.grow(4 * u), Color(0.02, 0.02, 0.08, 0.7), 12)
		_panel(Rect2(bar.position, Vector2(bar.size.x * clampf(boss[0], 0.0, 1.0), bar.size.y)), Color("ff7ad8") if boss[1] else Color("8a6fa0"), 9)
	var hint := sim.hint()
	if not hint.is_empty():
		RaceHud.text(self, Vector2(size.x * 0.5, (172 if boss.is_empty() else 196) * u), hint[0], int(38 * u), hint[1], HORIZONTAL_ALIGNMENT_CENTER)
	var all := 0
	for h in sim.heroes:
		all += h.stars
	_star(Vector2(size.x - 172 * u, 62 * u), 27 * u, Color("ffd94a"))
	RaceHud.text(self, Vector2(size.x - 132 * u, 78 * u), str(all), int(46 * u), Color.WHITE)
	RaceHud.text(self, Vector2(34 * u, 62 * u), "Capítulo %d" % number, int(25 * u), Color("cfe0ff"))
	RaceHud.text(self, Vector2(34 * u, 96 * u), chapter.name, int(31 * u), Color("fff3cf"))

func _draw_route(u: float) -> void:
	var x0 := size.x * 0.5 - 330 * u
	var y := 150 * u
	draw_line(Vector2(x0, y), Vector2(x0 + 660 * u, y), Color(1, 1, 1, 0.25), 6 * u, true)
	var t := sim.dist / sim.fly_length
	draw_line(Vector2(x0, y), Vector2(x0 + 660 * u * t, y), Color("ffd94a"), 6 * u, true)
	draw_circle(Vector2(x0 + 660 * u * t, y), 13 * u, Color.WHITE, true, -1, true)
	draw_circle(Vector2(x0 + 660 * u, y), 13 * u, Color("8dfff0"), true, -1, true)

## Flecha hacia lo próximo cuando está lejos o fuera de la pantalla.
func _draw_arrow(u: float) -> void:
	var to := sim.target(sim.center)
	if to == Vector3.INF or Vector2(to.x - sim.center.x, to.z - sim.center.z).length() < 9.0:
		return
	var p := camera.unproject_position(to + Vector3(0, 1.6, 0))
	if camera.is_position_behind(to):
		p = Vector2(size.x - p.x, size.y * 2.0)
	var box := Rect2(90 * u, 230 * u, size.x - 180 * u, size.y - 440 * u)
	var bob := sin(_t * 5.0) * 7.0 * u
	var dir := Vector2.DOWN
	if box.has_point(p):
		p.y -= (34 * u) + bob
	else:
		var c := size * 0.5
		dir = (p - c).normalized()
		var k := minf(absf((box.size.x * 0.5) / dir.x) if absf(dir.x) > 0.001 else 1e9, absf((box.size.y * 0.5) / dir.y) if absf(dir.y) > 0.001 else 1e9)
		p = box.get_center() + dir * (k + bob)
	var s := Vector2(-dir.y, dir.x)
	for q in [[1.32, Color(0.02, 0.03, 0.10, 0.8)], [1.0, Color("ffd94a")]]:
		var r: float = 30.0 * u * q[0]
		draw_colored_polygon(PackedVector2Array([p + dir * r, p - dir * r * 0.55 + s * r * 0.85, p - dir * r * 0.2, p - dir * r * 0.55 - s * r * 0.85]), q[1])

func _draw_people(u: float) -> void:
	var n := sim.heroes.size()
	var w := minf(218.0 * u, (size.x - 60 * u) / n)
	for i in n:
		var h: AdventureBase.Hero = sim.heroes[i]
		var x := size.x * 0.5 + (i - n * 0.5) * w
		var r := Rect2(x + 5 * u, size.y - 86 * u, w - 10 * u, 68 * u)
		_panel(r, Color(Color(h.color).darkened(0.55), 0.78), 20)
		draw_circle(r.position + Vector2(33 * u, 34 * u), 22 * u, h.color, true, -1, true)
		RaceHud.text(self, r.position + Vector2(33 * u, 45 * u), h.name.left(1).to_upper(), int(30 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		draw_string(RaceHud.font(), r.position + Vector2(64 * u, 29 * u), h.name, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 70 * u, int(23 * u), Color.WHITE)
		if h.bubble > 0.0:
			draw_string(RaceHud.font(), r.position + Vector2(64 * u, 56 * u), "Volviendo…", HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * u), Color("bff4ff"))
		elif sim.flying():
			_star(r.position + Vector2(76 * u, 48 * u), 11 * u, Color("ffd94a"))
			draw_string(RaceHud.font(), r.position + Vector2(94 * u, 56 * u), str(h.stars), HORIZONTAL_ALIGNMENT_LEFT, -1, int(23 * u), Color.WHITE)
		else:
			for q in AdventureBase.HEARTS:
				_heart(r.position + Vector2((76 + q * 28) * u, 47 * u), 11 * u, Color("ff5a78") if q < h.hearts else Color(1, 1, 1, 0.2))
		# aire, o cuánto le queda al fuego
		var p := camera.unproject_position(h.p + Vector3(0, 2.9, 0))
		if h.bubble <= 0.0 and h.air < AdventureBase.AIR - 0.2 and not sim.flying():
			_ring(p, h.air / AdventureBase.AIR, Color("6fd8ff") if h.air > 5.0 or fmod(_t, 0.4) < 0.25 else Color("ff5a5a"), u)
		elif h.carry == "flame":
			_ring(p, h.carry_t / AdventureSim.FLAME, Color("ffa03a"), u)
		elif n > 1 and not sim.flying():  # quién es quién cuando la cámara se aleja
			draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -12) * u, p + Vector2(14, -12) * u, p + Vector2(0, 10) * u]), Color(0.02, 0.03, 0.10, 0.8))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-10, -10) * u, p + Vector2(10, -10) * u, p + Vector2(0, 5) * u]), h.color)

func _ring(p: Vector2, t: float, c: Color, u: float) -> void:
	draw_circle(p, 20 * u, Color(0.02, 0.03, 0.10, 0.6), true, -1, true)
	draw_arc(p, 14 * u, -PI * 0.5, -PI * 0.5 + TAU * clampf(t, 0.0, 1.0), 28, c, 8 * u, true)

## Un capítulo puede traer "ending" (dos frases) y "tones" (los seis colores): si después no hay
## otro, la aventura termina ahí y se cierra con eso en vez de "continuará…".
func _draw_final(u: float) -> void:
	var c := size.x * 0.5
	var ending: Array = [] if more else chapter.get("ending", [])
	var tones: Array = [] if ending.is_empty() else chapter.tones.call()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.10, 0.35 if ending.is_empty() else 0.24))
	RaceHud.text(self, Vector2(c, 150 * u), chapter.won, int(88 * u), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	if not ending.is_empty():
		RaceHud.text(self, Vector2(c, 212 * u), ending[0], int(38 * u), Color("fff0c8"), HORIZONTAL_ALIGNMENT_CENTER)
		var foot := (350 + final.size() * 78 + 62) * u
		var room := final.size() < 7  # con más gente no queda lugar para otro renglón
		RaceHud.text(self, Vector2(c, foot), ending[1] if room else ending[1] + "   ·   Fin", int(42 * u), Color("fff0c8"), HORIZONTAL_ALIGNMENT_CENTER)
		if room:
			RaceHud.text(self, Vector2(c, foot + 58 * u), "Fin", int(50 * u), Color("ffd98a"), HORIZONTAL_ALIGNMENT_CENTER)
	else:
		RaceHud.text(self, Vector2(c, 212 * u), "%s   ·   %s" % ["Primer cristal recuperado" if number == 1 else "Ya son %d cristales" % number, "A = seguir viaje al capítulo %d" % (number + 1) if more else "continuará…"], int(36 * u), Color("9affe0"), HORIZONTAL_ALIGNMENT_CENTER)
	for i in AdventureChapters.CRYSTALS:
		var at := Vector2(c + (i - 2.5) * 86 * u, 282 * u)
		var pts := PackedVector2Array([at + Vector2(0, -34) * u, at + Vector2(20, -8) * u, at + Vector2(0, 34) * u, at + Vector2(-20, -8) * u])
		draw_colored_polygon(pts, tones[i] if i < tones.size() else (AdventureChapters.all()[i].crystal if i < number else Color(1, 1, 1, 0.16)))
	for i in final.size():
		var f: Dictionary = final[i]
		var y := (350 + i * 78) * u
		_panel(Rect2(c - 520 * u, y, 1040 * u, 68 * u), Color(Color(f.color).darkened(0.5), 0.86), 20)
		draw_circle(Vector2(c - 474 * u, y + 34 * u), 23 * u, f.color, true, -1, true)
		RaceHud.text(self, Vector2(c - 432 * u, y + 47 * u), f.name, int(36 * u), Color.WHITE)
		_star(Vector2(c + 150 * u, y + 34 * u), 18 * u, Color("ffd94a"))
		RaceHud.text(self, Vector2(c + 180 * u, y + 47 * u), str(f.stars), int(34 * u), Color.WHITE)
		RaceHud.text(self, Vector2(c + 500 * u, y + 47 * u), "ayudó %d %s" % [f.helped, "vez" if f.helped == 1 else "veces"], int(30 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_RIGHT)
