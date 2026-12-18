## Tests de las reglas del Fútbol (sin física).
extends TestCase

## La pausa del reloj (festejo y preparación de saques) la decide futbol.gd:
## test_futbol_game.gd :: test_reloj_parado_en_gol_y_preparando_saque.
func test_reloj_muestra_minutos() -> void:
	var r := FutbolRules.new()
	r.tick(120.0)
	assert_eq(r.display_minute(), 45)
	r.tick(60.0)
	assert_eq(r.display_minute(), 67)

func test_fin_con_ganador() -> void:
	var r := FutbolRules.new()
	r.goal("blue")
	r.tick(FutbolRules.MATCH_SECONDS)
	assert_true(r.over)
	assert_eq(r.winner(), "blue")
	assert_eq(r.display_minute(), 90)

func test_empate_pasa_a_gol_de_oro_y_el_gol_termina() -> void:
	var r := FutbolRules.new()
	r.tick(FutbolRules.MATCH_SECONDS + 5.0)
	assert_false(r.over)
	assert_true(r.golden_goal)
	r.goal("red")
	assert_true(r.over)
	assert_eq(r.winner(), "red")

func test_despues_del_final_no_cuenta_nada() -> void:
	var r := FutbolRules.new()
	r.goal("red")
	r.tick(FutbolRules.MATCH_SECONDS)
	r.goal("blue")
	assert_eq(r.score, {"red": 1, "blue": 0})

func test_lateral_para_el_que_no_la_toco() -> void:
	assert_eq(FutbolRules.restart_for_exit("side", 1, "red"), {"kind": "throw_in", "team": "blue"})

func test_fondo_positivo_toca_atacante_rojo_es_saque_de_arco_azul() -> void:
	assert_eq(FutbolRules.restart_for_exit("end", 1, "red"), {"kind": "goal_kick", "team": "blue"})

func test_fondo_positivo_toca_defensor_azul_es_corner_rojo() -> void:
	assert_eq(FutbolRules.restart_for_exit("end", 1, "blue"), {"kind": "corner", "team": "red"})

func test_fondo_negativo_simetrico() -> void:
	assert_eq(FutbolRules.restart_for_exit("end", -1, "red"), {"kind": "corner", "team": "blue"})
	assert_eq(FutbolRules.restart_for_exit("end", -1, "blue"), {"kind": "goal_kick", "team": "red"})

func test_resultados_por_equipo() -> void:
	var r := FutbolRules.new()
	r.goal("blue")
	r.tick(FutbolRules.MATCH_SECONDS)
	var res := r.results({"red": [1, 3], "blue": [2]})
	assert_eq(res, [{"id": 2, "place": 1}, {"id": 1, "place": 2}, {"id": 3, "place": 2}])

func test_equipo_que_ataca_hacia_x() -> void:
	assert_eq(FutbolRules.attack_sign("red"), 1)
	assert_eq(FutbolRules.attack_sign("blue"), -1)

func test_resultados_en_empate_todos_primero() -> void:
	var r := FutbolRules.new()
	var res := r.results({"red": [1], "blue": [2]})
	assert_eq(res, [{"id": 1, "place": 1}, {"id": 2, "place": 1}])

func test_gol_en_tiempo_reglamentario_no_termina_el_partido() -> void:
	var r := FutbolRules.new()
	r.goal("red")
	assert_false(r.over)
	assert_false(r.golden_goal)
	assert_eq(r.score, {"red": 1, "blue": 0})
