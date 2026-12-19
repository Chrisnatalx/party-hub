## Estadio del Fútbol, todo visual y por código (sin assets ni colisiones):
## tribunas escalonadas al fondo (-Z) y en las cabeceras (±X), público de
## cajitas (cuerpo + cabeza) con MultiMeshInstance3D y colores al azar con
## semilla fija, carteles publicitarios alrededor de la cancha y torres de luz.
## Del lado de la cámara (+Z) no hay tribuna (taparía la cancha): solo carteles.
## Todo queda fuera de la cancha y de las paredes invisibles (FutbolField).
class_name FutbolStadium
extends Node3D

const SEED := 20261219
const ROWS := 9
const ROW_DEPTH := 1.1
const ROW_RISE := 0.6
const SEAT_GAP := 0.62
const OCCUPANCY := 0.88
## Dónde empieza cada tribuna (borde de la primera fila, hacia afuera).
const FAR_Z := FutbolField.HALF_W + 9.0     # 22: detrás del piso (HALF_W + 8)
const END_X := FutbolField.HALF_L + 9.0     # 29
const FAR_HALF_LEN := END_X + ROWS * ROW_DEPTH
const END_HALF_LEN := FAR_Z - 1.0
const BOARD_H := 0.9
const BOARD_SIDE_Z := FutbolField.HALF_W + 2.6
const BOARD_END_X := FutbolField.HALF_L + 3.2
const SHIRTS := ["#d62828", "#d62828", "#1d4ed8", "#1d4ed8", "#f1f1f1", "#ffd166", "#2a9d8f", "#222222", "#f4a261", "#8338ec"]
const SKINS := ["#f1c27d", "#e0ac69", "#c68642", "#8d5524", "#ffdbac"]
const BOARD_COLORS := ["#ffd166", "#06d6a0", "#ef476f", "#118ab2", "#ffffff", "#f77f00"]
const BOARD_TEXTS := ["PARTY HUB", "¡GOOOL!", "JUGÁ YA", "5 VS 5", "PARTY HUB", "FÚTBOL"]

const CROWD_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float bob = 0.07;
uniform float speed = 4.5;
void vertex() {
	float ph = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	VERTEX.y += max(0.0, sin(TIME * speed * (0.7 + ph * 0.6) + ph * 6.283)) * bob;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
"""

var _rng := RandomNumberGenerator.new()
var _bodies: Array[Transform3D] = []
var _body_colors: Array[Color] = []
var _heads: Array[Color] = []

func build() -> void:
	_rng.seed = SEED
	_add_stands()
	_add_crowd()
	_add_boards()
	_add_lights()

## Gradas: una caja por fila y por tribuna (MultiMesh: un draw call por material).
func _add_stands() -> void:
	var steps: Array[Transform3D] = []
	var colors: Array[Color] = []
	var concrete := Color("#6b7280")
	var seat_a := Color("#2b3a55")
	var seat_b := Color("#33476b")
	for i in ROWS:
		var top := (i + 1) * ROW_RISE
		var c := seat_a if i % 2 == 0 else seat_b
		# Fondo (-Z): a lo largo de X.
		var z := -(FAR_Z + (i + 0.5) * ROW_DEPTH)
		steps.append(_box_xf(Vector3(0, top / 2.0, z), Vector3(FAR_HALF_LEN * 2.0, top, ROW_DEPTH)))
		colors.append(c)
		_row_people(Vector3(-FAR_HALF_LEN + 0.6, top, z), Vector3.RIGHT, FAR_HALF_LEN * 2.0 - 1.2, Vector3.BACK)
		# Cabeceras (±X): a lo largo de Z, desde el fondo hasta cerca de la cámara.
		for xs in [-1.0, 1.0]:
			var x: float = xs * (END_X + (i + 0.5) * ROW_DEPTH)
			var z0 := -FAR_Z
			var z1 := END_HALF_LEN * 0.6
			steps.append(_box_xf(Vector3(x, top / 2.0, (z0 + z1) / 2.0), Vector3(ROW_DEPTH, top, z1 - z0)))
			colors.append(c)
			_row_people(Vector3(x, top, z0 + 0.6), Vector3.BACK, z1 - z0 - 1.2, Vector3(-xs, 0, 0))
	# Pared de atrás de cada tribuna y una visera arriba del fondo.
	var back_h := ROWS * ROW_RISE + 2.5
	var far_back := -(FAR_Z + ROWS * ROW_DEPTH + 0.3)
	steps.append(_box_xf(Vector3(0, back_h / 2.0, far_back), Vector3(FAR_HALF_LEN * 2.0 + 0.6, back_h, 0.6)))
	colors.append(concrete)
	steps.append(_box_xf(Vector3(0, back_h + 0.15, far_back + 2.5), Vector3(FAR_HALF_LEN * 2.0 + 0.6, 0.3, 5.6)))
	colors.append(Color("#dfe3ea"))
	for xs in [-1.0, 1.0]:
		var x: float = xs * (END_X + ROWS * ROW_DEPTH + 0.3)
		var z0 := -FAR_Z - ROWS * ROW_DEPTH
		var z1 := END_HALF_LEN * 0.6
		steps.append(_box_xf(Vector3(x, back_h / 2.0, (z0 + z1) / 2.0), Vector3(0.6, back_h, z1 - z0)))
		colors.append(concrete)
	# Muro bajo delante de cada tribuna.
	steps.append(_box_xf(Vector3(0, 0.6, -FAR_Z + 0.15), Vector3(FAR_HALF_LEN * 2.0, 1.2, 0.3)))
	colors.append(concrete)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	box.material = mat
	_multimesh("Gradas", box, steps, colors)

func _row_people(start: Vector3, along: Vector3, length: float, facing_out: Vector3) -> void:
	var n := int(length / SEAT_GAP)
	var yaw := atan2(facing_out.x, facing_out.z) + PI  # miran hacia la cancha
	for k in n:
		if _rng.randf() > OCCUPANCY:
			continue
		var p := start + along * (k * SEAT_GAP + _rng.randf_range(-0.06, 0.06))
		var basis := Basis(Vector3.UP, yaw + _rng.randf_range(-0.25, 0.25))
		_bodies.append(Transform3D(basis, p + Vector3(0, 0.0, 0)))
		var shirt := Color(SHIRTS[_rng.randi() % SHIRTS.size()])
		_body_colors.append(shirt.darkened(_rng.randf_range(0.0, 0.25)))
		_heads.append(Color(SKINS[_rng.randi() % SKINS.size()]))

## Público: cuerpos y cabezas en dos MultiMesh con el mismo orden (así rebotan juntos).
func _add_crowd() -> void:
	var mat := _crowd_material()
	var body := BoxMesh.new()
	body.size = Vector3(0.44, 0.62, 0.3)
	body.material = mat
	var head := BoxMesh.new()
	head.size = Vector3(0.24, 0.24, 0.24)
	head.material = mat
	var body_xf: Array[Transform3D] = []
	var head_xf: Array[Transform3D] = []
	for t in _bodies:
		body_xf.append(t.translated_local(Vector3(0, 0.31, 0)))
		head_xf.append(t.translated_local(Vector3(0, 0.76, 0)))
	# Sin sombras: miles de cajitas chicas multiplicarían el costo de las sombras.
	_multimesh("Publico", body, body_xf, _body_colors).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_multimesh("Cabezas", head, head_xf, _heads).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Carteles publicitarios bajos alrededor de la cancha (fuera de la línea), de colores
## alternados, con textos en Label3D (uno por tramo, del lado de la cancha).
func _add_boards() -> void:
	var xfs: Array[Transform3D] = []
	var colors: Array[Color] = []
	var seg := 6.0
	var idx := 0
	for zs in [-1.0, 1.0]:
		var n := int((BOARD_END_X * 2.0) / seg)
		for k in n:
			var x := -BOARD_END_X + seg * (k + 0.5)
			xfs.append(_box_xf(Vector3(x, BOARD_H / 2.0, zs * BOARD_SIDE_Z), Vector3(seg - 0.1, BOARD_H, 0.2)))
			colors.append(Color(BOARD_COLORS[idx % BOARD_COLORS.size()]))
			# Texto en la cara +Z: la que ve la cámara en los dos costados.
			_board_text(Vector3(x, BOARD_H / 2.0, zs * BOARD_SIDE_Z + 0.11), 0.0, BOARD_TEXTS[idx % BOARD_TEXTS.size()], idx)
			idx += 1
	for xs in [-1.0, 1.0]:
		for zc in [-9.0, -3.0, 3.0, 9.0]:
			xfs.append(_box_xf(Vector3(xs * BOARD_END_X, BOARD_H / 2.0, zc), Vector3(0.2, BOARD_H, seg - 0.1)))
			colors.append(Color(BOARD_COLORS[idx % BOARD_COLORS.size()]))
			_board_text(Vector3(xs * (BOARD_END_X - 0.11), BOARD_H / 2.0, zc), -xs * PI / 2.0, BOARD_TEXTS[idx % BOARD_TEXTS.size()], idx)
			idx += 1
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.4
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.12, 0.12)
	box.material = mat
	_multimesh("Carteles", box, xfs, colors)

func _board_text(pos: Vector3, yaw: float, text: String, idx: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.008
	l.outline_size = 0
	var bg := Color(BOARD_COLORS[idx % BOARD_COLORS.size()])
	l.modulate = Color("#111111") if bg.get_luminance() > 0.55 else Color.WHITE
	l.double_sided = false
	l.shaded = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.position = pos
	l.rotation.y = yaw
	add_child(l)

## Torres de luz en las cuatro esquinas, detrás de las tribunas.
func _add_lights() -> void:
	var xfs: Array[Transform3D] = []
	var colors: Array[Color] = []
	var h := 16.0
	for xs in [-1.0, 1.0]:
		for zs in [-1.0, 1.0]:
			var z: float = -(FAR_Z + ROWS * ROW_DEPTH + 1.5) if zs < 0.0 else END_HALF_LEN * 0.6 + 1.5
			var p := Vector3(xs * (END_X + ROWS * ROW_DEPTH + 1.5), 0, z)
			xfs.append(_box_xf(p + Vector3(0, h / 2.0, 0), Vector3(0.5, h, 0.5)))
			colors.append(Color("#9aa3ad"))
			var lamp := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(3.2, 1.6, 0.4)
			lb.material = _lamp_material()
			lamp.mesh = lb
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var at := p + Vector3(0, h + 0.6, 0)
			lamp.transform = Transform3D(Basis.IDENTITY, at).looking_at(Vector3.ZERO, Vector3.UP)
			add_child(lamp)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	_multimesh("Torres", box, xfs, colors)

static var _crowd_mat: ShaderMaterial
static func _crowd_material() -> ShaderMaterial:
	if _crowd_mat == null:
		var shader := Shader.new()
		shader.code = CROWD_SHADER
		_crowd_mat = ShaderMaterial.new()
		_crowd_mat.shader = shader
	return _crowd_mat

static var _lamp_mat: StandardMaterial3D
static func _lamp_material() -> StandardMaterial3D:
	if _lamp_mat == null:
		_lamp_mat = StandardMaterial3D.new()
		_lamp_mat.albedo_color = Color("#fffbe6")
		_lamp_mat.emission_enabled = true
		_lamp_mat.emission = Color("#fff4c2")
		_lamp_mat.emission_energy_multiplier = 2.5
	return _lamp_mat

static func _box_xf(center: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), center)

func _multimesh(node_name: String, mesh: Mesh, xfs: Array[Transform3D], colors: Array[Color]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	add_child(mmi)
	return mmi
