## Juego Arena (sumo 3D): bolitas con física sobre una plataforma circular.
## Joystick = velocidad objetivo (acelera hasta MAX_SPEED y frena al soltar; sin efecto hielo). A = embiste con recarga.
## Fases: cuenta regresiva → juego → pausa con marcador → (siguiente ronda | fin).
extends PartyGame

const PLATFORM_RADIUS := 9.0
const SPAWN_RADIUS := 5.0
const BALL_RADIUS := 0.6
const MAX_SPEED := 6.0
const MAX_ACCEL := 25.0
const KNOCK_TIME := 0.35  # s con poco control tras embestir o recibir un golpe
const KNOCK_AUTHORITY := 0.15  # fracción del control que queda durante el knock
const KNOCK_JUMP := 3.0  # m/s de salto de velocidad en un frame que cuenta como golpe ajeno
const DASH_IMPULSE := 9.0
const DASH_COOLDOWN := 1.5
const FALL_Y := -1.0  # la bolita apoyada está en y≈0,6: debajo de -1 ya se cayó
const HIDE_Y := -8.0  # se la deja ver caer y se oculta acá
const COUNTDOWN := 3.0
const ROUND_END_PAUSE := 3.0
const ROUND_TIME_LIMIT := 60.0
const HUD_SIDE_MARGIN := 500.0  # px; el marcador ocupa la esquina izquierda

enum Phase { COUNTDOWN, PLAYING, ROUND_END, DONE }

var rules: ArenaRules
var phase := Phase.COUNTDOWN
var phase_time := 0.0
var _clock := 0.0
var balls := {}   # id -> RigidBody3D
var labels := {}  # id -> Label3D
var inputs := {}  # id -> {dir: Vector2, a: bool, dash: bool, cooldown: float, prev_v: Vector3, knock_until: float}
	# prev_v: velocidad horizontal que se esperaba tras el control del frame anterior; knock_until: _clock hasta el que hay poco control.
var _names := {}  # id -> String
var _hud := Label.new()
var _score := Label.new()

func start(p_players: Array) -> void:
	super.start(p_players)
	_build_world()
	var ids := []
	for p in players:
		ids.append(p.id)
		_names[p.id] = p.name
		_spawn_ball(p)
	rules = ArenaRules.new(ids)
	_begin_round()

func on_input(player_id: int, input: Dictionary) -> void:
	if not inputs.has(player_id):
		return
	var st: Dictionary = inputs[player_id]
	st.dir = Vector2(input.x, input.y).limit_length(1.0)
	if input.a and not st.a:
		st.dash = true
	st.a = input.a

func on_player_disconnected(player_id: int) -> void:
	if labels.has(player_id):
		labels[player_id].modulate = Color(1, 1, 1, 0.35)
		inputs[player_id].dir = Vector2.ZERO
		inputs[player_id].a = false

func on_player_reconnected(player_id: int) -> void:
	if labels.has(player_id):
		labels[player_id].modulate = Color(1, 1, 1, 1)

func _physics_process(delta: float) -> void:
	if rules == null:
		return
	phase_time += delta
	_clock += delta
	_hide_fallen()
	match phase:
		Phase.COUNTDOWN:
			_hud.text = str(ceili(COUNTDOWN - phase_time))
			if phase_time >= COUNTDOWN:
				_set_phase(Phase.PLAYING)
				_hud.text = "¡YA!"
				for id in rules.alive:
					balls[id].freeze = false
		Phase.PLAYING:
			if phase_time > 0.8:
				_hud.text = ""
			for id in rules.alive.duplicate():
				if balls[id].global_position.y < FALL_Y:
					_eliminate(id)
				else:
					_drive(id, delta)
			if phase_time >= ROUND_TIME_LIMIT:
				rules.timeout_round()
			if rules.round_over:
				_end_round()
		Phase.ROUND_END:
			if phase_time >= ROUND_END_PAUSE:
				if rules.is_match_over():
					_set_phase(Phase.DONE)
					finished.emit(rules.ranking())
				else:
					_begin_round()

func _drive(id: int, delta: float) -> void:
	var st: Dictionary = inputs[id]
	var ball: RigidBody3D = balls[id]
	st.cooldown = maxf(st.cooldown - delta, 0.0)
	# En el aire (fuera de la plataforma) el joystick y la embestida no empujan.
	var v := Vector3(ball.linear_velocity.x, 0, ball.linear_velocity.z)
	if Vector2(ball.global_position.x, ball.global_position.z).length() > PLATFORM_RADIUS:
		st.dash = false
		st.prev_v = v
		return
	# Un salto de velocidad que el control no pudo producir es un golpe de otro: pierde control un rato.
	if v.distance_to(st.prev_v) > KNOCK_JUMP:
		st.knock_until = _clock + KNOCK_TIME
	var kick_v := Vector3.ZERO
	if st.dash:
		st.dash = false
		if st.cooldown <= 0.0:
			var d: Vector2 = st.dir
			if d.length() < 0.1:
				d = Vector2(v.x, v.z)
			if d.length() > 0.01:
				var kick := Vector3(d.x, 0, d.y).normalized() * DASH_IMPULSE
				ball.apply_central_impulse(kick)
				kick_v = kick  # el impulso propio no cuenta como golpe en el próximo frame
				st.cooldown = DASH_COOLDOWN
				st.knock_until = _clock + KNOCK_TIME
	# Fuerza hacia la velocidad deseada, acotada a MAX_ACCEL (y a una fracción si está en knock).
	var desired := Vector3(st.dir.x, 0, st.dir.y) * MAX_SPEED
	var authority := KNOCK_AUTHORITY if _clock < st.knock_until else 1.0
	var force := ((desired - v) * ball.mass / delta).limit_length(MAX_ACCEL * ball.mass * authority)
	ball.apply_central_force(force)
	st.prev_v = v + kick_v + force / ball.mass * delta

func _eliminate(id: int) -> void:
	# Deja de contar y de recibir input, pero sigue cayendo a la vista (_hide_fallen la oculta).
	rules.eliminate(id)
	send_to_player(id, {"t": "state", "text": "¡Eliminado!", "vibrate": true})

func _begin_round() -> void:
	rules.start_round()
	var n := players.size()
	for i in n:
		var id: int = players[i].id
		var angle := TAU * i / n
		var ball: RigidBody3D = balls[id]
		ball.freeze = true
		ball.visible = true
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
		ball.global_position = Vector3(cos(angle) * SPAWN_RADIUS, BALL_RADIUS, sin(angle) * SPAWN_RADIUS)
		inputs[id].dash = false
		inputs[id].cooldown = 0.0
		inputs[id].prev_v = Vector3.ZERO
		inputs[id].knock_until = 0.0
		send_to_player(id, {"t": "state", "text": ""})
	_update_score()
	_set_phase(Phase.COUNTDOWN)

## Oculta y congela a las que ya cayeron lejos.
func _hide_fallen() -> void:
	for id in balls:
		var ball: RigidBody3D = balls[id]
		if ball.visible and ball.global_position.y < HIDE_Y:
			ball.freeze = true
			ball.visible = false

func _end_round() -> void:
	_set_phase(Phase.ROUND_END)
	# Ganador decidido: los que siguen en pie se congelan hasta la próxima cuenta.
	for id in rules.alive:
		balls[id].freeze = true
	var w := rules.last_round_winner
	_hud.text = "¡Gana %s!" % _names[w] if w != -1 else ("¡Te caíste!" if rules.practice else "Empate")
	if rules.is_match_over() and not rules.practice:
		_hud.text = "¡%s gana la partida!" % _names[rules.ranking()[0].id]
	if w != -1:
		send_to_player(w, {"t": "state", "text": "¡Ganaste la ronda!"})
	_update_score()

func _update_score() -> void:
	var lines := []
	for r in rules.ranking():
		lines.append("%s  %d" % [_names[r.id], r.score])
	_score.text = "\n".join(lines)

func _set_phase(p: Phase) -> void:
	phase = p
	phase_time = 0.0

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#14162b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.65, 0.75)
	env.ambient_light_energy = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)

	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 16, 14)
	cam.fov = 50.0  # la plataforma ocupa buena parte de la tele (con 75 quedaba chica)
	cam.look_at(Vector3(0, 0, 1))  # un poco hacia adelante: el borde cercano entra entero
	cam.current = true

	var platform := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = PLATFORM_RADIUS
	cyl.height = 1.0
	shape.shape = cyl
	platform.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.top_radius = PLATFORM_RADIUS
	cyl_mesh.bottom_radius = PLATFORM_RADIUS
	cyl_mesh.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#3d405b")
	cyl_mesh.material = mat
	mesh.mesh = cyl_mesh
	platform.add_child(mesh)
	platform.position.y = -0.5
	add_child(platform)

	var hud_layer := CanvasLayer.new()
	add_child(hud_layer)
	hud_layer.add_child(_hud)
	# Después de add_child: set_anchors_preset solo deja el rect en 0×0.
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Márgenes iguales a los dos lados: el texto queda centrado y no pisa el marcador.
	_hud.offset_left = HUD_SIDE_MARGIN
	_hud.offset_right = -HUD_SIDE_MARGIN
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # nombres largos: "¡X gana la partida!" no se sale
	_hud.add_theme_font_size_override("font_size", 120)
	_hud.add_theme_constant_override("outline_size", 16)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_score.position = Vector2(40, 30)
	_score.add_theme_font_size_override("font_size", 36)
	hud_layer.add_child(_score)

func _spawn_ball(p: Dictionary) -> void:
	var ball := RigidBody3D.new()
	ball.mass = 1.0
	ball.linear_damp = 0.1  # el frenado lo hace el control
	ball.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.6
	phys.friction = 0.4
	ball.physics_material_override = phys
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	shape.shape = sphere
	ball.add_child(shape)
	var mesh := MeshInstance3D.new()
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = BALL_RADIUS
	sphere_mesh.height = BALL_RADIUS * 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(p.color)
	sphere_mesh.material = mat
	mesh.mesh = sphere_mesh
	ball.add_child(mesh)
	add_child(ball)

	var label := Label3D.new()
	label.text = p.name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.pixel_size = 0.01  # legible desde el sillón
	label.outline_size = 12
	label.top_level = true
	add_child(label)
	balls[p.id] = ball
	labels[p.id] = label
	inputs[p.id] = {"dir": Vector2.ZERO, "a": false, "dash": false, "cooldown": 0.0, "prev_v": Vector3.ZERO, "knock_until": 0.0}

func _process(_delta: float) -> void:
	# El nombre sigue a la bolita sin girar con ella.
	for id in labels:
		labels[id].global_position = balls[id].global_position + Vector3(0, 1.3, 0)
		labels[id].visible = balls[id].visible
