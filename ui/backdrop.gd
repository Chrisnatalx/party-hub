## Fondo a pantalla completa: una foto que se mueve despacio y se funde con la siguiente.
class_name Backdrop
extends ColorRect

var _mat := ShaderMaterial.new()
var _now: Texture2D
var _mix := 1.0

func _init(soft := 0.0) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat.shader = load("res://ui/backdrop.gdshader")
	_mat.set_shader_parameter("soft", soft)
	material = _mat

func show_photo(t: Texture2D) -> void:
	if t == null or t == _now:
		return
	_mat.set_shader_parameter("photo_a", _now if _now != null else t)
	_mat.set_shader_parameter("photo_b", t)
	_mix = 0.0 if _now != null else 1.0
	_now = t

func _process(dt: float) -> void:
	_mix = minf(1.0, _mix + dt * 1.8)
	_mat.set_shader_parameter("mix_ab", smoothstep(0.0, 1.0, _mix))
	_mat.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
