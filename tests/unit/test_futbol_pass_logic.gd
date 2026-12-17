## Tests de la elección de pase y del objetivo del tiro.
extends TestCase

func _m(id: int, x: float, z: float) -> Dictionary:
	return {"id": id, "pos": Vector2(x, z)}

func test_elige_el_mas_alineado_con_el_joystick() -> void:
	var mates := [_m(1, 10, 0), _m(2, 0, 10), _m(3, -10, 0)]
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(0, 1), Vector2(1, 0), mates), 2)

func test_sin_joystick_usa_la_direccion_de_ataque() -> void:
	var mates := [_m(1, 8, 1), _m(3, -8, 0)]
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2.ZERO, Vector2(1, 0), mates), 1)

func test_fuera_del_cono_o_lejos_no_hay_receptor() -> void:
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), [_m(1, 0, 10)]), -1)
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), [_m(1, 30, 0)]), -1)

func test_a_igual_angulo_gana_el_mas_cercano() -> void:
	var mates := [_m(1, 20, 0), _m(2, 6, 0)]
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), mates), 2)

func test_velocidad_de_pase_acotada() -> void:
	assert_eq(PassLogic.pass_speed(1.0), 8.0)
	assert_eq(PassLogic.pass_speed(100.0), 18.0)
	assert_true(PassLogic.pass_speed(15.0) > PassLogic.pass_speed(5.0))

func test_objetivo_del_tiro_por_lado_del_joystick() -> void:
	assert_true(is_equal_approx(PassLogic.shot_target(20.0, -0.8, 0.5, 0.5).z, -PassLogic.SHOT_SIDE_Z))
	assert_true(is_equal_approx(PassLogic.shot_target(20.0, 0.8, 0.5, 0.5).z, PassLogic.SHOT_SIDE_Z))
	assert_eq(PassLogic.shot_target(20.0, 0.1, 0.5, 0.5).z, 0.0)
	assert_eq(PassLogic.shot_target(20.0, 0.0, 0.5, 0.5).x, 20.0)

func test_tiro_pasado_de_carga_sale_alto() -> void:
	assert_true(PassLogic.shot_target(20.0, 0.0, 0.5, 0.5).y < 2.0)
	assert_true(PassLogic.shot_target(20.0, 0.0, 1.0, 0.5).y > 2.0)

func test_velocidad_de_tiro() -> void:
	assert_eq(PassLogic.shot_speed(0.0), 14.0)
	assert_eq(PassLogic.shot_speed(1.0), 26.0)
