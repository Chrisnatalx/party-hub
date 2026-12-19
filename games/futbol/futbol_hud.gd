## HUD, indicadores y entorno (cielo, luces y estadio) del Fútbol, fuera de
## futbol.gd para que no crezca.
## - HUD: marcador y reloj arriba al centro sobre un panel oscuro, y un mensaje
##   grande centrado que se borra solo.
## - Cámara: FutbolCamera (futbol_camera.gd), encuadre puro y suavizado.
## - Indicadores (solo humanos): chevron del color del jugador con un rebote
##   (siempre de frente a la cámara), aro blanco extra en el que tiene la
##   pelota, y en 2D (FutbolOverlay) nombres que no se pisan y marcas de borde.
## Del muñeco solo usa la interfaz pública de FootballerModel: head_height(),
## show_name(), ring_color().
## Cámara, indicadores y overlay se actualizan en _process (cada frame
## dibujado); la física sigue en futbol.gd.
class_name FutbolHud
extends CanvasLayer

const CHEVRON_ABOVE_HEAD := 0.3  # la punta, por encima de la coronilla
const CHEVRON_BOB := 0.12
const CHEVRON_W := 0.55
const CHEVRON_H := 0.7
const RING_OWNER := Color(1, 1, 1)

var camera: FutbolCamera
var overlay: FutbolOverlay
var score_panel := PanelContainer.new()
var _red := Label.new()
var _score := Label.new()
var _blue := Label.new()
var _clock := Label.new()
var _message := Label.new()
var _message_left := 0.0
var _marks: Node3D               # chevrons y aro del poseedor (en el mundo)
var _owner_ring: MeshInstance3D
var _ball: Node3D
var _humans: Array = []          # [{f, chevron, mat, phase}]
var _t := 0.0

## parent: el juego (Node3D) donde van la cámara y los indicadores.
func build(parent: Node3D) -> void:
	camera = FutbolCamera.new()
	camera.name = "Camara"
	parent.add_child(camera)
	camera.current = true
	camera.transform = FutbolCamera.target(Vector3.ZERO, [])
	_marks = Node3D.new()
	_marks.name = "Indicadores"
	parent.add_child(_marks)
	_owner_ring = MeshInstance3D.new()
	_owner_ring.name = "AroPoseedor"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 0.98
	torus.rings = 40
	torus.ring_segments = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = RING_OWNER
	torus.material = mat
	_owner_ring.mesh = torus
	_owner_ring.scale = Vector3(1, 0.25, 1)
	_owner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_owner_ring.visible = false
	_marks.add_child(_owner_ring)

	overlay = FutbolOverlay.new()
	overlay.name = "Nombres"
	overlay.camera = camera
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_score()
	overlay.obstacles = [score_panel]
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_message.offset_left = 200
	_message.offset_right = -200
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # nombres largos no se salen
	_message.add_theme_font_size_override("font_size", 120)
	_message.add_theme_constant_override("outline_size", 18)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)

## Marcador: [ROJO] 1 – 0 [AZUL] y el reloj debajo, sobre un panel oscuro.
func _build_score() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.1, 0.78)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	score_panel.add_theme_stylebox_override("panel", sb)
	score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(score_panel)
	score_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	score_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	score_panel.offset_top = 14
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	score_panel.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for pair in [[_red, "ROJO", Color("#ff5a5a")], [_score, "0 – 0", Color.WHITE], [_blue, "AZUL", Color("#6f9bff")]]:
		var l: Label = pair[0]
		l.text = pair[1]
		_style_label(l, 52, pair[2])
		row.add_child(l)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_clock, 40, Color("#ffd166"))
	col.add_child(_clock)

static func _style_label(l: Label, size: int, c: Color) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)

## Cielo, luz ambiente, sol con sombras y el estadio alrededor de la cancha.
static func build_world(parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2f6fc4")
	sky_mat.sky_horizon_color = Color("#b9d4ef")
	sky_mat.ground_horizon_color = Color("#9fb3c4")
	sky_mat.ground_bottom_color = Color("#3a4450")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var world_env := WorldEnvironment.new()
	world_env.name = "Entorno"
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	parent.add_child(sun)
	var stadium := FutbolStadium.new()
	stadium.name = "Estadio"
	parent.add_child(stadium)
	stadium.build()

## Los futbolistas y la pelota que siguen la cámara y los indicadores.
## Los nombres los dibuja el overlay en 2D (sin pisarse): se apaga el del muñeco.
func track(ball: Node3D, players: Array) -> void:
	_ball = ball
	var humans := []
	var chevron_mesh := _chevron_mesh()
	for f in players:
		if f.ring == "":
			continue
		humans.append(f)
		f.model.show_name(false)
		var mi := MeshInstance3D.new()
		mi.name = "Chevron%d" % f.slot
		mi.mesh = chevron_mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(f.ring)
		mi.set_surface_override_material(1, mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_marks.add_child(mi)
		_humans.append({"f": f, "chevron": mi, "mat": mat, "phase": float(f.slot) * 0.9})
	camera.track(ball, humans)
	overlay.ball = ball
	overlay.humans = humans

func chevron_count() -> int:
	return _humans.size()

## Chevron (flecha hacia abajo) plano, de frente a la cámara (billboard): un
## contorno negro (superficie 0) y el relleno del color del humano
## (superficie 1, material por humano). Origen en la punta.
static var _chevron: ArrayMesh
static func _chevron_mesh() -> Mesh:
	if _chevron != null:
		return _chevron
	_chevron = ArrayMesh.new()
	var w := CHEVRON_W
	var h := CHEVRON_H
	var shape := [Vector3(0, 0, 0), Vector3(-w, h, 0), Vector3(0, h * 0.55, 0), Vector3(w, h, 0)]
	var center := Vector3(0, h * 0.5, 0)
	for surface in 2:
		var grow := 1.28 if surface == 0 else 1.0
		var z := -0.02 if surface == 0 else 0.0
		var v: Array = shape.map(func(p): return center + (p - center) * grow + Vector3(0, 0, z))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		for tri in [[v[0], v[2], v[1]], [v[0], v[3], v[2]]]:
			for p in tri:
				st.add_vertex(p)
		if surface == 0:
			var outline := StandardMaterial3D.new()
			outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			outline.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			outline.cull_mode = BaseMaterial3D.CULL_DISABLED
			outline.albedo_color = Color(0.05, 0.05, 0.05)
			st.set_material(outline)
		st.commit(_chevron)
	return _chevron

func set_score(red: int, blue: int, clock: String) -> void:
	var t := "%d – %d" % [red, blue]
	if _score.text != t:
		_score.text = t
	if _clock.text != clock:
		_clock.text = clock

## seconds <= 0: queda hasta el próximo mensaje.
func show_message(text: String, seconds := 1.5) -> void:
	_message.text = text
	_message_left = seconds if seconds > 0.0 else INF

func message() -> String:
	return _message.text

## Lo llama futbol.gd en cada frame de física: el reloj del mensaje va con el
## juego. ball_x no se usa (la cámara sigue a la pelota de track()); queda por
## compatibilidad.
func update(delta: float, _ball_x: float) -> void:
	if _message_left != INF:
		_message_left -= delta
		if _message_left <= 0.0:
			_message.text = ""
			_message_left = INF

## Chevrons y aro del poseedor, cada frame dibujado.
func _process(delta: float) -> void:
	_t += delta
	for h in _humans:
		var f: Node3D = h.f
		var mi: MeshInstance3D = h.chevron
		var p: Vector3 = f.global_position
		var y: float = f.model.head_height() + CHEVRON_ABOVE_HEAD
		mi.position = Vector3(p.x, y + absf(sin(_t * 3.2 + h.phase)) * CHEVRON_BOB, p.z)
		var c: Color = f.model.ring_color()
		if h.mat.albedo_color != c:
			h.mat.albedo_color = c
	var owner = _ball.get("owner_player") if is_instance_valid(_ball) else null
	_owner_ring.visible = is_instance_valid(owner)
	if _owner_ring.visible:
		_owner_ring.position = Vector3(owner.global_position.x, 0.05, owner.global_position.z)
