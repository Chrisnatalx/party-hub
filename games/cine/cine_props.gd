## Criaturas y objetos del bosque de cine: sombras de humo, hongos, estrellas, fuego, raíces,
## piedritas, hojas sueltas, pajaritos y mariposas.
class_name CineProps
extends RefCounted

static func _once(key: String, make: Callable) -> Variant:
	return RaceLook._once("cine_" + key, make)

static func soft() -> ShaderMaterial:
	return _once("soft", func(): return CineKit._shader("soft", {}))

# ---------------------------------------------------------------- hojas y piedras

## Hoja sola, combada: mira hacia arriba, el cabo en -Z. UV de 0 a 1.
static func leaf() -> Mesh:
	return _once("leaf", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for y in 3:
			for x in 3:
				var u := x - 1.0
				var v := y - 1.0
				st.set_uv(Vector2(0.5 + u * 0.49, 0.5 - v * 0.49))
				st.set_normal(Vector3(-u * 0.5, 1.0, -v * 0.4).normalized())
				st.set_tangent(Plane(1, 0, 0, 1))
				st.add_vertex(Vector3(u * 0.5, 0.16 * absf(u) + 0.10 * v * v, v * 0.5))
		for y in 2:
			for x in 2:
				var o := y * 3 + x
				for k in [o, o + 3, o + 1, o + 1, o + 3, o + 4]:
					st.add_index(k)
		return st.commit())

static func pebble() -> Mesh:
	return _once("pebble", func():
		var r := RandomNumberGenerator.new()
		r.seed = 8
		var f := FastNoiseLite.new()
		f.frequency = 0.9
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 7:
			for j in 11:
				var t := PI * i / 6.0
				var a := TAU * (j % 10) / 10.0
				var d := Vector3(cos(a) * sin(t), cos(t), sin(a) * sin(t))
				st.set_uv(Vector2(j / 10.0, i / 6.0) * 0.22 + Vector2(0.31, 0.42))
				st.add_vertex(Vector3(d.x, d.y * 0.62, d.z * 0.82) * (1.0 + 0.45 * f.get_noise_3dv(d * 1.4)))
		for i in 6:
			for j in 10:
				var o := i * 11 + j
				for k in [o, o + 1, o + 11, o + 1, o + 12, o + 11]:
					st.add_index(k)
		st.generate_normals()
		st.generate_tangents()
		return _lods(st))

static func _lods(st: SurfaceTool) -> Mesh:
	return CineKit._lod(st)

## Raíces que cruzan el camino, todas en una malla y pegadas al terreno. `from` = [de, hasta].
static func roots(list: Array, height: Callable) -> Mesh:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for q in list:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var side := (b - a).orthogonal().normalized()
		var path := []
		var fat := []
		var cuts := 9
		for i in cuts + 1:
			var t := i / float(cuts)
			var p := a.lerp(b, t) + side * (sin(t * 6.0 + q[2]) * 0.22 + r.randf_range(-0.16, 0.16))
			path.append(Vector3(p.x, height.call(p.x, p.y) + lerpf(0.05, -0.05, t) + 0.05 * sin(t * 13.0 + q[2]), p.y))
			fat.append(lerpf(0.15, 0.035, pow(t, 0.8)))
		n = CineKit._bark(st, n, path, fat, 8, 30, r)
		for i in 2:
			var k: Vector3 = path[3 + i * 2]
			var e := Vector2(k.x, k.z) + ((b - a).normalized() + side * (1.0 if i == 0 else -1.0)) * r.randf_range(0.6, 1.1)
			var m := Vector2(k.x, k.z).lerp(e, 0.5)
			n = CineKit._bark(st, n, [k, Vector3(m.x, height.call(m.x, m.y) + 0.02, m.y), Vector3(e.x, height.call(e.x, e.y) - 0.05, e.y)], [0.065, 0.05, 0.02], 6, 8, r)
	st.generate_normals()
	st.generate_tangents()
	return _lods(st)

# ---------------------------------------------------------------- hongos

static func _fungus(k: MeshKit, at: Vector3, s: float, cap: Color, tilt: float, turn: float, glow := 0.0, flat := 1.0, spots := true) -> void:
	var save := k.xf
	k.xf = save * Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3.ONE * s), at)
	k.paint(Color("e9dcc4"), 0.7, 0.0, glow * 0.35).lathe([Vector2(0.17, -0.08), Vector2(0.15, 0.10), Vector2(0.105, 0.40), Vector2(0.10, 0.72), Vector2(0.13, 0.84)], 14)
	k.paint(Color("f3ead6"), 0.8, 0.0, glow * 0.35).lathe([Vector2(0.105, 0.60), Vector2(0.20, 0.545), Vector2(0.215, 0.56), Vector2(0.11, 0.64)], 14)  # anillo
	k.paint(Color("d8c6a4"), 0.85, 0.0, glow).lathe([Vector2(0.12, 0.84), Vector2(0.38, 0.80 + 0.03 * flat), Vector2(0.585, 0.755)], 26)  # láminas
	var top := []
	for i in 11:
		var t := i / 10.0
		top.append(Vector2(0.60 * cos(t * PI * 0.5), 0.745 + 0.46 * flat * pow(sin(t * PI * 0.5), 0.85)))
	top.push_front(Vector2(0.575, 0.725))
	k.paint(cap, 0.34, 0.0, glow).lathe(top, 26)
	if spots:
		for i in 13:
			var a := i * 2.4
			var t := 0.30 + 0.085 * i if i < 12 else 1.5
			var e := Vector3(cos(a) * 0.60 * cos(t), 0.745 + 0.46 * flat * pow(sin(t), 0.85), sin(a) * 0.60 * cos(t))
			k.paint(Color("f6eedd"), 0.85, 0.0, glow * 0.6).lathe_at(e - Vector3(0, 0.008, 0), Vector3(e.x, (e.y - 0.70) * 1.6 / flat, e.z), [Vector2(0.060 - 0.0018 * i, 0.0), Vector2(0.045 - 0.0015 * i, 0.022), Vector2(0.0, 0.032)], 7)
	k.xf = save

## El hongo que hace saltar: grande y elástico, con hermanitos al pie.
static func bouncer() -> Mesh:
	return _once("bouncer", func():
		var k := MeshKit.new()
		_fungus(k, Vector3.ZERO, 2.1, Color("b3261a"), 0.0, 0.3, 0.0, 0.42)
		for q in [[1.15, 0.4, 0.50, 0.25], [1.0, 2.4, 0.36, -0.3], [1.35, 3.6, 0.42, 0.22], [1.2, 5.2, 0.28, 0.3]]:
			_fungus(k, Vector3(cos(q[1]) * q[0], -0.03, sin(q[1]) * q[0]), q[2], Color("b3261a"), q[3], q[1] * 2.0, 0.0, 0.8)
		var st := SurfaceTool.new()
		st.create_from_arrays(k.commit(null).surface_get_arrays(0))
		return _lods(st))

## Familias de hongos para el pie de los troncos.
static func cluster(v: int) -> Mesh:
	return _once("cluster%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 40 + v
		var cap: Color = [Color("8a5a34"), Color("d08a3c"), Color("a02c1c")][v]
		for i in [7, 11, 4][v]:
			var a: Variant = i * 2.4
			var d: Variant = 0.075 * sqrt(i) * [1.5, 1.0, 2.0][v]
			_fungus(k, Vector3(cos(a) * d, 0, sin(a) * d), r.randf_range(0.10, 0.22) * [1.0, 0.7, 1.25][v], cap.lightened(r.randf() * 0.15), r.randf_range(-0.25, 0.25), a, 0.0, r.randf_range(0.6, 1.1), v == 2)
		var st := SurfaceTool.new()
		st.create_from_arrays(k.commit(null).surface_get_arrays(0))
		return _lods(st))

## Corro de brujas: hongos violetas que brillan. Marca los faroles que se prenden de a dos.
static func fairy_ring() -> Mesh:
	return _once("ring", func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 9
		for i in 26:
			var a := TAU * i / 26.0 + r.randf_range(-0.07, 0.07)
			var d := 1.55 + r.randf_range(-0.13, 0.13)
			var tone := Color("8a3cf0").lerp(Color("c08cff"), r.randf())
			_fungus(k, Vector3(cos(a) * d, -0.21, sin(a) * d), r.randf_range(0.13, 0.30), tone, r.randf_range(-0.2, 0.2), a, r.randf_range(0.35, 0.6), r.randf_range(0.7, 1.3), false)
		for sg in [-1.0, 1.0]:  # y dos grandes, uno por persona
			_fungus(k, Vector3(sg * 1.62, -0.21, 0.1), 0.62, Color("9a50f5"), 0.0, 0.0, 0.55, 0.8, true)
		return k.commit(null))

# ---------------------------------------------------------------- estrella

static func star() -> Mesh:
	return _once("star", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for sg in [1.0, -1.0]:
			var rim := []
			var ridge := []
			for i in 10:
				var a := TAU * i / 10.0 + PI * 0.5
				var out := 0.42 if i % 2 == 0 else 0.20
				rim.append(Vector3(cos(a) * out, sin(a) * out, 0.022 * sg))
				ridge.append(Vector3(cos(a) * out * 0.80, sin(a) * out * 0.80, 0.062 * sg))
			var o := Vector3(0, 0, 0.135 * sg)
			for i in 10:
				var j := (i + 1) % 10
				for t in [[o, ridge[i], ridge[j]], [ridge[i], rim[i], rim[j]], [ridge[i], rim[j], ridge[j]], [rim[i], rim[i] * Vector3(1, 1, -1), rim[j]]]:
					var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
					var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
					var order := [0, 1, 2] if n.dot(mid) < 0.0 else [0, 2, 1]
					for q in order:
						st.add_vertex(t[q])
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.70, 0.24)
		m.metallic = 0.92
		m.roughness = 0.20
		m.emission_enabled = true
		m.emission = Color(1.0, 0.50, 0.10)
		m.emission_energy_multiplier = 0.42
		m.rim_enabled = true
		st.set_material(m)
		return st.commit())

# ---------------------------------------------------------------- sombra traviesa

static func wraith() -> MultiMesh:
	return _once("wraith", func():
		var k := MeshKit.new()
		var body := [Vector2(0.86, -0.05), Vector2(0.80, 0.12), Vector2(0.66, 0.32), Vector2(0.55, 0.55), Vector2(0.49, 0.80), Vector2(0.47, 1.00), Vector2(0.40, 1.16), Vector2(0.42, 1.30), Vector2(0.47, 1.46), Vector2(0.46, 1.62), Vector2(0.38, 1.80), Vector2(0.25, 1.97), Vector2(0.11, 2.12), Vector2(0.02, 2.26)]
		var fine := []
		for i in body.size() - 1:
			for q in 2:
				fine.append(body[i].lerp(body[i + 1], q * 0.5))
		k.paint(Color.BLACK).lathe(fine, 30)
		for sg in [-1.0, 1.0]:  # brazos de humo, largos, que terminan en garra
			k.smooth_tube([Vector3(sg * 0.36, 1.12, 0.05), Vector3(sg * 0.66, 0.96, 0.22), Vector3(sg * 0.74, 0.72, 0.48), Vector3(sg * 0.60, 0.62, 0.72)], [0.15, 0.12, 0.085, 0.05], 9, 4)
			for q in 3:
				k.smooth_tube([Vector3(sg * 0.60, 0.62, 0.70), Vector3(sg * (0.52 + 0.10 * q), 0.60, 0.86), Vector3(sg * (0.50 + 0.09 * q), 0.48, 0.96)], [0.04, 0.03, 0.004], 5, 3)
		for i in k.v.size():  # UV: ángulo y alto, para que el ruido suba parejo
			k.uv[i] = Vector2(atan2(k.v[i].x, k.v[i].z) / TAU, k.v[i].y)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = k.commit(CineKit._shader("wraith", {}))
		mm.instance_count = 7
		for i in 7:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
		return mm)

static func eyes() -> Mesh:
	return _once("eyes", func():
		var k := MeshKit.new()
		k.paint(Color("08060e"), 0.9).ball(Vector3(0, 1.50, 0.30), Vector3(0.33, 0.27, 0.22), 16, 10)  # el hueco de la capucha
		for sg in [-1.0, 1.0]:
			k.xf = Transform3D(Basis(Vector3.BACK, sg * -0.38), Vector3(sg * 0.155, 1.53, 0.50))
			k.paint(Color("ffc24a"), 0.2, 0.0, 1.0).ball(Vector3.ZERO, Vector3(0.105, 0.058, 0.04), 14, 8)
			k.paint(Color("1a0c04"), 0.2).ball(Vector3(0, 0, 0.022), Vector3(0.017, 0.050, 0.026), 8, 6)
		k.xf = Transform3D.IDENTITY
		return k.commit(CineKit._shader("soft", {"pulse": 1.7})))

# ---------------------------------------------------------------- fuego

## Llamas: `n` láminas alrededor del centro. `size` = ancho y alto.
static func flames(n: int, size: Vector2, spread: float, power := 1.0) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = n
	for i in n:
		var a := i * 2.4
		var k := 1.0 - 0.42 * i / maxf(1.0, n)
		var at := Vector3(cos(a), 0, sin(a)) * spread * sqrt(i / maxf(1.0, n))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size.x * k, size.y * k, size.x * k)), at))
		mm.set_instance_custom_data(i, Color(0, fmod(i * 0.381, 1.0), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = CineKit._shader("flame", {"power": power})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

# ---------------------------------------------------------------- bichos

static func bird() -> Mesh:
	return _once("bird", func():
		var k := MeshKit.new()
		var back := Color("5a4634")
		var chest := Color("d0763a")
		k.paint(back, 0.8).loft([[-0.10, 0.012, -0.004, 0.012, 2.0], [-0.06, 0.040, -0.035, 0.032, 2.0], [0.0, 0.055, -0.055, 0.045, 2.0], [0.05, 0.046, -0.040, 0.056, 2.0], [0.075, 0.030, -0.010, 0.066, 2.0]], 10)
		k.ball(Vector3(0, 0.052, 0.080), Vector3(0.037, 0.036, 0.040), 10, 7)
		k.paint(chest, 0.8).ball(Vector3(0, -0.014, 0.034), Vector3(0.043, 0.042, 0.048), 10, 7)
		k.paint(Color("2a2420"), 0.4).lathe_at(Vector3(0, 0.048, 0.112), Vector3(0, -0.1, 1), [Vector2(0.010, 0), Vector2(0, 0.030)], 6)
		for sg in [-1.0, 1.0]:
			k.paint(Color("0a0808"), 0.1).ball(Vector3(sg * 0.030, 0.060, 0.092), Vector3.ONE * 0.007, 6, 5)
			k.paint(back.darkened(0.25), 0.8)
			var o := []
			for i in 5:
				var t := i / 4.0
				o.append([Vector3(sg * (0.045 + 0.20 * t), 0.022, 0.045 - 0.055 * t * t), Vector3(sg * (0.045 + 0.20 * t), 0.018, -0.062 - 0.02 * t + 0.075 * t * t)])
			for i in 4:
				var b := k.v.size()
				for q in [[o[i][0], i], [o[i][1], i], [o[i + 1][1], i + 1], [o[i + 1][0], i + 1]]:
					k.vert(q[0], Vector3.UP, Vector2(0, 0.25 * q[1] + 0.001))
				k.tri(b, b + 1, b + 2)
				k.tri(b, b + 2, b + 3)
		k.paint(back.darkened(0.3), 0.8)
		k.quad(Vector3(-0.012, 0.006, -0.09), Vector3(0.012, 0.006, -0.09), Vector3(0.030, 0.0, -0.19), Vector3(-0.030, 0.0, -0.19), Vector3.UP)
		return k.commit(CineKit._shader("bird", {})))

static func wing(c: Color) -> Mesh:
	return _once("wing" + c.to_html(), func():
		var q := PlaneMesh.new()
		q.size = Vector2(0.17, 0.22)
		q.center_offset = Vector3(0.085, 0, 0)
		q.material = CineKit._shader("wing", {"tone": c})
		return q)
