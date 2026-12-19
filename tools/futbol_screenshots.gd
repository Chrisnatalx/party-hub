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
## Otra resolución, solo el saque: xvfb-run -a -s "-screen 0 1440x900x24" godot --path . \
##        --rendering-driver opengl3 --resolution 1440x900 -s res://tools/futbol_screenshots.gd -- /carpeta saque
extends SceneTree

var out := "."
var only_kickoff := false  # segundo argumento "saque": solo esa captura (otras resoluciones)
var main: Node
var game: PartyGame
var _t := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	only_kickoff = args.size() > 1 and args[1] == "saque"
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

func _human_spots() -> Array:
	var out := []
	for id in game.human_slot:
		var p: Vector3 = game.footballers[game.human_slot[id]].global_position
		out.append(Vector2(snappedf(p.x, 0.1), snappedf(p.z, 0.1)))
	return out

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

## Espera tiempo de JUEGO (frames de física): con xvfb los FPS son bajos y el
## tiempo real no alcanza para que pase algo.
func _wait_physics(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame

## Como _wait_until pero contando tiempo de juego.
func _wait_until_physics(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * Engine.physics_ticks_per_second):
		if cond.call():
			return true
		await physics_frame
	return cond.call()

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
			# Carriles distintos por jugador y un vaivén, para que no quede una formación quieta.
			var lane := (float(f.slot % 5) - 2.0) * 5.0 + sin(_t / 50.0 + f.slot) * 2.5
			var spot := Vector2(clampf(bp.x - att * (1.0 + (f.slot % 3) * 4.0), -16.0, 16.0), lane)
			to = spot - Vector2(f.global_position.x, f.global_position.z)
		var dir := to.normalized() if to.length() > 0.5 else Vector2.ZERO
		var a := false
		var b := false
		if has_ball:
			a = goal_dist > 12.0 and int(_t + id * 7) % 50 == 0  # pasa seguido: la pelota circula
			b = goal_dist <= 12.0 and int(_t + id) % 40 < 20
		elif chaser[f.team][0] == id:
			a = to.length() < 1.2 and int(_t + id) % 90 == 0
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
	await _wait_physics(0.8)
	var size := root.get_texture().get_size()
	await _shot("a-saque" if not only_kickoff else "a-saque-%dx%d" % [size.x, size.y])
	if only_kickoff:
		quit()
		return
	# Juego: 8 s de juego después del saque (no la formación inicial).
	await _wait_until_physics(func(): return game.phase == game.Phase.PLAY, 5.0)
	var before := _human_spots()
	await _wait_physics(8.0)
	print("juego: fase=%s, humanos antes %s, después %s" % [game.Phase.keys()[game.phase], before, _human_spots()])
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
	await _wait_physics(0.25)
	await _shot("b2-amontonados")
	physics_frame.connect(_drive_humans)
	# Gol: se espera uno de verdad (30 s de juego); si no llega, se fuerza: los
	# azules se apartan del arco y un humano rojo patea desde cerca. Se espera a
	# que el juego lo registre (fase GOAL y mensaje) antes de la captura.
	var score0: int = game.rules.score.red + game.rules.score.blue
	if not await _wait_until_physics(func(): return game.phase == game.Phase.GOAL, 30.0):
		print("sin gol natural en 30 s de juego: gol forzado")
		await _wait_until_physics(func(): return game.phase == game.Phase.PLAY, 10.0)
		var striker: Footballer = null
		for id in game.human_slot:
			var f: Footballer = game.footballers[game.human_slot[id]]
			if f.team == "red":
				striker = f
		for f in game.footballers.values():
			if f.team == "blue":
				f.place_at(Vector2(FutbolField.HALF_L - 6.0, FutbolField.HALF_W - 1.0 - f.slot % 5))
		striker.place_at(Vector2(FutbolField.HALF_L - 3.0, 2.0))
		game.ball.release()
		game.ball.place(Vector3(FutbolField.HALF_L - 2.0, 0.0, 0.0))
		game.ball.kick(Vector3(14, 0, 0), striker)
		if not await _wait_until_physics(func(): return game.phase == game.Phase.GOAL, 3.0):
			print("ERROR: el gol forzado no entró")
	await _wait_physics(0.5)
	print("gol: fase=%s marcador %d-%d (antes %d goles) mensaje='%s'" % [game.Phase.keys()[game.phase],
		game.rules.score.red, game.rules.score.blue, score0, game.hud.message()])
	await _shot("c-gol")
	# Córner o lateral natural; si no llega, se fuerza un córner.
	var is_set_piece := func(): return game.phase == game.Phase.RESTART and game.restart.get("kind", "") in ["corner", "throw_in"]
	if not await _wait_until_physics(is_set_piece, 40.0):
		print("sin córner/lateral natural en 40 s de juego: córner forzado")
		game.begin_restart("corner", "red", FutbolField.restart_point("corner", Vector3(FutbolField.HALF_L + 1.0, 0.0, FutbolField.HALF_W - 3.0)))
	print("reanudación: ", game.restart.kind)
	await _wait_physics(0.5)
	await _shot("d-%s" % ("corner" if game.restart.get("kind", "") == "corner" else "lateral"))
	# Final: se adelanta el reloj (y se desempata si hace falta).
	if game.rules.score.red == game.rules.score.blue:
		game.rules.score.red += 1
	game.rules.elapsed = FutbolRules.MATCH_SECONDS - 0.2
	await _wait_until_physics(func(): return game.phase == game.Phase.FINISHED, 10.0)
	await _wait_physics(1.0)
	await _shot("e-final")
	physics_frame.disconnect(_drive_humans)
	quit()
