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

## Partida armada y corrida `seconds` con bots, para mirar el dibujo.
func _play(people: int, seconds: float) -> Node:
	var g = preload("res://games/cine/cine.gd").new()
	add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.start(range(people).map(func(i): return {"id": i + 1, "name": "J", "color": "#e53935"}))
	var ch := {}
	for i in people:
		ch[i + 1] = i
	g.begin(ch)
	g.sim.rng.seed = 5
	for h in g.sim.heroes:
		h.auto = true
	for i in int(seconds * 60.0):
		g._physics_process(1.0 / 60.0)
		g._process(1.0 / 60.0)
	return g

func test_the_cape_hangs_and_never_crumples() -> void:
	var g := _play(4, 8.0)
	for h in g.sim.heroes:
		var c: CineHero = g.view._dolls[h]
		assert_eq(c._p.size(), CineHero.COLS * CineHero.ROWS)
		var top: Vector3 = c._p[3]
		var hem: Vector3 = c._p[(CineHero.ROWS - 1) * CineHero.COLS + 3]
		assert_true(is_finite(hem.length()), "sin números rotos")
		assert_true(top.distance_to(hem) > 0.45, "estirada: %.2f" % top.distance_to(hem))
		assert_true(top.distance_to(hem) < 1.1, "no se estira como goma: %.2f" % top.distance_to(hem))
	g.free()

func test_nobody_hides_behind_a_trunk() -> void:
	var g := _play(4, 1.0)
	var folk: PackedVector4Array = g.world._bark_mat.get_shader_parameter("folk")
	for i in 4:
		var h: AdventureBase.Hero = g.sim.heroes[i]
		assert_true(Vector3(folk[i].x, folk[i].y - 1.0, folk[i].z).distance_to(h.p) < 0.5, "los troncos saben dónde está cada persona")
		assert_eq(folk[i].w, 1.0)
	g.free()

func test_only_nearby_ferns_and_pebbles_cast_shadows() -> void:
	var g := _play(1, 3.0)
	var near := 0
	for q in g.world._low:
		var on: bool = q[0].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		near += int(on)
		if g.view.camera.position.distance_to(q[1]) > 28.0:
			assert_true(not on, "lejos no gasta sombra")
	assert_true(near > 0 and near < g.world._low.size() / 2, "%d de %d" % [near, g.world._low.size()])
	g.free()

func test_puddles_stay_off_lanterns() -> void:
	var w := CineWorld.new()
	w._puddles()
	assert_true(w._pools.size() >= 6)
	for q in w._pools:
		assert_true(absf(w._dent(q[0])) < 0.12, "un charco no es un pozo")
		for l in ValleyMap.LANTERNS:
			assert_true(q[0].distance_to(l) > 1.0)
	w.free()
