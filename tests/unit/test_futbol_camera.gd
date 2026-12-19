## Tests del encuadre de la cámara del Fútbol (puro, por proyección del frustum).
extends TestCase

const ASPECTS := [1440.0 / 900.0, 1920.0 / 1080.0, 2560.0 / 1080.0]

## Formación de saque: humanos en los costados y cerca de la cámara.
const KICKOFF := [Vector3(-12, 0, -4), Vector3(-12, 0, 4), Vector3(-6, 0, 0), Vector3(-0.7, 0, 0),
	Vector3(12, 0, -4), Vector3(12, 0, 4), Vector3(6, 0, 0), Vector3(5, 0, -8)]

func _min_dist() -> float:
	return Vector2(FutbolCamera.HEIGHT, FutbolCamera.BACK).length()

func test_humanos_juntos_dan_la_distancia_minima() -> void:
	var humans := [Vector3(1, 0, 0), Vector3(-1, 0, 1), Vector3(0.5, 0, -1)]
	var f := FutbolCamera.frame(Vector3.ZERO, humans)
	assert_eq(f.scale, 1.0, "escala mínima")
	var t := FutbolCamera.target(Vector3.ZERO, humans)
	assert_true(absf(t.origin.distance_to(f.focus) - _min_dist()) < 0.01, "distancia %.2f" % t.origin.distance_to(f.focus))

func test_humano_en_la_linea_de_fondo_no_aleja() -> void:
	# A escala 1 se ven ~36 m detrás del foco: un humano en la banda de enfrente entra.
	for a in ASPECTS:
		assert_eq(FutbolCamera.frame(Vector3.ZERO, [Vector3(0, 0, -FutbolField.HALF_W)], a).scale, 1.0, "aspecto %.2f" % a)

func test_humanos_dispersos_alejan_la_camara() -> void:
	var near := FutbolCamera.frame(Vector3.ZERO, [Vector3(2, 0, 0), Vector3(-2, 0, 0)])
	var far := FutbolCamera.frame(Vector3.ZERO, [Vector3(19, 0, 0), Vector3(-19, 0, 8)])
	assert_true(far.scale > near.scale, "dispersos: escala %.2f > %.2f" % [far.scale, near.scale])
	assert_true(far.scale <= FutbolCamera.MAX_SCALE)
	assert_true(FutbolCamera.target(Vector3.ZERO, [Vector3(19, 0, 0), Vector3(-19, 0, 8)]).origin.y > FutbolCamera.HEIGHT)

func test_x_sigue_la_pelota_y_se_acota() -> void:
	# Sin humanos: el foco sigue la X de la pelota...
	assert_true(absf(FutbolCamera.frame(Vector3(5, 0, 0), []).focus.x - 5.0) < 0.01, "sigue la pelota")
	# ...hasta MAX_X: en la esquina no se corre más (si no, se vería afuera del estadio).
	for bx in [-19.5, 19.5]:
		var f := FutbolCamera.frame(Vector3(bx, 0, 0), [])
		assert_eq(f.focus.x, signf(bx) * FutbolCamera.MAX_X, "pelota en %.1f" % bx)
		assert_true(FutbolCamera.target(Vector3(bx, 0, 0), []).origin.x == f.focus.x, "la cámara no se tuerce en X")

func test_la_pelota_y_los_humanos_entran_en_el_frustum() -> void:
	var cases := [[Vector3.ZERO, KICKOFF], [Vector3(19.5, 0, 12.5), []], [Vector3(-19.5, 0, -12.5), []],
		[Vector3(0, 0, 13), [Vector3(-8, 0, 10), Vector3(4, 0, -6)]], [Vector3(10, 0, -12), [Vector3(14, 0, -12), Vector3(3, 0, 2)]]]
	for a in ASPECTS:
		for c in cases:
			var f := FutbolCamera.frame(c[0], c[1], a)
			var xf := FutbolCamera.rig_transform(f.focus, f.scale)
			var pts: Array = [c[0]]
			if f.scale < FutbolCamera.MAX_SCALE:
				pts.append_array(c[1])  # a escala máxima un humano puede quedar afuera (marca de borde)
			for p in pts:
				var n := FutbolCamera.project(xf, a, Vector3(p.x, 0, p.z))
				assert_true(n.z > 0.0 and absf(n.x) <= 1.0 and absf(n.y) <= 1.0, "aspecto %.2f, %s fuera: %s" % [a, p, n])

## La cuenta pura coincide con Camera3D de Godot (KEEP_HEIGHT) en una pantalla de verdad.
func test_coincide_con_camera3d_en_varias_resoluciones() -> void:
	for size in [Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		var vp := SubViewport.new()
		vp.size = size
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var cam := FutbolCamera.new()
		vp.add_child(cam)
		cam.current = true
		var a: float = float(size.x) / size.y
		cam.transform = FutbolCamera.target(Vector3.ZERO, KICKOFF, a)
		for h in KICKOFF:
			assert_true(cam.is_position_in_frustum(Vector3(h.x, 0, h.z)), "%s: pies de %s" % [size, h])
			assert_true(cam.is_position_in_frustum(Vector3(h.x, FutbolCamera.MARK_TOP, h.z)), "%s: marca de %s" % [size, h])
			var n := FutbolCamera.project(cam.transform, a, Vector3(h.x, 0, h.z))
			var px := Vector2((n.x + 1.0) / 2.0 * size.x, (1.0 - n.y) / 2.0 * size.y)
			assert_true(px.distance_to(cam.unproject_position(Vector3(h.x, 0, h.z))) < 1.0, "%s: proyección %s" % [size, h])
		vp.queue_free()
