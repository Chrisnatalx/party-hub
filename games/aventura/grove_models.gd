## Mallas y materiales del capítulo 5: hojas gigantes, bichos, gotas, telas y la reina tejedora.
class_name GroveModels
extends RefCounted

const SH := "res://games/aventura/shaders/"
static var _mats := {}

## Material compartido de este capítulo. El mundo les pasa el viento y la ola de color.
static func mat(file: String, params := {}) -> ShaderMaterial:
	var key := file + str(params)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SH + file + ".gdshader")
		m.set_shader_parameter("noise_tex", RaceLook.noise())
		for q in params:
			m.set_shader_parameter(q, params[q])
		_mats[key] = m
	return _mats[key]

static func mats() -> Array: return _mats.values()
static func leaf_mat() -> ShaderMaterial: return mat("grove_leaf")
static func blade_mat() -> ShaderMaterial: return mat("grove_leaf", {"veins": 0.0})
static func dry_mat() -> ShaderMaterial: return mat("grove_leaf", {"dry": 1.0, "shine": 0.7, "sway": 0.15})
static func thing() -> ShaderMaterial: return mat("grove_thing")
static func bug_mat() -> ShaderMaterial: return mat("grove_thing", {"walk": 1.0, "hides": 0.0, "asleep": 0.0})
static func toy() -> ShaderMaterial: return mat("grove_thing", {"hides": 0.0, "asleep": 0.0})
static func dew() -> ShaderMaterial: return mat("grove_dew")
static func glass_wing() -> ShaderMaterial: return mat("grove_wing", {"glass": 1.0})
static func moth_wing() -> ShaderMaterial: return mat("grove_wing", {"glass": 0.0})
static func web(spokes := 18.0, turns := 13.0, power := 1.0) -> ShaderMaterial: return mat("grove_web", {"spokes": spokes, "turns": turns, "power": power})

static func _once(key: String, make: Callable) -> Variant:
	return RaceLook._once("grove_" + key, make)

# ---------------------------------------------------------------- hojas

## La misma malla con versiones livianas: la placa elige según el tamaño en pantalla, también en las sombras.
static func lods(m: Mesh) -> Mesh:
	var im := ImporterMesh.new()
	for i in m.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i), [], {}, m.surface_get_material(i))
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()

## Cinta de hoja a lo largo de una curva. `form`(t) = medio ancho. UV2 = (hamaca, fase).
static func strip(k: MeshKit, path: Curve3D, form: Callable, cup: float, sway0: float, sway1: float, cuts := 12, cols := 6, face := Vector3.UP) -> void:
	var long := path.get_baked_length()
	var base := k.v.size()
	var save := [k.rough, k.metal]
	for j in cuts + 1:
		var t := float(j) / cuts
		var at := path.sample_baked(t * long, true)
		var y := (path.sample_baked(minf(t * long + 0.05, long), true) - path.sample_baked(maxf(t * long - 0.05, 0.0), true)).normalized()
		var side := y.cross(face).normalized() if absf(y.dot(face)) < 0.98 else Vector3.RIGHT
		var up := side.cross(y).normalized()
		var half: float = form.call(t)
		k.rough = lerpf(sway0, sway1, t * t)
		for i in cols + 1:
			var x := 2.0 * i / cols - 1.0
			var fold := cup * half * x * x + 0.05 * half * sin(t * 31.0 + x * 2.0) * absf(x)
			k.vert(at + side * x * half + up * fold, (up - side * x * cup * 1.6).normalized(), Vector2(0.5 + 0.5 * x, t))
	for j in cuts:
		for i in cols:
			var o := base + j * (cols + 1) + i
			k.idx.append_array([o, o + 1, o + cols + 1, o + 1, o + cols + 2, o + cols + 1])
	k.rough = save[0]
	k.metal = save[1]

static func curve(points: Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.4
	for i in points.size():
		var d: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		c.add_point(points[i], -d, d)
	return c

static func oval(wide: float, tip := 0.8) -> Callable:
	return func(t: float) -> float: return wide * pow(sin(PI * pow(clampf(t, 0.001, 0.999), tip)), 0.72)

static func ribbon(wide: float) -> Callable:
	return func(t: float) -> float: return wide * (0.55 + 0.45 * smoothstep(0.0, 0.2, t)) * pow(1.0 - t, 0.55)

## Mata de pasto: hojas altísimas que se arquean.
static func grass(v: int) -> Mesh:
	return _once("grass%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 50 + v
		for i in 6 + v % 2:
			var a := i * 2.4 + r.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var tall := r.randf_range(22, 46)
			var out := r.randf_range(5, 17)
			var root := d * r.randf_range(0.2, 1.3) + Vector3(0, -0.8, 0)
			k.paint(Color(r.randf_range(0.36, 0.50), r.randf_range(0.60, 0.72), r.randf_range(0.16, 0.24)))
			k.metal = r.randf() * 9.0
			strip(k, curve([root, root + Vector3(0, tall * 0.4, 0) + d * out * 0.10, root + Vector3(0, tall * 0.82, 0) + d * out * 0.42, root + Vector3(0, tall * (0.95 - 0.02 * out), 0) + d * out]), ribbon(r.randf_range(0.75, 1.35)), 0.55, 0.0, 1.9, 15, 4, d)
		return lods(k.commit(blade_mat())))

## Lo mismo para el fondo, con menos caras.
static func grass_far() -> Mesh:
	return _once("grass_far", func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in 7:
			var a := i * 2.4
			var d := Vector3(cos(a), 0, sin(a))
			var tall := r.randf_range(26, 48)
			var root := d * r.randf_range(0.5, 3.0) + Vector3(0, -1, 0)
			k.paint(Color(0.40, 0.64, 0.20).darkened(0.15 * r.randf()))
			k.metal = i
			strip(k, curve([root, root + Vector3(0, tall * 0.6, 0) + d * 2.0, root + Vector3(0, tall, 0) + d * r.randf_range(6, 16)]), ribbon(1.2), 0.5, 0.0, 1.9, 8, 2, d)
		return lods(k.commit(blade_mat())))

static func _stalk(k: MeshKit, points: Array, fat: float, c: Color, sway: float, sides := 9) -> void:
	k.paint(c, 0.55, -0.35)
	var p := []
	var f := []
	var w := []
	var path := curve(points)
	for i in 10:
		var t := i / 9.0
		p.append(path.sample_baked(t * path.get_baked_length(), true))
		f.append(fat * lerpf(1.25, 0.75, t) * (1.35 if i == 0 else 1.0))
		w.append(sway * t * t)
	k.tube_weighted(p, f, w, sides)

## Trébol gigante: tallo y tres hojas en corazón.
static func clover(v: int) -> Mesh:
	return _once("clover%d" % v, func():
		var k := MeshKit.new()
		var s := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 80 + v
		for q in 2 + v % 2:
			var a0 := q * 2.3 + v
			var lean := Vector3(cos(a0), 0, sin(a0)) * r.randf_range(1.5, 4.5)
			var tall := r.randf_range(8.5, 15.0)
			var top := lean + Vector3(0, tall, 0)
			_stalk(s, [Vector3(0, -0.5, 0), lean * 0.3 + Vector3(0, tall * 0.5, 0), top], 0.26, Color(0.50, 0.66, 0.28), 1.0)
			for i in 3:
				var a := TAU * i / 3.0 + a0
				var d := Vector3(cos(a), 0, sin(a))
				var long := r.randf_range(3.6, 4.8)
				k.paint(Color(0.30, 0.60, 0.20).lightened(0.10 * r.randf()))
				k.metal = q + i
				var form := func(t: float) -> float: return long * 0.52 * pow(sin(PI * minf(0.999, 0.12 + 0.80 * pow(t, 0.85))), 0.65) * (1.0 - 0.5 * smoothstep(0.9, 1.0, t))
				strip(k, curve([top, top + d * long * 0.5 + Vector3(0, 0.7, 0), top + d * long + Vector3(0, r.randf_range(-0.5, 0.4), 0)]), form, -0.18, 1.0, 1.35, 10, 6)
		return lods(s.commit(thing(), k.commit(leaf_mat()))))

## Planta de tallo grueso con hojas anchas: los "árboles" del camino. Tallo de radio 0.6.
static func stem(v: int) -> Mesh:
	return _once("stem%d" % v, func():
		var k := MeshKit.new()
		var s := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 20 + v
		var tall := r.randf_range(26, 34)
		var bend := Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3))
		var red := v % 2 == 0
		_stalk(s, [Vector3(0, -1, 0), bend * 0.12 + Vector3(0, tall * 0.4, 0), bend + Vector3(0, tall, 0)], 0.58, Color(0.55, 0.42, 0.30) if red else Color(0.42, 0.60, 0.26), 1.0, 14)
		for i in 5:  # raíces que se agarran del suelo
			var a := TAU * i / 5.0 + v
			var d := Vector3(cos(a), 0, sin(a))
			s.paint(Color(0.46, 0.36, 0.26), 0.8).tube([d * 0.3 + Vector3(0, 1.1, 0), d * 1.0 + Vector3(0, 0.25, 0), d * 2.0 + Vector3(0, -0.4, 0)], [0.34, 0.24, 0.05], 6)
		for i in 9:
			var t := 0.24 + 0.085 * i
			var at := bend * t * t + Vector3(0, tall * t, 0)
			var a := i * 2.4 + v
			var d := Vector3(cos(a), 0, sin(a))
			var long := r.randf_range(7.5, 12.0) * (1.0 - 0.35 * t)
			s.paint(Color(0.50, 0.62, 0.28), 0.55, -0.35).tube([at, at + d * 1.4 + Vector3(0, 0.8, 0)], [0.2, 0.13], 6)
			var from := at + d * 1.3 + Vector3(0, 0.75, 0)
			k.paint(Color(0.32, 0.58, 0.18).lightened(0.14 * r.randf()))
			k.metal = i
			strip(k, curve([from, from + d * long * 0.5 + Vector3(0, long * 0.14, 0), from + d * long + Vector3(0, -long * r.randf_range(0.10, 0.34), 0)]), oval(long * 0.30), 0.22, t * t, t * t + 1.0, 11, 5)
		return lods(s.commit(thing(), k.commit(leaf_mat()))))

static func fallen(v: int) -> Mesh:
	return _once("fallen%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 60 + v
		var long := [13.0, 17.0, 10.0][v] as float
		k.paint([Color(0.72, 0.42, 0.20), Color(0.80, 0.52, 0.18), Color(0.62, 0.32, 0.20)][v])
		strip(k, curve([Vector3(-long * 0.5, 0.1, 0), Vector3(-long * 0.2, 1.7 + v * 0.5, 0.6), Vector3(long * 0.2, 1.2, -0.4), Vector3(long * 0.5, 2.6 - v, 0.3)]), oval(long * 0.27), 0.55 if v != 1 else -0.35, 0.0, 0.3, 22, 10)
		k.paint(Color(0.45, 0.28, 0.16))
		strip(k, curve([Vector3(-long * 0.5, 0.1, 0), Vector3(-long * 0.62, 0.3, 0.4), Vector3(-long * 0.74, 1.0, 0.5)]), func(_t: float) -> float: return 0.16, 0.9, 0.0, 0.0, 5, 3)
		return lods(k.commit(dry_mat())))

# ---------------------------------------------------------------- hongos y flores

static func shroom(v: int, cap := 1.7, tall := 1.2) -> Mesh:
	return _once("shroom%d_%.1f_%.1f" % [v, cap, tall], func():
		var k := MeshKit.new()
		var c: Color = [Color("e0533a"), Color("e8a050"), Color("c98ad0"), Color("e9dcc0")][v]
		k.paint(Color("f0e4cc"), 0.7, -0.6).lathe([Vector2(cap * 0.30, -0.5), Vector2(cap * 0.24, tall * 0.2), Vector2(cap * 0.19, tall * 0.7), Vector2(cap * 0.24, tall * 0.98)], 18)
		k.paint(Color("e6d2b0"), 0.7, -0.5).lathe([Vector2(cap * 0.21, tall * 0.52), Vector2(cap * 0.40, tall * 0.44), Vector2(cap * 0.38, tall * 0.50), Vector2(cap * 0.2, tall * 0.60)], 18)
		k.paint(Color("f4dfc0"), 0.75, -0.9)
		for i in 40:  # laminillas
			var a := TAU * i / 40.0
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x)
			k.quad(d * cap * 0.2 + Vector3(0, tall * 0.99, 0), d * cap * 0.92 + Vector3(0, tall * 0.90, 0), d * cap * 0.92 + Vector3(0, tall * 1.02, 0), d * cap * 0.2 + Vector3(0, tall * 1.12, 0), s)
			k.quad(d * cap * 0.2 + Vector3(0, tall * 0.99, 0), d * cap * 0.92 + Vector3(0, tall * 0.90, 0), d * cap * 0.92 + Vector3(0, tall * 1.02, 0), d * cap * 0.2 + Vector3(0, tall * 1.12, 0), -s)
		var y := tall
		k.paint(c, 0.32, -0.45).lathe([Vector2(cap * 0.2, y * 1.0 + 0.10), Vector2(cap * 0.94, y - 0.12), Vector2(cap, y - 0.02), Vector2(cap * 0.97, y + cap * 0.10), Vector2(cap * 0.80, y + cap * 0.30), Vector2(cap * 0.52, y + cap * 0.45), Vector2(cap * 0.22, y + cap * 0.52), Vector2(0, y + cap * 0.53)], 34)
		if v != 3:
			for i in 17:
				var t := sqrt((i + 0.6) / 17.0) * 0.92
				var a := i * 2.4
				k.paint(Color("fff4de"), 0.8, -0.3).ball(Vector3(cos(a) * cap * t, y + cap * 0.53 * sqrt(1.0 - t * t * 0.98) - 0.02, sin(a) * cap * t), Vector3(0.20, 0.09, 0.20) * cap * (0.55 + 0.25 * sin(i * 3.0)), 9, 5)
		return k.commit(toy() if v == 0 else thing()))

## Hoja trampolín sobre un tallo que baja hasta el suelo (alto `y`).
static func pad(y: float, v: int) -> Mesh:
	return _once("pad%.1f_%d" % [y, v], func():
		var k := MeshKit.new()
		var s := MeshKit.new()
		_stalk(s, [Vector3(0.9, -y - 0.6, 1.3), Vector3(1.0, -y * 0.5, 0.9), Vector3(0.3, -0.35, 0.2), Vector3(0, -0.06, 0)], 0.20, Color(0.55, 0.70, 0.30), 0.0)
		for i in 5:
			var a := TAU * i / 5.0 + v
			var d := Vector3(cos(a), 0, sin(a))
			k.paint(Color(0.46, 0.76, 0.24).lightened(0.05 * (i % 2)))
			strip(k, curve([d * 0.05 + Vector3(0, -0.05, 0), d * 1.2 + Vector3(0, 0.0, 0), d * 2.55 + Vector3(0, 0.42, 0)]), oval(1.05, 0.7), 0.10, 0.0, 0.0, 9, 6)
		return s.commit(toy(), k.commit(mat("grove_leaf", {"sway": 0.0, "ribs": 6.0}))))

## Campanilla: cerrada y gris, o abierta y con luz.
static func bell(open: bool) -> Mesh:
	return _once("bell%s" % open, func():
		var k := MeshKit.new()
		var c := Color("8f9cff") if open else Color("77809a")
		k.paint(Color(0.45, 0.62, 0.28), 0.6, -0.3).tube([Vector3(0, 2.6, -1.4), Vector3(0, 2.3, -0.5), Vector3(0, 1.4, 0), Vector3(0, 0.9, 0)], [0.10, 0.10, 0.09, 0.12], 7)
		k.lathe_at(Vector3(0, 0.95, 0), Vector3.DOWN, [Vector2(0, -0.1), Vector2(0.34, 0.0), Vector2(0.30, 0.22)], 10)
		if open:
			for i in 6:
				var a := TAU * i / 6.0
				var d := Vector3(cos(a), 0, sin(a))
				k.paint(c.lerp(Color("e6b8ff"), 0.3 * (i % 2)), 0.5, -1.0, 0.10)
				var l := MeshKit.new()
				strip(l, curve([Vector3(0, 0.75, 0) + d * 0.2, Vector3(0, 0.1, 0) + d * 0.75, Vector3(0, -0.75, 0) + d * 0.95, Vector3(0, -0.95, 0) + d * 1.6]), oval(0.52, 0.8), 0.2, 0, 0, 9, 4, d)
				var o := k.v.size()
				for j in l.v.size():
					k.vert(l.v[j], l.n[j])
				for j in l.idx:
					k.idx.append(o + j)
				var o2 := k.v.size()
				for j in l.v.size():  # revés
					k.vert(l.v[j] - l.n[j] * 0.02, -l.n[j])
				for j in range(0, l.idx.size(), 3):
					k.idx.append_array([o2 + l.idx[j], o2 + l.idx[j + 2], o2 + l.idx[j + 1]])
				k.paint(Color("fff0a8"), 0.4, 0.0, 0.8).tube([Vector3(0, 0.5, 0), d * 0.28 + Vector3(0, -0.7, 0)], 0.03, 4)
				k.ball(d * 0.28 + Vector3(0, -0.75, 0), Vector3.ONE * 0.09, 6, 4)
		else:
			k.paint(c, 0.6, -0.6).lathe([Vector2(0, -1.05), Vector2(0.10, -0.9), Vector2(0.40, -0.35), Vector2(0.48, 0.2), Vector2(0.34, 0.75), Vector2(0.15, 0.95)], 14)
			for i in 5:
				var a := TAU * i / 5.0
				k.paint(c.darkened(0.25), 0.6).tube([Vector3(cos(a) * 0.30, 0.8, sin(a) * 0.30), Vector3(cos(a + 0.5) * 0.49, 0.1, sin(a + 0.5) * 0.49), Vector3(cos(a + 1.3) * 0.12, -0.92, sin(a + 1.3) * 0.12)], 0.035, 5)
		return k.commit(toy()))

## Balancín: una hoja dura sobre una bellota.
static func seesaw() -> Mesh:
	return _once("seesaw", func():
		var k := MeshKit.new()
		var r := GroveMap.SEESAW_R + 1.4
		for up in [1.0, -1.0]:
			k.paint(Color("b07cff").lerp(Color("7f5ad0"), 0.3), 0.45, -0.5)
			var rs := []
			for j in 25:
				var t := j / 24.0
				var x := lerpf(-r, r, t)
				var half := 1.45 * pow(sin(PI * clampf(t, 0.02, 0.98)), 0.4)
				var ring := PackedVector3Array()
				for i in 9:
					var s := i / 4.0 - 1.0
					ring.append(Vector3(x, 0.10 * up + 0.22 * s * s + 0.10 * absf(x) / r, s * half))
				rs.append(ring)
			var o := k.v.size()
			k.rings(rs, false)
			for i in range(o, k.v.size()):
				if k.n[i].y * up < 0.0:
					k.n[i] = -k.n[i]
			for i in range(0, k.idx.size(), 3):
				if k.idx[i] >= o:
					var a := k.idx[i]
					var b := k.idx[i + 1]
					var c := k.idx[i + 2]
					if (k.v[b] - k.v[a]).cross(k.v[c] - k.v[a]).dot(k.n[a]) > 0.0:
						k.idx[i + 1] = c
						k.idx[i + 2] = b
		k.paint(Color("e8d0ff"), 0.4, -0.2, 0.15).tube([Vector3(-r, 0.24, 0), Vector3(0, 0.15, 0), Vector3(r, 0.24, 0)], [0.03, 0.10, 0.03], 6)
		for i in 7:
			for sg in [-1.0, 1.0]:
				var x := lerpf(-r * 0.7, r * 0.7, i / 6.0)
				k.tube([Vector3(x, 0.17, 0), Vector3(x + signf(x) * 0.5, 0.33, sg * 1.1)], [0.05, 0.02], 5)
		for sg in [-1.0, 1.0]:
			k.paint(Color("f0dcff"), 0.4, 0.0, 0.5).tube(RaceProps.arc(Vector3(sg * GroveMap.SEESAW_R, 0.27, 0), Vector3.RIGHT, Vector3.BACK, 0.85, 0, TAU, 22), 0.045, 5)
		return k.commit(toy()))

static func acorn(tall := 1.0) -> Mesh:
	return _once("acorn%.1f" % tall, func():
		var k := MeshKit.new()
		k.paint(Color("a8713c"), 0.28).lathe([Vector2(0, -1.0), Vector2(0.10, -0.95), Vector2(0.55, -0.6), Vector2(0.78, 0.0), Vector2(0.80, 0.45)], 24)
		k.paint(Color("6b4a2c"), 0.9).lathe([Vector2(0.86, 0.36), Vector2(0.94, 0.5), Vector2(0.80, 0.82), Vector2(0.40, 1.02), Vector2(0.12, 1.06), Vector2(0.09, 1.4), Vector2(0, 1.42)], 24)
		for i in 70:
			var t := i / 70.0
			var a := i * 2.4
			var rad := 0.93 * sqrt(1.0 - t * 0.9)
			k.paint(Color("80593a").darkened(0.15 * (i % 3)), 0.9).ball(Vector3(cos(a) * rad, 0.48 + 0.55 * t, sin(a) * rad), Vector3(0.12, 0.09, 0.12), 6, 4)
		return k.commit(toy()))

# ---------------------------------------------------------------- cargas

static func cargo(kind: String) -> Mesh:
	return _once("cargo_" + kind, func():
		var k := MeshKit.new()
		match kind:
			"seed":  # semilla de arce con su ala
				k.paint(Color("9a6a3a"), 0.6, -0.2).ball(Vector3(-0.9, 0.7, 0), Vector3(0.95, 0.62, 0.70), 16, 10)
				var l := MeshKit.new()
				strip(l, curve([Vector3(-0.4, 0.9, 0), Vector3(1.2, 1.7, 0), Vector3(3.2, 1.9, 0.2)]), oval(0.85, 0.6), 0.15, 0, 0, 12, 6)
				for back in [1.0, -1.0]:
					var o := k.v.size()
					k.paint(Color("d8a860"), 0.5, -1.0)
					for j in l.v.size():
						k.vert(l.v[j] + l.n[j] * 0.015 * back, l.n[j] * back)
					for j in range(0, l.idx.size(), 3):
						k.idx.append_array([o + l.idx[j], o + l.idx[j + (1 if back > 0 else 2)], o + l.idx[j + (2 if back > 0 else 1)]])
				for i in 7:
					k.paint(Color("8a5a2c"), 0.6).tube([Vector3(-0.3, 0.95, 0), Vector3(1.0, 1.66, -0.5 + i * 0.16), Vector3(2.7, 1.95, -0.6 + i * 0.2)], [0.05, 0.03, 0.01], 4)
			"berry":  # mora
				for i in 46:
					var t := (i + 0.5) / 46.0
					var y := 1.0 - 2.0 * t
					var a := i * 2.4
					var rad := sqrt(1.0 - y * y)
					k.paint(Color("d8304a").lerp(Color("7a1840"), 0.5 + 0.5 * sin(i * 2.7)), 0.12, -0.7).ball(Vector3(cos(a) * rad * 1.25, 1.45 + y * 1.25, sin(a) * rad * 1.25), Vector3.ONE * 0.44, 9, 7)
				for i in 5:
					var a := TAU * i / 5.0
					k.paint(Color("7aa844"), 0.6, -0.4).tube([Vector3(0, 2.95, 0), Vector3(cos(a) * 0.8, 3.1, sin(a) * 0.8), Vector3(cos(a) * 1.4, 2.8, sin(a) * 1.4)], [0.1, 0.16, 0.0], 6)
				k.tube([Vector3(0, 2.9, 0), Vector3(0.3, 3.9, 0.1)], [0.14, 0.1], 7)
			"petal":  # pétalo enrollado
				for q in 3:
					var l := MeshKit.new()
					var a := q * 2.1
					var d := Vector3(cos(a), 0, sin(a))
					strip(l, curve([d * -0.6 + Vector3(0, 0.2, 0), d * 0.9 + Vector3(0, 0.5, 0), d * 1.7 + Vector3(0, 1.7, 0), d * 1.1 + Vector3(0, 2.5, 0)]), oval(1.25, 0.6), 0.3, 0, 0, 12, 8)
					for back in [1.0, -1.0]:
						var o := k.v.size()
						k.paint(Color("ff9ac4").lerp(Color("ffd9e8"), 0.35 * q), 0.5, -1.0)
						for j in l.v.size():
							k.vert(l.v[j] + l.n[j] * 0.02 * back, l.n[j] * back)
						for j in range(0, l.idx.size(), 3):
							k.idx.append_array([o + l.idx[j], o + l.idx[j + (1 if back > 0 else 2)], o + l.idx[j + (2 if back > 0 else 1)]])
			"crumb":  # miga dorada
				AdventureLook.rock(k, Vector3(0, 0.95, 0), Vector3(1.55, 1.15, 1.35), Color("e8b468"), 0.34, 22, 16)
				for i in range(k.v.size()):
					k.uv2[i] = Vector2(0.9, -0.5)
				for i in 26:
					var a := i * 2.4
					var y := 0.3 + 1.6 * fmod(i * 0.37, 1.0)
					k.paint(Color("b87838"), 0.95).ball(Vector3(cos(a) * 1.25, y, sin(a) * 1.1), Vector3.ONE * (0.12 + 0.10 * fmod(i * 0.61, 1.0)), 7, 5)
			_:
				var m: Mesh = acorn()
				return m
		return lods(k.commit(toy())))

# ---------------------------------------------------------------- bichos

static func _leg(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, fat: float, phase: float) -> void:
	k.blink = Vector2(phase, 0)
	k.tube_weighted([a, a.lerp(b, 0.5), b, b.lerp(c, 0.5), c], [fat * 1.2, fat * 1.1, fat * 0.9, fat * 0.8, fat * 0.5], [0.0, 0.15, 0.4, 0.8, 1.0], 6)
	k.blink = Vector2.ZERO

static func _eyes(k: MeshKit, at: Vector3, r: float) -> void:
	for sg in [-1.0, 1.0]:
		var p := Vector3(at.x * sg, at.y, at.z)
		k.paint(Color("120c14"), 0.05).ball(p, Vector3(r * 0.85, r, r * 0.75), 14, 10)
		k.paint(Color.WHITE, 0.2, 0.0, 0.7).ball(p + Vector3(r * 0.25, r * 0.42, r * 0.58), Vector3.ONE * r * 0.25, 7, 5)
		k.ball(p + Vector3(-r * 0.25, -r * 0.2, r * 0.68), Vector3.ONE * r * 0.11, 6, 4)

## Hormiga simpática: ojos grandes, brillo de cobre.
static func ant() -> Mesh:
	return _once("ant", func():
		var k := MeshKit.new()
		var c := Color("7a3420")
		k.paint(c, 0.42, 0.25).ball(Vector3(0, 0.85, -0.95), Vector3(0.52, 0.48, 0.72), 18, 12)
		for i in 3:
			k.paint(Color("e8a860"), 0.3, 0.3).tube(RaceProps.arc(Vector3(0, 0.85, -0.65 - 0.28 * i), Vector3.RIGHT, Vector3.UP, 0.515 - 0.05 * i * i * 0.6, 0, TAU, 20), 0.035, 5)
		k.paint(c, 0.25, 0.35).ball(Vector3(0, 0.80, -0.18), Vector3(0.16, 0.16, 0.18), 10, 7)
		k.ball(Vector3(0, 0.88, 0.22), Vector3(0.31, 0.29, 0.40), 14, 10)
		k.ball(Vector3(0, 1.12, 0.86), Vector3(0.47, 0.42, 0.42), 18, 12)
		_eyes(k, Vector3(0.27, 1.22, 1.12), 0.19)
		k.paint(Color("ff9a7a"), 0.5, 0.0, 0.05)
		for sg in [-1.0, 1.0]:
			k.ball(Vector3(sg * 0.33, 1.0, 1.15), Vector3(0.09, 0.06, 0.05), 7, 5)
			k.paint(c.darkened(0.2), 0.35).tube([Vector3(sg * 0.18, 1.48, 0.95), Vector3(sg * 0.42, 1.95, 1.15), Vector3(sg * 0.62, 1.85, 1.65)], [0.05, 0.045, 0.035], 6)
			k.paint(Color("ffd08a"), 0.4, 0.0, 0.2).ball(Vector3(sg * 0.62, 1.85, 1.66), Vector3.ONE * 0.09, 8, 6)
			for i in 3:
				var z := 0.42 - 0.24 * i
				k.paint(c.darkened(0.3), 0.35, 0.2)
				_leg(k, Vector3(sg * 0.22, 0.82, z), Vector3(sg * 0.78, 1.05, z + 0.35 * (1 - i)), Vector3(sg * 1.05, 0.0, z + 0.75 * (1 - i)), 0.06, 0.5 * ((i + (0 if sg > 0 else 1)) % 2))
		return lods(k.commit(bug_mat())))

## Cascarudo tornasol. `dots` = vaquita de San Antonio.
static func beetle(lady := false) -> Mesh:
	return _once("beetle%s" % lady, func():
		var k := MeshKit.new()
		var c := Color("e23a2c") if lady else Color("2f9a86")
		k.paint(Color("231a24"), 0.4).ball(Vector3(0, 0.62, -0.1), Vector3(1.0, 0.36, 1.25), 18, 9)
		for sg in [-1.0, 1.0]:
			k.paint(c, 0.12, 0.5 if lady else 1.0)
			var rs := []
			for i in 11:
				var t := PI * i / 10.0
				var ring := PackedVector3Array()
				for j in 11:
					var a := PI * 0.5 * j / 10.0
					ring.append(Vector3(sg * (0.02 + sin(a) * sin(t) * 1.08), 0.62 + cos(a) * sin(t) * 0.86, -0.15 - cos(t) * -1.30))
				rs.append(ring)
			var o := k.v.size()
			k.rings(rs, false)
			for i in range(o, k.v.size()):
				if k.n[i].dot(k.v[i] - Vector3(0, 0.5, -0.15)) < 0.0:
					k.n[i] = -k.n[i]
			var f := k.idx.size() - 10 * 10 * 6
			for i in range(f, k.idx.size(), 3):
				var a := k.idx[i]
				if (k.v[k.idx[i + 1]] - k.v[a]).cross(k.v[k.idx[i + 2]] - k.v[a]).dot(k.n[a] + k.n[k.idx[i + 1]] + k.n[k.idx[i + 2]]) > 0.0:
					var s := k.idx[i + 1]
					k.idx[i + 1] = k.idx[i + 2]
					k.idx[i + 2] = s
			if lady:
				for q in [[0.5, 0.35], [0.95, 0.75], [0.55, 1.05], [1.05, 1.25]]:
					var a: float = q[0]
					var t: float = q[1] * 1.5 + 0.35
					k.paint(Color("1a1218"), 0.2, 0.2).ball(Vector3(sg * sin(a) * sin(t) * 1.06, 0.62 + cos(a) * sin(t) * 0.84, -0.15 + cos(t) * 1.27), Vector3(0.2, 0.09, 0.2), 10, 5)
			k.paint(Color("231a24"), 0.35, 0.3).tube([Vector3(sg * 0.2, 0.95, 1.55), Vector3(sg * 0.5, 1.4, 1.9), Vector3(sg * 0.85, 1.45, 2.15)], [0.05, 0.04, 0.03], 6)
			k.ball(Vector3(sg * 0.85, 1.45, 2.15), Vector3.ONE * 0.11, 8, 6)
			for i in 3:
				var z := 0.75 - 0.75 * i
				k.paint(Color("2c222c"), 0.35, 0.3)
				_leg(k, Vector3(sg * 0.7, 0.55, z), Vector3(sg * 1.3, 0.75, z + 0.25 * (1 - i)), Vector3(sg * 1.6, 0.0, z + 0.55 * (1 - i)), 0.09, 0.5 * ((i + (0 if sg > 0 else 1)) % 2))
		k.paint(c.darkened(0.25) if not lady else Color("231a24"), 0.15, 0.9).ball(Vector3(0, 0.78, 1.15), Vector3(0.72, 0.46, 0.42), 16, 9)
		k.paint(Color("2c222c"), 0.3, 0.3).ball(Vector3(0, 0.78, 1.55), Vector3(0.48, 0.38, 0.32), 14, 9)
		if not lady:
			k.paint(Color("3aa890"), 0.12, 1.0).lathe_at(Vector3(0, 1.0, 1.65), Vector3(0, 0.8, 0.6), [Vector2(0.17, 0), Vector2(0.10, 0.4), Vector2(0, 0.85)], 9)
		_eyes(k, Vector3(0.28, 0.92, 1.76), 0.19)
		return lods(k.commit(bug_mat())))

## Libélula de montar: [cuerpo, ala delantera, ala trasera]. Mira hacia +Z.
static func dragonfly(c: Color) -> Array:
	return _once("dragonfly" + c.to_html(), func():
		var k := MeshKit.new()
		var dark := c.darkened(0.45)
		k.paint(c, 0.16, 0.9).loft([[-0.9, 0.42, -0.30, 0.42, 2.0], [-0.4, 0.70, -0.52, 0.66, 2.0], [0.3, 0.76, -0.56, 0.76, 2.0], [0.95, 0.50, -0.36, 0.56, 2.0], [1.25, 0.26, -0.14, 0.34, 2.0]], 22)
		for i in 9:  # abdomen en anillos
			var z := -1.0 - 0.62 * i
			var f := 0.30 + 0.05 * sin(i * 0.8) + (0.06 if i > 6 else 0.0)
			k.paint(c if i % 2 == 0 else c.lerp(Color("fff0c0"), 0.55), 0.16, 0.9).loft([[z + 0.30, f * 0.72, -f * 0.72, f * 0.72, 2.0], [z + 0.18, f, -f, f, 2.0], [z - 0.24, f * 0.96, -f * 0.96, f * 0.96, 2.0], [z - 0.32, f * 0.70, -f * 0.70, f * 0.70, 2.0]], 14)
		for sg in [-1.0, 1.0]:
			k.paint(dark, 0.3, 0.5).tube([Vector3(sg * 0.1, 0, -6.5), Vector3(sg * 0.28, 0.05, -7.0), Vector3(sg * 0.18, 0.05, -7.35)], [0.09, 0.06, 0.0], 6)
			k.paint(c.lerp(Color("5af0ff"), 0.5), 0.05, 1.0).ball(Vector3(sg * 0.44, 0.36, 1.62), Vector3(0.52, 0.54, 0.50), 20, 14)
			k.paint(Color.WHITE, 0.1, 0.0, 0.6).ball(Vector3(sg * 0.56, 0.62, 2.0), Vector3.ONE * 0.10, 7, 5)
			for i in 3:
				k.paint(dark, 0.4, 0.3).tube([Vector3(sg * 0.3, -0.35, 0.7 - 0.4 * i), Vector3(sg * 0.72, -0.85, 0.8 - 0.45 * i), Vector3(sg * 0.45, -1.25, 0.6 - 0.45 * i)], [0.08, 0.06, 0.03], 6)
		k.paint(c.lightened(0.35), 0.3, 0.3).ball(Vector3(0, 0.05, 1.85), Vector3(0.40, 0.32, 0.30), 14, 9)
		k.paint(Color("4a2030"), 0.4).tube([Vector3(-0.16, -0.02, 2.13), Vector3(0, -0.08, 2.17), Vector3(0.16, -0.02, 2.13)], 0.025, 5)
		var saddle := Color("f6e2b0")
		k.paint(saddle, 0.8).loft([[-0.35, 0.52, 0.5, 0.80, 2.0], [0.0, 0.62, 0.55, 0.90, 2.0], [0.45, 0.50, 0.55, 0.86, 2.0]], 16)
		var out := [k.commit(toy())]
		for back in 2:
			var w := MeshKit.new()
			w.paint(c.lightened(0.2), 0.1)
			var long := 5.4 - 0.5 * back
			var wide := 0.75 + 0.35 * back
			var o := w.v.size()
			for i in 15:
				var t := i / 14.0
				var half := wide * pow(sin(PI * clampf(pow(t, 0.62 + 0.25 * back) * 0.97 + 0.02, 0.0, 1.0)), 0.55)
				for j in 5:
					var s := j / 4.0
					w.vert(Vector3(t * long, 0.03 * sin(j * PI), (s - 0.5) * 2.0 * half - 0.25 * t * (1 + back)), Vector3.UP, Vector2(t, s))
			for i in 14:
				for j in 4:
					var q := o + i * 5 + j
					w.idx.append_array([q, q + 1, q + 5, q + 1, q + 6, q + 5])
			out.append(w.commit(glass_wing()))
		return out)

## Mosquito gordito, el estorbo del vuelo.
static func midge() -> Mesh:
	return _once("midge", func():
		var k := MeshKit.new()
		k.paint(Color("6a5a9a"), 0.95).ball(Vector3(0, 0, 0), Vector3(1.0, 0.95, 1.05), 20, 14)
		k.paint(Color("efe2ff"), 0.9).ball(Vector3(0, -0.25, -0.75), Vector3(0.72, 0.68, 0.95), 16, 12)
		for i in 3:
			k.paint(Color("6a5a9a"), 0.8).tube(RaceProps.arc(Vector3(0, -0.25, -0.9 - 0.25 * i), Vector3.RIGHT, Vector3.UP, 0.70 - 0.09 * i, 0, TAU, 20), 0.06, 5)
		_eyes(k, Vector3(0.40, 0.25, 0.80), 0.36)
		k.paint(Color("ffb070"), 0.4, 0.0, 0.2).tube([Vector3(0, -0.12, 0.98), Vector3(0, -0.25, 1.5), Vector3(0, -0.55, 1.85)], [0.10, 0.07, 0.03], 7)
		for sg in [-1.0, 1.0]:
			k.paint(Color("dff0ff"), 0.12, 0.6, 0.12).lathe_at(Vector3(sg * 0.6, 0.7, -0.1), Vector3(sg * 1.0, 0.55, -0.35), [Vector2(0.05, 0), Vector2(0.42, 1.0), Vector2(0.36, 1.7), Vector2(0, 2.1)], 9)
			for i in 3:
				k.paint(Color("40345e"), 0.6).tube([Vector3(sg * 0.5, -0.7, 0.4 - 0.4 * i), Vector3(sg * 1.0, -1.1, 0.4 - 0.4 * i), Vector3(sg * 0.9, -1.7, 0.5 - 0.4 * i)], [0.06, 0.05, 0.03], 5)
		return k.commit(toy()))

## Mariposa apoyada con las alas abiertas en el piso: [cuerpo, ala de adelante, ala de atrás].
static func moth(v: int) -> Array:
	return _once("moth%d" % v, func():
		var c: Color = [Color("f0943a"), Color("4f8ff0"), Color("d870c8")][v]
		var k := MeshKit.new()
		k.paint(Color("6a4a3c"), 0.95).ball(Vector3(0, 0.7, -1.2), Vector3(0.8, 0.75, 1.3), 18, 12)
		k.ball(Vector3(0, 0.55, 1.6), Vector3(0.60, 0.55, 2.4), 16, 12)
		for i in 5:
			k.paint(c.lightened(0.3), 0.9).tube(RaceProps.arc(Vector3(0, 0.55, 0.6 + 0.6 * i), Vector3.RIGHT, Vector3.UP, 0.58 - 0.05 * i, 0, TAU, 18), 0.07, 5)
		k.paint(Color("7a5644"), 0.95).ball(Vector3(0, 0.95, -2.7), Vector3(0.72, 0.68, 0.62), 18, 12)
		k.xf = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		_eyes(k, Vector3(0.42, 1.1, 3.15), 0.28)
		k.xf = Transform3D.IDENTITY
		for sg in [-1.0, 1.0]:
			k.paint(Color("3a2a28"), 0.6).tube([Vector3(sg * 0.25, 1.5, -2.9), Vector3(sg * 0.8, 2.6, -3.8), Vector3(sg * 1.9, 3.0, -4.3)], [0.06, 0.05, 0.04], 6)
			k.paint(c, 0.6, 0.0, 0.3).ball(Vector3(sg * 1.9, 3.0, -4.3), Vector3(0.16, 0.16, 0.2), 8, 6)
		var out := [k.commit(toy())]
		for back in 2:
			var w := MeshKit.new()
			w.paint(c if back == 0 else c.lerp(Color("ffe0a0") if v == 0 else Color("d8c0ff"), 0.25), 0.5)
			for i in 19:
				var t := i / 18.0
				for j in 13:
					var s := j / 12.0
					var a := lerpf(-1.02, 0.10, s) if back == 0 else lerpf(0.02, 1.15, s)
					var long := (9.6 + 1.0 * sin(s * PI) - 1.6 * absf(s - 0.25)) if back == 0 else (7.6 + 0.9 * sin(s * PI) + 0.25 * sin(s * 19.0))
					w.vert(Vector3(0.35 + cos(a) * long * t, 0.05 * sin(t * PI) * 1.0, sin(a) * long * t - 0.5 + 0.6 * back), Vector3.UP, Vector2(t, s))
			for i in 18:
				for j in 12:
					var q := i * 13 + j
					w.idx.append_array([q, q + 13, q + 1, q + 1, q + 13, q + 14])
			out.append(w.commit(moth_wing()))
		return out)

static func spot() -> Mesh:
	return _once("spot", func():
		var p := PlaneMesh.new()
		p.size = Vector2(2.9, 2.9)
		p.material = mat("grove_spot", {"colors": PackedVector3Array([Vector3(1.0, 0.78, 0.16), Vector3(0.16, 0.62, 1.0), Vector3(1.0, 0.30, 0.42), Vector3(0.36, 0.90, 0.46)])})
		return p)

# ---------------------------------------------------------------- agua

static func drop() -> Mesh:
	return _once("drop", func():
		var k := MeshKit.new()
		var prof := []
		for i in 25:
			var t := PI * i / 24.0
			prof.append(Vector2(sin(t), -cos(t) * (0.80 if t < PI * 0.5 else 0.94)))
		k.lathe(prof, 36)
		return k.commit(dew()))

static func lamp(lit: bool) -> Mesh:  # nenúfar chiquito que se enciende
	return _once("lamp%s" % lit, func():
		var k := MeshKit.new()
		for ring in 3:
			var many := 9 - ring * 2
			for i in many:
				var a := TAU * i / many + ring * 0.4
				var d := Vector3(cos(a), 0, sin(a))
				var root := Color("ff7fb8") if lit else Color("6f7686")
				var tip := Color("fff0f6") if lit else Color("a4aab8")
				k.paint(root, 0.45, -1.0)
				Relics.leaf(k, d * 0.18 + Vector3(0, 0.08 + 0.05 * ring, 0), (d + Vector3(0, -0.12 + 0.46 * ring, 0)).normalized(), Vector3.UP, 1.80 - 0.28 * ring, 0.40 - 0.05 * ring, 0.30, root.lerp(tip, 0.2 * ring), tip, 0.10 if lit else 0.0, 5)
		for i in 16:  # estambres
			var a := i * 2.4
			var w := 0.10 + 0.018 * i
			k.paint(Color("ffcf4a") if lit else Color("6a6a60"), 0.4, 0.0, 0.8 if lit else 0.0).tube([Vector3(cos(a) * w * 0.5, 0.25, sin(a) * w * 0.5), Vector3(cos(a) * w, 0.62, sin(a) * w), Vector3(cos(a) * w * 1.5, 0.86, sin(a) * w * 1.5)], [0.025, 0.03, 0.055], 5)
		return k.commit(toy()))

## La hoja que hace de balsa.
static func raft() -> Mesh:
	return _once("raft", func():
		var k := MeshKit.new()
		var r := GroveSim.BOAT_R + 0.35
		for i in 13:
			var t := i / 12.0
			for j in 41:
				var a := 0.12 + (TAU - 0.24) * j / 40.0
				var edge := smoothstep(0.80, 1.0, t)
				k.paint(Color(0.40, 0.66, 0.22).lerp(Color(0.62, 0.36, 0.26), edge * 0.35))
				k.rough = 0.0
				var y := 0.10 + 0.55 * edge * edge + 0.03 * sin(a * 9.0) * t
				var u := fmod(a / TAU * 9.0, 1.0)
				k.vert(Vector3(cos(a) * r * t, y, sin(a) * r * t), Vector3(-cos(a) * edge * 0.7, 1, -sin(a) * edge * 0.7), Vector2(u if int(a / TAU * 9.0) % 2 == 0 else 1.0 - u, 0.1 + t * 0.85))
		for i in 12:
			for j in 40:
				var q := i * 41 + j
				k.idx.append_array([q, q + 1, q + 41, q + 1, q + 42, q + 41])
		return k.commit(mat("grove_leaf", {"sway": 0.0, "ribs": 5.0})))

static func sprout(alive: bool, big: bool) -> Mesh:
	return _once("sprout%s%s" % [alive, big], func():
		var k := MeshKit.new()
		var l := MeshKit.new()
		var c := Color(0.50, 0.80, 0.26) if alive else Color(0.55, 0.46, 0.28)
		if alive:
			_stalk(k, [Vector3(0, -0.4, 0), Vector3(0.3, 3.0, 0), Vector3(-0.2, 6.4, 0.2)], 0.24, c, 0.0)
			for i in 6:
				var a := i * 2.4
				var d := Vector3(cos(a), 0, sin(a))
				var from := Vector3(0.1, 1.4 + 0.8 * i, 0)
				l.paint(c.lightened(0.05 * i))
				strip(l, curve([from, from + d * 1.6 + Vector3(0, 0.8, 0), from + d * 3.4 + Vector3(0, 0.3, 0)]), oval(0.95), 0.2, 0.05, 0.3, 10, 5)
			var tone := Color("b48aff") if big else Color("ffd35a")
			for i in 10:
				var a := TAU * i / 10.0
				k.paint(tone.lerp(Color.WHITE, 0.25 * (i % 2)), 0.5, -1.0, 0.12).lathe_at(Vector3(-0.2, 6.5, 0.2), Vector3(cos(a), 0.45, sin(a)), [Vector2(0.10, 0.2), Vector2(0.42, 1.2), Vector2(0.30, 2.0), Vector2(0, 2.5)], 7)
			k.paint(Color("ffb03a"), 0.8, 0.0, 0.35).ball(Vector3(-0.2, 6.65, 0.2), Vector3(0.70, 0.45, 0.70), 14, 8)
		else:  # brote caído
			_stalk(k, [Vector3(0, -0.3, 0), Vector3(0.1, 1.5, 0), Vector3(0.7, 1.95, 0.1), Vector3(1.2, 1.3, 0.2)], 0.15, c, 0.0)
			for sg in [-1.0, 1.0]:
				l.paint(c)
				strip(l, curve([Vector3(1.2, 1.3, 0.2), Vector3(1.5, 1.0, 0.2 + sg * 0.5), Vector3(1.6, 0.35, 0.2 + sg * 0.8)]), oval(0.36), 0.5, 0.0, 0.1, 8, 4)
		return k.commit(toy(), l.commit(mat("grove_leaf", {"ribs": 6.0}))))

## Círculo de piedritas donde va la gota: violeta si pide una grande.
static func saucer(big: bool) -> Mesh:
	return _once("saucer%s" % big, func():
		var k := MeshKit.new()
		var c := Color("b48aff") if big else Color("8fe8ff")
		for i in 14 if big else 11:
			var a := TAU * i / (14.0 if big else 11.0)
			var r := 2.4 if big else 1.8
			k.paint(c.lerp(Color.WHITE, 0.3 * (i % 2)), 0.15, 0.4, 0.10).ball(Vector3(cos(a) * r, 0.12, sin(a) * r), Vector3(0.34, 0.24, 0.30), 9, 6)
		return k.commit(toy()))

static func seed_fluff() -> Mesh:  # panadero que vuela
	return _once("fluff", func():
		var k := MeshKit.new()
		k.paint(Color("8a6a48"), 0.7).tube([Vector3(0, -1.6, 0), Vector3(0, -1.2, 0)], [0.05, 0.03], 4)
		k.paint(Color("fff8ec"), 0.7, -1.0, 0.10).tube([Vector3(0, -1.2, 0), Vector3(0, 0, 0)], 0.012, 3)
		for i in 26:
			var a := i * 2.4
			var t := sqrt((i + 0.5) / 26.0)
			k.tube([Vector3.ZERO, Vector3(cos(a) * t * 0.9, 0.62 - 0.35 * t * t, sin(a) * t * 0.9)], [0.012, 0.007], 3)
		return k.commit(toy()))

# ---------------------------------------------------------------- telas

static func net_disc() -> Mesh:
	return _once("net_disc", func():
		var k := MeshKit.new()
		for i in 9:
			for j in 33:
				var a := TAU * j / 32.0
				var r := i / 8.0
				k.vert(Vector3(cos(a) * r, sin(a) * r, 0), Vector3.BACK, Vector2(0.5 + 0.5 * cos(a) * r, 0.5 + 0.5 * sin(a) * r))
		for i in 8:
			for j in 32:
				var q := i * 33 + j
				k.idx.append_array([q, q + 33, q + 1, q + 1, q + 33, q + 34])
		return k.commit(web()))

## Nudo de sueño: ovillo oscuro con espinas de vidrio y un ojo de luz.
static func knot(violet: bool) -> Mesh:
	return _once("knot%s" % violet, func():
		var k := MeshKit.new()
		var c := Color("b06aff") if violet else Color("5a78c8")
		var r := RandomNumberGenerator.new()
		r.seed = 4
		for i in 16:
			var x := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
			var y := x.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
			k.paint(Color("2a2348").lerp(c, 0.12 + 0.25 * r.randf()), 0.35, 0.6).tube(RaceProps.arc(Vector3.ZERO, x, y, r.randf_range(0.78, 0.98), 0, TAU, 26), r.randf_range(0.05, 0.12), 6)
		k.paint(c, 0.2, 0.0, 1.0).ball(Vector3.ZERO, Vector3.ONE * 0.66, 14, 10)
		return k.commit(toy()))

# ---------------------------------------------------------------- la reina

const LILAC := Color("b9a2e6")
const CREAM := Color("fff0dc")
const GOLD := Color("f2c14e")

static func fur(level: int, long := 0.34) -> ShaderMaterial:
	return _once("fur%d_%.2f" % [level, long], func():
		var first := toy()
		var base: ShaderMaterial = first.duplicate()
		_mats["fur%d_%.2f" % [level, long]] = base
		var last := base
		var layers: int = [5, 8, 11, 15][level] if long > 0.2 else [3, 5, 6, 8][level]  # pelo corto: menos capas
		for i in layers:
			var f := CineKit._shader("fur", {"shell": (i + 1.0) / layers, "limb": 0, "length_": long})
			last.next_pass = f
			last = f
		return base)

## Partes de la reina: [panza, pecho y cabeza, alhajas y ojos]. Mira hacia +Z.
static func queen() -> Array:
	return _once("queen", func():
		var a := MeshKit.new()  # abdomen
		a.paint(LILAC, 0.95).ball(Vector3(0, 0, 0), Vector3(3.5, 3.2, 3.9), 32, 20)
		for i in a.v.size():  # manchas crema en forma de hoja sobre el lomo
			var p := a.v[i]
			var stripe := smoothstep(0.25, 0.0, absf(fmod(p.z + 12.0 + absf(p.x) * 0.55, 1.7) - 0.85) - 0.18) * smoothstep(-0.6, 0.8, p.y)
			var c := LILAC.lerp(CREAM, stripe).lerp(Color("8f78cc"), smoothstep(0.5, -2.6, p.y) * 0.6)
			a.c[i] = Color(c.r, c.g, c.b, 0.0)
		var b := MeshKit.new()
		b.paint(LILAC.lightened(0.12), 0.95).ball(Vector3(0, 0, 0), Vector3(2.1, 1.9, 2.1), 28, 18)
		b.paint(CREAM, 0.95).ball(Vector3(0, -0.15, 1.35), Vector3(1.85, 1.62, 1.55), 28, 18)  # carita
		b.paint(LILAC.lightened(0.25), 0.95)
		for sg in [-1.0, 1.0]:  # patitas de la boca, como mofletes
			b.ball(Vector3(sg * 0.62, -1.0, 2.55), Vector3(0.48, 0.55, 0.46), 12, 8)
		b.paint(CREAM, 0.95)
		for i in 14:  # cuello de piel
			var t := TAU * i / 14.0
			b.ball(Vector3(cos(t) * 1.9, sin(t) * 1.7 + 0.1, -0.35), Vector3(0.62, 0.62, 0.55), 9, 6)
		var j := MeshKit.new()
		_eyes(j, Vector3(0.74, 0.18, 2.62), 0.62)
		_eyes(j, Vector3(1.42, 0.62, 2.02), 0.30)
		for sg in [-1.0, 1.0]:
			for i in 4:  # pestañas
				var t := lerpf(0.3, 1.25, i / 3.0)
				var p := Vector3(sg * (0.74 + cos(t) * 0.52), 0.18 + sin(t) * 0.62, 2.82)
				j.paint(Color("2a1c30"), 0.4).tube([p, p + Vector3(sg * cos(t) * 0.34, sin(t) * 0.34, 0.18), p + Vector3(sg * cos(t) * 0.48, sin(t) * 0.62, 0.16)], [0.045, 0.035, 0.0], 5)
			j.paint(Color("ff9ab8"), 0.8, -0.3, 0.05).ball(Vector3(sg * 1.25, -0.50, 2.42), Vector3(0.30, 0.18, 0.14), 10, 6)
		j.paint(Color("8a3a58"), 0.4).tube([Vector3(-0.30, -0.62, 2.88), Vector3(-0.12, -0.74, 2.95), Vector3(0, -0.68, 2.97), Vector3(0.12, -0.74, 2.95), Vector3(0.30, -0.62, 2.88)], 0.045, 6)
		# corona
		j.xf = Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, 1.62, 0.95))
		j.paint(GOLD, 0.16, 0.0).lathe([Vector2(1.02, 0.0), Vector2(1.10, 0.06), Vector2(1.10, 0.34), Vector2(1.02, 0.40), Vector2(0.96, 0.34), Vector2(0.96, 0.02)], 40)
		for i in 9:
			var t := TAU * i / 9.0 + PI * 0.5
			var d := Vector3(cos(t), 0, sin(t))
			var tall := 1.5 if i == 0 else (1.05 if i % 2 == 0 else 0.8)
			j.paint(GOLD, 0.16).tube([d * 1.03 + Vector3(0, 0.3, 0), d * 1.12 + Vector3(0, 0.3 + tall * 0.5, 0), d * 1.22 + Vector3(0, 0.3 + tall, 0)], [0.15, 0.10, 0.03], 7)
			j.paint(Color("fff6e8"), 0.12, 0.5).ball(d * 1.22 + Vector3(0, 0.36 + tall, 0), Vector3.ONE * 0.13, 10, 7)
			j.paint([Color("ff4f8a"), Color("4fd0ff"), Color("7affb0")][i % 3], 0.05, 0.4, 0.25).ball(d * 1.12 + Vector3(0, 0.2, 0), Vector3(0.13, 0.13, 0.13), 10, 7)
		j.xf = Transform3D.IDENTITY
		# collar de gotas
		for i in 15:
			var t := lerpf(PI * 0.95, PI * 2.05, i / 14.0)
			var p := Vector3(cos(t) * 2.0, sin(t) * 1.75 - 0.10, 0.95 - 0.25 * sin(t))
			j.paint(Color("e8fbff") if i % 2 == 0 else GOLD, 0.06, 0.5, 0.12).ball(p, Vector3.ONE * (0.20 if i % 2 == 0 else 0.12), 12, 8)
		j.paint(Color("ff5a9a"), 0.04, 0.4, 0.35).lathe_at(Vector3(0, -2.2, 1.35), Vector3(0, -1, 0.2), [Vector2(0, -0.1), Vector2(0.34, 0.2), Vector2(0.20, 0.6), Vector2(0, 0.8)], 8)
		return [a.commit(toy()), b.commit(toy()), j.commit(toy())])

## Joyas del lomo: van aparte porque siguen a la panza.
static func queen_gems() -> Mesh:
	return _once("queen_gems", func():
		var k := MeshKit.new()
		for i in 7:
			var z := lerpf(-2.7, 2.6, i / 6.0)
			var y := 3.25 * sqrt(maxf(0.0, 1.0 - z * z / 15.4))
			k.paint(GOLD, 0.16).ball(Vector3(0, y, z), Vector3(0.42, 0.20, 0.42), 12, 6)
			k.paint([Color("ff5a9a"), Color("5ad8ff"), Color("8affb8")][i % 3], 0.05, 0.4, 0.3).ball(Vector3(0, y + 0.16, z), Vector3(0.26, 0.22, 0.26), 12, 7)
			if i < 6:
				for sg in [-1.0, 1.0]:
					var p := []
					for q in 9:
						var t := q / 8.0
						var a: float = sg * (0.10 + t * 1.15)
						var zz := z + 0.45 + 0.35 * sin(t * PI)
						var s := sqrt(maxf(0.0, 1.0 - zz * zz / 15.6))
						p.append(Vector3(sin(a) * 3.62 * s, cos(a) * 3.36 * s, zz))
					k.paint(GOLD, 0.2, 0.0).tube(p, 0.05, 5)
					k.paint(Color("e8fbff"), 0.06, 0.5, 0.15).ball(p[8], Vector3.ONE * 0.16, 9, 6)
		return k.commit(toy()))

## Tramo de pata, de largo 1 sobre +Y. seg 0..2.
static func limb(seg: int) -> Mesh:
	return _once("limb%d" % seg, func():
		var k := MeshKit.new()
		var f: float = [0.46, 0.38, 0.27][seg]
		var c: Color = [LILAC, LILAC.lightened(0.15), CREAM][seg]
		var prof := []
		for i in 9:
			var t := i / 8.0
			prof.append(Vector2(f * (0.62 + 0.38 * sin(PI * minf(1.0, t * 1.1))) * (1.0 if seg < 2 else lerpf(1.1, 0.55, t)), t))
		k.paint(c, 0.95).lathe([Vector2(0, -0.03)] + prof + [Vector2(0, 1.03)], 11)
		return k.commit(toy()))

static func bangle(foot: bool) -> Mesh:  # pulsera de la rodilla, o botita
	return _once("bangle%s" % foot, func():
		var k := MeshKit.new()
		if foot:
			k.paint(LILAC.darkened(0.15), 0.95).ball(Vector3(0, 0.25, 0.1), Vector3(0.48, 0.38, 0.58), 14, 9)
		else:
			k.paint(GOLD, 0.16).tube(RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, 0.46, 0, TAU, 24), 0.09, 8)
			for i in 6:
				var a := TAU * i / 6.0
				k.paint([Color("ff5a9a"), Color("5ad8ff")][i % 2], 0.05, 0.4, 0.3).ball(Vector3(cos(a) * 0.54, 0, sin(a) * 0.54), Vector3.ONE * 0.10, 8, 6)
		return k.commit(toy()))

## Pompón: arañita bebé, puro pelo y ojos.
static func pompom() -> Array:
	return _once("pompom", func():
		var k := MeshKit.new()
		k.paint(Color("ffd6e6"), 0.95).ball(Vector3(0, 0.85, 0), Vector3(0.75, 0.70, 0.72), 22, 15)
		var e := MeshKit.new()
		_eyes(e, Vector3(0.30, 0.98, 0.78), 0.24)
		for sg in [-1.0, 1.0]:
			for i in 4:
				e.paint(Color("d890b4"), 0.8)
				_leg(e, Vector3(sg * 0.45, 0.75, 0.45 - 0.3 * i), Vector3(sg * 1.0, 1.0, 0.6 - 0.4 * i), Vector3(sg * 1.15, 0.0, 0.75 - 0.5 * i), 0.07, 0.5 * ((i + (0 if sg > 0 else 1)) % 2))
		e.paint(GOLD, 0.2).lathe_at(Vector3(0, 1.72, 0.05), Vector3.UP, [Vector2(0.24, 0), Vector2(0.30, 0.22), Vector2(0.24, 0.2), Vector2(0.2, 0)], 8)
		return [k.commit(toy()), e.commit(bug_mat())])

## Aro del vuelo: rocío ensartado en un hilo de seda.
static func hoop() -> Mesh:
	return _once("hoop", func():
		var k := MeshKit.new()
		k.paint(Color("ffe6a8"), 0.3, 0.0, 0.5).tube(RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 1.0, 0, TAU, 44), 0.018, 6)
		for i in 22:
			var a := TAU * i / 22.0
			k.paint(Color("ffd873") if i % 2 == 0 else Color("bff0ff"), 0.05, 0.6, 0.55).ball(Vector3(cos(a), sin(a), 0), Vector3.ONE * (0.085 if i % 2 == 0 else 0.055), 10, 7)
		return k.commit(toy()))

static func pillar(v: int) -> Mesh:  # tallo que cruza el vuelo; radio 5 en la base común
	return _once("pillar%d" % v, func():
		var k := MeshKit.new()
		var l := MeshKit.new()
		_stalk(k, [Vector3(0, -30, 0), Vector3(0.8, 10, 0), Vector3(-0.6, 60, 0)], 4.7, [Color(0.46, 0.64, 0.26), Color(0.58, 0.44, 0.28), Color(0.52, 0.66, 0.30)][v], 0.0, 22)
		for i in 5:
			var y := -4.0 + 11.0 * i
			k.paint(Color(0.62, 0.72, 0.36), 0.5, -0.3).tube(RaceProps.arc(Vector3(0.4, y, 0), Vector3.RIGHT, Vector3.BACK, 4.6, 0, TAU, 22), 0.7, 7)
		return k.commit(thing(), l.commit(leaf_mat()) if not l.v.is_empty() else null))
