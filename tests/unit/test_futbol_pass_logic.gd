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

func test_sin_joystick_va_al_mas_cercano_hacia_adelante() -> void:
	var mates := [_m(1, 3, 1.7), _m(2, 20, 0)]
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2.ZERO, Vector2(1, 0), mates), 1)

func test_sin_joystick_solo_hay_compañeros_atras() -> void:
	var mates := [_m(1, -5, 0), _m(2, -10, 2)]
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2.ZERO, Vector2(1, 0), mates), -1)

func test_error_del_tiro_crece_con_la_sobrecarga() -> void:
	var a := PassLogic.shot_target(20.0, 0.0, 0.5, 0.0)
	var b := PassLogic.shot_target(20.0, 0.0, 0.5, 1.0)
	assert_eq(a.z, b.z)
	var c := PassLogic.shot_target(20.0, 0.0, 1.0, 0.0)
	var d := PassLogic.shot_target(20.0, 0.0, 1.0, 1.0)
	assert_true(absf(d.z - c.z) > 1.0)
	var e := PassLogic.shot_target(20.0, 0.0, 0.95, 0.0)
	assert_true(absf(e.z) < absf(c.z))

func _polar(deg: float, dist: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * dist

func test_tie_break_no_depende_del_orden_de_la_lista() -> void:
	var a := _m(1, 20, 0)
	var b := {"id": 2, "pos": _polar(4.0, 6.0)}
	var c := {"id": 3, "pos": _polar(8.0, 3.0)}
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), [a, b, c]), 2)
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), [c, b, a]), 2)

func test_3_grados_contra_0_gana_el_mas_cercano() -> void:
	var mates := [_m(1, 20, 0), {"id": 2, "pos": _polar(3.0, 6.0)}]
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), mates), 2)

func test_borde_del_cono() -> void:
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), [{"id": 1, "pos": _polar(40.0, 10.0)}]), 1)
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), [{"id": 1, "pos": _polar(50.0, 10.0)}]), -1)

func test_misma_distancia_gana_el_id_menor() -> void:
	var mates := [_m(5, 10, 0), _m(2, 10, 0)]
	assert_eq(PassLogic.pick_receiver(Vector2.ZERO, Vector2(1, 0), Vector2(1, 0), mates), 2)
