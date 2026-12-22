## Tarjeta con foto y nombre: la usan el inicio (juegos) y la votación de pistas.
class_name PhotoCard
extends Control

var title := ""
var badge := ""  # tecla o número arriba a la izquierda
var accent := Color("ffd04a")
var selected := false
var dimmed := false
var _photo := TextureRect.new()
var _mat := ShaderMaterial.new()
var _front := Control.new()
var _k := 0.0  # 0 = normal, 1 = elegida
var _dim := 0.0

func _init(p_title := "", photo: Texture2D = null, p_badge := "") -> void:
	title = p_title
	badge = p_badge
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat.shader = load("res://ui/rounded.gdshader")
	_photo.texture = photo if photo != null else _plain()
	_photo.material = _mat
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_SCALE
	_photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo)
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)

static func _plain() -> Texture2D:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color("3a4a8c"), Color("1a2148")])
	g.fill_to = Vector2(0, 1)
	return g

func _process(dt: float) -> void:
	_k = lerpf(_k, 1.0 if selected else 0.0, 1.0 - exp(-12.0 * dt))
	_dim = lerpf(_dim, 1.0 if dimmed else 0.0, 1.0 - exp(-8.0 * dt))
	pivot_offset = size * 0.5
	scale = Vector2.ONE * (1.0 + 0.07 * _k)
	z_index = 1 if selected else 0
	_mat.set_shader_parameter("size", size)
	_mat.set_shader_parameter("dim", maxf(_dim, 0.25 * (1.0 - _k)))
	queue_redraw()
	_front.queue_redraw()

func _draw() -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.03, 0.09, 0.8)
	s.set_corner_radius_all(24)
	s.shadow_color = Color(accent, 0.55 * _k) if _k > 0.05 else Color(0, 0, 0, 0.4)
	s.shadow_size = int(8 + 18 * _k)
	draw_style_box(s, Rect2(Vector2.ZERO, size))

func _draw_front() -> void:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_border_width_all(int(2 + 4 * _k))
	s.border_color = Color(1, 1, 1, 0.28).lerp(accent, _k)
	s.set_corner_radius_all(24)
	_front.draw_style_box(s, Rect2(Vector2.ZERO, size))
	var px := int(clampf(size.x * 0.085, 18, 40))
	RaceHud.text(_front, Vector2(size.x * 0.5, size.y - px * 0.75), title, px, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if badge != "":
		var b := StyleBoxFlat.new()
		b.bg_color = Color(0.05, 0.07, 0.18, 0.85).lerp(accent, _k)
		b.set_corner_radius_all(12)
		_front.draw_style_box(b, Rect2(14, 14, 44, 44))
		_front.draw_string(RaceHud.font(), Vector2(14, 48), badge, HORIZONTAL_ALIGNMENT_CENTER, 44, 30, Color.WHITE.lerp(Color("1a1433"), _k))
