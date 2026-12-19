## Cancha del Fútbol: constantes, clasificación de la posición de la pelota y
## puntos de reanudación (funciones estáticas, testeables), más la construcción
## visual y física (build). X = largo (-20..20) y Z = ancho (-13..13).
## "ArcoRojo" es el arco que defiende Rojo (x = -HALF_L); Rojo ataca hacia +X.
class_name FutbolField
extends Node3D

const HALF_L := 20.0
const HALF_W := 13.0
const GOAL_HALF_W := 2.5
const GOAL_H := 2.0
const GOAL_DEPTH := 1.2
const BALL_MARGIN := 0.3  # la pelota tiene que cruzar entera la línea

## {kind: "in"|"goal"|"side"|"end", team (si goal: quién hizo el gol), x_sign}
static func classify(p: Vector3) -> Dictionary:
	var xs := 1 if p.x > 0 else -1
	if absf(p.x) > HALF_L + BALL_MARGIN:
		# p.y >= 0: una pelota hundida bajo el piso (error de física) nunca es gol.
		if absf(p.z) < GOAL_HALF_W and p.y < GOAL_H and p.y >= 0.0 and absf(p.x) < HALF_L + GOAL_DEPTH + BALL_MARGIN:
			return {"kind": "goal", "team": "red" if xs > 0 else "blue", "x_sign": xs}
		return {"kind": "end", "team": "", "x_sign": xs}
	if absf(p.z) > HALF_W + BALL_MARGIN:
		return {"kind": "side", "team": "", "x_sign": xs}
	return {"kind": "in", "team": "", "x_sign": xs}

static func restart_point(kind: String, exit_pos: Vector3) -> Vector3:
	var xs := 1.0 if exit_pos.x > 0 else -1.0
	var zs := 1.0 if exit_pos.z > 0 else -1.0
	match kind:
		"kickoff":
			return Vector3.ZERO
		"throw_in":
			return Vector3(clampf(exit_pos.x, -HALF_L + 0.5, HALF_L - 0.5), 0, zs * (HALF_W - 0.3))
		"corner":
			return Vector3(xs * (HALF_L - 0.5), 0, zs * (HALF_W - 0.5))
		"goal_kick":
			return Vector3(xs * (HALF_L - 2.0), 0, 0)
		"free_kick":
			return Vector3(clampf(exit_pos.x, -HALF_L + 0.5, HALF_L - 0.5), 0, clampf(exit_pos.z, -HALF_W + 0.5, HALF_W - 0.5))
	return Vector3.ZERO

func build() -> void:
	_add_floor()
	_add_lines()
	_add_goal("ArcoRojo", -1)
	_add_goal("ArcoAzul", 1)
	_add_outer_walls()

func _add_floor() -> void:
	var body := StaticBody3D.new()
	body.name = "Piso"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF_L * 2 + 16, 1, HALF_W * 2 + 16)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF_L * 2 + 16, HALF_W * 2 + 16)
	plane.material = _grass_material()
	mesh.mesh = plane
	body.add_child(mesh)
	var phys := PhysicsMaterial.new()
	phys.friction = 0.8
	phys.bounce = 0.3
	body.physics_material_override = phys
	add_child(body)

## Pasto con franjas de corte (cada STRIPE m a lo largo de X), un poco más oscuro
## fuera de las líneas y con algo de ruido. Textura generada por código.
const STRIPE := 4.0
const GRASS_PX_PER_M := 8
const GRASS_A := Color("#3f9a3c")
const GRASS_B := Color("#358a33")
const GRASS_OUT := Color("#2c7430")

static var _grass: StandardMaterial3D
static var _white: StandardMaterial3D

static func _grass_material() -> StandardMaterial3D:
	if _grass != null:
		return _grass
	var w := int((HALF_L * 2 + 16) * GRASS_PX_PER_M)
	var h := int((HALF_W * 2 + 16) * GRASS_PX_PER_M)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for py in h:
		var z := (py + 0.5) / GRASS_PX_PER_M - (HALF_W + 8)
		for px in w:
			var x := (px + 0.5) / GRASS_PX_PER_M - (HALF_L + 8)
			var c := GRASS_A if int(floor((x + HALF_L) / STRIPE)) % 2 == 0 else GRASS_B
			if absf(x) > HALF_L + 1.0 or absf(z) > HALF_W + 1.0:
				c = GRASS_OUT
			img.set_pixel(px, py, c.lightened(rng.randf_range(0.0, 0.05)).darkened(rng.randf_range(0.0, 0.05)))
	img.generate_mipmaps()
	_grass = StandardMaterial3D.new()
	_grass.albedo_texture = ImageTexture.create_from_image(img)
	_grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_grass.roughness = 0.95
	return _grass

static func _line_material() -> StandardMaterial3D:
	if _white == null:
		_white = StandardMaterial3D.new()
		_white.albedo_color = Color(0.95, 0.95, 0.95)
		_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _white

## Líneas: solo mallas (sin colisión).
func _line(pos: Vector3, size: Vector2) -> void:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	p.material = _line_material()
	m.mesh = p
	m.position = pos + Vector3(0, 0.01, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

## Círculo (aro aplanado) de radio r con trazo t.
func _circle(center: Vector3, r: float, t: float) -> void:
	var m := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = r - t / 2.0
	torus.outer_radius = r + t / 2.0
	torus.rings = 64
	torus.ring_segments = 6
	torus.material = _line_material()
	m.mesh = torus
	m.scale = Vector3(1, 0.05, 1)
	m.position = center + Vector3(0, 0.012, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

func _spot(center: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.02
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.material = _line_material()
	m.mesh = cyl
	m.position = center + Vector3(0, 0.012, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

## Banderín del córner (visual, sin colisión).
func _corner_flag(x: float, z: float) -> void:
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.03
	cyl.height = 1.5
	cyl.material = _line_material()
	pole.mesh = cyl
	pole.position = Vector3(x, 0.75, z)
	add_child(pole)
	var flag := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.32, 0.02)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ffd166")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	flag.mesh = box
	flag.position = Vector3(x - signf(x) * 0.24, 1.33, z)
	add_child(flag)

func _add_lines() -> void:
	var t := 0.18
	_line(Vector3(0, 0, -HALF_W), Vector2(HALF_L * 2 + t, t))
	_line(Vector3(0, 0, HALF_W), Vector2(HALF_L * 2 + t, t))
	_line(Vector3(-HALF_L, 0, 0), Vector2(t, HALF_W * 2))
	_line(Vector3(HALF_L, 0, 0), Vector2(t, HALF_W * 2))
	_line(Vector3(0, 0, 0), Vector2(t, HALF_W * 2))
	_circle(Vector3.ZERO, 3.5, t)
	_spot(Vector3.ZERO, 0.2)
	for xs in [-1, 1]:
		# Área grande (5 × 13 m), área chica (2 × 7 m) y punto penal a 4 m.
		_box_lines(xs, 5.0, 6.5, t)
		_box_lines(xs, 2.0, 3.5, t)
		_spot(Vector3(xs * (HALF_L - 4.0), 0, 0), 0.18)
		for zs in [-1, 1]:
			_corner_flag(xs * HALF_L, zs * HALF_W)

## Rectángulo de área desde la línea de fondo: depth hacia adentro, ±half_w en Z.
func _box_lines(xs: int, depth: float, half_w: float, t: float) -> void:
	_line(Vector3(xs * (HALF_L - depth), 0, 0), Vector2(t, half_w * 2 + t))
	_line(Vector3(xs * (HALF_L - depth / 2.0), 0, -half_w), Vector2(depth, t))
	_line(Vector3(xs * (HALF_L - depth / 2.0), 0, half_w), Vector2(depth, t))

## Arco con postes, travesaño y red (fondo y laterales) como colisiones reales.
func _add_goal(node_name: String, xs: int) -> void:
	var goal := StaticBody3D.new()
	goal.name = node_name
	var white := StandardMaterial3D.new()
	white.albedo_color = Color.WHITE
	var net := StandardMaterial3D.new()
	net.albedo_color = Color(1, 1, 1, 0.25)
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var x := xs * HALF_L
	var net_body := StaticBody3D.new()
	net_body.name = "Red" + node_name.trim_prefix("Arco")
	var net_phys := PhysicsMaterial.new()
	# absorbent resta el rebote de esta superficie al de la pelota (0.5): con 0.0 no
	# restaba nada y la pelota rebotaba; con 1.0 el rebote total queda en 0 (verificado).
	net_phys.bounce = 1.0
	net_phys.absorbent = true
	net_phys.friction = 1.0
	net_body.physics_material_override = net_phys
	_box(goal, Vector3(x, GOAL_H / 2, -GOAL_HALF_W), Vector3(0.12, GOAL_H, 0.12), white)
	_box(goal, Vector3(x, GOAL_H / 2, GOAL_HALF_W), Vector3(0.12, GOAL_H, 0.12), white)
	_box(goal, Vector3(x, GOAL_H, 0), Vector3(0.12, 0.12, GOAL_HALF_W * 2), white)
	_box(net_body, Vector3(x + xs * GOAL_DEPTH, GOAL_H / 2, 0), Vector3(0.05, GOAL_H, GOAL_HALF_W * 2), net)
	_box(net_body, Vector3(x + xs * GOAL_DEPTH / 2, GOAL_H / 2, -GOAL_HALF_W), Vector3(GOAL_DEPTH, GOAL_H, 0.05), net)
	_box(net_body, Vector3(x + xs * GOAL_DEPTH / 2, GOAL_H / 2, GOAL_HALF_W), Vector3(GOAL_DEPTH, GOAL_H, 0.05), net)
	_box(net_body, Vector3(x + xs * GOAL_DEPTH / 2, GOAL_H, 0), Vector3(GOAL_DEPTH, 0.05, GOAL_HALF_W * 2), net)
	add_child(goal)
	add_child(net_body)

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = pos
	parent.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mesh.mesh = bm
	mesh.position = pos
	parent.add_child(mesh)

## Paredes invisibles lejos de las líneas: la pelota sale (se detecta con classify)
## pero no se pierde en el infinito.
func _add_outer_walls() -> void:
	var walls := StaticBody3D.new()
	walls.name = "ParedesExteriores"
	var wall_l := HALF_L + 6.0
	var wall_w := HALF_W + 6.0
	for spec in [[Vector3(0, 5, -wall_w), Vector3(wall_l * 2, 10, 0.5)], [Vector3(0, 5, wall_w), Vector3(wall_l * 2, 10, 0.5)],
			[Vector3(-wall_l, 5, 0), Vector3(0.5, 10, wall_w * 2)], [Vector3(wall_l, 5, 0), Vector3(0.5, 10, wall_w * 2)]]:
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = spec[1]
		shape.shape = b
		shape.position = spec[0]
		walls.add_child(shape)
	add_child(walls)
