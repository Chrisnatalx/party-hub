## Tests del juego de aventura: guardado, etapas, botones del celular, desconexiones y final.
extends TestCase

const Aventura := preload("res://games/aventura/aventura.gd")
const SAVE := "user://test_aventura.json"

var sent: Array = []
var results: Array = []

func _players(n: int) -> Array:
	return range(n).map(func(i): return {"id": i + 1, "name": "P%d" % (i + 1), "color": "#e5393%d" % i})

func _game(n: int, begin := true, keep := false) -> PartyGame:
	sent.clear()
	results.clear()
	var g = Aventura.new()
	g.saved.path = SAVE
	if not keep:
		g.saved.clear()
	g.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	add_child(g)
	g.finished.connect(func(r): results.append(r))
	g.start(_players(n))
	g.set_physics_process(false)
	if begin:
		var c := {}
		for i in n:
			c[i + 1] = i
		g.begin(c)
	return g

func _step(g, seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		g._physics_process(1.0 / 60.0)

func _exit_tree() -> void:
	AdventureSaveCleaner.clean(SAVE)

class AdventureSaveCleaner:
	static func clean(path: String) -> void:
		var s := AdventureSave.new()
		s.path = path
		s.clear()

func test_arma_el_valle_en_menos_de_3_segundos_y_muestra_la_historia() -> void:
	var t0 := Time.get_ticks_msec()
	var g = _game(8)
	assert_true(Time.get_ticks_msec() - t0 < 3000, "%d ms" % (Time.get_ticks_msec() - t0))
	assert_eq(g.phase, g.Phase.TOUR)
	assert_true(g.hud.story != "")
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	_step(g, 0.1)
	assert_eq(g.phase, g.Phase.TOUR, "recién empezada no se saltea sin querer")
	_step(g, 1.6)
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	_step(g, 0.1)
	assert_eq(g.phase, g.Phase.PLAY)
	assert_eq(sent[-1][1].a, "Saltar")

func test_los_botones_cambian_al_nadar_y_volar() -> void:
	var g = _game(1)
	g._play()
	g.sim._enter(AdventureSim.Step.PEARLS)
	g.sim.heroes[0].p = Vector3(ValleyMap.LAKE.x, -0.6, ValleyMap.LAKE.y)
	_step(g, 0.2)
	assert_eq(sent[-1][1], {"t": "labels", "a": "Subir", "b": "Bucear"})
	g.sim._enter(AdventureSim.Step.FLIGHT)
	_step(g, 0.05)
	assert_eq(sent[-1][1], {"t": "labels", "a": "Pirueta", "b": "Fuego"})
	sent.clear()
	_step(g, 0.5)
	assert_eq(sent.size(), 0, "no los repite en cada cuadro")
	g.on_controller_ready(1)
	assert_eq(sent[0][1].a, "Pirueta", "al reconectar los vuelve a mandar")

func test_guarda_en_cada_mision_y_continua_con_otra_gente() -> void:
	var g = _game(2)
	g._play()
	g.sim.star_got[3] = true
	for i in ValleyMap.LIGHTS.size():
		g.sim.got[i] = true
	_step(g, 0.1)
	assert_eq(g.saved.read(), {"chapter": 0, "step": 1, "stars": [3]})
	g.free()
	g = _game(5, false, true)
	assert_eq(g.phase, g.Phase.MENU)
	_step(g, 1.0)
	g.on_input(4, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	_step(g, 0.1)
	assert_eq(g.phase, g.Phase.PICK)
	assert_eq(sent[-1][1].b, "Cambiar")
	g.begin({1: 0, 2: 1, 3: 2, 4: 3, 5: 4})
	assert_eq(g.phase, g.Phase.PLAY, "sin repetir la historia")
	assert_eq(g.sim.step, 1)
	assert_true(g.sim.star_got.has(3))
	assert_true(g.sim.heroes[0].p.x > 80.0)

func test_empezar_de_nuevo_borra_lo_guardado() -> void:
	var s := AdventureSave.new()
	s.path = SAVE
	s.store(0, 4, [])
	var g = _game(1, false, true)
	_step(g, 1.0)
	g.on_input(1, {"x": 0.0, "y": 1.0, "a": false, "b": false})
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	_step(g, 0.1)
	assert_eq(g.phase, g.Phase.PICK)
	assert_eq(s.read(), {})
	g.begin({1: 0})
	assert_eq(g.sim.step, 0)

func test_un_guardado_roto_no_rompe_nada() -> void:
	for text in ["", "{", "[]", "{\"step\": \"x\"}", "{\"step\": 99}", "{\"step\": -2}", "{\"step\": 0}", "{\"step\": 2, \"chapter\": 0}", "{\"step\": 2, \"chapter\": 99}", "{\"step\": 2, \"chapter\": \"x\"}", "{\"step\": 2, \"stars\": 5}"]:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var s := AdventureSave.new()
		s.path = SAVE
		var got := s.read()
		assert_true(got == {} or got == {"chapter": 0, "step": 2, "stars": []}, "%s -> %s" % [text, got])

func test_quien_se_va_lo_maneja_la_pc_y_sin_nadie_se_pausa() -> void:
	var g = _game(2)
	g._play()
	g.on_player_disconnected(2)
	assert_true(g._heroes[2].auto)
	_step(g, 0.5)
	assert_true(g.sim.time > 0.4)
	g.on_player_disconnected(1)
	var t: float = g.sim.time
	_step(g, 1.0)
	assert_eq(g.sim.time, t)
	g.on_player_reconnected(1)
	_step(g, 0.5)
	assert_true(g.sim.time > t and not g._heroes[1].auto)

func test_al_ganar_muestra_la_tabla_guarda_el_proximo_y_termina_una_vez() -> void:
	var g = _game(3)
	g._play()
	g.sim._enter(AdventureSim.Step.FLIGHT)
	g.sim.dist = AdventureSim.FLY_LENGTH - 0.5
	_step(g, 0.1)
	assert_eq(g.saved.read().step, 7)
	g.sim.boss_phase = 2
	g.sim.boss_mode = "stuck"
	g.sim.boss_hp = 0.0
	_step(g, 0.1)
	assert_eq(g.phase, g.Phase.DONE)
	assert_eq(g.saved.read(), {"chapter": 1, "step": 0, "stars": []}, "otro día sigue desde el capítulo 2")
	_step(g, 7.2)
	assert_eq(g.hud.final.size(), 3)
	_step(g, 30.0)
	assert_eq(results.size(), 1)
	assert_eq(results[0].size(), 3)

func test_al_ganar_se_sigue_viaje_con_los_mismos_personajes() -> void:
	var g = _game(3)
	g._play()
	g.sim.heroes[1].stars = 12
	g.sim._enter(AdventureSim.Step.DONE)
	_step(g, 7.2)
	g.on_input(2, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	assert_eq(g.phase, g.Phase.DONE, "un toque apurado no saltea la tabla")
	_step(g, 2.0)
	g.on_input(2, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	assert_eq(g.phase, g.Phase.TOUR)
	assert_eq(g.chapter, 1)
	assert_true(g.sim is ReefSim and g.view is ReefView and g.world is ReefWorld)
	assert_eq(g.sim.heroes[1].stars, 12)
	assert_eq(g.sim.heroes[2].kind, 2)
	_step(g, 18.0)
	assert_eq(sent[-1][1].a, "Subir")
	assert_eq(results.size(), 0)

func test_se_puede_arrancar_por_cualquier_capitulo() -> void:
	for i in AdventureChapters.all().size():
		var c: Dictionary = AdventureChapters.all()[i]
		assert_eq(c.titles.size(), c.help.size(), c.name)
		assert_eq(c.titles.size(), c.dots.size(), c.name)
		assert_true(ResourceLoader.exists(c.photo), c.photo)
		var s: AdventureBase = c.sim.call()
		assert_eq(s.last_step(), c.titles.size() - 1, c.name)

func test_dibuja_todo_el_arrecife_sin_errores() -> void:
	var t0 := Time.get_ticks_msec()
	var g = _game(2, false)
	g._from = {"chapter": 1, "step": 0, "stars": []}
	g.begin({1: 0, 2: 1})
	assert_true(Time.get_ticks_msec() - t0 < 5000, "armó en %d ms" % (Time.get_ticks_msec() - t0))
	for s in ReefSim.Step.DONE + 1:
		g.sim._enter(s)
		g.view.tour = -1.0
		for i in 30:
			g.sim.tick(1.0 / 60.0)
			g.view.draw(1.0 / 60.0)
		assert_true(g.view.camera.position.is_finite(), "misión %d" % s)
	for q in 4:
		g.set_quality(q)

func test_dibuja_todas_las_dunas_sin_errores() -> void:
	var t0 := Time.get_ticks_msec()
	var g = _game(2, false)
	g._from = {"chapter": 2, "step": 0, "stars": []}
	g.begin({1: 0, 2: 1})
	assert_true(g.sim is DunesSim and g.view is DunesView and g.world is DunesWorld)
	assert_true(Time.get_ticks_msec() - t0 < 5000, "armó en %d ms" % (Time.get_ticks_msec() - t0))
	for s in DunesSim.Step.DONE + 1:
		g.sim._enter(s)
		g.view.tour = -1.0
		for i in 30:
			g.sim.tick(1.0 / 60.0)
			g.view.draw(1.0 / 60.0)
		assert_true(g.view.camera.position.is_finite(), "misión %d" % s)
	for q in 4:
		g.set_quality(q)
	g.free()
	assert_eq(AdventureModels.living().get_shader_parameter("dry"), 0.0, "la arenisca no pasa a otros capítulos")
	assert_true(not AdventureStage.wave.is_valid())

func test_al_dejar_el_arrecife_el_valle_queda_seco() -> void:
	var g = _game(1, false)
	g._from = {"chapter": 1, "step": 0, "stars": []}
	g.begin({1: 0})
	assert_eq(AdventureModels.living().get_shader_parameter("sea"), 1.0)
	g.free()
	assert_eq(AdventureModels.living().get_shader_parameter("sea"), 0.0)

func test_dibuja_todas_las_misiones_sin_errores() -> void:
	var g = _game(2)
	for s in AdventureSim.Step.DONE:
		g.sim._enter(s)
		g.view.tour = -1.0
		for i in 30:
			g.sim.tick(1.0 / 60.0)
			g.view.draw(1.0 / 60.0)
		assert_true(g.view.camera.position.is_finite(), "misión %d" % s)
	for q in 3:
		g.set_quality(q)

func test_la_camara_muestra_a_todo_el_grupo() -> void:
	var before := get_tree().root.size
	get_tree().root.size = Vector2i(1920, 1080)  # como la tele
	var g = _game(4)
	g._play()
	for spread in [[Vector2(-15, 0), Vector2(15, 0)], [Vector2(0, -14), Vector2(0, 14)], [Vector2(-8, 11), Vector2(9, -10)]]:
		for i in 4:
			var q: Vector2 = Vector2(40, 0) + spread[i % 2] + Vector2(i, 0)
			g.sim.heroes[i].p = Vector3(q.x, ValleyMap.height(q.x, q.y), q.y)
			g.sim.heroes[i].v = Vector3.ZERO
		g.sim._group()
		for i in 240:
			g.view.draw(1.0 / 60.0)
		for h in g.sim.heroes:
			assert_eq(h.bubble, 0.0)
			assert_true(g.view.camera.is_position_in_frustum(h.p + Vector3(0, 0.6, 0)), "%s con %s" % [h.p, spread])
	get_tree().root.size = before

func test_la_calidad_ultra_se_prende_se_apaga_y_se_recuerda() -> void:
	var g = _game(2)
	g.look_path = "user://prueba_imagen.cfg"
	g.set_quality(3)
	g.view.draw(0.1)
	assert_true(g.world.env.sdfgi_enabled)
	assert_true(g.view._plush[0].material_override.next_pass != null)
	g.set_quality(2)
	g.view.draw(0.1)
	assert_true(not g.world.env.sdfgi_enabled)
	assert_true(g.view._plush[0].material_override.next_pass == null)
	g._remember()
	g.quality = 0
	g._recall()
	assert_eq(g.quality, 2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prueba_imagen.cfg"))

func test_en_el_vuelo_ultra_usa_nubes_con_volumen() -> void:
	var g = _game(2)
	g.set_quality(3)
	g.world.mood("sky", 1.0)
	assert_true(g.world._volume.visible and not g.world._clouds.visible and not g.world.env.sdfgi_enabled)
	g.set_quality(1)
	g.world.mood("sky", 1.0)
	assert_true(g.world._clouds.visible and not g.world._volume.visible)
