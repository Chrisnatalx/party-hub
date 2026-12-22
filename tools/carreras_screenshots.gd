## Capturas de Carreras con el dibujo de verdad (Forward+), sin celulares: maneja la IA.
## Uso: godot --path . --rendering-method forward_plus -s res://tools/carreras_screenshots.gd -- SALIDA PISTA PERSONAS SEGUNDO[:d|t] ...
## El segundo es de carrera; negativo = presentación. ":d" fuerza un derrape cargado y ":t" un turbo.
extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[2])
	var colors := ["#e53935", "#1e88e5", "#fdd835", "#8e24aa"]
	var names := ["Ana", "Beto", "Caro", "Dani"]
	var g = load("res://games/carreras/carreras.gd").new()
	root.add_child(g)
	g.start(range(n).map(func(i): return {"id": i + 1, "name": names[i], "color": colors[i]}))
	g.set_physics_process(false)
	if args[1] == "voto":
		await _vote(g, args[0])
		quit()
		return
	g.begin_race(args[1])
	g.auto_quality = false
	for k in g.karts:
		k.auto = true
	var now := -float(g.INTRO_TIME)
	for shot in args.slice(3):
		var parts := shot.split(":")
		var until: float = float(parts[0]) + (g.COUNT_TIME if float(parts[0]) >= 0.0 else 0.0)
		while now < until:
			g._physics_process(1.0 / 60.0)
			now += 1.0 / 60.0
		if parts.size() > 1:
			var sim: KartSim = g.karts[0].sim
			if parts[1] == "d":
				sim.drift = 1 if sim.steer >= 0.0 else -1
				sim.charge = KartSim.CHARGE_TIMES[1] * 0.8
			else:
				sim.boost = KartSim.BOOST_TIMES[1]
		for f in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [args[0], shot.replace(":", "")])
		print("captura ", shot)
	quit()

## La votación, con tres personas ya paradas en alguna pista.
func _vote(g, out: String) -> void:
	for q in [[1, 1.0, true], [2, 1.0, false], [3, -1.0, true]]:
		g.on_input(q[0], {"x": q[1], "y": 0.0, "a": false, "b": false})
		g.on_input(q[0], {"x": 0.0, "y": 0.0, "a": q[2], "b": false})
	for i in 60:
		g._physics_process(1.0 / 60.0)
	for f in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + ".png")
