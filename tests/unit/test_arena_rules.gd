## Tests de las reglas del Arena (sin física).
extends TestCase

func test_ultimo_en_pie_gana_la_ronda() -> void:
	var r := ArenaRules.new([1, 2, 3])
	r.start_round()
	r.eliminate(1)
	assert_false(r.round_over)
	r.eliminate(3)
	assert_true(r.round_over)
	assert_eq(r.last_round_winner, 2)
	assert_eq(r.scores[2], 1)

func test_eliminar_tras_fin_de_ronda_se_ignora() -> void:
	var r := ArenaRules.new([1, 2])
	r.start_round()
	r.eliminate(1)
	r.eliminate(2)
	assert_eq(r.scores[2], 1)
	assert_eq(r.rounds_played, 1)

func test_partida_termina_al_llegar_a_3() -> void:
	var r := ArenaRules.new([1, 2])
	for i in 3:
		assert_false(r.is_match_over())
		r.start_round()
		r.eliminate(1)
	assert_true(r.is_match_over())

func test_ranking_con_empates_comparte_puesto() -> void:
	var r := ArenaRules.new([1, 2, 3])
	r.scores = {1: 1, 2: 3, 3: 1}
	assert_eq(r.ranking(), [
		{"id": 2, "place": 1, "score": 3},
		{"id": 1, "place": 2, "score": 1},
		{"id": 3, "place": 2, "score": 1},
	])

func test_tiempo_agotado_es_empate_sin_puntos() -> void:
	var r := ArenaRules.new([1, 2])
	r.start_round()
	r.timeout_round()
	assert_true(r.round_over)
	assert_eq(r.last_round_winner, -1)
	assert_eq(r.scores, {1: 0, 2: 0})

func test_practica_un_jugador_termina_tras_3_caidas() -> void:
	var r := ArenaRules.new([1])
	assert_true(r.practice)
	for i in 3:
		assert_false(r.is_match_over())
		r.start_round()
		r.eliminate(1)
		assert_true(r.round_over)
	assert_true(r.is_match_over())

func test_limite_de_rondas_evita_partida_infinita() -> void:
	var r := ArenaRules.new([1, 2])
	for i in ArenaRules.MAX_ROUNDS:
		r.start_round()
		r.timeout_round()
	assert_true(r.is_match_over())
