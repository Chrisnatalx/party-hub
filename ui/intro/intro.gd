## Presentación al abrir: la animación de la web de Pantomik (cubo, anillos y estrella) que
## termina con la estrella en la punta del Obelisco, "PARTY HUB" y "by pantomik".
## Tapa al lobby, que ya está funcionando atrás. Se saltea con una tecla o un clic.
## Los trazos y colores son los de pantomik.com.
class_name Intro
extends Control

signal done

const LENGTH := 6.2
const FADE := 0.5
const PURPLE := Color("40143d")
const GROUND := Color("1d081b")
const CYAN := Color("60d9f5")
const CORAL := Color("ff785b")
const IVORY := Color("f8f1e9")
const RING_A := "60 52 153 14 263 -8 352 1 427 9 389 37 285 76 347 48 365 24 304 24 213 22 120 33 60 52"
const RING_B := "104 68 47 93 27 113 75 116 154 121 276 105 331 91 254 122 138 146 49 142 -37 138 -3 106 104 68"
const STAR := "116 74 174 70 184 71 192 59 198 70 202 70 268 73 212 77 201 75 191 89 187 77 177 77 116 74"
const HEART := Vector2(192, 74)  # centro de la estrella dentro del logo
const TIP := Vector2(960, 176)  # punta del Obelisco, en 1920x1080
const BASE := Vector2(960, 706)
## Chispas de la explosión: hacia dónde (en fracción de pantalla), tamaño y color.
const SHARDS := [[0.42, -0.30, 14, CYAN], [-0.40, 0.26, 18, CORAL], [0.30, 0.38, 10, CYAN], [-0.34, -0.36, 8, IVORY], [0.52, 0.06, 8, CORAL], [-0.54, -0.04, 12, CYAN],
	[0.08, -0.46, 10, CORAL], [-0.10, 0.46, 14, CYAN], [0.22, -0.14, 6, IVORY], [-0.20, 0.12, 7, CORAL], [0.38, 0.22, 6, CYAN], [-0.28, -0.18, 6, CYAN]]

var t := 0.0
var _city: Texture2D = load("res://ui/intro/ciudad.jpg")
var _glow := [load("res://ui/intro/brillo_a.png"), load("res://ui/intro/brillo_b.png")]
var _font: Font = load("res://ui/intro/raleway-700.woff2")
var _ring_a := _curve(RING_A)
var _ring_b := _curve(RING_B)
var _star := _curve(STAR)
var _over := false
var _msaa := Viewport.MSAA_DISABLED
var _o := Vector2.ZERO  # esquina del cuadro 1920x1080 en la pantalla
var _u := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100  # las tarjetas del lobby usan z_index propio
	mouse_filter = Control.MOUSE_FILTER_STOP
	_msaa = get_viewport().msaa_2d
	get_viewport().msaa_2d = Viewport.MSAA_4X

func _exit_tree() -> void:
	get_viewport().msaa_2d = _msaa

func _process(dt: float) -> void:
	advance(minf(dt, 0.05))  # un tirón al cargar no se come la animación

func advance(dt: float) -> void:
	if _over:
		return
	t += dt
	modulate.a = 1.0 - clampf((t - LENGTH + FADE) / FADE, 0.0, 1.0)
	queue_redraw()
	if t >= LENGTH:
		_over = true
		done.emit()
		queue_free()

func skip() -> void:
	t = maxf(t, LENGTH - FADE * 0.6)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_F11, KEY_ALT] or event.alt_pressed:
			return  # pantalla completa anda igual
	elif not (event is InputEventMouseButton and event.pressed):
		return
	skip()
	get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- dibujo

static func _curve(path: String) -> PackedVector2Array:
	var v := path.split_floats(" ")
	var out := PackedVector2Array()
	for s in range(0, v.size() - 2, 6):
		var p := []
		for i in 4:
			p.append(Vector2(v[s + i * 2], v[s + i * 2 + 1]))
		for i in 24:
			out.append(p[0].bezier_interpolate(p[1], p[2], p[3], i / 24.0))
	return out

## Avance de 0 a 1 entre dos momentos: sin suavizar, frenando al final y suave en las dos puntas.
func _lin(from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)

func _out(from: float, to: float) -> float:
	return 1.0 - pow(1.0 - _lin(from, to), 3.0)

func _soft(from: float, to: float) -> float:
	return smoothstep(0.0, 1.0, _lin(from, to))

func _place(at: Vector2, scl := Vector2.ONE, rot := 0.0) -> void:
	draw_set_transform(_o + at * _u, rot, scl * _u)

func _draw() -> void:
	_u = minf(size.x / 1920.0, size.y / 1080.0)
	_o = (size - Vector2(1920, 1080) * _u) * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), PURPLE)
	var scene := _soft(2.55, 3.2)
	if scene > 0.0:
		_scenery(scene)
	var fly := _soft(2.75, 3.75)
	var center := Vector2(960, 500)
	# primero sube un poco hacia el costado y después cae sobre la punta
	var at := center.bezier_interpolate(Vector2(1330, 420), Vector2(1190, 60), TIP, fly)
	var pulse := 1.0 + 0.05 * sin(_lin(2.3, 2.75) * PI)
	var zoom := lerpf(2.3, 0.86, fly) * pulse
	var landed := _lin(3.7, 4.2)
	var glow := 1.0 - 0.55 * fly + 0.9 * sin(landed * PI)
	_ring(_ring_a, 0, at, zoom, _out(1.35, 1.95), 1.0, glow)
	if scene > 0.0:
		_obelisk(_out(2.95, 3.8))
	_ring(_ring_b, 1, at, zoom, _out(1.45, 2.05), -1.0, glow)
	_draw_star(at, zoom, landed)
	_cube()
	_burst()
	_title()
	draw_set_transform(Vector2.ZERO)

func _scenery(a: float) -> void:
	var k := maxf(_u, size.x / 2560.0)
	var top := _o.y - 192.0 * _u
	draw_rect(Rect2(Vector2(0, top + 1000.0 * k), Vector2(size.x, size.y)), Color(GROUND, a))
	draw_texture_rect(_city, Rect2(size.x * 0.5 - 1280.0 * k, top, 2560.0 * k, 1080.0 * k), false, Color(1, 1, 1, a))
	# el suelo se oscurece hacia abajo, para que se lea el título
	var y := _o.y + 640.0 * _u
	var z := _o.y + 800.0 * _u
	var c := Color(GROUND, a)
	draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x, y), Vector2(size.x, z), Vector2(0, z)]), PackedColorArray([Color(c, 0), Color(c, 0), c, c]))
	draw_rect(Rect2(0, z, size.x, size.y - z), c)
	var rise := (1.0 - _out(2.7, 3.7)) * 170.0  # sale el sol
	_place(TIP + Vector2(0, 26 + rise))
	draw_circle(Vector2.ZERO, 172, Color(CORAL, a))
	draw_circle(Vector2.ZERO, 134, Color(Color("ffb08f"), a))
	draw_circle(Vector2.ZERO, 84, Color(Color("ffd9bf"), a))

func _obelisk(up: float) -> void:
	if up <= 0.0:
		return
	_place(BASE, Vector2(1.0, up * 0.95))
	var face := PackedVector2Array([Vector2(-31, 0), Vector2(-17, -514), Vector2(0, -558), Vector2(7, -514), Vector2(12, 0)])
	var side := PackedVector2Array([Vector2(12, 0), Vector2(7, -514), Vector2(0, -558), Vector2(17, -514), Vector2(31, 0)])
	draw_colored_polygon(face, Color("f6ddd2"))
	draw_colored_polygon(side, Color("c98d95"))
	draw_rect(Rect2(-8, -498, 6, 9), Color("57224f"))
	draw_rect(Rect2(-44, 0, 88, 12), Color("c98d95"))
	draw_rect(Rect2(-60, 12, 120, 9), Color("a86a80"))

func _ring(shape: PackedVector2Array, i: int, at: Vector2, zoom: float, come: float, side: float, glow: float) -> void:
	if come <= 0.0:
		return
	var m := Transform2D(0.0, Vector2.ONE * zoom * _u, -0.35 * side * (1.0 - come), _o + at * _u) * Transform2D(0.0, -HEART + Vector2(620.0 * side * (1.0 - come), 0))
	draw_set_transform_matrix(m)
	draw_texture(_glow[i], Vector2(-70, -75), Color(CYAN, clampf(0.75 * glow, 0, 1) * come))
	draw_colored_polygon(shape, Color(CYAN, come))

func _draw_star(at: Vector2, zoom: float, landed: float) -> void:
	var pop := _lin(1.55, 1.95)
	if pop <= 0.0:
		return
	var s := 1.5 * _out(1.55, 1.8) - 0.5 * _soft(1.8, 2.05) + 0.55 * sin(landed * PI) + 0.5 * _soft(3.3, 3.75)
	var spin := -PI * 0.5 * (1.0 - _out(1.55, 1.9)) + TAU * _soft(2.75, 3.75)  # da una vuelta en el vuelo
	draw_set_transform_matrix(Transform2D(spin, Vector2.ONE * zoom * s * _u, 0.0, _o + at * _u) * Transform2D(0.0, -HEART))
	var edge := _soft(3.1, 3.6)  # contorno: la estrella marfil se perdería sobre el sol
	if edge > 0.0:
		draw_polyline(_star + PackedVector2Array([_star[0], _star[1]]), Color(PURPLE, edge), 6.0)
	draw_colored_polygon(_star, IVORY.lerp(Color.WHITE, edge))
	if landed > 0.0 and landed < 1.0:  # destello al llegar
		_place(at)
		draw_arc(Vector2.ZERO, 20 + 210 * landed, 0, TAU, 72, Color(IVORY, 1.0 - landed), 7.0 * (1.0 - landed) + 1.0)

func _cube() -> void:
	var s := _out(0.0, 0.3) * (1.0 - _soft(1.1, 1.45))
	if s <= 0.0:
		return
	_place(Vector2(960, 500))
	var turn := Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.UP, TAU * smoothstep(-0.2, 1.7, t) * 1.2)
	var p := []
	for i in 8:
		var q: Vector3 = turn * (Vector3(i & 1, (i >> 1) & 1, i >> 2) * 2.0 - Vector3.ONE) * 82.0
		p.append(Vector2(q.x, q.y) * (1300.0 / (1300.0 - q.z)) * s)
	for f in [[0, 1, 3, 2, CORAL], [4, 5, 7, 6, CYAN], [0, 2, 6, 4, CORAL], [1, 3, 7, 5, CYAN], [0, 1, 5, 4, CORAL], [2, 3, 7, 6, CYAN]]:
		var quad := PackedVector2Array([p[f[0]], p[f[1]], p[f[2]], p[f[3]], p[f[0]]])
		for w in [[16.0, 0.07], [9.0, 0.14], [3.5, 1.0]]:
			draw_polyline(quad, Color(f[4], w[1]), w[0] * s)

func _burst() -> void:
	for i in 2:
		var k := _out(2.5 + i * 0.09, 3.35 + i * 0.09)
		if k > 0.0 and k < 1.0:
			_place(Vector2(960, 500))
			draw_arc(Vector2.ZERO, 40 + 1050 * k, 0, TAU, 128, Color([CYAN, CORAL][i], (1.0 - k) * 0.85), 10 + 90 * k)
	var k := _out(2.5, 3.4)
	if k > 0.0 and k < 1.0:
		for q in SHARDS:
			_place(Vector2(960 + q[0] * 1920 * k, 500 + q[1] * 1080 * k))
			draw_circle(Vector2.ZERO, q[2] * (1.0 - 0.7 * k), Color(q[3], 1.0 - k * k))

func _title() -> void:
	const TEXT := "PARTY HUB"
	const PX := 148
	const GAP := 10.0
	var wide := _font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x + GAP * (TEXT.length() - 1)
	var x := 960.0 - wide * 0.5
	for i in TEXT.length():  # letra por letra
		var k := _out(3.75 + i * 0.045, 4.2 + i * 0.045)
		if k > 0.0:
			_place(Vector2(x, 892 + 50 * (1.0 - k)))
			draw_string(_font, Vector2.ZERO, TEXT[i], HORIZONTAL_ALIGNMENT_LEFT, -1, PX, Color(IVORY, k))
		x += _font.get_string_size(TEXT[i], HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x + GAP
	var b := _out(4.35, 4.85)
	if b > 0.0:
		_place(Vector2(960, 980 + 16 * (1.0 - b)))
		var w := _font.get_string_size("by pantomik", HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
		draw_string(_font, Vector2(-w * 0.5, 0), "by pantomik", HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color(CYAN, b))
