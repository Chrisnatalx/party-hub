## Piezas de la Ciudad de las Nubes: islas, ruinas de piedra clara y oro, telas, la máquina de
## los astros, los recuerdos, los borrones y el Olvido. Piedra escaneada (ver CREDITOS_cloud.md).
class_name CloudModels
extends RefCounted

const DIR := "res://games/aventura/shaders/"
const TEX := "res://games/aventura/cloud/"
const PALE := Color("ffffff")
const GOLD := Color("ffffff")  # el oro lo pone el material: ver `gold()`
const ORBS := [Color("ff8fb4"), Color("5fd8ff"), Color("ffc24a")]  # astro de adentro, del medio y de afuera
const CLOTHS := [Color("b8343c"), Color("2f6f9c"), Color("e0a13a"), Color("5b3a86"), Color("2f8a78"), Color("e8dcc6")]
## Color de cada recuerdo: valle, arrecife, dunas, montaña y bosque.
const HUES := [Color("7dffd8"), Color("6fb8ff"), Color("ffc85a"), Color("b8a0ff"), Color("8fe06a")]

static func _once(key: String, make: Callable) -> Variant:
	return RaceLook._once("cloud_" + key, make)

static func shader(file: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + file + ".gdshader")
	m.set_shader_parameter("noise_tex", RaceLook.noise())
	for q in params:
		m.set_shader_parameter(q, params[q])
	return m

static func tex(name: String) -> Texture2D:
	return load(TEX + name + ".webp")

# ---------------------------------------------------------------- materiales

static func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

static func _stone(side: String, top: String, p: Dictionary) -> ShaderMaterial:
	var q := {"side_c": tex(side + "_c"), "side_n": tex(side + "_n"), "top_c": CineKit.tex("mossy_c") if top == "grass" else tex(top + "_c"), "top_n": CineKit.tex("mossy_n") if top == "grass" else tex(top + "_n"), "moss_c": CineKit.tex("mossy_c")}
	q.merge(p)
	return shader("cloud_stone", q)

## "paved" pisos y muros · "cliff" roca viva · "garden" roca con pasto · "plain" mármol labrado · "far" lo mismo, visto de lejos
static func stone(kind: String) -> ShaderMaterial:
	return _once("mat_" + kind, func(): return _make(kind))

static func _make(kind: String) -> ShaderMaterial:
	match kind:
		"paved": return _stone("stone", "tile", {"side_tint": Vector3(1.02, 0.95, 0.86), "top_tint": Vector3(1.05, 1.0, 0.95), "side_scale": 0.30, "top_scale": 0.21, "moss": 0.40, "yields": 0.0})
		"cliff": return _stone("cliff", "cliff", {"strata": 1.0, "side_tint": Vector3(1.0, 0.96, 0.92), "side_scale": 0.17, "top_scale": 0.17, "relief": 1.05, "moss": 0.52, "yields": 0.0})
		"garden": return _stone("cliff", "grass", {"top_tint": Vector3(0.60, 0.80, 0.30), "side_scale": 0.17, "top_scale": 0.42, "relief": 1.2, "moss": 0.95, "yields": 0.0})
		"plain": return _stone("plain", "plain", {"side_tint": Vector3(0.95, 0.90, 0.82), "top_tint": Vector3(0.95, 0.90, 0.82), "side_scale": 0.42, "top_scale": 0.42, "local": 1.0, "moss": 0.30})
		"prop": return _stone("plain", "plain", {"side_tint": Vector3(0.95, 0.90, 0.82), "top_tint": Vector3(0.95, 0.90, 0.82), "side_scale": 0.42, "top_scale": 0.42, "local": 1.0, "moss": 0.20, "yields": 0.0})
		"palace": return _stone("stone", "tile", {"side_tint": Vector3(1.0, 0.93, 0.85), "top_tint": Vector3(1.0, 0.95, 0.9), "side_scale": 0.16, "top_scale": 0.12, "moss": 0.25, "yields": 0.0})
	return null

## Hojas de copas y enredaderas; una copia por uso, porque cada una despierta o cede distinto.
static func crown() -> ShaderMaterial:
	return shader("cloud_crown", {"c_tex": CineKit.tex("leaves_c"), "n_tex": CineKit.tex("leaves_n")})

static func cloth() -> ShaderMaterial:
	return _once("mat_cloth", func(): return shader("cloud_cloth", {"weave": tex("cloth_n")}))

static func fall() -> ShaderMaterial:
	return _once("mat_fall", func(): return shader("cloud_fall"))

static func ink() -> ShaderMaterial:
	return _once("mat_ink", func(): return shader("cloud_ink"))

static func beam_mat() -> ShaderMaterial:
	return _once("mat_beam", func(): return shader("cloud_beam"))

static func veil_mat() -> ShaderMaterial:
	return _once("mat_veil", func(): return shader("cloud_veil"))

## Todo lo que despierta con la ola de color o se mancha con la tinta.
static func moody() -> Array:
	return ["paved", "cliff", "garden", "plain", "prop", "palace"].map(func(k): return stone(k)) + [cloth(), fall()]

# ---------------------------------------------------------------- pinceles

static func pale(k: MeshKit, tone := 1.0, moss := 0.0, dark := 0.0) -> MeshKit:
	k.blink = Vector2(moss, dark)
	return k.paint(Color(tone, tone, tone), 0.8)

static func gold(k: MeshKit, tone := 1.0) -> MeshKit:
	k.blink = Vector2.ZERO
	return k.paint(Color(tone, tone, tone), 0.3, 1.0)

# ---------------------------------------------------------------- islas

static func _lumps() -> FastNoiseLite:
	return _once("lumps", func():
		var q := FastNoiseLite.new()
		q.seed = 9
		q.noise_type = FastNoiseLite.TYPE_CELLULAR
		q.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		q.frequency = 0.085
		q.fractal_octaves = 3
		return q)

## Isla: tapa donde se camina, borde y roca que cuelga en agujas.
## `rim` radio según el ángulo, `top` alto según (x, z), `kind` garden, ruin, plaza o arena.
static func isle_mesh(rim: Callable, top: Callable, kind: String, v: int, deep: float, fine := 1.0) -> Mesh:
	var paved := kind != "garden"
	var r0: float = rim.call(0.0)
	var segs := clampi(int(r0 * 7.0 * fine), 36, 110)
	var f := _lumps()
	var lid := MeshKit.new()
	var rows := []
	var steps := clampi(int(r0 * 1.1 * fine), 4, 20)
	pale(lid)
	for i in range(steps, -1, -1):
		var t := float(i) / steps
		var row := PackedVector3Array()
		for j in segs:
			var a := TAU * j / segs
			var p: Variant = Vector2.from_angle(a) * rim.call(a) * maxf(t, 0.002)
			row.append(Vector3(p.x, top.call(p.x, p.y), p.y))
		rows.append(row)
	for i in rows.size():
		var t := 1.0 - float(i) / steps
		for j in segs:
			lid.blink = Vector2(0.22 * smoothstep(0.80, 1.0, t) if paved else 0.3, 0.0)
			var p: Vector3 = rows[i][j]
			var e := 0.3
			lid.vert(p, Vector3(top.call(p.x - e, p.z) - top.call(p.x + e, p.z), 2.0 * e, top.call(p.x, p.z - e) - top.call(p.x, p.z + e)))
	for i in rows.size() - 1:
		for j in segs:
			var a := i * segs + j
			var b := i * segs + (j + 1) % segs
			lid.tri(a, b, a + segs)
			lid.tri(b, b + segs, a + segs)
	var mesh := lid.commit(stone("paved" if paved else "garden"))
	# borde: cornisa labrada y muro, o pasto que se redondea
	var edge := MeshKit.new()
	var from := 0.0
	var fit := 1.0
	if paved:
		var wall := 1.9 if r0 < 7.0 else 3.2
		var profile := [[1.0, 0.0], [1.018, -0.05], [1.02, -0.34], [0.985, -0.44], [0.975, -0.62], [0.955, -0.70], [0.955, -wall], [0.985, -wall - 0.12], [0.985, -wall - 0.42], [0.94, -wall - 0.52]]
		for i in profile.size() - 1:
			var q := []
			for o in [profile[i], profile[i + 1]]:
				var row := PackedVector3Array()
				for j in segs:
					var a := TAU * j / segs
					var p: Variant = Vector2.from_angle(a) * (rim.call(a) - (1.0 - o[0]) * minf(r0, 9.0))
					row.append(Vector3(p.x, o[1], p.y))
				q.append(row)
			if i == 2 or i == 7:
				gold(edge, 0.9)
			else:
				pale(edge, 1.0, 0.12 if i < 2 else 0.0, 0.25 if i in [3, 4] else 0.0)
			edge.rings(q)
		mesh = edge.commit(stone("paved"), mesh)
		from = -wall - 0.35
		fit = 0.97
	var rock := MeshKit.new()
	pale(rock)
	var hang := []
	var layers := clampi(int(deep * 1.7 * fine), 17, 32)
	for i in layers + 1:
		var t := pow(float(i) / layers, 1.25)
		var row := PackedVector3Array()
		for j in segs:
			var a := TAU * j / segs
			var wide: float = rim.call(a) * fit
			var slim := pow(1.0 - t, 0.62) * (1.0 - 0.18 * sin(t * PI)) + 0.05 * sin(t * 17.0 + v) * (1.0 - t)
			var p := Vector3(cos(a) * wide * slim, from - deep * t, sin(a) * wide * slim)
			var n := f.get_noise_3d(p.x * 1.6 + v * 37.0, p.y * 0.75, p.z * 1.6)
			var bite := smoothstep(0.0, 0.10, t) * (0.35 + 0.65 * slim)
			var bed := deep * t * 0.42 + 1.4 * f.get_noise_2d(cos(a) * 9.0 + v * 7.0, sin(a) * 9.0)  # capas de unos 2,4 m
			var shelf := (smoothstep(0.55, 0.95, fposmod(bed, 1.0)) - 0.45) * (0.7 + f.get_noise_2d(floorf(bed) * 31.0 + v, a * 6.0))
			var bulge := 1.0 + n * 0.34 * bite + shelf * 0.13 * bite
			p *= Vector3(bulge, 1.0, bulge)
			p.y += f.get_noise_2d(a * 9.0 + v * 11.0, 5.0) * deep * 0.42 * t * (1.0 - 0.6 * t)
			if i == 0 and not paved:
				p.y = top.call(p.x, p.z) - 0.02
			row.append(p)
		hang.append(row)
	rock.blink = Vector2(0.0, 0.0)
	rock.rings(hang)
	for i in rock.uv.size():  # musgo arriba, sombra abajo
		var t := float(i / segs) / layers
		rock.uv[i] = Vector2(0.35 * smoothstep(0.25, 0.0, t), 0.35 * smoothstep(0.1, 0.9, t))
	return rock.commit(stone("cliff"), mesh)

## Isla suelta para el fondo y el vuelo.
static func loose(v: int) -> Mesh:
	return _once("loose%d" % v, func():
		var r: float = [7.0, 10.0, 5.0, 13.0][v % 4]
		return isle_mesh(func(a: float) -> float: return r * (1.0 + 0.10 * sin(a * 3.0 + v) + 0.05 * sin(a * 7.0 + v * 2.0)), func(x: float, z: float) -> float: return 0.5 * CloudMap.n(x + v * 50.0, z), "garden" if v % 4 != 1 else "ruin", v, r * 1.5 + 3.0, 0.62))  # paisaje de fondo: con menos malla se ve igual

## Cortina de enredaderas para el borde de un jardín colgante: [tallos, hojas].
static func vines(v: int) -> Array:
	return _once("vines%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 500 + v
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lf := SurfaceTool.new()
		lf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 0
		var f := 0
		for i in 7:
			var x := lerpf(-1.6, 1.6, i / 6.0) + r.randf_range(-0.15, 0.15)
			var long := r.randf_range(1.6, 5.2)
			var path := [Vector3(x, 0.05, -0.4), Vector3(x, 0.12, 0.1), Vector3(x + 0.1, -long * 0.4, 0.28), Vector3(x - 0.1, -long, 0.22)]
			n = CineKit._bark(st, n, path, [0.04, 0.035, 0.02, 0.01], 5, 7, r)
			for q in int(long * 2.4):
				var t := (q + 0.5) / (long * 2.4)
				f = CineKit._leaves(lf, f, Vector3(x + r.randf_range(-0.12, 0.12), 0.05 - long * t, 0.30), 0.95 * (1.0 - 0.4 * t), 2, r, Vector3(x, -long * t, -0.6), 0.9)
		st.generate_normals()
		st.generate_tangents()
		lf.generate_tangents()
		return [st.commit(), lf.commit()])

static func waterfall(v: int) -> Mesh:
	return _once("fall%d" % v, func():
		var k := MeshKit.new()
		var long: float = [30.0, 42.0][v]
		for sheet in 3:
			var half: float = [1.5, 1.0, 1.9][sheet] * (1.0 + 0.5 * v)
			var from := k.v.size()
			for i in 25:
				var t := i / 24.0
				for j in 5:
					var u := j / 4.0
					k.vert(Vector3((u - 0.5) * 2.0 * half * (1.0 + 0.7 * t), 0.12 - long * t * t - 0.25 * t, 0.2 + sheet * 0.22 + 3.6 * sqrt(t) * (1.0 - 0.35 * t) + 0.2 * cos(u * PI * 2.0)), Vector3((u - 0.5) * 0.8, 0.3, 1), Vector2(u, t))
			for i in 24:
				for j in 4:
					var o := from + i * 5 + j
					k.idx.append_array([o, o + 1, o + 5, o + 1, o + 6, o + 5])
		return k.commit(fall()))

# ---------------------------------------------------------------- ruinas

static func _shaft(k: MeshKit, y0: float, y1: float, r: float, tilt := Vector2.ZERO) -> void:
	var rs := []
	var cuts := maxi(2, int((y1 - y0) * 1.6))
	for i in cuts + 1:
		var t := float(i) / cuts
		var y := lerpf(y0, y1, t)
		var row := PackedVector3Array()
		for j in 48:
			var a := TAU * j / 48
			var flute := 1.0 - 0.055 * (0.5 + 0.5 * cos(j * PI * 0.5))
			row.append(Vector3(cos(a) * r * flute * (1.0 - 0.10 * t) + tilt.x * t, y, sin(a) * r * flute * (1.0 - 0.10 * t) + tilt.y * t))
		rs.append(row)
	k.rings(rs)

static func column() -> Mesh:
	return _once("column", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.12).box(Vector3(0, 0.0, 0), Vector3(1.7, 0.5, 1.7))
		pale(k, 1.0, 0.1).lathe([Vector2(0.80, 0.25), Vector2(0.84, 0.36), Vector2(0.76, 0.48), Vector2(0.64, 0.52)], 36)
		pale(k)
		_shaft(k, 0.5, 5.3, 0.58)
		gold(k).lathe([Vector2(0.55, 5.22), Vector2(0.62, 5.27), Vector2(0.62, 5.36), Vector2(0.54, 5.42)], 36)
		for i in 10:  # hojas del capitel
			var a := TAU * i / 10.0
			var d := Vector3(cos(a), 0, sin(a))
			gold(k, 0.95 if i % 2 == 0 else 0.8).tube([d * 0.50 + Vector3(0, 5.4, 0), d * 0.60 + Vector3(0, 5.7, 0), d * 0.82 + Vector3(0, 5.95, 0), d * 0.90 + Vector3(0, 5.86, 0)], [0.10, 0.12, 0.07, 0.02], 6)
		pale(k).lathe([Vector2(0.50, 5.35), Vector2(0.56, 5.7), Vector2(0.80, 6.02)], 30)
		pale(k, 1.0, 0.1).box(Vector3(0, 6.17, 0), Vector3(1.75, 0.32, 1.75))
		gold(k, 0.9).box(Vector3(0, 6.06, 0), Vector3(1.80, 0.07, 1.80))
		return k.commit(stone("plain")))

## Columna rota: lo que quedó en pie y sus tambores en el piso.
static func stub(v: int) -> Mesh:
	return _once("stub%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 30 + v
		var k := MeshKit.new()
		pale(k, 1.0, 0.25).box(Vector3(0, 0.0, 0), Vector3(1.7, 0.5, 1.7))
		pale(k, 1.0, 0.2).lathe([Vector2(0.80, 0.25), Vector2(0.84, 0.36), Vector2(0.76, 0.48), Vector2(0.64, 0.52)], 30)
		var rs := []
		for q in 4:
			var row := PackedVector3Array()
			for j in 48:
				var a := TAU * j / 48
				var y: float = [0.5, 0.8, 1.0, 1.02][q]
				if q >= 2:
					y += 0.30 * sin(a + v) + 0.10 * sin(a * 5.0 + v * 2.0)
				var rad: float = [0.58, 0.57, 0.55, 0.02][q] * (1.0 - 0.055 * (0.5 + 0.5 * cos(j * PI * 0.5)))
				row.append(Vector3(cos(a) * rad, y, sin(a) * rad))
			rs.append(row)
		pale(k, 1.0, 0.18).rings(rs)
		return k.commit(stone("plain")))

## Tambor de columna caído.
static func drum() -> Mesh:
	return _once("drum", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.15)
		_shaft(k, -0.55, 0.55, 0.56)
		k.lathe([Vector2(0.0, 0.52), Vector2(0.50, 0.55)], 48)
		k.lathe([Vector2(0.52, -0.55), Vector2(0.0, -0.5)], 48)
		return k.commit(stone("plain")))

## Arco grande entre dos pilares: 9 m de luz.
static func arch(broken := false) -> Mesh:
	return _once("arch%s" % broken, func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			pale(k, 1.0, 0.1).box(Vector3(sg * 5.2, 0.2, 0), Vector3(2.1, 0.9, 2.1))
			pale(k).box(Vector3(sg * 5.2, 3.2, 0), Vector3(1.5, 5.4, 1.5))
			gold(k, 0.9).box(Vector3(sg * 5.2, 5.95, 0), Vector3(1.75, 0.12, 1.75))
			pale(k, 1.0, 0.1).box(Vector3(sg * 5.2, 6.15, 0), Vector3(1.9, 0.30, 1.9))
		for i in 13:  # dovelas
			if broken and i in [7, 8, 9]:
				continue
			var a := PI * (i + 0.5) / 13.0
			k.xf = Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(cos(a) * 5.05, 6.3 + sin(a) * 5.05, 0))
			pale(k, 0.94 if i % 2 == 0 else 1.0, 0.05).box(Vector3.ZERO, Vector3(1.22, 1.5, 1.5 if i != 6 else 1.8))
			if i % 3 == 0:
				gold(k).box(Vector3(0, 0.1, 0), Vector3(0.45, 0.45, 1.66))
		k.xf = Transform3D.IDENTITY
		return k.commit(stone("plain")))

## Baranda de piedra de 3 m, para bordes y puentes.
static func rail() -> Mesh:
	return _once("rail", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.1).box(Vector3(0, 0.08, 0), Vector3(3.0, 0.18, 0.42))
		pale(k, 1.0, 0.1).box(Vector3(0, 0.86, 0), Vector3(3.0, 0.16, 0.40))
		for i in 6:
			k.xf = Transform3D(Basis(), Vector3(-1.25 + i * 0.5, 0, 0))
			pale(k).lathe([Vector2(0.10, 0.16), Vector2(0.15, 0.34), Vector2(0.07, 0.62), Vector2(0.12, 0.80)], 12)
		k.xf = Transform3D.IDENTITY
		gold(k, 0.9).box(Vector3(0, 0.945, 0), Vector3(3.0, 0.02, 0.16))
		return k.commit(stone("plain")))

## Puente de piedra de `long` metros que baja de alto 0 a `rise`.
static func slab(long: float, rise: float, half: float) -> Mesh:
	return _once("slab%.1f_%.1f" % [long, rise], func():
		var k := MeshKit.new()
		var tilt := Basis(Vector3.BACK, atan2(rise, long))
		k.xf = Transform3D(tilt, Vector3(long * 0.5, rise * 0.5, 0))
		pale(k, 1.0, 0.05).box(Vector3(0, -0.45, 0), Vector3(long + 0.6, 0.9, half * 2.0 + 0.3))
		gold(k, 0.9).box(Vector3(0, -0.5, 0), Vector3(long + 0.5, 0.10, half * 2.0 + 0.42))
		k.xf = Transform3D.IDENTITY
		var arcs := maxi(1, int(long / 9.0))
		for q in arcs:  # arcos por debajo
			var c := long * (q + 0.5) / arcs
			var w := long / arcs * 0.5
			for i in 9:
				var a := PI * (i + 0.5) / 9.0
				k.xf = Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(c + cos(a) * w, -3.6 + rise * (c + cos(a) * w) / long + sin(a) * 2.6, 0))
				pale(k, 0.92 if i % 2 == 0 else 1.0, 0.0, 0.2).box(Vector3.ZERO, Vector3(w * 0.40, 0.9, half * 1.7))
		k.xf = Transform3D.IDENTITY
		return k.commit(stone("paved")))

## Palacio lejano: torres con cúpulas de oro sobre terrazas.
static func citadel(v: int) -> Mesh:
	return _once("citadel%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 700 + v
		var k := MeshKit.new()
		var towers := [7, 11, 5][v % 3] as int
		for q in 3:  # terrazas
			var rad: float = 26.0 - q * 7.0
			pale(k, 1.0, 0.08).lathe([Vector2(rad, q * 5.0 - 2.0), Vector2(rad, q * 5.0 + 4.2), Vector2(rad + 0.7, q * 5.0 + 4.6), Vector2(rad + 0.7, q * 5.0 + 5.2), Vector2(rad - 7.5, q * 5.0 + 5.2)], 40)
			for i in 26 - q * 6:  # arcadas en sombra
				var a := TAU * i / (26 - q * 6)
				var d := Vector3(cos(a), 0, sin(a))
				k.xf = Transform3D(Basis(Vector3.UP, -a), d * rad + Vector3(0, q * 5.0 + 1.6, 0))
				pale(k, 0.18, 0.0, 0.9).box(Vector3.ZERO, Vector3(0.3, 2.7, 1.8))
				pale(k).box(Vector3(0.25, 0, 1.6), Vector3(0.6, 4.6, 0.7))
			k.xf = Transform3D.IDENTITY
		for i in towers:
			var a := TAU * i / towers + r.randf() * 0.4
			var big := i == 0
			var at := Vector3.ZERO if big else Vector3(cos(a), 0, sin(a)) * r.randf_range(9.0, 23.0)
			var w := 6.5 if big else r.randf_range(1.6, 3.4)
			var tall := 44.0 if big else r.randf_range(18.0, 34.0)
			k.xf = Transform3D(Basis(), at)
			pale(k).lathe([Vector2(w * 1.1, 0), Vector2(w, tall * 0.5), Vector2(w * 0.94, tall * 0.8), Vector2(w * 1.22, tall * 0.84), Vector2(w * 1.22, tall * 0.88), Vector2(w * 0.86, tall * 0.88), Vector2(w * 0.86, tall)], 28)
			for q in 12 if big else 8:
				var b := TAU * q / (12 if big else 8)
				var d := Vector3(cos(b), 0, sin(b))
				for y in ([0.35, 0.60, 0.93] if big else [0.45, 0.93]):
					k.xf = Transform3D(Basis(Vector3.UP, -b), at + d * w * (0.98 if y < 0.9 else 0.87) + Vector3(0, tall * y, 0))
					pale(k, 0.14, 0.0, 0.9).box(Vector3.ZERO, Vector3(0.4, tall * 0.075, w * 0.24))
			k.xf = Transform3D(Basis(), at)
			gold(k, 0.95).lathe([Vector2(w * 1.0, tall), Vector2(w * 1.08, tall + w * 0.25), Vector2(w * 0.98, tall + w * 0.75), Vector2(w * 0.55, tall + w * 1.35), Vector2(w * 0.14, tall + w * 1.75), Vector2(w * 0.07, tall + w * 2.3), Vector2(0, tall + w * 3.0)], 28)
			gold(k).lathe([Vector2(w * 1.24, tall * 0.835), Vector2(w * 1.27, tall * 0.85), Vector2(w * 1.24, tall * 0.865)], 28)
		k.xf = Transform3D.IDENTITY
		return k.commit(stone("palace")))

# ---------------------------------------------------------------- telas

## Tela que cuelga de (0,0,0) hacia abajo. `fly` = cuánto vuela la punta.
static func drape(wide: float, long: float, c: Color, fly := 1.0, taper := 1.0) -> Mesh:
	return _once("drape%.1f_%.1f_%.1f_%.1f%s" % [wide, long, fly, taper, c.to_html()], func():
		var k := MeshKit.new()
		k.paint(c, fly)
		var rows := maxi(8, int(long * 5.0))
		for i in rows + 1:
			var t := float(i) / rows
			for j in 7:
				var u := j / 6.0
				k.vert(Vector3((u - 0.5) * wide * lerpf(1.0, taper, t), -long * t, 0.05 * sin(u * 9.0) * (1.0 - t)), Vector3(0, 0, 1), Vector2(u, t))
		for i in rows:
			for j in 6:
				var o := i * 7 + j
				k.idx.append_array([o, o + 1, o + 7, o + 1, o + 8, o + 7])
		return k.commit(cloth()))

## Mástil de bandera, con travesaño.
static func mast() -> Mesh:
	return _once("mast", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.15).lathe([Vector2(0.75, -0.2), Vector2(0.75, 0.22), Vector2(0.55, 0.30), Vector2(0.5, 0.62), Vector2(0.30, 0.70), Vector2(0.0, 0.72)], 8)
		gold(k, 0.95).tube([Vector3(0, 0.6, 0), Vector3(0, 6.6, 0)], [0.10, 0.07], 12)
		gold(k).ball(Vector3(0, 6.75, 0), Vector3(0.2, 0.2, 0.2), 14, 9)
		for i in 8:
			var a := TAU * i / 8.0
			gold(k).lathe_at(Vector3(0, 6.75, 0), Vector3(cos(a), sin(a), 0), [Vector2(0.06, 0.15), Vector2(0.0, 0.52)], 5)
		gold(k, 0.9).tube([Vector3(-0.95, 6.0, 0), Vector3(0.95, 6.0, 0)], 0.05, 8)
		for sg in [-1.0, 1.0]:
			gold(k).ball(Vector3(sg * 0.98, 6.0, 0), Vector3.ONE * 0.10, 9, 6)
		return k.commit(stone("plain")))

# ---------------------------------------------------------------- puentes de luz

static func plate() -> Mesh:
	return _once("plate", func():
		var k := MeshKit.new()
		pale(k, 1.0).lathe([Vector2(1.75, -0.2), Vector2(1.75, 0.05), Vector2(1.62, 0.12), Vector2(1.35, 0.12)], 6)
		gold(k).lathe([Vector2(1.36, 0.10), Vector2(1.34, 0.15), Vector2(1.18, 0.15), Vector2(1.16, 0.10)], 6)
		pale(k, 0.9).lathe([Vector2(1.18, 0.10), Vector2(0.0, 0.11)], 6)
		return k.commit(stone("prop")))

## El dibujo de la losa que se prende al pisarla (se tiñe por instancia con la luz del suelo).
static func glyph() -> Mesh:
	return _once("glyph", func():
		var k := MeshKit.new()
		k.paint(Color("ffe2a0"), 0.3, 0.0, 1.0)
		for i in 6:
			var a := TAU * i / 6.0
			var d := Vector3(cos(a), 0, sin(a))
			k.tube([d * 0.35 + Vector3(0, 0.16, 0), d * 1.0 + Vector3(0, 0.16, 0)], 0.035, 5)
			k.ball(d * 1.02 + Vector3(0, 0.16, 0), Vector3(0.09, 0.05, 0.09), 8, 5)
		k.lathe([Vector2(0.36, 0.14), Vector2(0.36, 0.19), Vector2(0.28, 0.19), Vector2(0.28, 0.14)], 24)
		return k.commit(AdventureModels.mat(0.4)))

static func span(q: Array) -> Mesh:
	return _once("span%.0f" % q[0], func():
		var k := MeshKit.new()
		var long := Vector2(q[2] - q[0], q[3] - q[1]).length()
		var n := int(long)
		for i in n + 1:
			for j in 5:
				var z: float = lerpf(-q[5], q[5], j / 4.0)
				var t := float(i) / n
				k.vert(Vector3((q[2] - q[0]) * t, (q[3] - q[1]) * t, z), Vector3.UP, Vector2(long * t, z))
		for i in n:
			for j in 4:
				var o := i * 5 + j
				k.idx.append_array([o, o + 5, o + 1, o + 1, o + 5, o + 6])
		return k.commit(beam_mat()))

## Pilón al borde del precipicio, de donde nace la luz.
static func pylon() -> Mesh:
	return _once("pylon", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.15).lathe([Vector2(0.62, -0.3), Vector2(0.62, 0.3), Vector2(0.46, 0.42), Vector2(0.34, 2.3), Vector2(0.46, 2.45), Vector2(0.46, 2.62), Vector2(0.0, 2.64)], 4)
		gold(k).lathe([Vector2(0.50, 0.36), Vector2(0.50, 0.46)], 4)
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			gold(k).tube([Vector3(cos(a) * 0.3, 2.6, sin(a) * 0.3), Vector3(cos(a) * 0.42, 3.0, sin(a) * 0.42), Vector3(cos(a) * 0.12, 3.45, sin(a) * 0.12)], [0.05, 0.05, 0.01], 6)
		return k.commit(stone("plain")))

static func gem(c: Color, r := 0.24) -> Mesh:
	return _once("gem%s%.2f" % [c.to_html(), r], func():
		var k := MeshKit.new()
		k.paint(c, 0.1, 0.0, 0.8).lathe([Vector2(0, -r * 1.5), Vector2(r, 0), Vector2(0, r * 1.5)], 6)
		return k.commit(AdventureModels.mat(1.0)))

# ---------------------------------------------------------------- los astros

const RING_R := [3.1, 4.5, 5.9]

static func orrery() -> Mesh:
	return _once("orrery", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.1).lathe([Vector2(2.2, -0.2), Vector2(2.2, 0.35), Vector2(1.9, 0.45), Vector2(1.9, 0.75), Vector2(1.2, 0.9), Vector2(0.8, 1.6), Vector2(0.62, 2.4), Vector2(0.0, 2.5)], 12)
		gold(k).lathe([Vector2(1.94, 0.44), Vector2(1.98, 0.52), Vector2(1.94, 0.60)], 12)
		gold(k).lathe([Vector2(0.66, 2.36), Vector2(0.84, 2.5), Vector2(0.66, 2.64), Vector2(0.2, 2.8), Vector2(0.16, 4.9), Vector2(0.0, 5.0)], 24)
		return k.commit(stone("prop")))

## Anillo con seis muescas; el astro va en la de +X.
static func ring(i: int) -> Mesh:
	return _once("ring%d" % i, func():
		var k := MeshKit.new()
		var r: float = RING_R[i]
		var rs := []
		for q in [Vector2(-0.24, -0.09), Vector2(0.24, -0.09), Vector2(0.24, 0.09), Vector2(-0.24, 0.09), Vector2(-0.24, -0.09)]:
			var row := PackedVector3Array()
			for j in 72:
				var a := TAU * j / 72
				row.append(Vector3(cos(a) * (r + q.x), q.y, sin(a) * (r + q.x)))
			rs.append(row)
		gold(k)
		for q in 4:
			k.rings([rs[q], rs[q + 1]])
		for j in 6:
			var a := TAU * j / 6.0
			gold(k, 0.8).ball(Vector3(cos(a) * r, 0, sin(a) * r), Vector3(0.36, 0.18, 0.36), 10, 6)
		for j in 3:  # radios
			var a := TAU * (j + 0.25) / 3.0
			gold(k, 0.85).tube([Vector3(cos(a) * 0.3, 0, sin(a) * 0.3), Vector3(cos(a) * r, 0, sin(a) * r)], 0.07, 6)
		return k.commit(stone("prop")))

static func orb(i: int) -> Mesh:
	return _once("orb%d" % i, func():
		var k := MeshKit.new()
		var c: Color = ORBS[i]
		var r: float = [0.42, 0.55, 0.68][i]
		k.paint(c, 0.25, 0.0, 0.45).ball(Vector3.ZERO, Vector3.ONE * r, 24, 16)
		if i == 1:  # luna con otra luna
			k.paint(c.lightened(0.5), 0.3, 0.0, 0.5).ball(Vector3(0.75, 0.25, 0), Vector3.ONE * 0.15, 12, 8)
		if i == 2:  # con aro
			for q in 40:
				var a := TAU * q / 40
				k.paint(Color("fff0c0"), 0.3, 0.3, 0.4).ball(Vector3(cos(a) * 1.05, 0.28 * cos(a), sin(a) * 1.05), Vector3(0.09, 0.03, 0.09), 6, 4)
		return k.commit(AdventureModels.mat(1.0)))

## Dónde tienen que quedar: un arco de luz que cruza los tres anillos.
static func meridian() -> Mesh:
	return _once("meridian", func():
		var k := MeshKit.new()
		for i in 3:
			var at := Vector3(RING_R[i], 0, 0)
			k.paint(ORBS[i].lightened(0.35), 0.2, 0.0, 0.9)
			for q in 28:
				if q % 7 == 6:
					continue
				var a := TAU * q / 28
				var b := TAU * (q + 1) / 28
				k.tube([at + Vector3(cos(a), sin(a), 0) * 0.95, at + Vector3(cos(b), sin(b), 0) * 0.95], 0.085, 6)
		return k.commit(AdventureModels.mat(0.6)))

static func lever() -> Mesh:
	return _once("lever", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.15).lathe([Vector2(0.85, -0.2), Vector2(0.85, 0.2), Vector2(0.6, 0.3), Vector2(0.5, 0.95), Vector2(0.66, 1.05), Vector2(0.66, 1.18), Vector2(0.0, 1.2)], 8)
		gold(k).lathe([Vector2(0.69, 1.06), Vector2(0.71, 1.12), Vector2(0.69, 1.17)], 8)
		return k.commit(stone("prop")))

## Rueda de timón que se empuja: gira al usarla.
static func wheel() -> Mesh:
	return _once("wheel", func():
		var k := MeshKit.new()
		gold(k).tube(range(33).map(func(i): return Vector3(cos(TAU * i / 32.0) * 0.72, 0, sin(TAU * i / 32.0) * 0.72)), 0.06, 7)
		gold(k).lathe([Vector2(0.16, -0.1), Vector2(0.16, 0.14), Vector2(0, 0.18)], 12)
		for i in 6:
			var a := TAU * i / 6.0
			gold(k, 0.9).tube([Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * 1.0], [0.05, 0.05], 6)
			gold(k).ball(Vector3(cos(a), 0, sin(a)) * 1.02, Vector3.ONE * 0.09, 8, 5)
		return k.commit(stone("prop")))

# ---------------------------------------------------------------- recuerdos

static func altar() -> Mesh:
	return _once("altar", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.1).lathe([Vector2(1.15, -0.2), Vector2(1.15, 0.18), Vector2(0.9, 0.26), Vector2(0.62, 0.42), Vector2(0.52, 0.85), Vector2(0.72, 1.02), Vector2(0.9, 1.10), Vector2(0.9, 1.22), Vector2(0.66, 1.24), Vector2(0.60, 1.14), Vector2(0.0, 1.10)], 24)
		gold(k).lathe([Vector2(0.92, 1.09), Vector2(0.95, 1.16), Vector2(0.92, 1.23)], 24)
		return k.commit(stone("prop")))

static func keepsake(i: int) -> Mesh:
	return _once("keepsake%d" % i, func():
		var k := MeshKit.new()
		var m := AdventureModels.mat(0.8)
		match i:
			0:  # farol del valle
				var iron := Color("4a3a30")
				k.paint(iron, 0.4, 0.8).lathe([Vector2(0.30, -0.50), Vector2(0.34, -0.42), Vector2(0.26, -0.36)], 6)
				k.paint(iron, 0.4, 0.8).lathe([Vector2(0.36, 0.28), Vector2(0.20, 0.46), Vector2(0.05, 0.56), Vector2(0.0, 0.6)], 6)
				for q in 6:
					var a := TAU * q / 6.0
					k.tube([Vector3(cos(a) * 0.27, -0.4, sin(a) * 0.27), Vector3(cos(a) * 0.32, 0.3, sin(a) * 0.32)], 0.025, 5)
				k.tube(range(9).map(func(q): return Vector3(cos(PI * q / 8.0) * 0.16, 0.58 + sin(PI * q / 8.0) * 0.2, 0)), 0.022, 5)
				k.paint(Color("ffb040"), 0.2, 0.0, 1.0).ball(Vector3(0, -0.06, 0), Vector3(0.16, 0.26, 0.16), 12, 9)
			1:  # caracola
				var path := []
				var rad := []
				for q in 46:
					var t := q / 45.0
					var a := t * TAU * 3.2
					path.append(Vector3(cos(a) * 0.40 * t, 0.5 - t * 0.85, sin(a) * 0.40 * t))
					rad.append(0.03 + 0.27 * t * t)
				k.paint(Color("ffd2c2"), 0.22, 0.0, 0.08).tube(path, rad, 14, [Color("ffd8c8"), Color("ff9f9a"), Color("ffe9dc")], 0.13)
				k.paint(Color("ff8f98"), 0.15, 0.0, 0.25).ball(path[45] + Vector3(-0.02, -0.02, 0.1), Vector3(0.24, 0.27, 0.12), 14, 9)
			2:  # barrilete
				for sg in [1.0, -1.0]:
					var o := k.v.size()
					for q in [[Vector3(0, 0.62, 0), Color("ff5f7a")], [Vector3(0.44, 0.14, 0), Color("ffc04a")], [Vector3(0, -0.6, 0), Color("3fd0c0")], [Vector3(-0.44, 0.14, 0), Color("ffc04a")], [Vector3(0, 0.14, 0.12), Color("fff0d0")]]:
						k.paint(q[1], 0.7, 0.0, 0.12).vert(q[0], Vector3(0, 0, sg))
					for q in 4:
						k.tri(o + 4, o + q, o + (q + 1) % 4)
				k.paint(Color("7a4a2c"), 0.7).tube([Vector3(0, 0.64, 0), Vector3(0, -0.62, 0)], 0.022, 5)
				k.tube([Vector3(-0.46, 0.14, 0), Vector3(0.46, 0.14, 0)], 0.02, 5)
				var tail := range(9).map(func(q): return Vector3(0.14 * sin(q * 0.9), -0.6 - q * 0.09, 0.03 * q))
				k.paint(Color("fff0d0"), 0.7).tube(tail, 0.012, 4)
				for q in [2, 4, 6, 8]:
					k.paint([Color("ff5f7a"), Color("3fd0c0")][(q / 2) % 2], 0.7).ball(tail[q], Vector3(0.11, 0.04, 0.03), 7, 4)
			3:  # campana de hielo
				k.paint(Color("a8e4ff"), 0.05, 0.1, 0.22).lathe([Vector2(0.44, -0.44), Vector2(0.40, -0.32), Vector2(0.29, -0.08), Vector2(0.26, 0.18), Vector2(0.16, 0.34), Vector2(0.0, 0.40)], 10)
				k.paint(Color("7fc8f0"), 0.05, 0.1, 0.1).lathe([Vector2(0.38, -0.43), Vector2(0.25, -0.08), Vector2(0.0, 0.3)], 10)
				k.paint(Color("e8faff"), 0.05, 0.0, 0.7).ball(Vector3(0, -0.46, 0), Vector3.ONE * 0.10, 10, 7)
				for q in 6:
					var a := TAU * q / 6.0
					k.paint(Color("d8f4ff"), 0.05, 0.1, 0.4).lathe_at(Vector3(cos(a) * 0.38, -0.36, sin(a) * 0.38), Vector3(cos(a) * 0.5, -1, sin(a) * 0.5), [Vector2(0.06, 0), Vector2(0.0, 0.26)], 5)
				k.paint(Color("ffd070"), 0.25, 1.0).tube(range(9).map(func(q): return Vector3(cos(PI * q / 8.0) * 0.12, 0.38 + sin(PI * q / 8.0) * 0.18, 0)), 0.035, 6)
			4:  # bellota
				k.paint(Color("c07a30"), 0.22, 0.0, 0.05).lathe([Vector2(0.0, -0.62), Vector2(0.05, -0.54), Vector2(0.22, -0.40), Vector2(0.34, -0.12), Vector2(0.35, 0.12)], 22)
				for q in 5:
					for j in 16:
						var a := TAU * (j + 0.5 * (q % 2)) / 16.0
						var t := q / 4.0
						var rr := 0.41 * cos(t * 1.25)
						k.paint(Color("7a5228").lightened(0.08 * ((j + q) % 3)), 0.85).ball(Vector3(cos(a) * rr, 0.12 + 0.30 * sin(t * 1.4), sin(a) * rr), Vector3(0.095, 0.075, 0.095), 6, 4)
				k.paint(Color("5a3c20"), 0.9).tube([Vector3(0, 0.38, 0), Vector3(0.03, 0.52, 0), Vector3(0.09, 0.64, 0)], [0.05, 0.04, 0.05], 7)
				k.paint(Color("7fd050"), 0.6, 0.0, 0.25).ball(Vector3(0.24, 0.62, 0), Vector3(0.20, 0.03, 0.10), 10, 5)
		return k.commit(m))

## Burbuja de luz que envuelve un recuerdo.
static func halo_mat(c: Color) -> StandardMaterial3D:
	return _once("halo" + c.to_html(), func():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(c.r, c.g, c.b, 0.55)
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		g.gradient = Gradient.new()
		g.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.60, 1.0])
		g.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0)])
		m.albedo_texture = g
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.disable_receive_shadows = true
		return m)

static func halo() -> Mesh:
	return _once("halo_quad", func():
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		return q)

# ---------------------------------------------------------------- brasero del camino

static func brazier() -> Mesh:
	return _once("brazier", func():
		var k := MeshKit.new()
		pale(k, 1.0, 0.1).lathe([Vector2(0.9, -0.2), Vector2(0.9, 0.22), Vector2(0.55, 0.34), Vector2(0.38, 0.6), Vector2(0.32, 2.4), Vector2(0.5, 2.62), Vector2(0.5, 2.75)], 8)
		gold(k).lathe([Vector2(0.34, 1.2), Vector2(0.40, 1.27), Vector2(0.34, 1.34)], 8)
		gold(k).lathe([Vector2(0.25, 2.72), Vector2(0.72, 2.95), Vector2(0.95, 3.35), Vector2(0.88, 3.38), Vector2(0.66, 3.08), Vector2(0.0, 2.95)], 20)
		for i in 5:
			var a := TAU * i / 5.0
			gold(k).tube([Vector3(cos(a) * 0.9, 3.3, sin(a) * 0.9), Vector3(cos(a) * 1.05, 3.6, sin(a) * 1.05), Vector3(cos(a) * 0.86, 3.95, sin(a) * 0.86)], [0.06, 0.05, 0.0], 6)
		return k.commit(stone("prop")))

# ---------------------------------------------------------------- tinta

static func veil() -> Mesh:
	return _once("veil", func():
		var p := PlaneMesh.new()
		p.size = Vector2(1, 1)
		p.orientation = PlaneMesh.FACE_Z
		p.subdivide_width = 24
		p.subdivide_depth = 16
		p.material = veil_mat()
		return p)

## Borrón: gota de tinta con dos ojos grandes, más curiosos que malos.
static func blot() -> Mesh:
	return _once("blot", func():
		var k := MeshKit.new()
		k.paint(Color("16121f"), 0.30)
		var rs := []
		for q in [[0.02, 1.75], [0.20, 1.55], [0.42, 1.25], [0.62, 0.90], [0.72, 0.55], [0.80, 0.25], [1.05, 0.06], [0.0, 0.02]]:
			var row := PackedVector3Array()
			for j in 28:
				var a := TAU * j / 28
				var foot := 1.0 + 0.22 * sin(a * 5.0) * smoothstep(0.6, 0.0, q[1])
				row.append(Vector3(cos(a) * q[0] * foot, q[1], sin(a) * q[0] * foot))
			rs.append(row)
		k.rings(rs)
		for i in k.uv.size():
			k.uv[i] = Vector2(0, smoothstep(0.7, 1.8, k.v[i].y))
		k.blink = Vector2.ZERO
		for sg in [-1.0, 1.0]:
			k.paint(Color("f4ecff"), 0.0, 0.0, 0.55).ball(Vector3(sg * 0.24, 0.98, 0.52), Vector3(0.17, 0.22, 0.10), 14, 9)
			k.paint(Color("1a1024"), 0.0).ball(Vector3(sg * 0.22, 0.96, 0.61), Vector3(0.075, 0.11, 0.05), 10, 7)
		return k.commit(ink()))

## Cuerpo del Olvido: un manto de tinta que chorrea y nunca termina de tener forma.
static func mantle() -> Mesh:
	return _once("mantle", func():
		var k := MeshKit.new()
		k.paint(Color("15111f"), 0.62)
		var rs := []
		var prof := [[0.05, 11.6], [0.9, 11.4], [1.7, 10.7], [2.1, 9.6], [1.9, 8.5], [2.6, 7.6], [3.7, 6.7], [4.0, 5.4], [3.7, 4.0], [3.9, 2.6], [4.7, 1.2], [6.2, 0.2], [7.4, -0.2]]
		var big := []
		for i in prof.size() - 1:
			for s in 4:
				big.append([lerpf(prof[i][0], prof[i + 1][0], smoothstep(0.0, 1.0, s / 4.0)), lerpf(prof[i][1], prof[i + 1][1], s / 4.0)])
		big.append(prof[-1])
		for q in big:
			var row := PackedVector3Array()
			for j in 72:
				var a := TAU * j / 72
				var fold := 1.0 + (0.07 * sin(a * 9.0 + q[1] * 0.5) + 0.05 * sin(a * 5.0 - q[1])) * smoothstep(8.5, 2.0, q[1])
				row.append(Vector3(cos(a) * q[0] * fold, q[1], sin(a) * q[0] * 0.82 * fold))
			rs.append(row)
		k.rings(rs)
		for i in k.uv.size():
			k.uv[i] = Vector2(0, 0.35 * smoothstep(6.5, 0.0, k.v[i].y))
			k.uv2[i].x = lerpf(0.16, 0.62, smoothstep(10.0, 6.0, k.v[i].y))
		return k.commit(ink()))

## Máscara pálida, sin boca: lo único que recuerda de sí mismo.
static func mask() -> Mesh:
	return _once("mask", func():
		var k := MeshKit.new()
		pale(k)
		var rs := []
		for i in 15:
			var t := i / 14.0
			var row := PackedVector3Array()
			for j in 40:
				var a := TAU * j / 40
				var chin := 1.0 - 0.34 * smoothstep(0.1, -1.0, sin(a))
				var p := Vector3(cos(a) * 1.30 * t * chin, sin(a) * 1.75 * t, 0.0)
				p.z = 0.95 * sqrt(maxf(0.0, 1.0 - t * t)) + 0.05
				var nose := exp(-pow(p.x / 0.16, 2.0)) * smoothstep(-0.55, -0.35, p.y) * smoothstep(0.55, -0.3, p.y)
				p.z += 0.20 * nose
				for sg in [-1.0, 1.0]:  # cuencas
					p.z -= 0.42 * exp(-(pow((p.x - sg * 0.48) / 0.30, 2.0) + pow((p.y - 0.22 + 0.10 * sg * p.x) / 0.24, 2.0)))
				row.append(p)
			rs.append(row)
		k.rings(rs)
		var back := PackedVector3Array()
		for p in rs[14]:
			back.append(Vector3(p.x * 0.96, p.y * 0.96, -0.16))
		k.rings([rs[14], back])
		for sg in [-1.0, 1.0]:  # una lágrima de oro bajo cada ojo
			gold(k).tube([Vector3(sg * 0.50, -0.02, 0.78), Vector3(sg * 0.53, -0.5, 0.80), Vector3(sg * 0.50, -0.95, 0.64)], [0.055, 0.04, 0.0], 7)
		gold(k).lathe_at(Vector3(0, 1.12, 0.66), Vector3(0, 0.55, 1), [Vector2(0.20, 0), Vector2(0.20, 0.06), Vector2(0, 0.09)], 6)
		return k.commit(stone("plain")))

static func eye() -> Mesh:
	return _once("eye", func():
		var k := MeshKit.new()
		k.paint(Color("fff2d8"), 0.2, 0.0, 1.0).ball(Vector3.ZERO, Vector3(0.20, 0.13, 0.08), 14, 9)
		return k.commit(AdventureModels.mat(0.5)))

## Brazo de tinta: nace en el cuerpo y cae hacia adelante.
static func tendril(v: int) -> Mesh:
	return _once("tendril%d" % v, func():
		var k := MeshKit.new()
		k.paint(Color("15111f"), 0.24)
		var long: float = [9.0, 7.5, 6.5][v % 3]
		var path := []
		var rad := []
		for i in 30:
			var t := i / 29.0
			path.append(Vector3(0.7 * sin(t * 4.0 + v), 2.4 * sin(t * PI * 0.9) * (1.0 - t * 0.5) - 5.2 * t * t, long * t))
			rad.append(lerpf(0.95, 0.10, pow(t, 0.8)) * (1.0 + 0.22 * sin(t * 13.0 + v)))
		k.tube(path, rad, 14)
		for i in k.uv.size():
			k.uv[i] = Vector2(0, (i / 14) / 29.0)
			k.uv2[i].x = 0.22 + 0.5 * k.uv[i].y
		return k.commit(ink()))

# ---------------------------------------------------------------- dragones y vuelo

## Arnés de oro y tela para los dragones de siempre: pechera, collar, frente y manta.
static func harness() -> Mesh:
	return _once("harness", func():
		var k := MeshKit.new()
		var loop := func(z: float, y: float, r: float, w: float) -> void:
			gold(k).tube(range(29).map(func(i): return Vector3(cos(TAU * i / 28.0) * r, y + sin(TAU * i / 28.0) * r, z)), w, 7)
		loop.call(0.95, 0.24, 0.90, 0.06)
		loop.call(-0.95, 0.06, 0.90, 0.06)
		loop.call(2.02, 0.78, 0.56, 0.07)
		for i in 7:
			var a := lerpf(-0.15, PI + 0.15, i / 6.0)
			gold(k, 0.95).lathe_at(Vector3(cos(a) * 0.56, 0.78 - sin(a) * 0.56, 2.04), Vector3(cos(a), -sin(a), 0.5), [Vector2(0.09, 0), Vector2(0.05, 0.16), Vector2(0.0, 0.3)], 6)
		for sg in [-1.0, 1.0]:
			gold(k, 0.9).tube([Vector3(sg * 0.9, 0.3, 0.95), Vector3(sg * 1.0, 0.25, 0.0), Vector3(sg * 0.9, 0.1, -0.95)], 0.05, 6)
			gold(k).lathe_at(Vector3(sg * 1.0, 0.25, 0.0), Vector3(sg, 0.1, 0), [Vector2(0.24, 0), Vector2(0.24, 0.06), Vector2(0.10, 0.12), Vector2(0, 0.13)], 12)
		gold(k).lathe_at(Vector3(0, 2.08, 3.45), Vector3(0, 1, 0.45), [Vector2(0.20, 0), Vector2(0.14, 0.07), Vector2(0, 0.10)], 6)
		return k.commit(stone("plain")))

static func hoop() -> Mesh:
	return _once("hoop", func():
		var k := MeshKit.new()
		k.xf = Transform3D(Basis().scaled(Vector3.ONE * 3.3), Vector3.ZERO)  # el aro cuenta hasta 3,7 m
		k.paint(Color("ffd27a"), 0.25, 0.6, 0.65).tube(range(65).map(func(i): return Vector3(cos(TAU * i / 64.0), sin(TAU * i / 64.0), 0)), 0.045, 8)
		for i in 12:
			var a := TAU * i / 12.0
			var d := Vector3(cos(a), sin(a), 0)
			k.paint(Color("fff0c0"), 0.2, 0.2, 0.8).lathe_at(d * 1.03, d, [Vector2(0.05, 0), Vector2(0.03, 0.07), Vector2(0, 0.17 if i % 3 == 0 else 0.10)], 5)
		return k.commit(AdventureModels.mat(0.8)))

## Columna gigante que asoma de las nubes: lo que hay que esquivar volando. Radio 5.
static func giant(v: int) -> Mesh:
	return _once("giant%d" % v, func():
		var k := MeshKit.new()
		var tall: float = [46.0, 40.0, 52.0][v % 3]
		var rs := []
		for i in 17:
			var t := i / 16.0
			var row := PackedVector3Array()
			for j in 60:
				var a := TAU * j / 60
				var crack := 0.0 if t < 0.95 or v % 3 == 2 else 2.0 * sin(a * 2.0 + v) + sin(a * 7.0)
				row.append(Vector3(cos(a), 0, sin(a)) * 4.4 * (1.0 - 0.08 * t) * (1.0 - 0.06 * (0.5 + 0.5 * cos(j * PI * 0.4))) + Vector3(0, tall * t + crack, 0))
			rs.append(row)
		pale(k, 1.0, 0.05).rings(rs)
		for y in [0.30, 0.62]:
			gold(k).lathe([Vector2(4.45, tall * y), Vector2(4.75, tall * y + 0.3), Vector2(4.75, tall * y + 1.3), Vector2(4.4, tall * y + 1.6)], 40)
		if v % 3 == 2:
			gold(k).lathe([Vector2(4.2, tall), Vector2(5.6, tall + 2.0), Vector2(5.8, tall + 2.4)], 40)
			pale(k, 1.0, 0.2).lathe([Vector2(5.9, tall + 2.4), Vector2(5.9, tall + 3.6), Vector2(0, tall + 3.8)], 8)
		else:
			pale(k, 0.95, 0.2).lathe([Vector2(4.0, tall - 0.6), Vector2(0.0, tall - 0.2)], 40)
		return k.commit(stone("palace")))

## Sombra de tinta que vuela: el Olvido no quiere que lleguen.
static func wraith() -> Mesh:
	return _once("wraith", func():
		var k := MeshKit.new()
		k.paint(Color("15111f"), 0.35).ball(Vector3.ZERO, Vector3(1.5, 1.2, 1.5), 26, 18)
		k.blink = Vector2.ZERO
		for q in 5:
			var a := lerpf(-1.1, 1.1, q / 4.0)
			var from := k.v.size()
			k.paint(Color("15111f"), 0.30).tube(range(12).map(func(i): return Vector3(sin(a) * (0.9 + i * 0.22), 0.2 * cos(q * 2.0) * i * 0.3, -0.6 - i * 0.42)), range(12).map(func(i): return 0.5 * (1.0 - i / 11.0) + 0.02), 9)
			for i in range(from, k.v.size()):
				k.uv[i] = Vector2(0, float((i - from) / 9) / 11.0)
		for sg in [-1.0, 1.0]:
			k.paint(Color("f4ecff"), 0.0, 0.0, 0.7).ball(Vector3(sg * 0.45, 0.25, 1.28), Vector3(0.26, 0.32, 0.14), 14, 9)
			k.paint(Color("1a1024"), 0.0).ball(Vector3(sg * 0.42, 0.22, 1.40), Vector3(0.11, 0.16, 0.07), 10, 7)
		return k.commit(ink()))
