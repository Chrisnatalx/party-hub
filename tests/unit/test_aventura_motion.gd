## Tests del movimiento de los personajes: los resortes no explotan y la cámara del viaje va
## al mismo tiempo que las monturas.
extends TestCase

func test_spring_reaches_its_target_at_any_frame_rate() -> void:
	for dt in [1.0 / 240.0, 1.0 / 60.0, 1.0 / 20.0, 0.25]:
		var s := [0.0, 0.0]
		var top := 0.0
		for i in int(4.0 / dt):
			AdventureStage.spring(s, 1.0, 230.0, 13.0, dt)
			top = maxf(top, s[0])
		assert_true(absf(s[0] - 1.0) < 0.02, "llega con dt %s: %s" % [dt, s[0]])
		assert_true(top < 1.8, "no se dispara con dt %s: %s" % [dt, top])

func test_spring_bounces_a_little() -> void:
	var s := [0.0, 0.0]
	var top := 0.0
	for i in 120:
		top = maxf(top, AdventureStage.spring(s, 1.0, 95.0, 8.5, 1.0 / 60.0))
	assert_true(top > 1.05, "se pasa un poco y vuelve: %s" % top)

func test_spring_works_with_vectors() -> void:
	var s := [Vector3.ZERO, Vector3.ZERO]
	for i in 300:
		AdventureStage.spring(s, Vector3(1, -2, 3), 95.0, 8.5, 1.0 / 60.0)
	assert_true(s[0].distance_to(Vector3(1, -2, 3)) < 0.02)
