## Tests de las ubicaciones de saques (sin física).
extends TestCase

func _f(slot: int, team: String, role: String, human_id: int, pos: Vector2) -> Footballer:
	var f := Footballer.new()
	f.setup({"slot": slot, "team": team, "role": role, "number": slot, "human_id": human_id, "name": "N%d" % slot, "ring": "#ffffff" if human_id != -1 else ""})
	f.position = Vector3(pos.x, Footballer.HEIGHT_Y, pos.y)
	add_child(f)
	return f

func test_lugar_libre_lejos_dentro_y_sin_pisar() -> void:
	var placed := [Vector2(15, 12)]
	for i in 9:  # más de los que entran en el anillo de la esquina
		var p := FutbolPlacement.free_spot(Vector2(19.5, 12.5), Vector2(1, 1), 4.2, placed)
		assert_true(p.distance_to(Vector2(19.5, 12.5)) >= 4.19, "lejos de la pelota")
		assert_true(absf(p.x) <= FutbolField.HALF_L and absf(p.y) <= FutbolField.HALF_W, "dentro de la cancha")
		assert_false(placed.any(func(q): return q.distance_to(p) < FutbolPlacement.SPACING), "no pisa a otro")
		placed.append(p)

func test_saque_inicial_rival_lejos_y_en_su_mitad() -> void:
	var me := {"slot": 9, "team": "blue", "role": "fwd", "pos": Vector2.ZERO}
	var p := FutbolPlacement.kickoff_spot(me, "red", 4.2, [Vector2.ZERO])
	assert_true(p.length() >= 4.19)
	assert_true(p.x >= 0.0, "Azul en su mitad (+X)")

func test_saca_el_humano_cercano_si_no_la_ia() -> void:
	var gk := _f(0, "red", "gk", -1, Vector2(-19, 0))
	var hu := _f(4, "red", "fwd", 7, Vector2(0, 8))
	var ai := _f(3, "red", "mid", -1, Vector2(2, 12))
	_f(6, "blue", "def", -1, Vector2(1, 12.5))
	var all := [gk, hu, ai]
	assert_eq(FutbolPlacement.pick_taker("throw_in", "red", Vector2(1, 12.7), all), hu)
	hu.global_position.z = -12.0  # a más de 10 m
	assert_eq(FutbolPlacement.pick_taker("throw_in", "red", Vector2(1, 12.7), all), ai)
	assert_eq(FutbolPlacement.pick_taker("goal_kick", "red", Vector2(-18, 0), all), gk)

func test_equipo_sin_ia_de_campo_saca_el_humano_aunque_este_lejos() -> void:
	var gk := _f(0, "red", "gk", -1, Vector2(-19, 0))
	var hu := _f(4, "red", "fwd", 7, Vector2(-10, -12))
	assert_eq(FutbolPlacement.pick_taker("throw_in", "red", Vector2(10, 12.7), [gk, hu]), hu)

func test_el_que_saca_mira_hacia_adentro() -> void:
	assert_eq(FutbolPlacement.restart_facing("throw_in", "red", Vector2(3, 12.7)), Vector2(0, -1))
	assert_true(FutbolPlacement.restart_facing("corner", "red", Vector2(19.5, -12.5)).dot(Vector2(-1, 1)) > 0.0)
	assert_eq(FutbolPlacement.restart_facing("free_kick", "blue", Vector2(3, 2)), Vector2(-1, 0))
