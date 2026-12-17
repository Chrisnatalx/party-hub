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
