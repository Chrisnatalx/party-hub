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
	return _shader("plant", {"c_tex": tex("leaves_c"), "n_tex": tex("leaves_n"), "tint": Vector3(0.86, 1.02, 0.58), "sway": 0.20, "card": 1.0, "shine": 1.7})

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

## Una ramita con hojas de verdad: lámina doblada al medio que cae por su peso. Nace en `at`.
## COLOR: r = qué tan afuera de la copa está, g = cuánto se mueve, b = número al azar de la ramita.
static func _sprig(st: SurfaceTool, base: int, at: Vector3, dir: Vector3, long_: float, cell: int, r: RandomNumberGenerator, heart: Vector3, wide: float, fine := true) -> int:
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT).normalized().rotated(dir, r.randf_range(-1.1, 1.1))
	var face := side.cross(dir)
	var flip := 1.0 if r.randf() < 0.5 else -1.0
	var luck := r.randf_range(0.02, 1.0)
	var corner := Vector2(cell % 2, cell / 2) * 0.5
	var us: Array = [-1.0, 0.0, 1.0] if fine else [-1.0, 1.0]
	var vs: Array = [0.0, 0.5, 1.0] if fine else [0.0, 1.0]
	for v: float in vs:
		for u: float in us:
			var p := at + dir * long_ * v + side * u * long_ * 0.5 - face * absf(u) * long_ * 0.13 + Vector3.DOWN * long_ * 0.24 * v * v
			var out := (p - heart).normalized()
			st.set_uv(corner + Vector2(0.5 + 0.49 * u * flip, 0.992 - 0.984 * v) * 0.5)
			st.set_color(Color(clampf((p - heart).length() / wide, 0.22, 1.0), 1.0 + 0.8 * v, luck))
			st.set_normal((out * 0.9 + face * signf(face.dot(out) + 0.001) * 0.55 + side * u * 0.30 + Vector3(0, 0.25, 0)).normalized())
			st.add_vertex(p)
	var n := us.size()
	for y in vs.size() - 1:
		for x in n - 1:
			var o := base + y * n + x
			for k in [o, o + 1, o + n, o + 1, o + n + 1, o + n]:
				st.add_index(k)
	return base + n * vs.size()

## Un manojo de ramitas alrededor de `c`, que se abren hacia afuera de la copa.
static func _leaves(st: SurfaceTool, base: int, c: Vector3, size: float, count: int, r: RandomNumberGenerator, heart: Vector3, wide: float, long_ := 1.9, kinds := [0, 1, 2], fine := true) -> int:
	for i in count:
		var dir := Vector3(r.randfn(), r.randfn() * 0.5, r.randfn()).normalized()
		var at := c + dir * size * 0.36 * sqrt(r.randf())
		var grow := (dir + (at - heart).normalized() * 0.55 + Vector3(0, r.randf_range(-0.35, 0.40), 0)).normalized()
		base = _sprig(st, base, at - grow * long_ * 0.25, grow, long_ * r.randf_range(0.75, 1.2), kinds[r.randi() % kinds.size()], r, heart, wide, fine)
	return base

static func _tools() -> Array:
	var out := []
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		out.append(st)
	return out

static func _tree_done(q: Array) -> Array:
	q[0].generate_normals()
	for st: SurfaceTool in q:
		st.generate_tangents()
	return [_lod(q[0]), q[1].commit(), q[2].commit()]

## Árbol gigante: [tronco y ramas, copa, copa liviana para lejos y para la sombra].
static func giant(v: int) -> Array:
	return RaceLook._once("cine_giant%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 70 + v
		var q := _tools()
		var bend := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1))
		var trunk := [Vector3(0, -0.9, 0), Vector3(0, 1.5, 0), bend * 0.35 + Vector3(0, 7, 0), bend * 0.2 + Vector3(0, 14, 0), bend + Vector3(0, 22, 0)]
		var n := _bark(q[0], 0, trunk, [1.0, 0.92, 0.80, 0.70, 0.60, 0.48, 0.34, 0.12], 48, 64, r, 1.0)
		var heart := bend * 0.6 + Vector3(0, 14.5, 0)
		var f := 0
		var far := 0
		for i in 11:  # las tres primeras son ramas bajas, que entran en cuadro
			var low := i < 3
			var a := TAU * i / 8.0 + r.randf_range(-0.3, 0.3) if not low else TAU * i / 3.0 + r.randf_range(-0.5, 0.5) + v
			var y := lerpf(7.5, 18.5, (i - 3) / 7.0) + r.randf_range(-0.8, 0.8) if not low else r.randf_range(4.4, 6.6)
			var d := Vector3(cos(a), 0, sin(a))
			var long := (r.randf_range(4.5, 7.0) * (1.0 - 0.3 * (i - 3) / 7.0)) if not low else r.randf_range(3.2, 4.6)
			var from := bend * (0.3 if y < 14.0 else 0.6) + Vector3(0, y, 0)
			var tip := from + d * long + Vector3(0, long * (r.randf_range(0.15, 0.6) if not low else r.randf_range(-0.12, 0.10)), 0)
			n = _bark(q[0], n, [from, from + d * long * 0.45 + Vector3(0, long * (0.05 if not low else 0.12), 0), tip], [0.30 if not low else 0.17, 0.22 if not low else 0.10, 0.05], 7, 7, r)
			for k in 4:  # ramas secundarias: sin ellas las hojas flotan
				var o := from.lerp(tip, 0.42 + 0.17 * k) + Vector3(0, long * 0.03, 0)
				var e := o + (d.rotated(Vector3.UP, (1.0 if k % 2 == 0 else -1.0) * r.randf_range(0.5, 1.0)) + Vector3(0, r.randf_range(-0.05, 0.4), 0)) * r.randf_range(1.0, 1.9)
				n = _bark(q[0], n, [o, e], [0.07, 0.02], 5, 3, r)
				f = _leaves(q[1], f, e, 2.4 if low else 3.0, 8 if low else 10, r, heart, 9.0, 1.35 if low else 2.0)
			far = _leaves(q[2], far, tip, 5.0, 7, r, heart, 9.0, 3.4, [0, 1, 2], false)
			far = _leaves(q[2], far, from + (tip - from) * 0.6 + Vector3(0, 0.6, 0), 4.0, 4, r, heart, 9.0, 3.0, [0, 1, 2], false)
		f = _leaves(q[1], f, bend + Vector3(0, 21.0, 0), 7.0, 44, r, heart, 9.0, 2.3)
		far = _leaves(q[2], far, bend + Vector3(0, 21.0, 0), 7.0, 16, r, heart, 9.0, 3.8, [0, 1, 2], false)
		var ivy := r.randf() * TAU  # hiedra que trepa por un costado
		for i in 46 + 20 * (v % 2):
			var y := pow(r.randf(), 1.4) * 5.5
			var a := ivy + r.randfn() * 0.55 + y * 0.25
			var d := Vector3(cos(a), 0, sin(a))
			var fat := lerpf(1.0, 0.80, y / 7.0) + 0.34 * exp(-y / 1.6)
			f = _sprig(q[1], f, Vector3(0, y, 0) + bend * 0.05 * y + d * fat * 0.98, d * 0.35 + Vector3(r.randfn() * 0.5, r.randf_range(-0.2, 1.0), r.randfn() * 0.5), r.randf_range(0.42, 0.75), 1, r, Vector3(0, y - 0.2, 0), 1.6)
		return _tree_done(q))

## Árbol joven para el fondo y los bordes: [tronco, copa, copa liviana].
static func young(v: int) -> Array:
	return RaceLook._once("cine_young%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 170 + v
		var q := _tools()
		var tall := r.randf_range(5.0, 7.5)
		var lean := Vector3(r.randf_range(-0.8, 0.8), 0, r.randf_range(-0.8, 0.8))
		var n := _bark(q[0], 0, [Vector3(0, -0.3, 0), lean * 0.2 + Vector3(0, tall * 0.4, 0), lean + Vector3(0, tall, 0)], [0.13, 0.095, 0.06, 0.02], 9, 16, r)
		var heart := lean * 0.6 + Vector3(0, tall * 0.62, 0)
		var kinds: Array = [[0, 1], [3], [1, 2], [3, 3, 0]][v % 4]
		var f := 0
		var far := 0
		for i in 13:
			var a := i * 2.4 + r.randf()
			var t := i / 12.0
			var y := lerpf(tall * 0.24, tall * 0.94, t)
			var from := lean * (y / tall) + Vector3(0, y, 0)
			var tip := from + Vector3(cos(a), r.randf_range(0.1, 0.55), sin(a)) * r.randf_range(0.9, 1.7) * (1.15 - 0.55 * t)
			n = _bark(q[0], n, [from, tip], [0.035, 0.012], 5, 3, r)
			f = _leaves(q[1], f, from.lerp(tip, 0.75), 1.5, 9, r, heart, 2.8, 1.05, kinds)
			far = _leaves(q[2], far, from.lerp(tip, 0.75), 1.5, 3, r, heart, 2.8, 1.75, kinds, false)
		return _tree_done(q))

## Arbusto: varas que nacen del piso y se abren. [varas, hojas, hojas livianas].
static func shrub(v: int) -> Array:
	return RaceLook._once("cine_shrub%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 270 + v
		var q := _tools()
		var n := 0
		var f := 0
		var far := 0
		var kinds: Array = [[1], [0, 1], [2], [3]][v % 4]
		for i in 12:
			var a := i * 2.4 + r.randf() * 0.6
			var open := r.randf_range(0.15, 0.95)
			var tall := r.randf_range(0.75, 1.45) * (1.15 - 0.45 * open)
			var d := Vector3(cos(a), 0, sin(a))
			var tip := d * open * 0.95 + Vector3(0, tall, 0)
			n = _bark(q[0], n, [d * 0.08 + Vector3(0, -0.1, 0), d * open * 0.40 + Vector3(0, tall * 0.62, 0), tip], [0.018, 0.013, 0.006], 5, 4, r)
			for k in 7:
				var t := lerpf(0.30, 1.0, k / 6.0)
				var o := (d * open * 0.40 + Vector3(0, tall * 0.62, 0)).lerp(tip, (t - 0.62) / 0.38) if t > 0.62 else (d * open * 0.40 + Vector3(0, tall * 0.62, 0)) * (t / 0.62)
				var g := (d.rotated(Vector3.UP, k * 2.4) * (1.1 - 0.7 * t) + d * open * 0.5 + Vector3(0, 0.35 + 0.6 * t, 0))
				f = _sprig(q[1], f, o, g, r.randf_range(0.50, 0.78), kinds[r.randi() % kinds.size()], r, Vector3(0, 0.25, 0), 1.35)
				if k % 3 == 0:
					far = _sprig(q[2], far, o - g.normalized() * 0.2, g, r.randf_range(0.95, 1.25), kinds[r.randi() % kinds.size()], r, Vector3(0, 0.25, 0), 1.35, false)
		return _tree_done(q))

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
			k.paint(Color("ffa040"), 0.2, 0.0, 0.8).ball(Vector3(0, 2.26, 0), Vector3(0.07, 0.09, 0.07), 12, 9)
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
			var f := _shader("fur", {"strand_tex": load(TEX + "strand.png"), "shell": (i + 1.0) / layers, "limb": 1})
			last.next_pass = f
			last = f
		return first)
