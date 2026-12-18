## Tests de la pelota: física, CCD, posesión y último toque.
extends TestCase

class FakeOwner extends Node3D:
	var facing := Vector2(1, 0)
	var team := "red"
	var slot := 3

func _floor() -> void:
	var f := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(100, 1, 100)
	s.shape = b
	s.position.y = -0.5
	f.add_child(s)
	add_child(f)

func _ball() -> FutbolBall:
	var b := FutbolBall.new()
	add_child(b)
	b.setup()
	return b

func test_setup_activa_ccd() -> void:
	assert_true(_ball().continuous_cd)

func test_posesion_lleva_la_pelota_adelante() -> void:
	var b := _ball()
	var o := FakeOwner.new()
	add_child(o)
	o.global_position = Vector3(2, 0, 1)
	b.place(Vector3(2.5, 0, 1))  # adelante del dueño: take() lo hace mirar hacia la pelota
	b.take(o)
	b.carry_step(0.016)
	assert_true(b.global_position.distance_to(Vector3(2 + FutbolBall.CARRY_DIST, FutbolBall.RADIUS, 1)) < 0.01)
	assert_eq(b.last_touch_team, "red")
	assert_eq(b.last_touch_slot, 3)

func test_patear_suelta_y_pone_recarga() -> void:
	_floor()
	var b := _ball()
	var o := FakeOwner.new()
	add_child(o)
	b.take(o)
	b.kick(Vector3(10, 0, 0), o)
	assert_eq(b.owner_player, null)
	assert_false(b.can_be_taken())
	for i in 30:
		await get_tree().physics_frame
		b.carry_step(1.0 / 60.0)
	assert_true(b.global_position.x > 2.0, "se movió")

func test_place_deja_quieta_y_sin_duenio() -> void:
	var b := _ball()
	b.place(Vector3(5, 0, -3))
	assert_eq(b.owner_player, null)
	assert_true(b.global_position.distance_to(Vector3(5, FutbolBall.RADIUS, -3)) < 0.01)
	assert_eq(b.linear_velocity, Vector3.ZERO)

# --- Con futbolistas reales y la cancha real ---

func _field() -> FutbolField:
	var field := FutbolField.new()
	add_child(field)
	field.build()
	return field

func _player(pos: Vector3, facing: Vector2) -> Footballer:
	var f := Footballer.new()
	add_child(f)
	f.setup({"slot": 1, "team": "red", "role": "fwd", "number": 9, "human_id": 7, "name": "Ana", "ring": "#ff0000"})
	f.global_position = Vector3(pos.x, Footballer.HEIGHT_Y, pos.z)
	f.facing = facing
	return f

func _frames(n: int, players: Array, b: FutbolBall) -> void:
	for i in n:
		await get_tree().physics_frame
		for f in players:
			f.step(1.0 / 60.0)
		b.carry_step(1.0 / 60.0)

func test_patear_hacia_atras_no_rebota_en_el_pateador() -> void:
	_field()
	var b := _ball()
	var f := _player(Vector3(0, 0, 0), Vector2(1, 0))
	b.place(Vector3(0.7, 0, 0))
	b.take(f)
	await _frames(1, [f], b)
	b.kick(Vector3(-20, 0, 0), f)
	await _frames(30, [f], b)
	assert_true(b.global_position.x < -3.0, "la pelota pasó por el pateador (x=%.2f)" % b.global_position.x)

func test_soltar_despues_de_girar_no_da_velocidad_fantasma() -> void:
	_field()
	var b := _ball()
	var f := _player(Vector3(0, 0, 0), Vector2(1, 0))
	b.place(Vector3(0.7, 0, 0))
	b.take(f)
	await _frames(3, [f], b)
	f.facing = Vector2(-1, 0)  # giro de 180° en un frame
	b.carry_step(1.0 / 60.0)
	await get_tree().physics_frame  # el servidor ve el salto de la pelota congelada
	b.release()
	await _frames(1, [f], b)
	var owner_speed := Vector2(f.velocity.x, f.velocity.z).length()
	assert_true(b.linear_velocity.length() <= owner_speed + 0.5, "velocidad al soltar %.2f" % b.linear_velocity.length())

func test_soltar_despues_de_dos_place_queda_quieta() -> void:
	_field()
	var b := _ball()
	b.place(Vector3(10, 0, 5))
	await get_tree().physics_frame
	b.place(Vector3(-10, 0, 5))
	await get_tree().physics_frame
	assert_true(b.can_be_taken(), "quieta tras place se puede tomar")
	b.release()
	for i in 3:
		await get_tree().physics_frame
	assert_true(b.linear_velocity.length() < 0.5, "velocidad tras soltar %.2f" % b.linear_velocity.length())

func test_llevada_no_atraviesa_la_red_lateral() -> void:
	_field()
	var b := _ball()
	b.place(Vector3(0, 0, 0))
	var f := _player(Vector3(20.6, 0, 3.4), Vector2(-1, 0))
	b.take(f)
	await _frames(1, [f], b)
	assert_true(FutbolField.classify(b.global_position).kind != "goal", "arranca afuera del arco")
	f.set_move(Vector2(0, -1), false)
	var goals := 0
	for i in 20:
		await _frames(1, [f], b)
		if FutbolField.classify(b.global_position).kind == "goal":
			goals += 1
	assert_eq(goals, 0, "frames con la pelota dentro del arco")

func test_soltar_contra_la_red_no_hunde_la_pelota() -> void:
	_field()
	var b := _ball()
	b.place(Vector3(0, 0, 0))
	var f := _player(Vector3(20.6, 0, 3.4), Vector2(-1, 0))
	b.take(f)
	await _frames(1, [f], b)
	f.set_move(Vector2(0, -1), false)
	await _frames(20, [f], b)
	f.set_move(Vector2.ZERO, false)
	b.release()
	await _frames(60, [f], b)
	assert_true(b.global_position.y > 0.0, "la pelota no se hundió (y=%.2f)" % b.global_position.y)

func test_get_velocity_es_la_del_duenio_si_la_lleva() -> void:
	_field()
	var b := _ball()
	var f := _player(Vector3(0, 0, 0), Vector2(1, 0))
	b.place(Vector3(0.7, 0, 0))
	b.take(f)
	f.set_move(Vector2(1, 0), false)
	await _frames(3, [f], b)
	assert_true(b.get_velocity().distance_to(f.velocity) < 0.01)
	b.kick(Vector3(5, 0, 0), f)
	assert_eq(b.get_velocity(), b.linear_velocity)

func test_duenio_liberado_suelta_la_pelota() -> void:
	var b := _ball()
	var o := FakeOwner.new()
	add_child(o)
	b.take(o)
	o.free()
	b.carry_step(1.0 / 60.0)
	assert_eq(b.owner_player, null)
	assert_false(b.freeze)

func test_el_futbolista_pasa_a_traves_de_la_pelota_suelta() -> void:
	_field()
	var b := _ball()
	b.place(Vector3(0, 0, 0))
	b.release()
	var f := _player(Vector3(-2, 0, 0), Vector2(1, 0))
	f.set_move(Vector2(1, 0), false)
	await _frames(45, [f], b)
	assert_true(f.global_position.x > 2.0, "no lo frenó la pelota (x=%.2f)" % f.global_position.x)

func test_la_pelota_pateada_rebota_en_un_futbolista() -> void:
	_field()
	var b := _ball()
	var f := _player(Vector3(3, 0, 0), Vector2(-1, 0))
	b.place(Vector3(0, 0, 0))
	# Un cuerpo recién creado y movido sigue un paso de física en el origen (donde
	# está la pelota): se espera a que se asiente, como en el juego.
	for i in 2:
		await get_tree().physics_frame
	b.kick(Vector3(10, 0, 0), null)
	await _frames(40, [f], b)
	assert_true(b.global_position.x < 3.0, "la frenó el futbolista (x=%.2f)" % b.global_position.x)

## Un pase a pass_speed(d) llega a la distancia d con poca velocidad de sobra
## (2 a 4,5 m/s; a 5 m sale a la mínima de 8 m/s y sobra algo más).
func test_el_pase_llega_a_su_distancia() -> void:
	_floor()
	var dists := [5.0, 10.0, 18.0, 25.0]
	var balls := []
	for i in dists.size():
		var b := _ball()
		b.place(Vector3(-20, 0, i * 3.0))
		b.kick(Vector3(PassLogic.pass_speed(dists[i]), 0, 0), null)
		balls.append(b)
	var residual := [-1.0, -1.0, -1.0, -1.0]
	for f in 60 * 4:
		await get_tree().physics_frame
		for i in dists.size():
			if residual[i] < 0.0 and balls[i].global_position.x + 20.0 >= dists[i]:
				residual[i] = balls[i].linear_velocity.length()
	for i in dists.size():
		assert_true(residual[i] > 0.0, "llega a %d m" % dists[i])
		var hi := 6.0 if dists[i] < 8.0 else 4.5
		assert_true(residual[i] < hi, "a %d m sobra %.1f m/s" % [dists[i], residual[i]])
		if dists[i] >= 10.0:
			assert_true(residual[i] >= 1.5, "a %d m no llega muerta (%.1f m/s)" % [dists[i], residual[i]])
