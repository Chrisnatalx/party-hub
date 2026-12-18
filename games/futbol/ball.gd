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
const SWEEP_LIFT := 0.05

## Capas de física compartidas por el Fútbol (bits de collision_layer).
const LAYER_WORLD := 1
const LAYER_PLAYERS := 2
const LAYER_BALL := 4

var owner_player: Node3D = null  # Footballer que la lleva (o null)
var last_touch_team := ""        # "red" | "blue" | ""
var last_touch_slot := -1
var cooldown := 0.0              # tras patear, nadie la toma
var _carrying := false           # distingue "sin dueño" de "dueño liberado"
var _excepted: PhysicsBody3D = null  # el que pateó: no choca con él durante la recarga
var _sweep: PhysicsShapeQueryParameters3D = null  # consulta de barrido; se crea una vez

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
	# Medido con giro de rodado (ver _set_velocity): frena ~0,6 m/s por metro
	# recorrido, así un pase a PassLogic.pass_speed(d) llega a d con 2-4 m/s.
	linear_damp = 0.5
	angular_damp = 0.5
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.5
	phys.friction = 0.6
	physics_material_override = phys
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	collision_layer = LAYER_BALL
	collision_mask = LAYER_WORLD | LAYER_PLAYERS

## Posesión: la pelota deja de simular y sigue al dueño. El dueño pasa a
## mirar hacia la pelota, así el primer carry_step la mueve lo mínimo.
func take(player: Node3D) -> void:
	_clear_exception()
	owner_player = player
	_carrying = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var to_ball := Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z)
	if to_ball.length() > 0.001 and "facing" in player:
		player.facing = to_ball.normalized()
	_touch(player)

## Suelta la pelota con la velocidad horizontal del dueño (o quieta). Hay que
## imponerla: un cuerpo congelado (kinematic) que se teletransporta guarda como
## linear_velocity el salto/delta (cientos de m/s) y la conservaría al soltarse.
func release() -> void:
	var v := Vector3.ZERO
	if _carrying and is_instance_valid(owner_player):
		if "velocity" in owner_player:
			var ov: Vector3 = owner_player.velocity
			v = Vector3(ov.x, 0.0, ov.z)
		# Contra la red o un poste la pelota puede quedar dentro de la cápsula del
		# dueño: sin esta excepción la expulsión la hunde en el piso. Dura lo que
		# la recarga (kick() la reemplaza por la del que patea).
		if owner_player is PhysicsBody3D:
			_clear_exception()
			add_collision_exception_with(owner_player)
			_excepted = owner_player
	owner_player = null
	_carrying = false
	freeze = false
	cooldown = TOUCH_COOLDOWN
	_set_velocity(v)

## Mientras dura la recarga la pelota no choca con el que pateó (si no, un tiro
## hacia atrás rebota en su propia cápsula).
func kick(v: Vector3, by: Node3D) -> void:
	release()
	_set_velocity(v, true)
	_clear_exception()
	if by is PhysicsBody3D:
		add_collision_exception_with(by)
		_excepted = by
	_touch(by)

## Para saques: sin dueño, quieta y apoyada en el piso en p. Queda congelada
## hasta que alguien la tome y la patee (kick → release la descongela).
func place(p: Vector3) -> void:
	_clear_exception()
	owner_player = null
	_carrying = false
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	cooldown = 0.0
	global_position = Vector3(p.x, RADIUS, p.z)

## Velocidad "real": la del dueño si la lleva, cero si está congelada sin dueño
## (linear_velocity de un cuerpo congelado mide teletransportes, no movimiento).
func get_velocity() -> Vector3:
	if _carrying and is_instance_valid(owner_player):
		return owner_player.velocity if "velocity" in owner_player else Vector3.ZERO
	if freeze:
		return Vector3.ZERO
	return linear_velocity

func can_be_taken() -> bool:
	return not is_instance_valid(owner_player) and cooldown <= 0.0 and get_velocity().length() < MAX_TAKE_SPEED

## Llamar una vez por frame de física (después de mover a los futbolistas).
## La pelota llevada se barre desde el dueño hasta su lugar contra el mundo
## (postes, red, paredes): no se teletransporta a través de ellos.
func carry_step(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if cooldown <= 0.0:
		_clear_exception()
	if not _carrying:
		return
	if not is_instance_valid(owner_player):
		release()  # el dueño se liberó: la pelota queda suelta
		return
	var facing: Vector2 = owner_player.facing
	var o := owner_player.global_position
	var from := Vector3(o.x, RADIUS, o.z)
	var motion := Vector3(facing.x, 0.0, facing.y) * CARRY_DIST
	global_position = from + motion * _safe_fraction(from, motion)

func _safe_fraction(from: Vector3, motion: Vector3) -> float:
	if not is_inside_tree():
		return 1.0
	if _sweep == null:
		_sweep = PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = RADIUS * 0.9
		_sweep.shape = sphere
		_sweep.collision_mask = LAYER_WORLD
		_sweep.exclude = [get_rid()]
	# Un poco levantada para no "tocar" el piso durante el barrido.
	_sweep.transform = Transform3D(Basis(), from + Vector3(0, SWEEP_LIFT, 0))
	_sweep.motion = motion
	var r := get_world_3d().direct_space_state.cast_motion(_sweep)
	return r[0] if r.size() > 0 else 1.0

## rolling: sale ya rodando (giro acorde a la velocidad horizontal). Una patada
## sin giro pierde de golpe ~2/7 de la velocidad por el roce con el piso
## (medido) y los pases largos no llegan. Al soltarla (release) no se usa:
## contra la red, el giro la hacía trepar y hundirse (medido).
func _set_velocity(v: Vector3, rolling := false) -> void:
	linear_velocity = v
	angular_velocity = Vector3(v.z, 0.0, -v.x) / RADIUS if rolling else Vector3.ZERO

func _clear_exception() -> void:
	if _excepted != null and is_instance_valid(_excepted):
		remove_collision_exception_with(_excepted)
	_excepted = null

func _touch(by: Node3D) -> void:
	if by == null:
		return
	last_touch_team = by.team
	last_touch_slot = by.slot
