## Partido IA contra IA acelerado (sin humanos): juega de verdad, hay goles y saques,
## termina una sola vez, sin errores y sin que la pelota atraviese el piso.
##
## Aceleración: Engine.time_scale = 4 con 240 ticks/s (el paso de física queda igual
## que a 60 ticks/s y velocidad normal) y hasta 64 pasos por frame: rinde ~3,3× (un
## partido entero, 240 s de reloj, tardó ~74 s reales). Es demasiado para sumarlo a
## una suite con watchdog de 180 s reales (el watchdog ignora time_scale). Por eso, SOLO en este test, se juegan de verdad los primeros
## PLAY_CLOCK segundos de reloj (y hasta que haya al menos un gol y un saque) y
## después se adelanta el reloj escribiendo rules.elapsed = MATCH_SECONDS - TAIL_CLOCK:
## el final (y el gol de oro si va empatado) también se juega de verdad (~31 s reales).
## Si en REAL_LIMIT_MS no hubo gol o no terminó, falla como aserción, no por el watchdog.
## El runner restaura time_scale, ticks y pasos por frame después de cada test.
extends TestCase

const Futbol := preload("res://games/futbol/futbol.gd")
const PLAY_CLOCK := 90.0      # segundos de reloj jugados sin adelantar
const TAIL_CLOCK := 10.0      # segundos de reloj que quedan después de adelantar
const REAL_LIMIT_MS := 45000

func test_partido_ia_vs_ia_termina_con_goles() -> void:
	var g: PartyGame = Futbol.new()
	add_child(g)
	g.rng.seed = 7
	var results := []
	g.finished.connect(func(r): results.append(r))
	var old := [Engine.time_scale, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame]
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = 4.0
	g.start([])  # sin humanos: 10 IA
	var t0 := Time.get_ticks_msec()
	var min_y := INF
	var restarts := 0
	var kickoffs := 0
	var prev_phase = g.phase
	var jumped := false
	var played_clock := 0.0
	while results.is_empty() and Time.get_ticks_msec() - t0 < REAL_LIMIT_MS:
		await get_tree().physics_frame
		min_y = minf(min_y, g.ball.global_position.y)
		if g.phase != prev_phase:
			if g.phase == g.Phase.RESTART:
				restarts += 1
			elif g.phase == g.Phase.KICKOFF:
				kickoffs += 1
			prev_phase = g.phase
		var goals: int = g.rules.score.red + g.rules.score.blue
		if not jumped and g.rules.elapsed >= PLAY_CLOCK and goals >= 1 and restarts >= 1:
			jumped = true
			played_clock = g.rules.elapsed
			g.rules.elapsed = maxf(g.rules.elapsed, FutbolRules.MATCH_SECONDS - TAIL_CLOCK)
	# Unos frames más: finished no se repite.
	for i in 120:
		await get_tree().physics_frame
	var real_ms := Time.get_ticks_msec() - t0
	Engine.time_scale = old[0]
	Engine.physics_ticks_per_second = old[1]
	Engine.max_physics_steps_per_frame = old[2]
	print("    partido IA: %d ms reales, %.0f s de reloj jugados antes de adelantar, %s, gol de oro: %s, saques: %d, saques del medio: %d, pelota y mín.: %.2f" \
		% [real_ms, played_clock, g.rules.score, g.rules.golden_goal, restarts, kickoffs, min_y])
	assert_true(jumped, "jugó %d s de reloj con gol y saque antes de adelantar" % int(PLAY_CLOCK))
	assert_eq(results.size(), 1, "terminó una sola vez")
	assert_true(g.rules.over, "reglas terminadas")
	assert_true(g.rules.score.red + g.rules.score.blue >= 1, "hubo al menos un gol")
	assert_true(restarts >= 1, "hubo al menos un saque (lateral, córner, arco o falta)")
	assert_true(kickoffs >= 1, "hubo saque del medio después de un gol")
	if not results.is_empty():
		assert_eq(results[0], [], "sin humanos, resultados vacíos")
	assert_true(min_y >= -0.5, "la pelota nunca bajó de y = -0.5 (mín. %.2f)" % min_y)
