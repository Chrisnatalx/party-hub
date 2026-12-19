## Futbolista: CharacterBody3D sin gravedad (piso plano, centro de la cápsula
## fijo en Y = HEIGHT_Y). Movimiento con sprint y energía, estados (normal,
## quite, barrida, caído, congelado) y traducción del input {x, y, a, b} a
## intenciones (pass, shoot, tackle, slide, call) que ejecuta futbol.gd. La IA
## produce las mismas, salvo call. No se mueve solo: futbol.gd llama a step()
## en cada frame de física (move_and_slide usa el delta de física).
class_name Footballer
extends CharacterBody3D

const SPEED := 6.0
const SPRINT_SPEED := 9.0
const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 30.0    # por segundo de sprint
const STAMINA_REGEN := 15.0
const TACKLE_COOLDOWN := 1.0
const TACKLE_LUNGE_TIME := 0.25
const TACKLE_LUNGE_SPEED := 6.0  # ≈ 1,5 m en 0,25 s
const SLIDE_TIME := 0.5
const SLIDE_SPEED := 8.0         # ≈ 4 m en 0,5 s
const DOWN_TIME := 0.8
const CHARGE_TIME := 1.0
const TAKE_RADIUS := 1.2          # ajustes 2.1 (antes 0,8: "paso al lado y no la toma")
## Un humano que acaba de tomar la pelota no la pierde por quite durante esto.
const HUMAN_SHIELD_TIME := 0.8
const RADIUS := 0.35
const HEIGHT := 1.7
const HEIGHT_Y := 0.85           # centro de la cápsula: los pies tocan Y = 0
const SPRINT_THRESHOLD := 0.9
const TIME_EPS := 0.0001         # tolera el error de sumar deltas de 1/60

enum State { NORMAL, TACKLING, SLIDING, DOWN, FROZEN }

var slot: int
var team: String               # "red" | "blue"
var role: String               # "gk" | "def" | "mid" | "fwd"
var number: int
var human_id := -1             # -1 = IA
var human_connected := true: set = _set_human_connected
var display_name := ""
var ring := ""                 # color del humano; "" = IA
var facing := Vector2(1, 0)    # dirección en XZ, siempre normalizada
var stamina := STAMINA_MAX
var state := State.NORMAL
var state_time := 0.0
var tackle_cd := 0.0
var charging := false
var charge := 0.0
var model: FootballerModel
var speed_mult := 1.0          # multiplica correr y sprint; futbol.gd lo baja para la IA de campo

var move_dir := Vector2.ZERO
var sprint := false
var prev_a := false
var prev_b := false
var _down_time := DOWN_TIME

## slot_data: un slot de FutbolTeams {slot, team, role, number, human_id, name, ring}.
func setup(slot_data: Dictionary) -> void:
	slot = slot_data.slot
	team = slot_data.team
	role = slot_data.role
	number = slot_data.number
	human_id = slot_data.human_id
	display_name = slot_data.name
	ring = slot_data.get("ring", "")
	name = "Futbolista%d" % slot
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = FutbolBall.LAYER_PLAYERS
	collision_mask = FutbolBall.LAYER_WORLD | FutbolBall.LAYER_PLAYERS
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	shape.shape = capsule
	add_child(shape)
	position.y = HEIGHT_Y
	model = FootballerModel.new()
	model.position.y = -HEIGHT_Y
	add_child(model)
	model.setup(Color(FutbolTeams.TEAM_COLORS[team]), number, display_name if ring != "" else "", ring)
	model.set_facing(facing)

func is_ai() -> bool:
	return human_id == -1 or not human_connected

## dir de magnitud <= 1 (se acota).
func set_move(dir: Vector2, p_sprint: bool) -> void:
	move_dir = dir.limit_length(1.0)
	sprint = p_sprint

func step(delta: float) -> void:
	tackle_cd = maxf(0.0, tackle_cd - delta)
	if charging:
		charge = minf(1.0, charge + delta / CHARGE_TIME)
	var v := Vector2.ZERO
	match state:
		State.NORMAL:
			var sprinting := sprint and stamina > 0.0 and move_dir.length() > 0.1
			v = move_dir * (SPRINT_SPEED if sprinting else SPEED) * speed_mult
			if sprinting:
				stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
			else:
				stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)
			if move_dir.length() > 0.1:
				facing = move_dir.normalized()
		State.TACKLING:
			v = facing * TACKLE_LUNGE_SPEED
		State.SLIDING:
			v = facing * SLIDE_SPEED
	if state != State.NORMAL:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)
	velocity = Vector3(v.x, 0.0, v.y)
	move_and_slide()
	velocity.y = 0.0
	if not is_equal_approx(global_position.y, HEIGHT_Y):
		global_position.y = HEIGHT_Y
	state_time += delta
	match state:
		State.TACKLING:
			if state_time >= TACKLE_LUNGE_TIME - TIME_EPS:
				_set_state(State.NORMAL)
		State.SLIDING:
			if state_time >= SLIDE_TIME - TIME_EPS:
				_down_time = DOWN_TIME
				_set_state(State.DOWN)
		State.DOWN:
			if state_time >= _down_time - TIME_EPS:
				_set_state(State.NORMAL)
	_update_model()

## Humano: {x, y, a, b} → set_move + lista de intenciones. Sin pelota, A es
## quite, o "call" (pedir el pase) si la tiene un compañero de la IA
## (mate_ai_has_ball). Detecta flancos de A y B contra la llamada anterior,
## así que hay que llamarla con CADA input que llega del celular (desde
## on_input) y encolar las intenciones: si solo se le pasa el último input del
## frame, un toque corto (apretar y soltar en el mismo frame) se pierde.
func read_input(input: Dictionary, has_ball: bool, mate_ai_has_ball := false) -> Array:
	var v := Vector2(float(input.get("x", 0.0)), float(input.get("y", 0.0))).limit_length(1.0)
	var a: bool = input.get("a", false)
	var b: bool = input.get("b", false)
	set_move(v, v.length() > SPRINT_THRESHOLD)
	var out := []
	if a and not prev_a:
		if has_ball:
			charging = false  # pasar cancela un tiro a medio cargar
			out.append({"kind": "pass", "dir": v})
		elif mate_ai_has_ball:
			out.append({"kind": "call"})  # "Pedí": que el compañero IA me la pase
		else:
			out.append({"kind": "tackle"})
	if b and not prev_b:
		if has_ball:
			charging = true
			charge = 0.0
		else:
			out.append({"kind": "slide"})
	elif not b and prev_b and charging:
		if has_ball:
			out.append({"kind": "shoot", "charge": charge, "stick": v})
		cancel_charge()
	prev_a = a
	prev_b = b
	return out

## Si pierde la pelota mientras carga: no hay tiro.
func cancel_charge() -> void:
	charging = false
	charge = 0.0

func start_tackle() -> void:
	if tackle_cd > 0.0 or state != State.NORMAL:
		return
	tackle_cd = TACKLE_COOLDOWN
	_set_state(State.TACKLING)

func start_slide() -> void:
	if state != State.NORMAL:
		return
	cancel_charge()
	_set_state(State.SLIDING)

func knock_down(extra := 0.0) -> void:
	cancel_charge()
	_down_time = DOWN_TIME + extra
	_set_state(State.DOWN)

func freeze_for_restart(on: bool) -> void:
	if on:
		cancel_charge()
		_set_state(State.FROZEN)
		velocity = Vector3.ZERO
	elif state == State.FROZEN:
		_set_state(State.NORMAL)
	_update_model()

## Ubica al futbolista en p (plano XZ) quieto. Reglas medidas con la física:
## - nunca teletransportarlo encima de la pelota: para un saque, ponerlo
##   CARRY_DIST detrás de ella y después llamar a ball.take();
## - a un futbolista nuevo, darle la posición ANTES de add_child (si no, el
##   servidor lo tiene un paso en el origen y puede lanzar la pelota);
## - seguir llamando a step() en cada frame a todos, también a los congelados.
func place_at(p: Vector2) -> void:
	global_position = Vector3(p.x, HEIGHT_Y, p.y)
	velocity = Vector3.ZERO

func plane_pos() -> Vector2:
	return Vector2(global_position.x, global_position.z)

func _set_state(s: State) -> void:
	state = s
	state_time = 0.0

func _set_human_connected(on: bool) -> void:
	human_connected = on
	if model != null and ring != "":
		model.set_ring_connected(on)

func _update_model() -> void:
	if model == null:
		return
	model.set_facing(facing)
	if ring != "":
		model.set_energy(stamina / STAMINA_MAX)  # la IA no tiene barra
	match state:
		State.SLIDING:
			model.play("slide")
		State.DOWN:
			model.play("fall")
		_:
			model.play("run" if Vector2(velocity.x, velocity.z).length() > 0.5 else "idle")
