## Tests de los cristales y de lo que se toca: mallas sanas, reacción sin saltos y cada misión
## dibujándose con sus objetos nuevos.
extends TestCase

const Aventura := preload("res://games/aventura/aventura.gd")

class Who extends RefCounted:
	var p := Vector3(99, 0, 0)
	var bubble := 0.0

func _node(at := Vector3.ZERO, mesh: Mesh = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh if mesh != null else CrystalKit.hero(Color.RED)
	n.position = at
	add_child(n)
	return n

func _stage() -> Node3D:
	var s := Node3D.new()
	add_child(s)
	return s

func test_los_cristales_son_mallas_sanas_y_livianas() -> void:
	for q in [[CrystalKit.hero(Color.CYAN), 200], [CrystalKit.cluster(0, [Color.CYAN], 1.4, 4.0, 8), 450], [CrystalKit.gem(Color.RED), 24]]:
		var a: Array = q[0].surface_get_arrays(0)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		assert_true(idx.size() / 3 <= q[1], "%d triángulos" % (idx.size() / 3))
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in v.size():
			assert_true(v[i].is_finite() and absf(n[i].length() - 1.0) < 0.02)
		for i in range(0, idx.size(), 3):  # todas las caras miran para el lado de su normal
			assert_true((v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]]).dot(n[idx[i]]) <= 0.0001)

## Un shader que no compila se queda sin parámetros (y el corredor lo marca como error).
func test_todos_los_shaders_compilan() -> void:
	for f in ["crystal", "crystal_touch", "crystal_clear", "crystal_ice", "relic"]:
		var s: Shader = load("res://games/aventura/cristal/%s.gdshader" % f)
		assert_true(s.get_shader_uniform_list().size() > 5, f)
	assert_true(AuroraModels.ice().shader.get_shader_uniform_list().size() > 5)

func test_el_cristal_nuevo_ocupa_lo_mismo_que_el_viejo() -> void:
	var b := CrystalKit.hero(Color.CYAN).get_aabb()
	assert_true(b.end.y > 1.6 and b.end.y < 2.1, str(b))
	assert_true(b.size.x < 2.6 and b.size.z < 2.6 and b.position.y > -0.9, str(b))

func test_las_frutas_se_distinguen_por_forma_y_color() -> void:
	var tall := []
	for i in 3:
		var b := Relics.fruit(i).get_aabb()
		tall.append(b.size.y / b.size.x)
	assert_true(tall[1] > tall[0] and tall[0] > tall[2], str(tall))

func test_lo_que_se_toca_no_se_deforma_con_el_tiempo_ni_con_cuadros_lentos() -> void:
	for dt in [0.004, 0.016, 0.1, 0.4]:
		var live := Touchy.new(_stage())
		var n := _node(Vector3(3, 0, 0))
		n.scale = Vector3.ONE * 1.4
		live.add(n, {})
		live.show(n, true)
		var w := Who.new()
		w.p = Vector3(4, 0, 0)
		for i in 200:
			live.before()
			assert_true(n.scale.distance_to(Vector3.ONE * 1.4) < 0.001 and n.rotation.length() < 0.001, "la pose propia vuelve intacta")
			if i % 20 == 0:
				live.touch(n, 1.3, Vector3(1, 0, 0))
			live.after(dt, [w])
			assert_true(n.transform.is_finite() and n.scale.y > 0.7 and n.scale.y < 2.2, "dt %.3f escala %s" % [dt, n.scale])
		live.before()
		assert_true(n.position == Vector3(3, 0, 0))

func test_se_despereza_solo_cerca_y_si_hace_falta() -> void:
	var live := Touchy.new(_stage())
	var a := _node()
	var b := _node()
	live.add(a, {})
	live.add(b, {})
	live.show(a, true)
	var w := Who.new()
	var last := 0.0
	for i in 90:
		w.p.x = 9.0 - i * 0.09
		live.before()
		live.after(1.0 / 60.0, [w])
		var near: float = live.things[a].near
		assert_true(absf(near - last) < 0.08, "sin saltos")
		last = near
	assert_true(last > 0.7, "%.2f" % last)
	assert_true(live.things[b].near < 0.001, "lo ya resuelto no llama")
	assert_true(live.things[a].ring.visible and not live.things[b].ring.visible)

func test_lo_logrado_festeja_y_se_va_solo() -> void:
	var live := Touchy.new(_stage())
	var n := _node()
	live.add(n, {"leave": true})
	live.show(n, true)
	live.done(n)
	assert_true(live.leaving(n))
	live.retire(n)
	assert_true(not n.is_queued_for_deletion(), "primero termina el festejo")
	for i in 60:
		live.before()
		live.after(1.0 / 60.0, [])
		if n.is_queued_for_deletion():
			break
	assert_true(n.is_queued_for_deletion())
	live.before()
	assert_true(live.things.is_empty())

func test_lo_que_vuelve_a_hacer_falta_vuelve_a_llamar() -> void:
	var live := Touchy.new(_stage())
	var n := _node()
	live.add(n, {"leave": true})
	live.show(n, true)
	live.done(n)
	for i in 80:
		live.before()
		live.after(1.0 / 60.0, [])
	live.show(n, true)
	live.before()
	live.after(1.0 / 60.0, [])
	assert_true(n.scale.y > 0.9)
	assert_true(live.things[n].joy < 0.0)

func test_de_a_dos_es_siempre_violeta() -> void:
	var live := Touchy.new(_stage())
	var n := _node()
	live.add(n, {"color": Color.GREEN, "pair": true})
	assert_eq(live.things[n].color, Touchy.VIOLET)
	live.pair(n, false, Color.GREEN)
	assert_eq(live.things[n].ring.modulate, Color.GREEN)

## Cada misión de los seis capítulos: se arma, se juega sola un rato y nada queda torcido.
func test_cada_mision_se_dibuja_con_lo_nuevo() -> void:
	for chapter in 6:
		for step in 8:
			var g = Aventura.new()
			g.saved.path = "user://test_cristal.json"
			g.saved.clear()
			g.send = func(_i: int, _m: Dictionary) -> void: pass
			add_child(g)
			g.start([{"id": 1, "name": "A", "color": "#e53935"}, {"id": 2, "name": "B", "color": "#1e88e5"}])
			g.set_physics_process(false)
			g.set_process(false)
			g._from = {"chapter": chapter, "step": step, "stars": []}
			g.begin({1: 0, 2: 1})
			g._play()
			assert_true(chapter in [3, 5] or g.view.live is Touchy)
			for h in g.sim.heroes:
				h.auto = true
			for i in 150:
				g._physics_process(1.0 / 60.0)
				if i % 5 == 0:
					g._process([0.016, 0.05, 0.12][i % 3])
			for n in g.view.live.things if "live" in g.view else {}:
				assert_true(not is_instance_valid(n) or n.transform.is_finite(), "capítulo %d misión %d" % [chapter + 1, step + 1])
			g.saved.clear()
			g.free()

func test_el_cristal_del_final_se_enciende_y_prende_a_los_demas() -> void:
	var w := AdventureWorld.new()
	add_child(w)
	w.build()
	assert_true(w._mats.has(CrystalKit.wild()), "los del paisaje duermen con el resto")
	assert_true(not w._crystal.visible and not w._crystal_pool.visible)
	var last := -1.0
	for i in 100:
		w.show_crystal(i * 0.05)
		var full: Vector4 = w._crystal.get_instance_shader_parameter("react") if i > 0 else Vector4.ZERO
		assert_true(full.y >= last - 0.0001, "la carga sólo sube")
		last = full.y
	assert_true(last > 0.99)
	assert_true((CrystalKit.wild().get_shader_parameter("ripple") as Vector4).w > 20.0)
	w.show_crystal(9.0)
	assert_true((CrystalKit.wild().get_shader_parameter("ripple") as Vector4).w < 0.0)
