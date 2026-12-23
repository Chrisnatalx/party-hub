## Piezas del bosque de cine: materiales escaneados y árboles gigantes armados con ellos.
class_name CineKit
extends RefCounted

const TEX := "res://games/cine/tex/"
const DIR := "res://games/cine/shaders/"
## planta: [cuántas mallas, tinte, vaivén, luz que la atraviesa]
const PLANTS := {
	"fern": [4, Color(0.80, 0.92, 0.62), 0.22, 1.1], "grass": [7, Color(0.80, 0.98, 0.50), 0.42, 1.0], "reed": [3, Color(0.78, 0.92, 0.50), 0.36, 1.0],
	"celandine": [4, Color(0.95, 1.0, 0.8), 0.25, 0.9], "periwinkle": [3, Color(1.0, 0.95, 1.05), 0.30, 0.9], "weed": [3, Color(0.85, 1.0, 0.65), 0.15, 0.9], "nettle": [2, Color(0.80, 0.95, 0.6), 0.25, 0.9]}

static func tex(name: String) -> Texture2D:
	return load(TEX + name + ".webp")

static func _shader(file: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + file + ".gdshader")
	m.set_shader_parameter("noise_tex", RaceLook.noise())
	for q in params:
		m.set_shader_parameter(q, params[q])
	return m

static func solid(name: String, moss: float, tint := Color.WHITE) -> ShaderMaterial:
	return _shader("solid", {"c_tex": tex(name + "_c"), "n_tex": tex(name + "_n"), "moss_c": tex("mossy_c"), "moss_n": tex("mossy_n"), "moss": moss, "tint": Vector3(tint.r, tint.g, tint.b)})

static func plant(name: String, range_ := 0.0) -> ShaderMaterial:
	var q: Array = PLANTS[name]
	return _shader("plant", {"c_tex": tex(name + "_c"), "n_tex": tex(name + "_n"), "tint": Vector3(q[1].r, q[1].g, q[1].b), "sway": q[2], "shine": q[3], "range_": range_})

static func canopy() -> ShaderMaterial:
	return _shader("plant", {"c_tex": tex("leaves_c"), "n_tex": tex("leaves_n"), "tint": Vector3(0.74, 0.98, 0.52), "sway": 0.22, "card": 1.0, "shine": 1.25})

static func ground() -> ShaderMaterial:
	return _shader("ground", {"a_c": tex("litter_c"), "a_n": tex("litter_n"), "b_c": tex("mossy_c"), "b_n": tex("mossy_n"), "p_c": tex("path_c"), "p_n": tex("path_n")})

static func mesh(name: String, i: int) -> Mesh:
	return load("res://games/cine/mesh/%s_%d.res" % [name, i])

# ---------------------------------------------------------------- árboles

## Tubo con corteza a lo largo de un camino. `flare` abre raíces en la base.
static func _bark(st: SurfaceTool, base: int, path: Array, rad: Array, sides: int, cuts: int, r: RandomNumberGenerator, roots := 0.0) -> int:
	var lobes := []
	for i in 6:
		lobes.append([TAU * (i + r.randf_range(-0.28, 0.28)) / 6.0, r.randf_range(0.55, 1.25)])
	var curve := Curve3D.new()
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]) / 6.0
		curve.add_point(path[i], -d, d)
	var long := curve.get_baked_length()
	var turns := maxf(1.0, roundf(rad[0] * TAU / 2.5))
	var side := Vector3.RIGHT
	for j in cuts + 1:
		var t := pow(float(j) / cuts, 1.6 if roots > 0.0 else 1.0)  # más cortes abajo, donde se ve
		var at := curve.sample_baked(t * long, true)
		var up := (curve.sample_baked(minf(t * long + 0.1, long), true) - curve.sample_baked(maxf(t * long - 0.1, 0.0), true)).normalized()
		side = (side - up * side.dot(up)).normalized()
		var f := up.cross(side)
		var q := t * (rad.size() - 1)
		var fat := lerpf(rad[int(q)], rad[mini(int(q) + 1, rad.size() - 1)], q - floorf(q))
		for i in sides + 1:
			var a := TAU * i / sides
			var bump := 0.045 * sin(a * 3.0 + t * 9.0) + 0.03 * sin(a * 7.0 - t * 23.0)
			var rr := fat * (1.0 + bump)
			var dark := 0.0
			if roots > 0.0:
				var y := maxf(0.0, at.y)
				var s := 0.0
				for l in lobes:
					s += l[1] * pow(maxf(0.0, cos(angle_difference(a, l[0]))), 9.0)
				rr += roots * s * (1.05 * exp(-y / 0.55) + 0.34 * exp(-y / 2.6))
				dark = 0.45 * exp(-y / 0.45) * (1.0 - clampf(s, 0.0, 1.0))
			st.set_uv(Vector2(turns * i / sides, t * long / 2.5))
			st.set_color(Color(0.35 * exp(-maxf(0.0, at.y) / 2.5) if roots > 0.0 else 0.15, dark, 0))
			st.set_normal(side * cos(a) + f * sin(a))
			st.add_vertex(at + (side * cos(a) + f * sin(a)) * rr)
	for j in cuts:
		for i in sides:
			var o := base + j * (sides + 1) + i
			for k in [o, o + 1, o + sides + 1, o + 1, o + sides + 2, o + sides + 1]:
				st.add_index(k)
	return base + (cuts + 1) * (sides + 1)

static func _lod(st: SurfaceTool) -> Mesh:
	var a := st.commit_to_arrays()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()

## Un manojo de planchitas con ramas reales. Las normales miran hacia afuera de la copa.
static func _leaves(st: SurfaceTool, base: int, c: Vector3, size: float, count: int, r: RandomNumberGenerator, heart: Vector3, wide: float) -> int:
	for i in count:
		var dir := Vector3(r.randfn(), r.randfn() * 0.45, r.randfn()).normalized()
		var at := c + dir * size * 0.42 * r.randf()
		var face := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.75, 0.75))
		var s := size * r.randf_range(0.42, 0.62)
		var cell := Vector2(r.randi() % 2, r.randi() % 2) * 0.5
		var out := (at - heart).normalized()
		var flip := 1.0 if r.randf() < 0.5 else -1.0
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := at + face * Vector3(q.x * s, q.y * s, 0.16 * s * (1.0 - absf(q.x)))
			st.set_uv(cell + Vector2(0.5 + 0.485 * q.x * flip, 0.5 - 0.485 * q.y) * 0.5)
			st.set_color(Color(clampf((p - heart).length() / wide, 0.25, 1.0), 1.0 + 0.6 * q.length(), 0))
			st.set_normal((out + face.z * 0.35 * signf(face.z.dot(out)) + Vector3(0, 0.25, 0)).normalized())
			st.add_vertex(p)
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_index(base + k)
		base += 4
	return base

## Árbol gigante: [tronco y ramas, copa].
static func giant(v: int) -> Array:
	return RaceLook._once("cine_giant%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 70 + v
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lf := SurfaceTool.new()
		lf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bend := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1))
		var trunk := [Vector3(0, -0.9, 0), Vector3(0, 1.5, 0), bend * 0.35 + Vector3(0, 7, 0), bend * 0.2 + Vector3(0, 14, 0), bend + Vector3(0, 22, 0)]
		var n := _bark(st, 0, trunk, [1.0, 0.92, 0.80, 0.70, 0.60, 0.48, 0.34, 0.12], 56, 84, r, 1.0)
		var heart := bend * 0.6 + Vector3(0, 15.5, 0)
		var f := 0
		for i in 8:
			var a := TAU * i / 8.0 + r.randf_range(-0.3, 0.3)
			var y := lerpf(7.5, 18.5, i / 7.0) + r.randf_range(-0.8, 0.8)
			var d := Vector3(cos(a), 0, sin(a))
			var long := r.randf_range(4.5, 7.0) * (1.0 - 0.3 * i / 7.0)
			var from := bend * (0.3 if y < 14.0 else 0.6) + Vector3(0, y, 0)
			var tip := from + d * long + Vector3(0, long * r.randf_range(0.15, 0.6), 0)
			n = _bark(st, n, [from, from + d * long * 0.45 + Vector3(0, long * 0.05, 0), tip], [0.30, 0.22, 0.06], 9, 10, r)
			f = _leaves(lf, f, tip, 5.6, 11, r, heart, 9.0)
			f = _leaves(lf, f, from + (tip - from) * 0.6 + Vector3(0, 0.8, 0), 4.6, 6, r, heart, 9.0)
		f = _leaves(lf, f, bend + Vector3(0, 21.5, 0), 7.0, 16, r, heart, 9.0)
		st.generate_normals()
		st.generate_tangents()
		lf.generate_tangents()
		return [_lod(st), lf.commit()])

## Árbol joven para el fondo y los bordes: [tronco, copa].
static func young(v: int) -> Array:
	return RaceLook._once("cine_young%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 170 + v
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lf := SurfaceTool.new()
		lf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tall := r.randf_range(5.0, 7.5)
		var lean := Vector3(r.randf_range(-0.8, 0.8), 0, r.randf_range(-0.8, 0.8))
		var n := _bark(st, 0, [Vector3(0, -0.3, 0), lean * 0.2 + Vector3(0, tall * 0.4, 0), lean + Vector3(0, tall, 0)], [0.15, 0.11, 0.07, 0.03], 9, 16, r)
		var heart := lean * 0.6 + Vector3(0, tall * 0.7, 0)
		var f := 0
		for i in 7:
			var a := i * 2.4 + r.randf()
			var y := lerpf(tall * 0.32, tall * 0.9, i / 6.0)
			var from := lean * (y / tall) + Vector3(0, y, 0)
			var tip := from + Vector3(cos(a), 0.45, sin(a)) * r.randf_range(0.9, 1.7)
			n = _bark(st, n, [from, tip], [0.05, 0.02], 5, 3, r)
			f = _leaves(lf, f, tip, 2.5, 4, r, heart, 3.0)
		f = _leaves(lf, f, lean + Vector3(0, tall, 0), 2.3, 4, r, heart, 3.0)
		st.generate_normals()
		st.generate_tangents()
		lf.generate_tangents()
		return [_lod(st), lf.commit()])

# ---------------------------------------------------------------- faroles

## Farol de camino: poste de tronco, base de piedra, jaula de hierro y vidrio con luz.
static func lantern(lit: bool) -> Mesh:
	return RaceLook._once("cine_lantern%s" % lit, func():
		var k := MeshKit.new()
		var iron := Color("23262b")
		k.paint(iron, 0.42, 0.9).lathe([Vector2(0.20, 2.02), Vector2(0.34, 2.06), Vector2(0.36, 2.12), Vector2(0.30, 2.16)], 6)
		k.paint(iron, 0.42, 0.9).lathe([Vector2(0.46, 2.80), Vector2(0.44, 2.86), Vector2(0.22, 3.08), Vector2(0.07, 3.20), Vector2(0.05, 3.32), Vector2(0.0, 3.36)], 6)
		for i in 6:
			var a := TAU * i / 6.0
			k.paint(iron, 0.42, 0.9).tube([Vector3(cos(a) * 0.32, 2.12, sin(a) * 0.32), Vector3(cos(a) * 0.36, 2.84, sin(a) * 0.36)], 0.022, 5)
		k.paint(iron, 0.42, 0.9).tube([Vector3(0, 3.34, 0), Vector3(0.09, 3.46, 0), Vector3(0, 3.56, 0), Vector3(-0.09, 3.46, 0), Vector3(0, 3.34, 0)], 0.02, 5)
		if lit:
			k.paint(Color("ffb650"), 0.2, 0.0, 1.0).ball(Vector3(0, 2.44, 0), Vector3(0.15, 0.25, 0.15), 12, 9)
		else:
			k.paint(Color("3a4450"), 0.12, 0.0).ball(Vector3(0, 2.44, 0), Vector3(0.12, 0.20, 0.12), 12, 9)
		return k.commit(AdventureModels.mat(0.6)))

# ---------------------------------------------------------------- personajes

static func skin() -> ShaderMaterial:
	return RaceLook._once("cine_skin", func():
		return _shader("skin", {"wool_c": tex("wool_c"), "wool_n": tex("wool_n"), "limb": 1}))

## Personaje con pelo. Cuántas capas, según la calidad.
static func fur(level: int) -> ShaderMaterial:
	return RaceLook._once("cine_fur%d" % level, func():
		var first := _shader("skin", {"wool_c": tex("wool_c"), "wool_n": tex("wool_n"), "limb": 1})
		var last := first
		var layers: int = [5, 10, 16, 22][level]
		for i in layers:
			var f := _shader("fur", {"shell": (i + 1.0) / layers, "limb": 1})
			last.next_pass = f
			last = f
		return first)
