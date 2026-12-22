## Una pantalla de la división: su viewport, su cámara de persecución, su lente y su HUD.
class_name RaceView
extends SubViewportContainer

const FOV := 66.0

var viewport := SubViewport.new()
var camera := Camera3D.new()
var hud := RaceHud.new()
var _lens := ShaderMaterial.new()
var _yaw := 0.0
var _eye_y := 0.0
var _rush := 0.0
var _shake := 0.0
var _t := 0.0
var _ready_cam := false

func _init() -> void:
	stretch = true
	viewport.positional_shadow_atlas_size = 0  # los faroles no hacen sombra
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.audio_listener_enable_3d = false
	add_child(viewport)
	camera.fov = FOV
	camera.near = 0.15
	camera.far = 800.0
	viewport.add_child(camera)
	var back := CanvasLayer.new()
	viewport.add_child(back)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lens.shader = load("res://games/carreras/shaders/lens.gdshader")
	_lens.set_shader_parameter("noise_tex", RaceLook.noise())
	rect.material = _lens
	back.add_child(rect)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(hud)

## Ajusta la lente al clima de la pista.
func set_frost(amount: float) -> void:
	_lens.set_shader_parameter("frost_amount", amount)

## Persigue al kart: más atrás y más abierta con velocidad, se inclina en la curva y tiembla al chocar.
func follow(k: KartSim, p: Vector3, heading: float, dt: float) -> void:
	_t += dt
	var speed := k.speed()
	var want := heading - k.drift * 0.22
	_yaw = lerp_angle(_yaw, want, 1.0 - exp(-6.5 * dt)) if _ready_cam else want
	_eye_y = lerpf(_eye_y, p.y, 1.0 - exp(-9.0 * dt)) if _ready_cam else p.y
	_ready_cam = true
	_rush = lerpf(_rush, 1.0 if k.boost > 0.0 else 0.0, 1.0 - exp(-7.0 * dt))
	_shake = maxf(_shake - dt * 2.5, k.hit * 0.6)
	var f := Vector3(cos(_yaw), 0, sin(_yaw))
	var side := Vector3(-f.z, 0, f.x)
	var run := clampf(speed / KartSim.MAX_SPEED, 0.0, 1.3)
	var eye := Vector3(p.x, _eye_y, p.z) - f * (4.6 + run * 0.7 + _rush * 0.5) + Vector3.UP * 2.25
	eye += (side * sin(_t * 47.0) + Vector3.UP * sin(_t * 39.0)) * _shake * 0.12
	camera.position = eye
	camera.look_at(p + f * 5.5 + Vector3.UP * (0.95 + k.track.dir(k.s + 8.0).y * 5.0), Vector3.UP + side * k.steer * 0.035 * run)
	camera.fov = FOV + run * 6.0 + _rush * 11.0
	_lens.set_shader_parameter("rush", _rush)
