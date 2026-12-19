## Tests de la capa 2D del Fútbol: nombres que no se pisan, marcas de borde y marcador.
extends TestCase

const VIEW := Vector2(1920, 1080)
const PANEL := Rect2(733, 14, 455, 132)   # el marcador medido en las capturas

func _e(text: String, body: Vector2, prio := 0.0, connected := true) -> Dictionary:
	return {"text": text, "color": Color.RED, "body": body, "head": body - Vector2(0, 50), "chev": body - Vector2(0, 80),
		"top": body - Vector2(0, 110), "in_front": true, "connected": connected, "priority": prio}

func _no_overlaps(l: Dictionary, obstacles: Array, msg: String) -> void:
	var rects := []
	for n in l.names:
		rects.append(n.rect)
	var marks := []
	for m in l.marks:
		marks.append(m.rect)
		assert_true(Rect2(Vector2(40, 40), VIEW - Vector2(80, 80)).has_point(m.p), "%s: marca dentro del cuadro %s" % [msg, m.p])
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			assert_false((rects[i] as Rect2).intersects(rects[j]), "%s: nombres %d y %d" % [msg, i, j])
		for r in marks + obstacles:
			assert_false((rects[i] as Rect2).intersects(r), "%s: nombre %d pisa marca/marcador" % [msg, i])
	for m in marks:
		for o in obstacles:
			assert_false((m as Rect2).intersects(o), "%s: marca pisa el marcador" % msg)

func test_nombres_sin_superposicion_se_ven_todos() -> void:
	var rects := [Rect2(0, 0, 100, 30), Rect2(200, 0, 100, 30), Rect2(0, 100, 100, 30)]
	assert_eq(FutbolOverlay.visible_names(rects, [1.0, 2.0, 3.0]), [true, true, true] as Array[bool])

func test_nombres_que_se_pisan_gana_la_prioridad() -> void:
	var rects := [Rect2(0, 0, 100, 30), Rect2(50, 10, 100, 30), Rect2(120, 0, 100, 30)]
	assert_eq(FutbolOverlay.visible_names(rects, [1.0, 5.0, 2.0]), [false, true, false] as Array[bool])
	assert_eq(FutbolOverlay.visible_names(rects, [9.0, 5.0, 2.0]), [true, false, true] as Array[bool])

func test_spread_separa_ordena_acota_y_es_continuo() -> void:
	var out := FutbolOverlay.spread([300.0, 310.0, 100.0, 305.0], 64.0, 46.0, 1034.0)
	assert_eq(out[2], 100.0, "el que está solo no se mueve")
	var mid := [out[0], out[3], out[1]]  # orden de entrada: 300 < 305 < 310
	assert_true(mid[1] - mid[0] >= 63.99 and mid[2] - mid[1] >= 63.99, "separados %s" % [out])
	# Contra el borde: no se sale.
	var edge := FutbolOverlay.spread([1030.0, 1030.0, 1030.0], 64.0, 46.0, 1034.0)
	for v in edge:
		assert_true(v >= 46.0 and v <= 1034.0, "dentro: %s" % [edge])
	# Continuo: mover la entrada 1 px no hace saltar la salida (antes saltaba 80 px).
	for base in [280.0, 300.0, 330.0, 341.0]:
		var a := FutbolOverlay.spread([300.0, base], 64.0, 46.0, 1034.0)
		var b := FutbolOverlay.spread([300.0, base + 1.0], 64.0, 46.0, 1034.0)
		assert_true(absf(a[0] - b[0]) <= 1.01 and absf(a[1] - b[1]) <= 1.01, "salto con %.0f: %s -> %s" % [base, a, b])
	# Más de los que entran: se reparten parejo dentro del rango.
	var many := FutbolOverlay.spread([500.0, 500.0, 500.0, 500.0], 400.0, 0.0, 900.0)
	for v in many:
		assert_true(v >= 0.0 and v <= 900.0)

func test_nombres_no_pisan_marcas_ni_marcador() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for it in 150:
		var entries := []
		for i in 8:
			# Algunos adentro, algunos afuera, algunos bajo el marcador.
			var body := Vector2(rng.randf_range(-300, 2200), rng.randf_range(-200, 1300))
			if i == 0:
				body = PANEL.get_center() + Vector2(rng.randf_range(-200, 200), rng.randf_range(-50, 50))
			entries.append(_e("Jugador%d" % i, body, rng.randf()))
		_no_overlaps(FutbolOverlay.layout(entries, VIEW, [PANEL]), [PANEL], "iteración %d" % it)

func test_el_tapado_por_el_marcador_tiene_marca() -> void:
	# Repro de la revisión: pelota en (0,0,12,5), humana en (0,0,-12,5), escala 1,25.
	var a := VIEW.x / VIEW.y
	var xf := FutbolCamera.rig_transform(FutbolCamera.frame(Vector3(0, 0, 12.5), [], a).focus, FutbolCamera.MAX_SCALE)
	var sp := func(p: Vector3) -> Vector2:
		var n := FutbolCamera.project(xf, a, p)
		return Vector2((n.x + 1.0) / 2.0 * VIEW.x, (1.0 - n.y) / 2.0 * VIEW.y)
	var e := _e("Ana", sp.call(Vector3(0, 1.0, -12.5)))
	e.head = sp.call(Vector3(0, 2.0, -12.5))
	e.chev = sp.call(Vector3(0, 2.62, -12.5))
	e.top = sp.call(Vector3(0, 3.1, -12.5))
	var l := FutbolOverlay.layout([e], VIEW, [PANEL])
	_no_overlaps(l, [PANEL], "tapada")
	assert_true(l.names.size() + l.marks.size() == 1, "se la indica: nombre visible o marca (%d, %d)" % [l.names.size(), l.marks.size()])
	# Cuerpo justo bajo el marcador: marca, por debajo del panel.
	var hidden := FutbolOverlay.layout([_e("Bea", PANEL.get_center())], VIEW, [PANEL])
	assert_eq(hidden.marks.size(), 1, "marca para la que tapa el marcador")
	assert_eq(hidden.names.size(), 0)
	assert_true(hidden.marks[0].p.y > PANEL.end.y, "la marca queda debajo del marcador")

func test_desconectado_fuera_de_cuadro_sin_marca() -> void:
	var l := FutbolOverlay.layout([_e("Ana", Vector2(-100, 500), 0.0, false), _e("Beto", Vector2(-100, 600))], VIEW, [])
	assert_eq(l.marks.size(), 1)
	assert_eq(l.marks[0].text, "Beto")

func test_marcas_del_mismo_borde_no_se_pisan() -> void:
	var entries := []
	for i in 6:
		entries.append(_e("J%d" % i, Vector2(-50, 500 + i * 3)))
	var l := FutbolOverlay.layout(entries, VIEW, [PANEL])
	for i in l.marks.size():
		for j in range(i + 1, l.marks.size()):
			assert_true((l.marks[i].p as Vector2).distance_to(l.marks[j].p) >= FutbolOverlay.MARK_GAP - 0.01, "%d y %d" % [i, j])
