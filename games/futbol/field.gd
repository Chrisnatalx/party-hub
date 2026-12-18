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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2f7d32")
	plane.material = mat
	mesh.mesh = plane
	body.add_child(mesh)
	var phys := PhysicsMaterial.new()
	phys.friction = 0.8
	phys.bounce = 0.3
	body.physics_material_override = phys
	add_child(body)

func _line(pos: Vector3, size: Vector2) -> void:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material = mat
	m.mesh = p
	m.position = pos + Vector3(0, 0.01, 0)
	add_child(m)

func _add_lines() -> void:
	var t := 0.18
	_line(Vector3(0, 0, -HALF_W), Vector2(HALF_L * 2, t))
	_line(Vector3(0, 0, HALF_W), Vector2(HALF_L * 2, t))
	_line(Vector3(-HALF_L, 0, 0), Vector2(t, HALF_W * 2))
	_line(Vector3(HALF_L, 0, 0), Vector2(t, HALF_W * 2))
	_line(Vector3(0, 0, 0), Vector2(t, HALF_W * 2))
	for xs in [-1, 1]:
		_line(Vector3(xs * (HALF_L - 3.0), 0, 0), Vector2(t, 9.0))
		_line(Vector3(xs * (HALF_L - 1.5), 0, -4.5), Vector2(3.0, t))
		_line(Vector3(xs * (HALF_L - 1.5), 0, 4.5), Vector2(3.0, t))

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
