## El personaje: que los pies apoyados no patinen, que nada pegue saltos aunque los cuadros lleguen
## desparejos, y que el mando responda en el mismo paso.
extends TestCase

const DT := 1.0 / 60.0
const KINDS := 8

## Terreno de prueba: ondulado, con las mismas reglas de andar y saltar que los capítulos.
class Yard:
	extends AdventureBase
	var steep := 0.0

	func floor_y(x: float, z: float, _y: float) -> float:
		return steep * (sin(x * 0.35) + cos(z * 0.3))

	func tick(dt: float) -> void:
		time += dt
		for h in heroes:
			_walk(h, dt)

	func _walk(h: Hero, dt: float) -> void:
		var stick := Vector2(h.input.x, h.input.y)
		var jump: bool = h.input.a and not h.a_was
		h.a_was = h.input.a
		if stick != Vector2.ZERO:
			h.face = stick.normalized()
		_drive(h, stick * SPEED, 13.0 if h.ground else 7.5, dt)
		h.p += Vector3(h.v.x, 0, h.v.z) * dt
		if h.swim:
			h.v.y = 0.0
			return
		h.glide = h.input.a and not h.ground and h.v.y < 0.0
		h.v.y -= GRAVITY * dt
		_short_hop(h, GRAVITY, dt)
		if h.glide:
			h.v.y = maxf(h.v.y, -2.6)
		if _leaps(h, jump, dt):
			h.v.y = JUMP
			h.ground = false
		h.p.y += h.v.y * dt
		var low := floor_y(h.p.x, h.p.z, h.p.y)
		if h.p.y <= low or (h.ground and h.v.y <= 0.0 and h.p.y - low < 0.5):
			h.p.y = low
			h.v.y = 0.0
			h.ground = true
		else:
			h.ground = false

func _yard(steep := 0.0) -> Yard:
	var y := Yard.new()
	y.steep = steep
	var h := y.add_hero(1, "A", 0, Color.RED)
	h.ground = true
	h.p.y = y.floor_y(0, 0, 0)
	return y

func _hero(kind := 0) -> HeroMotion:
	var m := HeroMotion.new()
	m.setup(load("res://games/aventura/hero/mesh/hero_%d.res" % kind).get_meta("rest"), kind, 0.3)
	return m

func _press(h: AdventureBase.Hero, x: float, y: float, a := false) -> void:
	h.input = {"x": x, "y": y, "a": a, "b": false}

func test_el_pie_apoyado_no_patina() -> void:
	for steep in [0.0, 0.8]:
		for pace in [0.3, 0.6, 1.0]:
			var y := _yard(steep)
			var h: AdventureBase.Hero = y.heroes[0]
			var m := _hero()
			var from := [Vector3.INF, Vector3.INF]
			var worst := 0.0
			var steps := 0
			for i in 600:
				var a := i * DT * 0.8  # va dando una vuelta grande
				_press(h, cos(a) * pace, sin(a) * pace)
				y.tick(DT)
				m.foot(h, h.p, h.v, y.floor_y, DT, i * DT)
				for k in 2:
					if not m.planted[k] or m.slide:
						from[k] = Vector3.INF
						continue
					# la punta de la bota, donde de verdad se dibuja
					var toe: Vector3 = m._spot[k]
					if from[k] == Vector3.INF or m.stepped == k:
						from[k] = toe
						steps += 1
					worst = maxf(worst, toe.distance_to(from[k]))
			assert_true(steps > 20, "camina: %d pasos" % steps)
			assert_true(worst < 0.03, "a %.1f con pendiente %.1f patina %.1f cm" % [pace, steep, worst * 100.0])

func test_los_pies_siguen_la_pendiente() -> void:
	var y := _yard(0.8)
	var h: AdventureBase.Hero = y.heroes[0]
	var m := _hero()
	var worst := 0.0
	for i in 400:
		_press(h, 0.7, 0.2)
		y.tick(DT)
		m.foot(h, h.p, h.v, y.floor_y, DT, i * DT)
		for k in 2:
			if m.planted[k] and i > 30:
				var p: Vector3 = m.plant[k]
				worst = maxf(worst, absf(p.y - y.floor_y(p.x, p.z, p.y)))
	assert_true(worst < 0.02, "el pie apoya en el piso: %.1f cm" % (worst * 100.0))

## Corre, frena, pega la vuelta, salta, planea, nada, tira magia y recibe golpes. Devuelve lo más
## que se movió una articulación en un cuadro, descontando lo que se mueve alguien corriendo rápido.
func _shake(kind: int, seed_: int, fast: float, slow: float) -> Array:
	var y := _yard(0.3)
	var h: AdventureBase.Hero = y.heroes[0]
	var m := _hero(kind)
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var was := PackedVector3Array()
	var t := 0.0
	var worst := [0.0, ""]
	while t < 22.0:
		var dt := r.randf_range(fast, slow)
		t += dt
		var part := int(t * 1.4) % 14
		var turn := 1.0 if int(t * 0.35) % 2 == 0 else -1.0
		h.swim = part in [10, 11]
		h.under = part == 11
		if h.swim:
			h.ground = false
		h.carry = "fruit" if part == 8 else ("flame" if part == 9 else "")
		_press(h, 0.0 if part in [3, 7, 12] else turn * (0.35 if part == 1 else 1.0), 0.4 if part == 5 else 0.0, part in [4, 6])
		if r.randf() < dt * 0.8:
			m.cast = 1.0
		if r.randf() < dt * 0.3:
			h.hits += 1
		y.tick(dt)
		m.foot(h, h.p, h.v, y.floor_y, dt, t)
		if not was.is_empty():
			for k in HeroMotion.COUNT:
				var gone := m.joint[k].distance_to(was[k]) - 20.0 * dt
				if not is_finite(gone):
					return [INF, "hueso %d roto a los %.2f s" % [k, t]]
				if gone > worst[0]:
					worst = [gone, "hueso %d a los %.2f s" % [k, t]]
		was = m.joint.duplicate()
	return worst

func test_ninguna_articulacion_salta_con_cuadros_desparejos() -> void:
	for kind in KINDS:
		var worst := _shake(kind, 7 + kind, 0.004, 0.040)
		assert_true(worst[0] < 0.10, "personaje %d: salta %.1f cm, %s" % [kind, worst[0] * 100.0, worst[1]])

## Con cuadros cortísimos un movimiento continuo avanza casi nada: lo que se mueva es un salto.
func test_la_postura_es_continua() -> void:
	var worst := _shake(0, 3, 0.002, 0.002)
	assert_true(worst[0] < 0.04, "salta %.1f cm, %s" % [worst[0] * 100.0, worst[1]])

func test_montado_no_pega_saltos() -> void:
	for seat in HeroMotion.SEATS:
		var y := _yard()
		var h: AdventureBase.Hero = y.heroes[0]
		var m := _hero()
		var r := RandomNumberGenerator.new()
		r.seed = 3
		var was := PackedVector3Array()
		var t := 0.0
		while t < 8.0:
			var dt := r.randf_range(0.004, 0.040)
			t += dt
			var side := 11.0 if int(t * 0.9) % 2 == 0 else -11.0
			m.ride(h, HeroMotion.SEATS[seat], Vector2(side, 5.0 * sin(t)), t * 9.0, dt, t)
			if not was.is_empty():
				for k in HeroMotion.COUNT:
					assert_true(m.joint[k].is_finite() and m.joint[k].distance_to(was[k]) < (dt + 0.01) * 14.0, "%s hueso %d" % [seat, k])
			was = m.joint.duplicate()
			if not _errors.is_empty():
				return

func test_el_mando_responde_en_el_mismo_paso() -> void:
	var y := _yard()
	var h: AdventureBase.Hero = y.heroes[0]
	_press(h, 1, 0)
	y.tick(DT)
	assert_true(h.v.x > 1.0, "arranca ya: %.2f" % h.v.x)
	for i in 5:
		y.tick(DT)
	assert_true(h.v.x > AdventureBase.SPEED * 0.75, "en una décima va casi a fondo: %.2f" % h.v.x)
	for i in 30:
		y.tick(DT)
	_press(h, -1, 0)
	for i in 5:
		y.tick(DT)
	assert_true(h.v.x < 0.0, "pega la vuelta en menos de una décima: %.2f" % h.v.x)
	_press(h, -1, 0, true)
	y.tick(DT)
	assert_true(h.v.y > 8.0 and not h.ground, "salta en el mismo paso en que se aprieta")

func _jump_height(hold: float, auto := false) -> float:
	var y := _yard()
	var h: AdventureBase.Hero = y.heroes[0]
	h.auto = auto
	var top := 0.0
	for i in 60:
		_press(h, 0, 0, i * DT < hold)
		y.tick(DT)
		top = maxf(top, h.p.y)
	return top

func test_el_salto_sale_mas_alto_si_se_mantiene() -> void:
	var tap := _jump_height(0.01)
	var full := _jump_height(0.4)
	assert_true(full > 1.8, "entero: %.2f" % full)
	assert_true(tap > 1.25 and tap < full - 0.35, "toque: %.2f" % tap)
	assert_true(_jump_height(0.01, true) > 1.8, "los pilotos saltan siempre entero")

func test_se_perdona_apretar_un_poco_antes_o_un_poco_despues() -> void:
	var y := _yard()
	var h: AdventureBase.Hero = y.heroes[0]
	y.tick(DT)
	h.ground = false  # se terminó el piso
	h.p.y = 3.0
	for i in 4:
		y.tick(DT)
	_press(h, 0, 0, true)
	y.tick(DT)
	assert_true(h.v.y > 8.0, "salta aunque ya pasó el borde")
	y = _yard()
	h = y.heroes[0]
	h.ground = false
	h.p.y = 3.0
	for i in 12:
		y.tick(DT)
	_press(h, 0, 0, true)
	y.tick(DT)
	assert_true(h.v.y < 0.0, "pero no en pleno aire")
	y = _yard()
	h = y.heroes[0]
	h.ground = false
	h.p.y = 0.35
	h.v.y = -5.0
	_press(h, 0, 0, true)
	y.tick(DT)
	_press(h, 0, 0, false)
	var up := false
	for i in 10:
		y.tick(DT)
		up = up or h.v.y > 5.0
	assert_true(up, "el salto apretado antes de tocar el piso sale al tocarlo")

## Con la física a 60 y la imagen a 144, el dibujo avanza parejo.
func test_a_144_cuadros_no_se_ve_a_los_saltitos() -> void:
	var y := _yard()
	var h: AdventureBase.Hero = y.heroes[0]
	var stage := AdventureStage.new()
	stage._sim = y
	stage._bodies[h] = {"seen": [-1.0, h.p, h.v]}
	_press(h, 1, 0)
	for i in 60:
		y.tick(DT)
		stage._place(h, 0.0)
	var t := 0.0
	var ticked := 0.0
	var was := NAN
	var low := INF
	var high := 0.0
	for i in 144:
		t += 1.0 / 144.0
		while ticked + DT <= t:
			ticked += DT
			y.tick(DT)
		var x: float = stage._place(h, t - ticked).x
		if not is_nan(was):
			low = minf(low, x - was)
			high = maxf(high, x - was)
		was = x
	assert_true(high - low < 0.002, "cada cuadro avanza lo mismo: de %.4f a %.4f m" % [low, high])
	stage.free()

## El ruedo es una tela sin cortes en todos los niveles de detalle: no hay bordes sueltos.
func test_el_ruedo_no_se_corta_en_ningun_nivel_de_detalle() -> void:
	for kind in 8:
		var mesh: ArrayMesh = load("res://games/aventura/hero/mesh/hero_%d.res" % kind)
		var a := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var levels := [a[Mesh.ARRAY_INDEX]]
		for l in RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", []):
			var raw: PackedByteArray = l.index_data
			var idx := PackedInt32Array()
			for i in raw.size() / 2:
				idx.append(raw.decode_u16(i * 2))
			levels.append(idx)
		assert_true(levels.size() >= 4, "especie %d: niveles de detalle" % kind)
		for n in levels.size():
			var edges := {}
			var idx: PackedInt32Array = levels[n]
			for i in range(0, idx.size(), 3):
				if absf(uv2[idx[i]].x - 0.80) > 0.004 or uv[idx[i]].y < 0.1:
					continue  # sólo la túnica
				for k in 3:
					var p := idx[i + k]
					var q := idx[i + (k + 1) % 3]
					var e := Vector2i(mini(p, q), maxi(p, q))
					edges[e] = edges.get(e, 0) + 1
			var loose := 0
			for e in edges:
				if edges[e] == 1 and v[e.x].y < 0.5 and v[e.y].y < 0.5 and (absf(v[e.x].x) > 0.002 or absf(v[e.y].x) > 0.002):
					loose += 1
			assert_true(edges.size() > 200 and loose == 0, "especie %d, nivel %d: %d bordes sueltos en el ruedo" % [kind, n, loose])

## Lo que se lleva en alto va siempre con las dos manos arriba, en cualquier capítulo.
func test_todo_lo_que_se_lleva_en_alto_levanta_las_manos() -> void:
	for what in ["", "fruit", "piece", "memory", "mote"]:
		var y := _yard()
		var h: AdventureBase.Hero = y.heroes[0]
		var m := _hero()
		h.carry = what
		for i in 60:
			y.tick(DT)
			m.foot(h, h.p, h.v, y.floor_y, DT, i * DT)
		var low := minf(m.hand[0].origin.y, m.hand[1].origin.y)
		assert_true((low > 1.15) == (what != ""), "'%s': mano más baja a %.2f" % [what, low])
