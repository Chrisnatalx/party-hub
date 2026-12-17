## Pelota del Fútbol: RigidBody3D con CCD (no atraviesa postes ni red con
## tiros fuertes) y posesión "pegajosa": mientras un futbolista la lleva, queda
## congelada (kinematic) y se ubica CARRY_DIST adelante suyo en cada frame.
## Guarda el último que la tocó (equipo y slot) para decidir saques.
## Capas: la pelota choca con el mundo y con los futbolistas; los futbolistas
## no la ven (no se traban con ella). Tomarla es por distancia (futbol.gd).
class_name FutbolBall
extends RigidBody3D

const RADIUS := 0.3
const CARRY_DIST := 0.7
const TOUCH_COOLDOWN := 0.3
const MAX_TAKE_SPEED := 12.0

## Capas de física compartidas por el Fútbol (bits de collision_layer).
const LAYER_WORLD := 1
const LAYER_PLAYERS := 2
const LAYER_BALL := 4

var owner_player: Node3D = null  # Footballer que la lleva (o null)
var last_touch_team := ""        # "red" | "blue" | ""
var last_touch_slot := -1
var cooldown := 0.0              # tras patear, nadie la toma

func setup() -> void:
	name = "Pelota"
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	shape.shape = sphere
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = RADIUS
	sphere_mesh.height = RADIUS * 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.4
	sphere_mesh.material = mat
	mesh.mesh = sphere_mesh
	add_child(mesh)
	continuous_cd = true
	mass = 0.45
	linear_damp = 0.6
	angular_damp = 1.0
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.5
	phys.friction = 0.6
	physics_material_override = phys
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	collision_layer = LAYER_BALL
	collision_mask = LAYER_WORLD | LAYER_PLAYERS

## Posesión: la pelota deja de simular y sigue al dueño.
func take(player: Node3D) -> void:
	owner_player = player
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_touch(player)

func release() -> void:
	owner_player = null
	freeze = false
	cooldown = TOUCH_COOLDOWN

func kick(v: Vector3, by: Node3D) -> void:
	release()
	linear_velocity = v
	_touch(by)

## Para saques: sin dueño, quieta y apoyada en el piso en p. Queda congelada
## hasta que alguien la tome y la patee (kick → release la descongela).
func place(p: Vector3) -> void:
	owner_player = null
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	cooldown = 0.0
	global_position = Vector3(p.x, RADIUS, p.z)

func can_be_taken() -> bool:
	return owner_player == null and cooldown <= 0.0 and linear_velocity.length() < MAX_TAKE_SPEED

## Llamar una vez por frame de física (después de mover a los futbolistas).
func carry_step(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if owner_player == null:
		return
	var facing: Vector2 = owner_player.facing
	var o := owner_player.global_position
	global_position = Vector3(o.x + facing.x * CARRY_DIST, RADIUS, o.z + facing.y * CARRY_DIST)

func _touch(by: Node3D) -> void:
	if by == null:
		return
	last_touch_team = by.team
	last_touch_slot = by.slot
