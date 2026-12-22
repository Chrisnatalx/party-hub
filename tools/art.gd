## Fotos para el inicio y la votación: juego de verdad, sin textos encima.
## Uso: godot --path . --rendering-method forward_plus -s res://tools/art.gd -- SALIDA.jpg JUEGO [PISTA SEGUNDO lado,alto,adelante]
extends SceneTree

const COLORS := ["#e53935", "#1e88e5", "#fdd835", "#8e24aa", "#43a047", "#fb8c00", "#00acc1", "#d81b60"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var g = load("res://games/%s/%s.gd" % [a[1], a[1]]).new()
	root.add_child(g)
	RenderingServer.render_loop_enabled = false  # sólo se dibuja la foto
	var n := 1 if a[1] == "carreras" else 8
	g.start(range(n).map(func(i): return {"id": i + 1, "name": "P%d" % (i + 1), "color": COLORS[i]}))
	if a[1] == "carreras":
		await _race(g, a)
	else:
		var t := float(a[2]) if a.size() > 2 else 4.0
		g.set_physics_process(true)
		for i in int(t * 60.0):
			if i % 40 == 0:
				for id in range(1, n + 1):
					var d := Vector2.from_angle(randf() * TAU)
					g.on_input(id, {"x": d.x, "y": d.y, "a": i % 80 == 0, "b": false})
			await physics_frame
	_hide_text(g, a[1] != "carreras")
	if a[1] != "carreras" and a.size() > 3:
		_stage(g, a[3].split_floats(","))
	RenderingServer.render_loop_enabled = true
	for f in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(a[0], 0.88)
	print("foto ", a[0])
	quit()

func _hide_text(node: Node, layers: bool) -> void:
	for c in node.get_children():
		if (c is CanvasLayer and layers) or c is Label3D or c is Label:
			c.visible = false
		else:
			_hide_text(c, layers)

## Cámara baja y luz de atardecer para los juegos con cámara fija: ojo, mirada, lente.
func _stage(g: Node, q: PackedFloat64Array) -> void:
	g.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]))
	cam.fov = q[6]
	cam.make_current()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("1b1a4b")
	sky.sky_horizon_color = Color("ff7a59")
	sky.ground_bottom_color = Color("120f2e")
	sky.ground_horizon_color = Color("ff7a59")
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.glow_enabled = true
	e.glow_intensity = 0.6
	cam.environment = e
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffb27a")
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.rotation = Vector3(-0.45, 2.3, 0)
	root.add_child(sun)

## Los karts recién largados, vistos de adelante (o de donde se pida respecto del primero).
func _race(g, a: PackedStringArray) -> void:
	g.set_physics_process(false)
	g.begin_race(a[2])
	g.auto_quality = false
	for k in g.karts:
		k.auto = true
	for i in int((g.INTRO_TIME + g.COUNT_TIME + float(a[3])) * 60.0):
		g._physics_process(1.0 / 60.0)
	for f in 8:
		await process_frame
	g.set_process(false)
	g._ui.get_children().map(func(c): c.visible = c == g.views[0])
	var v: RaceView = g.views[0]
	v.hud.visible = false
	var o := a[4].split_floats(",")
	var lead = g.karts[0].sim
	for k in g.karts:
		if k.sim.progress > lead.progress:
			lead = k.sim
	var s: float = lead.s + o[2]
	var eye: Vector3 = g.track.point(s, o[0]) + Vector3.UP * o[1]
	var look: Vector3 = g.track.at(s - signf(o[2]) * 13.0) + Vector3.UP * 1.6
	v.camera.look_at_from_position(eye, look)
	v.camera.fov = 58.0
