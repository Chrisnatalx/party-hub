## Tests del futbolista: movimiento, energía, estados e intenciones.
extends TestCase

func _f(human_id := 7) -> Footballer:
	var f := Footballer.new()
	add_child(f)
	f.setup({"slot": 1, "team": "red", "role": "fwd", "number": 9, "human_id": human_id, "name": "Ana", "ring": "#ff0000"})
	return f

func test_corre_hacia_el_joystick_y_actualiza_facing() -> void:
	var f := _f()
	f.set_move(Vector2(0, 1), false)
	for i in 30:
		await get_tree().physics_frame
		f.step(1.0 / 60.0)
	assert_true(f.global_position.z > 2.0)
	assert_true(f.facing.distance_to(Vector2(0, 1)) < 0.01)

func test_sprint_es_mas_rapido_y_gasta_energia() -> void:
	var a := _f()
	var b := _f()
	b.position.z = 3.0  # en otro carril: dos cápsulas en el mismo punto se chocan
	a.set_move(Vector2(1, 0), false)
	b.set_move(Vector2(1, 0), true)
	for i in 60:
		await get_tree().physics_frame
		a.step(1.0 / 60.0)
		b.step(1.0 / 60.0)
	assert_true(b.global_position.x > a.global_position.x + 2.0)
	assert_true(b.stamina < Footballer.STAMINA_MAX - 20.0)

func test_sin_energia_no_hay_sprint() -> void:
	var f := _f()
	f.stamina = 0.0
	f.set_move(Vector2(1, 0), true)
	f.step(0.5)
	assert_true(f.velocity.length() <= Footballer.SPEED + 0.01)

func test_input_A_con_pelota_es_pase_sin_pelota_es_quite() -> void:
	var f := _f()
	assert_eq(f.read_input({"x": 1.0, "y": 0.0, "a": true, "b": false}, true), [{"kind": "pass", "dir": Vector2(1, 0)}])
	f.read_input({"x": 0.0, "y": 0.0, "a": false, "b": false}, false)
	assert_eq(f.read_input({"x": 0.0, "y": 0.0, "a": true, "b": false}, false), [{"kind": "tackle"}])

func test_mantener_A_no_repite() -> void:
	var f := _f()
	f.read_input({"x": 0.0, "y": 0.0, "a": true, "b": false}, true)
	assert_eq(f.read_input({"x": 0.0, "y": 0.0, "a": true, "b": false}, true), [])

func test_tiro_se_carga_mientras_B_esta_apretado() -> void:
	var f := _f()
	f.read_input({"x": 0.0, "y": -1.0, "a": false, "b": true}, true)
	assert_true(f.charging)
	for i in 30:
		f.step(1.0 / 60.0)
	var out := f.read_input({"x": 0.0, "y": -1.0, "a": false, "b": false}, true)
	assert_eq(out.size(), 1)
	assert_eq(out[0].kind, "shoot")
	assert_true(absf(out[0].charge - 0.5) < 0.05)
	assert_eq(out[0].stick, Vector2(0, -1))
	assert_false(f.charging)

func test_B_sin_pelota_es_barrida_y_queda_caido() -> void:
	var f := _f()
	assert_eq(f.read_input({"x": 1.0, "y": 0.0, "a": false, "b": true}, false), [{"kind": "slide"}])
	f.start_slide()
	for i in int(Footballer.SLIDE_TIME * 60) + 2:
		await get_tree().physics_frame
		f.step(1.0 / 60.0)
	assert_eq(f.state, Footballer.State.DOWN)
	assert_true(f.global_position.x > 3.0)

func test_congelado_no_se_mueve() -> void:
	var f := _f()
	f.freeze_for_restart(true)
	f.set_move(Vector2(1, 0), true)
	f.step(0.5)
	assert_eq(f.global_position.x, 0.0)

func test_humano_desconectado_es_ia() -> void:
	var f := _f()
	assert_false(f.is_ai())
	f.human_connected = false
	assert_true(f.is_ai())
	assert_true(_f(-1).is_ai())

func test_tocar_B_entre_dos_frames_tira_sin_carga() -> void:
	var f := _f()
	assert_eq(f.read_input({"x": 1.0, "y": 0.0, "a": false, "b": true}, true), [])
	var out := f.read_input({"x": 1.0, "y": 0.0, "a": false, "b": false}, true)
	assert_eq(out, [{"kind": "shoot", "charge": 0.0, "stick": Vector2(1, 0)}])

func test_cancelar_la_carga_no_tira() -> void:
	var f := _f()
	f.read_input({"x": 0.0, "y": 0.0, "a": false, "b": true}, true)
	f.cancel_charge()
	assert_false(f.charging)
	assert_eq(f.read_input({"x": 0.0, "y": 0.0, "a": false, "b": false}, true), [])
	# Soltar B después de perder la pelota tampoco tira.
	f.read_input({"x": 0.0, "y": 0.0, "a": false, "b": true}, true)
	assert_eq(f.read_input({"x": 0.0, "y": 0.0, "a": false, "b": false}, false), [])
	assert_false(f.charging)

func test_quite_amaga_y_tiene_recarga() -> void:
	var f := _f()
	f.start_tackle()
	assert_eq(f.state, Footballer.State.TACKLING)
	for i in int(Footballer.TACKLE_LUNGE_TIME * 60) + 1:
		await get_tree().physics_frame
		f.step(1.0 / 60.0)
	assert_eq(f.state, Footballer.State.NORMAL)
	assert_true(absf(f.global_position.x - 1.5) < 0.15, "amague de ~1,5 m (%.2f)" % f.global_position.x)
	f.start_tackle()
	assert_eq(f.state, Footballer.State.NORMAL, "en recarga no hay otro quite")

func test_caido_con_extra_dura_mas() -> void:
	var f := _f()
	f.knock_down(0.5)
	for i in int(Footballer.DOWN_TIME * 60) + 2:
		await get_tree().physics_frame
		f.step(1.0 / 60.0)
	assert_eq(f.state, Footballer.State.DOWN)
	for i in 32:
		await get_tree().physics_frame
		f.step(1.0 / 60.0)
	assert_eq(f.state, Footballer.State.NORMAL)

func test_aro_del_humano_gris_al_desconectarse_y_la_ia_sin_aro() -> void:
	var f := _f()
	assert_true(f.model.is_ring_visible())
	assert_eq(f.model.ring_color(), Color("#ff0000"))
	f.human_connected = false
	assert_eq(f.model.ring_color(), FootballerModel.RING_OFF)
	f.human_connected = true
	assert_eq(f.model.ring_color(), Color("#ff0000"))
	var ai := Footballer.new()
	add_child(ai)
	ai.setup({"slot": 2, "team": "blue", "role": "def", "number": 2, "human_id": -1, "name": "CPU 2", "ring": ""})
	assert_false(ai.model.is_ring_visible())

func test_congelar_cancela_la_carga() -> void:
	var f := _f()
	f.read_input({"x": 0.0, "y": 0.0, "a": false, "b": true}, true)
	f.freeze_for_restart(true)
	assert_false(f.charging)

func test_los_munecos_comparten_mallas_pero_no_el_aro() -> void:
	var a := _f()
	var b := _f()
	assert_true(a.model._torso.mesh == b.model._torso.mesh, "misma camiseta compartida")
	var c := Footballer.new()
	add_child(c)
	c.setup({"slot": 6, "team": "blue", "role": "def", "number": 2, "human_id": 3, "name": "Beto", "ring": "#00ff00"})
	assert_true(a.model._torso.mesh != c.model._torso.mesh, "otra camiseta para otro equipo")
	a.human_connected = false
	assert_eq(b.model.ring_color(), Color("#ff0000"), "desconectar a uno no cambia el aro del otro")

func test_place_at_ubica_y_frena() -> void:
	var f := _f()
	f.set_move(Vector2(1, 0), false)
	await get_tree().physics_frame
	f.step(1.0 / 60.0)
	f.place_at(Vector2(4, -2))
	assert_eq(f.global_position, Vector3(4, Footballer.HEIGHT_Y, -2))
	assert_eq(f.velocity, Vector3.ZERO)

## La IA de campo corre más lento con speed_mult (spec de ajustes 2.4), también en sprint.
func test_speed_mult_escala_correr_y_sprint() -> void:
	var a := _f()
	var b := _f()
	b.speed_mult = 0.88
	for sprint in [false, true]:
		# Lejos del origen: medido, en el origen `a` perdía un frame de recorrido.
		a.place_at(Vector2(0, 20))
		b.place_at(Vector2(0, 23))
		a.set_move(Vector2(1, 0), sprint)
		b.set_move(Vector2(1, 0), sprint)
		for i in 30:
			await get_tree().physics_frame
			a.step(1.0 / 60.0)
			b.step(1.0 / 60.0)
		var ratio: float = b.global_position.x / a.global_position.x
		assert_true(absf(ratio - 0.88) < 0.02, "sprint=%s: recorre el 88 %% (%.3f)" % [sprint, ratio])

## Sin pelota y con un compañero IA con la pelota, A pide el pase (no es quite).
func test_A_con_companero_ia_con_pelota_es_pedir() -> void:
	var f := _f()
	assert_eq(f.read_input({"x": 0.0, "y": 0.0, "a": true, "b": false}, false, true), [{"kind": "call"}])
	f.read_input({"x": 0.0, "y": 0.0, "a": false, "b": false}, false, true)
	assert_eq(f.read_input({"x": 0.0, "y": 0.0, "a": true, "b": false}, false, false), [{"kind": "tackle"}])
