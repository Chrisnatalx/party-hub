## Tests del armado de equipos del Fútbol.
extends TestCase

func _h(id: int) -> Dictionary:
	return {"id": id, "name": "J%d" % id, "color": "#ffffff"}

func _humans(team: Array) -> Array:
	var ids: Array = team.filter(func(s): return s.human_id != -1).map(func(s): return s.human_id)
	ids.sort()
	return ids

func test_cada_equipo_tiene_arquero_ia_y_4_de_campo() -> void:
	var t := FutbolTeams.build([_h(1), _h(2)])
	for key in ["red", "blue"]:
		var team: Array = t[key]
		assert_eq(team.size(), 5)
		assert_eq(team[0].role, "gk")
		assert_eq(team[0].human_id, -1)
		assert_eq(team.map(func(s): return s.role), ["gk", "def", "mid", "mid", "fwd"])
		assert_eq(team.map(func(s): return s.number), [1, 2, 6, 8, 9])

func test_humanos_alternan_y_un_solo_humano_va_a_rojo() -> void:
	assert_eq(_humans(FutbolTeams.build([_h(1)]).red), [1])
	var t := FutbolTeams.build([_h(1), _h(2), _h(3)])
	assert_eq(_humans(t.red), [1, 3])
	assert_eq(_humans(t.blue), [2])

func test_humanos_ocupan_primero_delantero_y_medios() -> void:
	var t := FutbolTeams.build([_h(1)])
	var me: Dictionary = t.red.filter(func(s): return s.human_id == 1)[0]
	assert_eq(me.role, "fwd")
	assert_eq(me.name, "J1")
	assert_eq(me.ring, "#ffffff")

func test_ocho_humanos_llenan_todos_los_de_campo() -> void:
	var hs := []
	for i in range(1, 9):
		hs.append(_h(i))
	var t := FutbolTeams.build(hs)
	assert_eq(_humans(t.red).size(), 4)
	assert_eq(_humans(t.blue).size(), 4)

func test_ia_se_llama_por_numero_y_sin_aro() -> void:
	var t := FutbolTeams.build([_h(1)])
	assert_eq(t.blue[4].name, "CPU 9")
	assert_eq(t.blue[4].ring, "")

func test_slots_tienen_id_unico_y_equipo() -> void:
	var t := FutbolTeams.build([_h(1), _h(2)])
	var ids := {}
	for s in t.red + t.blue:
		ids[s.slot] = true
	assert_eq(ids.size(), 10)
	assert_eq(t.red[0].team, "red")
	assert_eq(t.blue[0].team, "blue")

func test_mas_de_8_humanos_ignora_el_sobrante() -> void:
	var hs := []
	for i in range(1, 11):
		hs.append(_h(i))
	var t := FutbolTeams.build(hs)
	assert_eq(_humans(t.red).size() + _humans(t.blue).size(), 8)

func test_siete_humanos_rojo_ocupa_fwd_mid_mid_def_en_orden() -> void:
	var hs := []
	for i in range(1, 8):
		hs.append(_h(i))
	var t := FutbolTeams.build(hs)
	var roles := []
	for id in [1, 3, 5, 7]:
		roles.append(t.red.filter(func(s): return s.human_id == id)[0].role)
	assert_eq(roles, ["fwd", "mid", "mid", "def"])

func test_ocho_humanos_el_arquero_sigue_siendo_ia() -> void:
	var hs := []
	for i in range(1, 9):
		hs.append(_h(i))
	var t := FutbolTeams.build(hs)
	assert_eq(t.red[0].human_id, -1)
	assert_eq(t.blue[0].human_id, -1)

func test_human_ids_by_team_en_orden_de_asignacion() -> void:
	var hs := []
	for i in range(1, 8):
		hs.append(_h(i))
	var ids := FutbolTeams.human_ids_by_team(FutbolTeams.build(hs))
	assert_eq(ids.red, [1, 3, 5, 7])
	assert_eq(ids.blue, [2, 4, 6])
