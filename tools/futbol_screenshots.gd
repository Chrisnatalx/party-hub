## Capturas reales del Fútbol en la tele (necesita display: xvfb-run, sin --headless).
## Arranca main.gd, mete 8 humanos falsos por Session.handle_message (que van hacia la
## pelota y pasan o tiran), elige Fútbol con la tecla 2, lo arranca con Enter y guarda:
## lobby, saque inicial, juego, 8 humanos amontonados, gol, córner/lateral y final.
## Con cada captura imprime la altura en px de un futbolista (pies a cabeza) y, en
## juego, los FPS y draw calls (indicativo: xvfb no es la PC del usuario).
## Corre main.gd de verdad: abre los puertos 8080 y 8081, así que no puede haber otro
## Party Hub corriendo (si no, falla al escuchar y la captura del lobby muestra el error).
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##        -s res://tools/futbol_screenshots.gd -- /carpeta/de/salida
extends SceneTree

var out := "."
var main: Node
var game: PartyGame
var _t := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	main = load("res://main.gd").new()
	root.add_child(main)
	_run.call_deferred()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var path := "%s/futbol-%s.png" % [out, name]
	var err := root.get_texture().get_image().save_png(path)
	print("captura: ", path, " err=", err, _player_px())

## Altura en pantalla (px, a la resolución de la ventana) de los humanos visibles:
## de los pies (y=0) a la coronilla (y=1,92) proyectados con la cámara actual.
func _player_px() -> String:
	if game == null or not is_instance_valid(game) or game.hud == null:
		return ""
	var cam: Camera3D = game.hud.camera
	var scale := float(root.get_texture().get_image().get_height()) / cam.get_viewport().get_visible_rect().size.y
	var hs := []
	for id in game.human_slot:
		var p: Vector3 = game.footballers[game.human_slot[id]].global_position
		var a := cam.unproject_position(Vector3(p.x, 0.0, p.z))
		var b := cam.unproject_position(Vector3(p.x, 1.92, p.z))
		if cam.get_viewport().get_visible_rect().has_point(a):
			hs.append(snappedf((a.y - b.y) * scale, 0.1))
	hs.sort()
	return " | altura px humanos visibles: %s (cámara y=%.1f)" % [hs, cam.global_position.y]

## FPS y draw calls promedio durante seconds.
func _perf(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	var frames := 0
	var draws := 0
	var prims := 0
	while Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await process_frame
		frames += 1
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	print("rendimiento: %.1f FPS, %d draw calls/frame, %d primitivas/frame (%d frames, %d futbolistas)" % [
		frames / secs, draws / maxi(frames, 1), prims / maxi(frames, 1), frames, game.footballers.size()])

func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	main._unhandled_input(ev)

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

## Espera hasta que cond() sea verdadero (o pasen seconds). Devuelve si se cumplió.
func _wait_until(cond: Callable, seconds: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < seconds * 1000.0:
		if cond.call():
			return true
		await physics_frame
	return false

## Humanos falsos: por equipo, el más cercano a la pelota va a buscarla; los demás
## acompañan unos metros detrás de la pelota en su carril. Con la pelota, van hacia
## el arco rival; lejos pasan de vez en cuando y cerca del arco tiran.
func _drive_humans() -> void:
	if game == null or not is_instance_valid(game) or game.ball == null:
		return
	_t += 1.0
	var bp: Vector3 = game.ball.global_position
	var chaser := {}
	for id in game.human_slot:
		var f: Footballer = game.footballers[game.human_slot[id]]
		var d := Vector2(bp.x - f.global_position.x, bp.z - f.global_position.z).length()
		if not chaser.has(f.team) or d < chaser[f.team][1]:
			chaser[f.team] = [id, d]
	for id in game.human_slot:
		var f: Footballer = game.footballers[game.human_slot[id]]
		var att := float(FutbolRules.attack_sign(f.team))
		var has_ball: bool = game.ball.owner_player == f
		var goal_dist := absf(att * FutbolField.HALF_L - f.global_position.x)
		var to: Vector2
		if has_ball:
			to = Vector2(att * FutbolField.HALF_L - f.global_position.x, -f.global_position.z * 0.5)
		elif chaser[f.team][0] == id:
			to = Vector2(bp.x - f.global_position.x, bp.z - f.global_position.z)
		else:
			var lane := (float(f.slot % 5) - 2.0) * 5.0
			var spot := Vector2(clampf(bp.x - att * 5.0, -16.0, 16.0), lane)
			to = spot - Vector2(f.global_position.x, f.global_position.z)
		var dir := to.normalized() if to.length() > 0.5 else Vector2.ZERO
		var a := false
		var b := false
		if has_ball:
			a = goal_dist > 12.0 and int(_t + id * 7) % 120 == 0
			b = goal_dist <= 12.0 and int(_t + id) % 40 < 20
		elif chaser[f.team][0] == id:
			a = to.length() < 1.2 and int(_t + id) % 30 == 0
		main.session.handle_message(100 + id, {"t": "input", "x": dir.x, "y": dir.y, "a": a, "b": b})

func _run() -> void:
	await _wait(1.0)
	for i in 8:
		main.session.handle_message(101 + i, {"t": "join", "name": ["Ana", "Beto", "Caro", "Dani", "Eli", "Fede", "Gabi", "Hugo"][i], "token": ""})
	_key(KEY_2)
	await _wait(0.5)
	var lobby_path := "%s/futbol-lobby.png" % out
	await process_frame
	print("captura: ", lobby_path, " err=", root.get_texture().get_image().save_png(lobby_path))
	_key(KEY_ENTER)
	game = main.session.current_game
	physics_frame.connect(_drive_humans)
	await _wait(0.8)
	await _shot("a-saque")
	await _wait(5.0)
	await _shot("b-juego")
	await _perf(5.0)
	# 8 humanos amontonados alrededor de la pelota (se dejan de manejar un momento).
	physics_frame.disconnect(_drive_humans)
	var bp: Vector3 = game.ball.global_position
	var k := 0
	for id in game.human_slot:
		main.session.handle_message(100 + id, {"t": "input", "x": 0.0, "y": 0.0, "a": false, "b": false})
		var f: Footballer = game.footballers[game.human_slot[id]]
		if game.ball.owner_player == f:
			continue
		var ang := k * TAU / 8.0
		k += 1
		f.place_at(Vector2(clampf(bp.x, -15, 15), clampf(bp.z, -9, 9)) + Vector2(cos(ang), sin(ang)) * (1.3 + (k % 2) * 0.9))
	await _wait(0.25)
	await _shot("b2-amontonados")
	physics_frame.connect(_drive_humans)
	# Gol: se espera uno de verdad; si no llega, se aparta al arquero azul y se patea
	# la pelota desde cerca hacia el arco (solo para tener la captura).
	if not await _wait_until(func(): return game.phase == game.Phase.GOAL, 60.0):
		print("sin gol natural en 60 s: gol forzado")
		var striker: Footballer = game.footballers[game.human_slot[1]]
		for f in game.footballers.values():
			if f.team == "blue" and f.role == "gk":
				f.place_at(Vector2(FutbolField.HALF_L - 2.0, FutbolField.HALF_W - 3.0))
		game.ball.release()
		game.ball.place(Vector3(FutbolField.HALF_L - 3.0, 0.0, 0.0))
		game.ball.kick(Vector3(14, 0, 0), striker)
		await _wait_until(func(): return game.phase == game.Phase.GOAL, 5.0)
	await _wait(0.4)
	await _shot("c-gol")
	# Córner o lateral natural; si no llega, se fuerza un córner.
	var is_set_piece := func(): return game.phase == game.Phase.RESTART and game.restart.get("kind", "") in ["corner", "throw_in"]
	if not await _wait_until(is_set_piece, 60.0):
		print("sin córner/lateral natural en 60 s: córner forzado")
		game.begin_restart("corner", "red", FutbolField.restart_point("corner", Vector3(FutbolField.HALF_L + 1.0, 0.0, FutbolField.HALF_W - 3.0)))
	print("reanudación: ", game.restart.kind)
	await _wait(0.5)
	await _shot("d-%s" % ("corner" if game.restart.get("kind", "") == "corner" else "lateral"))
	# Final: se adelanta el reloj (y se desempata si hace falta).
	if game.rules.score.red == game.rules.score.blue:
		game.rules.score.red += 1
	game.rules.elapsed = FutbolRules.MATCH_SECONDS - 0.2
	await _wait_until(func(): return game.phase == game.Phase.FINISHED, 10.0)
	await _wait(1.0)
	await _shot("e-final")
	physics_frame.disconnect(_drive_humans)
	quit()
