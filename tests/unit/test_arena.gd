## El Arena con física real: empujar a un jugador hacia afuera lo elimina.
## Tarda ~5 s porque la física corre en tiempo real (cuenta 3-2-1 incluida).
extends TestCase

const Arena := preload("res://games/arena/arena.gd")
const DASH_MIN := 5.0  # m en 0,5 s (se midió 5,94; sin knock en la embestida 3,8)
const KNOCK_MIN_DIST := 1.0  # m en 0,5 s (con knock 1,39; sin knock 0,46)

func test_empujado_afuera_queda_eliminado_y_el_otro_gana_la_ronda() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	var sent := []
	arena.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	# El jugador 1 aparece en +X; empujarlo hacia +X lo saca de la plataforma.
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": false})
	var ball: RigidBody3D = arena.balls[1]
	var frames_desde_el_borde := -1
	for i in 60 * 12:
		await get_tree().physics_frame
		if frames_desde_el_borde >= 0:
			frames_desde_el_borde += 1
		elif Vector2(ball.global_position.x, ball.global_position.z).length() > Arena.PLATFORM_RADIUS:
			frames_desde_el_borde = 0
		if arena.rules.round_over:
			break
	assert_true(arena.rules.round_over, "la ronda terminó")
	assert_eq(arena.rules.last_round_winner, 2)
	var eliminated := sent.filter(func(s): return s[0] == 1 and s[1].t == "state" and s[1].text == "¡Eliminado!")
	assert_eq(eliminated.size(), 1, "avisó al celular del eliminado")
	# Se elimina apenas está claramente afuera, no cuando ya cayó lejos.
	assert_true(ball.global_position.y > -3.0, "eliminado antes de caer mucho (y=%.2f)" % ball.global_position.y)
	# Caer libre de y=0,6 a y=-1 ya lleva ~0,57 s; antes eran ~1,3 s (con FALL_Y = -6).
	assert_true(frames_desde_el_borde >= 0 and frames_desde_el_borde <= 42, "eliminado ≤0,7 s después de pasar el borde (%d frames)" % frames_desde_el_borde)
	# Sigue visible mientras cae y sin fuerza del joystick en el aire.
	assert_true(ball.visible, "se ve caer")
	var v0 := Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	for i in 10:
		await get_tree().physics_frame
	var v1 := Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	assert_true(v1 <= v0 + 0.001, "el joystick no empuja en el aire (%.3f -> %.3f)" % [v0, v1])
	# Cuando ya cayó lejos se oculta y se congela.
	for i in 60 * 3:
		await get_tree().physics_frame
		if not ball.visible:
			break
	assert_false(ball.visible, "se oculta al caer lejos")
	assert_true(ball.freeze, "queda congelada al caer lejos")

func test_desconectado_se_ve_gris() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.on_player_disconnected(2)
	assert_true(arena.labels[2].modulate.a < 1.0)
	arena.on_player_reconnected(2)
	assert_eq(arena.labels[2].modulate.a, 1.0)

func test_embestida_lleva_mas_lejos_que_solo_empujar() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.phase_time = Arena.COUNTDOWN  # sin cuenta regresiva: arranca en el próximo frame
	# Los dos empujan hacia afuera (1 en +X, 2 en -X); solo el 1 embiste.
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": true})
	arena.on_input(2, {"x": -1.0, "y": 0.0, "a": false})
	for i in 30:  # medio segundo
		await get_tree().physics_frame
	var con_dash: float = arena.balls[1].global_position.x - Arena.SPAWN_RADIUS
	var sin_dash: float = -Arena.SPAWN_RADIUS - arena.balls[2].global_position.x
	assert_true(sin_dash > 0.3, "sin embestir igual se mueve (%.2f)" % sin_dash)
	assert_true(con_dash > sin_dash + 1.0, "la embestida se nota (%.2f vs %.2f)" % [con_dash, sin_dash])
	assert_eq(arena.inputs[1].cooldown > 0.0, true, "la embestida quedó en recarga")

func test_al_terminar_la_ronda_los_que_quedan_no_se_mueven() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.phase_time = Arena.COUNTDOWN
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": true})
	arena.on_input(2, {"x": 1.0, "y": 0.0, "a": false})  # Beto va hacia el centro
	for i in 60 * 5:
		await get_tree().physics_frame
		if arena.rules.round_over:
			break
	assert_true(arena.rules.round_over, "la ronda terminó")
	var ball: RigidBody3D = arena.balls[2]
	var pos := ball.global_position
	arena.on_input(2, {"x": -1.0, "y": 0.0, "a": true})
	arena.on_input(2, {"x": 0.0, "y": 1.0, "a": false})
	arena.on_input(2, {"x": 0.0, "y": 1.0, "a": true})
	for i in 30:
		await get_tree().physics_frame
	assert_true(ball.global_position.distance_to(pos) < 0.0001, "el ganador quedó quieto (se movió %.4f)" % ball.global_position.distance_to(pos))
	assert_true(ball.freeze, "el ganador quedó congelado")

# --- Control por velocidad objetivo (sin efecto hielo) ---

## Arena en juego, sin cuenta regresiva y ya con las bolitas libres (2 jugadores, spawn en ±X).
func _arena_en_juego() -> PartyGame:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.phase_time = Arena.COUNTDOWN
	await get_tree().physics_frame  # pasa a PLAYING y descongela
	return arena

func _vel_h(ball: RigidBody3D) -> float:
	return Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()

func test_soltar_el_joystick_frena() -> void:
	var arena: PartyGame = await _arena_en_juego()
	var ball: RigidBody3D = arena.balls[1]
	arena.on_input(1, {"x": 0.0, "y": 1.0, "a": false})  # tangente: no se cae del borde
	for i in 60:
		await get_tree().physics_frame
	assert_true(_vel_h(ball) > 4.0, "viene corriendo (%.2f)" % _vel_h(ball))
	arena.on_input(1, {"x": 0.0, "y": 0.0, "a": false})
	for i in 36:  # 0,6 s
		await get_tree().physics_frame
	assert_true(_vel_h(ball) < 0.5, "frenó en menos de 0,6 s (%.2f m/s)" % _vel_h(ball))

func test_velocidad_maxima_con_joystick() -> void:
	var arena: PartyGame = await _arena_en_juego()
	var ball: RigidBody3D = arena.balls[1]
	arena.on_input(1, {"x": 0.0, "y": 1.0, "a": false})
	var maxima := 0.0
	for i in 120:
		await get_tree().physics_frame
		maxima = maxf(maxima, _vel_h(ball))
	assert_true(maxima <= Arena.MAX_SPEED + 0.5, "nunca pasa MAX_SPEED (máx %.2f)" % maxima)
	assert_true(maxima > Arena.MAX_SPEED * 0.8, "llega cerca de MAX_SPEED (máx %.2f)" % maxima)

func test_doblar_responde() -> void:
	var arena: PartyGame = await _arena_en_juego()
	var ball: RigidBody3D = arena.balls[1]
	ball.global_position = Vector3(-6, 0.6, 3)  # lejos de Beto, con lugar para correr hacia +X
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": false})
	for i in 60:
		await get_tree().physics_frame
	assert_true(ball.linear_velocity.x > Arena.MAX_SPEED * 0.9, "a velocidad máxima hacia +X (%.2f)" % ball.linear_velocity.x)
	arena.on_input(1, {"x": 0.0, "y": 1.0, "a": false})
	for i in 24:  # 0,4 s
		await get_tree().physics_frame
	assert_true(ball.linear_velocity.z > 0.6 * Arena.MAX_SPEED, "doblar a +Z responde en 0,4 s (vz=%.2f)" % ball.linear_velocity.z)
	# Con inercia (efecto hielo) vx seguía en ~5: el control tiene que sacar la velocidad vieja.
	assert_true(absf(ball.linear_velocity.x) < 0.3 * Arena.MAX_SPEED, "la velocidad en X se fue (vx=%.2f)" % ball.linear_velocity.x)

func test_dash_soltando_el_joystick_sigue_la_velocidad() -> void:
	# Corriendo, suelta el stick y aprieta A: embiste hacia donde iba (no se queda quieta).
	var arena: PartyGame = await _arena_en_juego()
	var ball: RigidBody3D = arena.balls[1]
	ball.global_position = Vector3(4, 0.6, -8)
	arena.on_input(1, {"x": 0.0, "y": 1.0, "a": false})
	for i in 45:
		await get_tree().physics_frame
	var p0 := ball.global_position
	arena.on_input(1, {"x": 0.0, "y": 0.0, "a": true})
	for i in 30:
		await get_tree().physics_frame
	var d := ball.global_position.distance_to(p0)
	assert_true(arena.inputs[1].cooldown > 0.0, "la embestida quedó en recarga")
	assert_true(d > DASH_MIN, "embiste con el stick suelto (%.2f m en 0,5 s)" % d)

func _impulso_ajeno_en_reposo() -> Array:
	# Golpe de 5 m/s (+Z) sobre una bolita quieta. Devuelve [knock_until - _clock, distancia en 0,5 s].
	var arena: PartyGame = await _arena_en_juego()
	var ball: RigidBody3D = arena.balls[1]
	await get_tree().physics_frame  # ya sin freeze
	var p0 := ball.global_position
	ball.apply_central_impulse(Vector3(0, 0, 5.0))
	for i in 3:
		await get_tree().physics_frame
	var ventana: float = arena.inputs[1].knock_until - arena._clock
	for i in 27:
		await get_tree().physics_frame
	return [ventana, ball.global_position.distance_to(p0)]

func test_golpe_ajeno_quita_control_un_rato() -> void:
	var r: Array = await _impulso_ajeno_en_reposo()
	assert_true(r[0] > 0.0, "el golpe abrió la ventana de knock (%.3f)" % r[0])
	# Sin knock (control completo) frena en ~0,5 m; con knock sigue deslizando.
	assert_true(r[1] > KNOCK_MIN_DIST, "con knock llega más lejos (%.2f m)" % r[1])

func test_correr_doblar_y_soltar_no_dispara_knock() -> void:
	var arena: PartyGame = await _arena_en_juego()
	var st: Dictionary = arena.inputs[1]
	var pasos := [[0.0, 1.0, 60], [0.0, -1.0, 30], [-1.0, 0.0, 30], [0.0, 0.0, 30]]  # correr, invertir, doblar 90°, soltar
	for paso in pasos:
		arena.on_input(1, {"x": paso[0], "y": paso[1], "a": false})
		for i in paso[2]:
			await get_tree().physics_frame
			assert_eq(st.knock_until, 0.0, "el control propio no se toma por un golpe (paso %s)" % str(paso))

func test_choque_puede_tirar_del_borde() -> void:
	var arena: PartyGame = await _arena_en_juego()
	var a: RigidBody3D = arena.balls[1]
	var b: RigidBody3D = arena.balls[2]
	b.global_position = Vector3(Arena.PLATFORM_RADIUS - 1.0, 0.6, 0)  # quieta a 1 m del borde
	a.global_position = Vector3(Arena.PLATFORM_RADIUS - 5.0, 0.6, 0)  # a 4 m de B
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": true})
	var cayo := false
	for i in 180:  # 3 s
		await get_tree().physics_frame
		if b.global_position.y < Arena.FALL_Y:
			cayo = true
			break
	assert_true(cayo, "B cayó por debajo de FALL_Y antes de 3 s (y=%.2f)" % b.global_position.y)
