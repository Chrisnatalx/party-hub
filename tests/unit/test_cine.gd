## Tests de la prueba "Bosque de cine": mando girado con la cámara y encuadre del grupo.
extends TestCase

func test_forward_on_the_stick_walks_away_from_the_camera() -> void:
	var d := CineView.to_world(Vector2(0, -1))
	assert_true(d.distance_to(Vector2(CineView.AHEAD.x, CineView.AHEAD.z)) < 0.001)

func test_right_on_the_stick_is_right_on_screen() -> void:
	var right := CineView.AHEAD.cross(Vector3.UP)
	assert_true(CineView.to_world(Vector2(1, 0)).distance_to(Vector2(right.x, right.z)) < 0.001)

func test_the_stick_keeps_its_strength() -> void:
	assert_true(absf(CineView.to_world(Vector2(0.3, 0.4)).length() - 0.5) < 0.001)

func test_the_camera_opens_when_the_group_splits() -> void:
	assert_eq(CineView.distance_for(Vector3.ZERO), CineView.NEAR)
	assert_true(CineView.distance_for(Vector3(6, 0, 3)) > 14.0)
	assert_eq(CineView.distance_for(Vector3(90, 0, 90)), CineView.FAR)

func test_4k_draws_at_1080_and_a_small_window_as_is() -> void:
	const Cine := preload("res://games/cine/cine.gd")
	assert_eq(Cine.scale_for(3, 2160.0), 0.5)
	assert_eq(Cine.scale_for(3, 720.0), 1.0)
	assert_true(Cine.scale_for(0, 1080.0) < 0.7)

func test_furniture_leaves_path_and_lanterns_free_and_goes_away() -> void:
	var before := ValleyMap.solids().size()
	var w := CineWorld.new()
	var extra := w._furniture()
	ValleyMap.furnish(extra)
	assert_true(extra.size() > 25, "hay bosque: %d" % extra.size())
	assert_eq(ValleyMap.solids().size(), before + extra.size())
	for q in extra:
		assert_true(absf(q[0].y - ValleyMap.path_z(q[0].x)) >= 5.0)
		for l in ValleyMap.LANTERNS:
			assert_true(q[0].distance_to(l) >= 5.2)
	ValleyMap.furnish([])
	assert_eq(ValleyMap.solids().size(), before, "el capítulo 1 queda como estaba")
	w.free()

func test_bots_light_every_lantern_and_the_trial_ends() -> void:
	for people in [1, 4]:
		var g = preload("res://games/cine/cine.gd").new()
		add_child(g)
		g.set_physics_process(false)
		g.set_process(false)
		g.start(range(6 if people == 4 else 1).map(func(i): return {"id": i + 1, "name": "J", "color": "#e53935"}))
		assert_eq(g.players.size(), people, "juegan hasta cuatro")
		var ch := {}
		for i in people:
			ch[i + 1] = i
		g.begin(ch)
		g.sim.rng.seed = 5
		for h in g.sim.heroes:
			h.auto = true
		var t := 0
		while g.phase == g.Phase.PLAY and t < 60 * 240:
			g._physics_process(1.0 / 60.0)
			if t % 20 == 0:
				g._process(1.0 / 60.0)
			t += 1
		assert_eq(g.phase, g.Phase.DONE, "%d: terminó en %d s" % [people, t / 60])
		print("cine con ", people, ": ", t / 60, " s")
		g.free()
