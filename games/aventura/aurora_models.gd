## Piezas de la Montaña de la Aurora: materiales con nieve y hielo, abetos, casas, trineo,
## campanas, lobos y el coloso. Todo por código; las texturas son escaneadas (Poly Haven, CC0).
class_name AuroraModels
extends RefCounted

const DIR := "res://games/aventura/shaders/aurora/"
const TEX := "res://games/aventura/tex_aurora/"
const WOOD := Color("6b4a35")
const DARK := Color("3b2a24")
const IRON := Color("2b2f36")
const VIOLET := Color("b46cff")
const ICE := Color("bfe8ff")
const FROST := Color("e9f4ff")
const HIP := 4.8  # alto de cadera del coloso

static func _once(key: String, make: Callable) -> Variant:
	return RaceLook._once("aurora_" + key, make)

static func shader(file: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + file + ".gdshader")
	m.set_shader_parameter("noise_tex", RaceLook.noise())
	for q in params:
		m.set_shader_parameter(q, params[q])
	return m

static func _own(name: String) -> Texture2D:
	return load(TEX + name + ".webp")

static func snow() -> ShaderMaterial:
	return _once("m_snow", func(): return shader("snow", {"s_c": _own("snow_c"), "s_n": _own("snow_n"), "r_c": _own("rock_c"), "r_n": _own("rock_n")}))

static func solid(name: String, cap: float, tint := Color.WHITE, painted := 0.0) -> ShaderMaterial:
	return _once("m_%s_%s_%s" % [name, cap, tint.to_html()], func(): return shader("solid", {"c_tex": CineKit.tex(name + "_c"), "n_tex": CineKit.tex(name + "_n"), "snow": cap, "tint": Vector3(tint.r, tint.g, tint.b), "painted": painted}))

static func needles() -> ShaderMaterial:
	return _once("m_fir", func(): return shader("fir", {"c_tex": _own("fir_c"), "n_tex": _own("fir_n")}))

## `fixed`: las grietas quedan quietas en el mundo; si no, viajan con el objeto.
static func ice(cap := 0.4, inner := 1.0, fixed := true, through := Color(0.10, 0.45, 0.70)) -> ShaderMaterial:
	return _once("m_ice_%s_%s_%s_%s" % [cap, inner, fixed, through.to_html()], func(): return shader("ice", {"snow": cap, "inner": inner, "worldly": 1.0 if fixed else 0.0, "through": Vector3(through.r, through.g, through.b)}))

static func prop(cap := 0.6) -> ShaderMaterial:
	return _once("m_prop_%s" % cap, func(): return shader("prop", {"snow": cap, "g_c": CineKit.tex("bark_c"), "g_n": CineKit.tex("bark_n")}))

static func flame() -> ShaderMaterial:
	return _once("m_flame", func(): return shader("flame"))

## Todos los que se despiertan con la magia.
static func waking() -> Array:
	return [snow(), needles(), solid("bark", 0.55, Color(0.62, 0.60, 0.62), 1.0), solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55)), solid("rocks_b", 0.85, Color(1.1, 1.2, 1.35)), solid("log", 0.6, Color(0.72, 0.68, 0.66)),
		ice(), ice(0.1, 2.3), ice(0.05, 2.4, false), ice(0.0, 2.4, false, Color(0.42, 0.16, 0.80)), prop(), prop(0.0)]

static func pelt(level: int, hip: float, long_: float) -> ShaderMaterial:
	return _once("m_pelt%d_%s" % [level, hip], func():
		var first := shader("beast", {"hip": hip})
		var last := first
		var layers: int = [5, 9, 14, 20][level]
		for i in layers:
			var f := shader("beastfur", {"hip": hip, "shell": (i + 1.0) / layers, "long_": long_, "fine": 90.0 if hip < 2.0 else 120.0})
			last.next_pass = f
			last = f
		return first)

# ---------------------------------------------------------------- ayudas para armar

## Cristal tallado, de caras planas.
static func shard(k: MeshKit, at: Vector3, up: Vector3, r: float, h: float, sides := 6, turn := 0.0) -> void:
	var y := up.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized().rotated(y, turn)
	var z := x.cross(y)
	var tip := at + y * h + x * r * 0.25
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var fa := 1.0 + 0.22 * sin(i * 2.7 + turn)
		var fb := 1.0 + 0.22 * sin((i + 1) % sides * 2.7 + turn)
		var da := (x * cos(a) + z * sin(a)) * r * fa
		var db := (x * cos(b) + z * sin(b)) * r * fb
		var ma := at + da * 0.92 + y * h * (0.66 + 0.09 * sin(i * 3.1))
		var mb := at + db * 0.92 + y * h * (0.66 + 0.09 * sin((i + 1) % sides * 3.1))
		var out := (da + db).normalized()
		k.quad(at + da * 0.8, at + db * 0.8, mb, ma, out)
		var nt := (mb - ma).cross(tip - ma).normalized()
		if nt.dot(out) < 0.0:
			nt = -nt
		var o := k.vert(ma, nt)
		k.vert(mb, nt)
		k.vert(tip, nt)
		k.tri(o, o + 1, o + 2)

## Caja con los cantos cortados.
static func chamfer(k: MeshKit, c: Vector3, size: Vector3, cut: float) -> void:
	var h := size * 0.5
	for ax in 3:
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var p := []
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var o := c
				o[ax] += sg * h[ax]
				o[u] += q.x * (h[u] - cut)
				o[w] += q.y * (h[w] - cut)
				p.append(o)
			k.quad(p[0], p[1], p[2], p[3], n)
			for sw in [-1.0, 1.0]:  # canto entre esta cara y la siguiente
				var e := n
				e[u] = sw
				var a := c
				a[ax] += sg * h[ax]
				a[u] += sw * (h[u] - cut)
				var b := c
				b[ax] += sg * (h[ax] - cut)
				b[u] += sw * h[u]
				var l := Vector3.ZERO
				l[w] = h[w] - cut
				k.quad(a - l, a + l, b + l, b - l, e.normalized())
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				var n := s.normalized()
				var o := k.vert(c + s * (h - Vector3(0, cut, cut)), n)
				k.vert(c + s * (h - Vector3(cut, 0, cut)), n)
				k.vert(c + s * (h - Vector3(cut, cut, 0)), n)
				k.tri(o, o + 1, o + 2)

## Carne de bicho: tubo ovalado y simétrico a lo largo de un camino. `rad` = (ancho, alto).
## Deja en UV la parte del cuerpo y el avance, que es lo que mueve el shader.
static func flesh(k: MeshKit, part: float, path: Array, rad: Array, sides := 16, cuts := 4, round_ := true) -> void:
	var rs := []
	var ts := []
	var many := path.size() - 1
	var p := []
	var q := []
	for i in many:
		for j in cuts:
			var t := j / float(cuts)
			p.append((path[i] as Vector3).cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, many)], t))
			q.append((rad[i] as Vector2).cubic_interpolate(rad[i + 1], rad[maxi(i - 1, 0)], rad[mini(i + 2, many)], t))
			ts.append((i + t) / many)
	p.append(path[many])
	q.append(rad[many])
	ts.append(1.0)
	for i in p.size():
		var along: Vector3 = (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var up := along.cross(Vector3.RIGHT).normalized()
		if up.y < 0.0 and absf(along.y) < 0.8:
			up = -up
		var side := Vector3.RIGHT
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			ring.append(p[i] + side * cos(a) * q[i].x + up * sin(a) * q[i].y)
		rs.append(ring)
	if round_:  # tapas redondeadas
		for end in [0, 1]:
			var i := 0 if end == 0 else p.size() - 1
			var out: Vector3 = (p[0] - p[1] if end == 0 else p[-1] - p[-2]).normalized() * minf(q[i].x, q[i].y)
			for s in [[0.75, 0.66], [1.0, 0.02]]:
				var ring := PackedVector3Array()
				for v in rs[0 if end == 0 else rs.size() - 1] if s[0] == 0.75 else rs[1 if end == 0 else rs.size() - 2]:
					ring.append(p[i] + (v - p[i]) * s[1] + out * s[0])
				if end == 0:
					rs.push_front(ring)
					ts.push_front(0.0)
				else:
					rs.append(ring)
					ts.append(1.0)
	var from := k.v.size()
	k.rings(rs)
	for i in k.v.size() - from:
		k.uv[from + i] = Vector2(part, ts[i / sides])

static func _bit(k: MeshKit, part: float, t: float, make: Callable) -> void:
	k.blink = Vector2(part, t)
	make.call()
	k.blink = Vector2.ZERO

# ---------------------------------------------------------------- bosque

## Abeto: [tronco, copa]. `far` = versión liviana para lejos.
static func fir(v: int, far := false) -> Array:
	return _once("fir%d%s" % [v, far], func():
		var r := RandomNumberGenerator.new()
		r.seed = 300 + v
		var tall: float = [13.0, 10.0, 15.5][v % 3]
		var wide: Variant = tall * [0.27, 0.31, 0.22][v % 3]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lean := Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3))
		CineKit._bark(st, 0, [Vector3(0, -0.6, 0), Vector3(0, tall * 0.3, 0), lean + Vector3(0, tall * 0.98, 0)], [0.44, 0.34, 0.26, 0.17, 0.09, 0.02], 6 if far else 14, 5 if far else 22, r, 0.0 if far else 0.4)
		st.generate_normals()
		st.generate_tangents()
		var lf := SurfaceTool.new()
		lf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := 0
		var levels := 9 if far else 17
		for i in levels:
			var t := (i + 0.2) / levels
			var y := lerpf(tall * 0.22, tall * 0.97, pow(t, 0.92))
			var reach: Variant = wide * pow(1.0 - t, 0.80) * r.randf_range(0.86, 1.1) + 0.35
			var many := int(lerpf(7.0 if far else 11.0, 4.0, t))
			for j in many:
				var a := TAU * (j + 0.5 * (i % 2) + r.randf_range(-0.2, 0.2)) / many + i * 0.7
				var d := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-d.z, 0, d.x)
				var long: Variant = reach * r.randf_range(0.82, 1.12)
				var half: Variant = long * (0.40 if far else 0.31)
				var root := lean * (y / tall) + Vector3(0, y, 0)
				var u0 := 0.5 * (r.randi() % 2)
				var segs := 2 if far else 4
				var rise := lerpf(-0.10, 0.42, t)
				var droop := lerpf(0.50, 0.30, t)
				for q in segs + 1:
					var f := q / float(segs)
					var mid: Variant = root + d * long * f + Vector3(0, long * (rise * f - droop * f * f), 0)
					var slope := rise - 2.0 * droop * f
					var up := (Vector3.UP - d * slope).normalized()
					for w in [-1.0, 0.0, 1.0]:
						var p: Vector3 = mid + s * w * half - Vector3(0, absf(w) * half * 0.34, 0)  # techito: cae a los lados
						lf.set_uv(Vector2(u0 + 0.25 + 0.24 * w, 1.0 - 0.99 * f))
						lf.set_color(Color(clampf(0.25 + 0.85 * f, 0.0, 1.0) * lerpf(0.75, 1.0, t), f * long * 0.4, 0.62 + 0.38 * f - 0.25 * absf(w), 1))
						lf.set_normal((up + s * w * 0.55 + d * 0.35 * f).normalized())
						lf.add_vertex(p)
				for q in segs:
					for w in 2:
						var o := base + q * 3 + w
						for e in [o, o + 3, o + 1, o + 1, o + 3, o + 4]:
							lf.add_index(e)
				base += (segs + 1) * 3
		lf.generate_tangents()
		return [st.commit(), lf.commit()])

static func icicles(k: MeshKit, a: Vector3, b: Vector3, many: int, long: float, r: RandomNumberGenerator) -> void:
	for i in many:
		var p := a.lerp(b, (i + r.randf()) / many)
		var l := long * pow(r.randf_range(0.25, 1.0), 1.5)
		k.paint(ICE, 0.12).lathe_at(p, Vector3.DOWN, [Vector2(0.055, -0.03), Vector2(0.045, l * 0.3), Vector2(0.02, l * 0.75), Vector2(0, l)], 5)

static func shards(v: int) -> Mesh:
	return _once("shards%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 40 + v
		for i in 7:
			var a := i * 2.4 + v
			var out := 0.0 if i == 0 else r.randf_range(0.35, 0.85)
			k.paint([ICE, Color("9fd4ff"), Color("d4ecff")][i % 3])
			shard(k, Vector3(cos(a) * out, -0.3, sin(a) * out), Vector3(cos(a) * out * 0.7, 1.0, sin(a) * out * 0.7), r.randf_range(0.22, 0.42) * (1.4 if i == 0 else 1.0), r.randf_range(1.2, 2.4) * (1.7 if i == 0 else 1.0), 6, r.randf() * 3.0)
		return k.commit(ice(0.1, 2.3)))

## Columna de hielo de la cueva: de piso a techo, con cintura.
static func pillar(v: int) -> Mesh:
	return _once("pillar%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 90 + v
		k.paint(Color("a8dcff"))
		var rs := []
		for i in 25:
			var t := i / 24.0
			var ring := PackedVector3Array()
			var waist := 1.35 - 0.62 * sin(PI * clampf(t * 1.05, 0.0, 1.0)) + 0.7 * pow(t, 5.0)
			for j in 26:
				var a := TAU * j / 26.0
				var f := 1.0 + 0.12 * sin(a * 3.0 + v + t * 2.0) + 0.09 * sin(a * 7.0 - t * 5.0) + 0.05 * sin(t * 40.0 + a)
				ring.append(Vector3(cos(a) * waist * f, -0.4 + t * 10.5, sin(a) * waist * f))
			rs.append(ring)
		k.rings(rs)
		for i in 9:
			var a := i * 0.7 + v
			shard(k, Vector3(cos(a) * 1.25, -0.2, sin(a) * 1.25), Vector3(cos(a) * 0.5, 1, sin(a) * 0.5), r.randf_range(0.16, 0.34), r.randf_range(0.6, 1.7), 6, a)
		return k.commit(ice(0.1, 2.3)))

# ---------------------------------------------------------------- aldea

## Casa de troncos, el frente mira a +Z. Techo cargado de nieve, ventanas tibias.
static func house(v: int) -> Mesh:
	return _once("house%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 60 + v
		var w := 2.7
		var d := 2.3
		var tone: Color = [WOOD, Color("5a4438"), Color("74503a")][v % 3]
		for sg in [-1.0, 1.0]:
			for e in [-1.0, 1.0]:
				k.paint(Color("6e747e"), 0.7).ball(Vector3(sg * w, 0.0, e * d), Vector3(0.5, 0.45, 0.5), 9, 6)
		k.paint(Color("5b606a"), 0.72).box(Vector3(0, 0.05, 0), Vector3(w * 2 + 0.1, 0.7, d * 2 + 0.1))
		for i in 9:  # troncos encastrados
			var y := 0.52 + i * 0.29
			var c := tone.lightened(r.randf() * 0.10).darkened(r.randf() * 0.12)
			for sg in [-1.0, 1.0]:
				k.paint(c, 0.92).tube([Vector3(-w - 0.35, y, sg * d), Vector3(w + 0.35, y, sg * d)], 0.165, 9)
				k.paint(c.darkened(0.06), 0.92).tube([Vector3(sg * w, y + 0.14, -d - 0.35), Vector3(sg * w, y + 0.14, d + 0.35)], 0.165, 9)
				for e in [-1.0, 1.0]:  # puntas cortadas
					k.paint(Color("a5805c"), 0.9).lathe_at(Vector3(e * (w + 0.35), y, sg * d), Vector3(e, 0, 0), [Vector2(0.165, 0), Vector2(0.0, 0.01)], 9)
					k.paint(Color("a5805c"), 0.9).lathe_at(Vector3(sg * w, y + 0.14, e * (d + 0.35)), Vector3(0, 0, e), [Vector2(0.165, 0), Vector2(0.0, 0.01)], 9)
		var top := 3.05
		var peak := 5.1
		for sg in [-1.0, 1.0]:  # tímpanos de tabla
			for i in 13:
				var x := -w + (i + 0.5) * w * 2.0 / 13.0
				var h := (peak - top) * (1.0 - absf(x) / w)
				k.paint(tone.darkened(0.14 + 0.1 * (i % 2)), 0.9).box(Vector3(x, top + h * 0.5 - 0.05, sg * (d - 0.02)), Vector3(w * 2.0 / 13.0 - 0.02, h + 0.1, 0.12))
		var slope := atan2(peak - top, w)
		for sg in [-1.0, 1.0]:
			var mid := Vector3(sg * (w * 0.5 + 0.28), (top + peak) * 0.5 - 0.16, 0)
			k.xf = Transform3D(Basis(Vector3.BACK, -sg * slope), mid)
			k.paint(DARK, 0.9).box(Vector3.ZERO, Vector3(4.1, 0.14, d * 2 + 1.5))
			k.paint(FROST, 0.72)  # la nieve: gorda, redondeada y con panza en el alero
			var rs := []
			for i in 15:
				var z := lerpf(-d - 0.86, d + 0.86, i / 14.0)
				var edge := pow(absf(i / 14.0 * 2.0 - 1.0), 6.0)
				var ring := PackedVector3Array()
				for j in 18:
					var a := TAU * j / 18.0
					var px := cos(a)
					var lump := 0.05 * sin(z * 2.1 + v) + 0.04 * sin(z * 5.0 + px * 3.0)
					ring.append(Vector3(signf(px) * pow(absf(px), 0.35) * (2.12 - 0.06 * edge) + sg * 0.10, 0.10 + (0.46 + lump) * (1.0 - 0.75 * edge) * maxf(0.0, signf(sin(a)) * pow(absf(sin(a)), 0.55)), z))
				rs.append(ring)
			k.rings(rs)
			k.xf = Transform3D.IDENTITY
			var eave := Vector3(sg * (w + 0.62), top - 0.42, 0)
			icicles(k, eave + Vector3(0, 0, -d - 0.6), eave + Vector3(0, 0, d + 0.6), 26, 0.75, r)
		for sg in [-1.0, 1.0]:  # cruce de vigas del frente
			k.paint(DARK, 0.9)
			k.tube([Vector3(-sg * 0.35, peak + 0.62, d + 0.76), Vector3(sg * (w + 0.7), top - 0.52, d + 0.76)], 0.09, 6)
		for q in [Vector3(1.35, 1.75, d + 0.16), Vector3(0, 3.75, d + 0.06)] + ([Vector3(-1.5, 1.75, d + 0.16)] if v % 2 == 0 else []):  # ventanas
			var s := 0.42 if q.y < 3.0 else 0.28
			k.paint(Color("ffb35a"), 0.4, 0.0, 0.62).box(q, Vector3(s * 2, s * 2.2, 0.06))
			k.paint(DARK, 0.85)
			for e in [-1.0, 1.0]:
				k.box(q + Vector3(e * s, 0, 0.04), Vector3(0.10, s * 2.3, 0.12))
				k.box(q + Vector3(0, e * s * 1.1, 0.04), Vector3(s * 2.2, 0.10, 0.14))
				if q.y < 3.0:
					k.paint([Color("9c3f3a"), Color("3f6a7c"), Color("5d7a45")][v % 3], 0.85).box(q + Vector3(e * (s + 0.24), 0, 0.02), Vector3(0.36, s * 2.2, 0.06))
					k.paint(DARK, 0.85)
			k.box(q + Vector3(0, 0, 0.04), Vector3(0.05, s * 2.2, 0.08))
			k.box(q + Vector3(0, 0.05, 0.04), Vector3(s * 2, 0.05, 0.08))
			k.paint(FROST, 0.7).ball(q + Vector3(0, -s * 1.1 + 0.07, 0.12), Vector3(s * 1.1, 0.07, 0.12), 10, 5)
		var side := Vector3(w + 0.16, 1.75, 0.3)  # ventana del costado
		for sg in [-1.0, 1.0]:
			k.paint(Color("ffb35a"), 0.4, 0.0, 0.62).box(Vector3(side.x * sg, side.y, side.z), Vector3(0.06, 0.9, 0.84))
			k.paint(DARK, 0.85).box(Vector3((side.x + 0.04) * sg, side.y, side.z), Vector3(0.08, 0.9, 0.05))
			k.box(Vector3((side.x + 0.04) * sg, side.y - 0.48, side.z), Vector3(0.14, 0.10, 1.0))
			k.box(Vector3((side.x + 0.04) * sg, side.y + 0.48, side.z), Vector3(0.14, 0.10, 1.0))
		k.paint([Color("7c3530"), Color("35596a"), Color("4c6338")][v % 3], 0.85).box(Vector3(-0.1, 1.35, d + 0.17), Vector3(1.0, 1.95, 0.10))
		k.paint(DARK, 0.85).box(Vector3(-0.1, 2.36, d + 0.2), Vector3(1.25, 0.14, 0.16))
		for i in 3:
			k.paint(IRON, 0.5, 0.8).box(Vector3(-0.1, 0.75 + i * 0.6, d + 0.23), Vector3(0.96, 0.05, 0.02))
		k.paint(Color("e0a24a"), 0.35, 0.8).ball(Vector3(0.28, 1.35, d + 0.27), Vector3.ONE * 0.05, 7, 5)
		k.paint(Color("8a8f98"), 0.7).box(Vector3(-0.1, 0.2, d + 0.65), Vector3(1.5, 0.28, 0.9))
		for i in 6:  # chimenea de piedra
			for j in 4:
				var a := TAU * (j + 0.5 * (i % 2)) / 4.0
				k.paint(Color("7b818c").darkened(r.randf() * 0.2), 0.72).ball(Vector3(-1.3 + cos(a) * 0.24, 3.6 + i * 0.36, -0.9 + sin(a) * 0.24), Vector3(0.30, 0.21, 0.30), 8, 5)
		k.paint(FROST, 0.7).ball(Vector3(-1.3, 5.72, -0.9), Vector3(0.5, 0.16, 0.5), 12, 6)
		k.paint(Color("ff8a3c"), 0.6, 0.0, 0.5).ball(Vector3(-1.3, 5.84, -0.9), Vector3(0.18, 0.06, 0.18), 8, 5)
		for i in 7:  # leña apilada
			k.paint(tone.lightened(0.1), 0.92).tube([Vector3(-w - 0.55, 0.45 + 0.2 * (i % 3), -1.6 + 0.24 * i), Vector3(-w - 0.2, 0.45 + 0.2 * (i % 3), -1.6 + 0.24 * i)], 0.12, 7)
		return k.commit(prop()))

## Farolito que cuelga de un poste torcido.
static func lamp_post() -> Mesh:
	return _once("lamp", func():
		var k := MeshKit.new()
		k.paint(DARK, 0.9).tube([Vector3(0, -0.4, 0), Vector3(0.05, 1.5, 0), Vector3(0, 2.9, 0), Vector3(0.35, 3.25, 0), Vector3(0.75, 3.15, 0)], [0.12, 0.10, 0.08, 0.06, 0.04], 8)
		k.paint(IRON, 0.45, 0.8).tube([Vector3(0.72, 3.15, 0), Vector3(0.72, 2.92, 0)], 0.015, 5)
		k.lathe_at(Vector3(0.72, 2.78, 0), Vector3.UP, [Vector2(0.20, 0), Vector2(0.17, 0.05), Vector2(0.05, 0.16), Vector2(0, 0.17)], 6)
		k.lathe_at(Vector3(0.72, 2.38, 0), Vector3.UP, [Vector2(0.0, 0), Vector2(0.16, 0.0), Vector2(0.16, 0.05), Vector2(0, 0.06)], 6)
		k.paint(Color("ffb050"), 0.3, 0.0, 0.8).lathe_at(Vector3(0.72, 2.44, 0), Vector3.UP, [Vector2(0.10, 0), Vector2(0.13, 0.17), Vector2(0.11, 0.34)], 6)
		k.paint(FROST, 0.7).ball(Vector3(0.0, 2.98, 0), Vector3(0.12, 0.07, 0.12), 8, 5)
		return k.commit(prop()))

static func fence() -> Mesh:
	return _once("fence", func():
		var k := MeshKit.new()
		for i in 4:
			var x := -2.4 + i * 1.6
			k.paint(DARK.lightened(0.04 * i), 0.92).tube([Vector3(x, -0.4, 0), Vector3(x + 0.05, 1.05, 0.02)], 0.085, 7)
			k.paint(FROST, 0.7).ball(Vector3(x + 0.05, 1.08, 0.02), Vector3(0.12, 0.09, 0.12), 8, 5)
		for y in [0.45, 0.82]:
			k.paint(WOOD.darkened(0.15), 0.92).tube([Vector3(-2.5, y, 0.05), Vector3(0, y - 0.05, 0.09), Vector3(2.5, y + 0.02, 0.05)], 0.055, 6)
			k.paint(FROST, 0.7).tube([Vector3(-2.45, y + 0.05, 0.05), Vector3(0, y, 0.09), Vector3(2.45, y + 0.07, 0.05)], 0.045, 6)
		return k.commit(prop()))

## Brasero de hierro sobre tres patas de piedra. Los violetas llevan dos aros.
static func bowl(pair: bool) -> Mesh:
	return _once("bowl%s" % pair, func():
		var k := MeshKit.new()
		var s := 1.3 if pair else 1.0
		for i in 3:
			var a := TAU * i / 3.0 + 0.4
			var d := Vector3(cos(a), 0, sin(a))
			k.paint(IRON, 0.5, 0.8).tube([d * 0.62 * s + Vector3(0, -0.2, 0), d * 0.34 * s + Vector3(0, 0.45, 0), d * 0.52 * s + Vector3(0, 0.98, 0)], [0.06, 0.05, 0.045], 7)
			k.paint(Color("6e747e"), 0.7).ball(d * 0.66 * s, Vector3(0.24, 0.18, 0.24), 8, 5)
		k.paint(IRON.lightened(0.05), 0.42, 0.85).lathe([Vector2(0, 0.55), Vector2(0.30 * s, 0.60), Vector2(0.52 * s, 0.82), Vector2(0.60 * s, 1.06), Vector2(0.64 * s, 1.08), Vector2(0.62 * s, 1.12), Vector2(0.52 * s, 1.05), Vector2(0.36 * s, 0.94), Vector2(0, 0.92)], 20)
		for j in 2 if pair else 1:
			k.paint(VIOLET if pair else Color("8a5a34"), 0.35, 0.3, 0.75 if pair else 0.0).tube(RaceProps.arc(Vector3(0, 0.90 - j * 0.16, 0), Vector3.RIGHT, Vector3.BACK, (0.585 - j * 0.10) * s, 0, TAU, 30), 0.028, 6)
		for i in 9:
			var a := i * 2.4
			k.paint(Color("2a2322").lightened(0.08 * (i % 2)), 0.9).tube([Vector3(cos(a) * 0.36 * s, 0.98, sin(a) * 0.36 * s), Vector3(-cos(a) * 0.10, 1.22 + 0.03 * (i % 3), -sin(a) * 0.10)], [0.07, 0.05], 6)
		return k.commit(prop(0.0)))

static func coals() -> Mesh:
	return _once("coals", func():
		var k := MeshKit.new()
		for i in 22:
			var a := i * 2.4
			var q := 0.095 * sqrt(i)
			k.paint(Color("ff5a1c").lerp(Color("ffb040"), fmod(i * 0.37, 1.0)), 0.9, 0.0, 0.35 + 0.4 * fmod(i * 0.61, 1.0)).ball(Vector3(cos(a) * q, 1.05 + 0.03 * (i % 3), sin(a) * q), Vector3(0.09, 0.07, 0.08), 7, 5)
		return k.commit(prop(0.0)))

static func fire_card() -> Mesh:
	return _once("fire_card", func():
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 1.9)
		q.center_offset = Vector3(0, 0.86, 0)
		q.material = flame()
		return q)

# ---------------------------------------------------------------- huellas

static func den() -> Mesh:
	return _once("den", func():
		var k := MeshKit.new()
		k.paint(FROST, 0.72)
		var rs := []
		for i in 15:
			var t := i / 14.0
			var ring := PackedVector3Array()
			for j in 30:
				var a := TAU * j / 30.0
				var r := lerpf(2.0, 0.55, t) * (1.0 + 0.05 * sin(a * 3.0) + 0.03 * sin(a * 7.0))
				var y := -0.3 + 1.05 * smoothstep(0.0, 0.9, t) + 0.07 * sin(a * 2.0 + 1.0)
				ring.append(Vector3(cos(a) * r, y, sin(a) * r * 0.92))
			rs.append(ring)
		for i in 5:  # el pozo
			var t := (i + 1) / 5.0
			var ring := PackedVector3Array()
			for j in 30:
				var a := TAU * j / 30.0
				var r := lerpf(0.55, 0.62, t)
				ring.append(Vector3(cos(a) * r, 0.75 - 0.75 * t, sin(a) * r * 0.92))
			rs.append(ring)
		k.rings(rs)
		k.paint(Color("0c1220"), 1.0).lathe_at(Vector3(0, 0.12, 0), Vector3.UP, [Vector2(0.66, 0), Vector2(0, 0.01)], 20)
		return k.commit(prop(0.0)))

## Nieve suelta que tapa la boca: se achica al escarbar.
static func plug(frozen: bool) -> Mesh:
	return _once("plug%s" % frozen, func():
		var k := MeshKit.new()
		if frozen:
			k.paint(Color("c9a4ff"), 0.1, 0.0, 0.12)
			for i in 9:
				var a := i * 2.4
				shard(k, Vector3(cos(a) * 0.45, 0.35, sin(a) * 0.45), Vector3(cos(a) * 0.9, 1, sin(a) * 0.9), 0.24, 0.8 + 0.3 * (i % 3), 6, a)
			return k.commit(ice(0.0, 2.4, false, Color(0.42, 0.16, 0.80)))
		k.paint(FROST, 0.72)
		for i in 9:
			var a := i * 2.4
			var q := 0.20 * sqrt(i)
			k.ball(Vector3(cos(a) * q, 0.72 + 0.12 * cos(i), sin(a) * q), Vector3(0.36, 0.26, 0.34), 10, 7)
		return k.commit(prop(0.0)))

# ---------------------------------------------------------------- cueva y lago

static func block(pair: bool) -> Mesh:
	return _once("block%s" % pair, func():
		var k := MeshKit.new()
		k.paint(Color("cba8ff") if pair else Color("a6dcff"))
		chamfer(k, Vector3(0, 1.3, 0), Vector3(2.62, 2.6, 2.62), 0.20)
		return k.commit(ice(0.0, 2.4, false, Color(0.42, 0.16, 0.80)) if pair else ice(0.05, 2.4, false)))

## Manijas y marcas: se ve que se empuja (y si hacen falta dos).
static func block_trim(pair: bool) -> Mesh:
	return _once("trim%s" % pair, func():
		var k := MeshKit.new()
		var c := VIOLET if pair else Color("7fe0ff")
		for side in 4:
			k.xf = Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
			for j in 2 if pair else 1:
				var x := (j * 2 - 1) * 0.5 if pair else 0.0
				k.paint(c, 0.3, 0.0, 0.75).tube(RaceProps.arc(Vector3(x, 1.35, 1.325), Vector3.RIGHT, Vector3.UP, 0.30, 0, TAU, 22), 0.035, 6)
				k.ball(Vector3(x, 1.35, 1.32), Vector3(0.09, 0.09, 0.03), 8, 5)
		k.xf = Transform3D.IDENTITY
		return k.commit(prop(0.0)))

static func socket(lit: bool) -> Mesh:
	return _once("socket%s" % lit, func():
		var k := MeshKit.new()
		var c := Color("9affd8") if lit else Color("ffd27a")
		for sg in [-1.0, 1.0]:
			k.paint(c, 0.3, 0.0, 0.85).box(Vector3(sg * 1.42, 0.05, 0), Vector3(0.10, 0.07, 2.94))
			k.box(Vector3(0, 0.05, sg * 1.42), Vector3(2.94, 0.07, 0.10))
			for e in [-1.0, 1.0]:
				shard(k, Vector3(sg * 1.42, 0, e * 1.42), Vector3(sg * 0.2, 1, e * 0.2), 0.10, 0.5, 5)
		k.paint(c.darkened(0.3), 0.3, 0.0, 0.22).box(Vector3(0, 0.02, 0), Vector3(2.8, 0.03, 2.8))
		return k.commit(prop(0.0)))

static func bell_frame() -> Mesh:
	return _once("bell_frame", func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			k.paint(DARK, 0.92).tube([Vector3(sg * 1.55, -0.3, 0), Vector3(sg * 1.40, 2.2, 0), Vector3(sg * 1.05, 3.55, 0)], [0.17, 0.14, 0.11], 9)
			k.tube([Vector3(sg * 1.45, 1.6, 0), Vector3(sg * 1.75, 0.6, 0.55), Vector3(sg * 1.85, -0.3, 0.8)], [0.07, 0.08, 0.09], 7)
			k.paint(FROST, 0.7).ball(Vector3(sg * 1.55, 0.05, 0), Vector3(0.5, 0.25, 0.5), 10, 6)
		k.paint(WOOD, 0.92).tube([Vector3(-1.75, 3.42, 0), Vector3(0, 3.72, 0), Vector3(1.75, 3.42, 0)], 0.15, 9)
		k.paint(FROST, 0.7).tube([Vector3(-1.7, 3.55, 0), Vector3(0, 3.86, 0), Vector3(1.7, 3.55, 0)], [0.10, 0.15, 0.10], 8)
		var r := RandomNumberGenerator.new()
		r.seed = 5
		icicles(k, Vector3(-1.6, 3.33, 0), Vector3(1.6, 3.33, 0), 12, 0.5, r)
		return k.commit(prop()))

## Campana tallada en hielo; cuelga del origen hacia abajo.
static func bell() -> Mesh:
	return _once("bell", func():
		var k := MeshKit.new()
		k.paint(Color("c4ecff"), 0.1)
		k.lathe([Vector2(0.0, 0.0), Vector2(0.20, -0.05), Vector2(0.34, -0.22), Vector2(0.42, -0.60), Vector2(0.52, -0.98), Vector2(0.76, -1.28), Vector2(0.80, -1.36), Vector2(0.72, -1.38), Vector2(0.50, -1.10), Vector2(0.36, -0.6), Vector2(0.0, -0.2)], 28)
		for i in 7:
			var a := TAU * i / 7.0
			shard(k, Vector3(cos(a) * 0.47, -0.92, sin(a) * 0.47), Vector3(cos(a), 0.9, sin(a)), 0.07, 0.24, 5)
		return k.commit(ice(0.0, 2.4, false, Color(0.12, 0.55, 0.70))))

static func clapper() -> Mesh:
	return _once("clapper", func():
		var k := MeshKit.new()
		k.paint(Color("e8f6ff"), 0.2, 0.0, 0.3).tube([Vector3(0, -0.3, 0), Vector3(0, -1.35, 0)], 0.03, 6)
		k.ball(Vector3(0, -1.42, 0), Vector3.ONE * 0.15, 12, 8)
		k.paint(IRON, 0.4, 0.8).tube([Vector3(0, 0.45, 0), Vector3(0, -0.05, 0)], 0.03, 6)
		return k.commit(prop(0.0)))

## Cueva: cáscara de hielo que se ve sólo desde adentro (las caras miran hacia el grupo).
static func cave() -> Mesh:
	return _once("cave", func():
		var k := MeshKit.new()
		k.paint(Color("8fcfff"))
		var f := FastNoiseLite.new()
		f.seed = 6
		f.frequency = 0.045
		f.fractal_octaves = 4
		var cols := 66
		var rows := 34
		var p := []
		for i in cols + 1:
			var row := []
			var x := lerpf(AuroraMap.CAVE.x, AuroraMap.CAVE.y, i / float(cols))
			var mouth := smoothstep(AuroraMap.CAVE.x + 9.0, AuroraMap.CAVE.x, x) + smoothstep(AuroraMap.CAVE.y - 9.0, AuroraMap.CAVE.y, x)
			for j in rows + 1:
				var a := PI * j / rows
				var wz := lerpf(25.0, 13.0, mouth)
				var hy := lerpf(12.5, 7.5, mouth)
				var q := Vector3(x, 0.4 + pow(maxf(0.0, sin(a)), 0.62) * hy, -cos(a) * wz)
				var bump := f.get_noise_3dv(q * 1.6) * 3.4 + absf(f.get_noise_3dv(q * 4.0 + Vector3.ONE * 40.0)) * 1.7
				var inward := Vector3(0, -sin(a), cos(a))
				row.append(q + inward * (bump - 0.6))
			p.append(row)
		var base := k.v.size()
		for i in cols + 1:
			for j in rows + 1:
				var du: Vector3 = p[mini(i + 1, cols)][j] - p[maxi(i - 1, 0)][j]
				var dv: Vector3 = p[i][mini(j + 1, rows)] - p[i][maxi(j - 1, 0)]
				var n := du.cross(dv).normalized()
				var c := Vector3(p[i][j].x, 4.0, 0)
				if n.dot(c - p[i][j]) < 0.0:
					n = -n
				k.vert(p[i][j], n)
		for i in cols:
			for j in rows:
				var o := base + i * (rows + 1) + j
				k.tri(o, o + 1, o + rows + 1)
				k.tri(o + 1, o + rows + 2, o + rows + 1)
		return k.commit(ice(0.1, 2.3)))

static func ceiling_spikes(v: int) -> Mesh:
	return _once("spikes%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = v
		for i in 9:
			var a := i * 2.4
			k.paint(Color("b8e4ff"))
			shard(k, Vector3(cos(a) * 0.3 * i, 0.4, sin(a) * 0.3 * i), Vector3(r.randf_range(-0.1, 0.1), -1, r.randf_range(-0.1, 0.1)), r.randf_range(0.14, 0.42), r.randf_range(1.0, 3.4), 6, a)
		return k.commit(ice(0.1, 2.3)))

## Pared de hielo que cierra el paso hasta terminar la misión.
static func wall(v: int) -> Mesh:
	return _once("wall%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 70 + v
		for i in 9:
			k.paint([ICE, Color("9fd4ff"), Color("86c4f6")][i % 3])
			shard(k, Vector3(r.randf_range(-0.7, 0.7), -0.8, -2.6 + i * 0.65), Vector3(r.randf_range(-0.25, 0.25), 1, r.randf_range(-0.25, 0.25)), r.randf_range(0.6, 1.0), r.randf_range(3.2, 6.2), 6, i * 1.3)
		return k.commit(ice(0.1, 2.3)))

# ---------------------------------------------------------------- trineo y bajada

## Trineo grande, avanza hacia +X. Los asientos coinciden con AuroraSim.SEATS.
static func sled() -> Mesh:
	return _once("sled", func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			var z: Variant = sg * 0.78
			k.paint(Color("8a5a38"), 0.9).tube([Vector3(-2.5, 0.14, z), Vector3(1.9, 0.10, z), Vector3(2.7, 0.28, z), Vector3(3.15, 0.85, z), Vector3(2.95, 1.35, z), Vector3(2.55, 1.35, z)], 0.075, 8)
			k.paint(IRON, 0.3, 0.9).tube([Vector3(-2.5, 0.05, z), Vector3(1.9, 0.02, z), Vector3(2.75, 0.20, z)], 0.045, 6)
			for x in [-2.1, -0.9, 0.3, 1.5]:
				k.paint(DARK, 0.9).tube([Vector3(x, 0.12, z), Vector3(x + 0.05, 0.52, sg * 0.70)], 0.055, 6)
			k.paint(Color("a8402f"), 0.85).tube([Vector3(-2.5, 0.60, sg * 0.86), Vector3(2.35, 0.60, sg * 0.86)], 0.07, 7)
			k.paint(Color("8a5a38"), 0.9).tube([Vector3(-2.35, 0.55, sg * 0.75), Vector3(-2.75, 1.25, sg * 0.72), Vector3(-2.95, 1.7, sg * 0.70)], 0.055, 7)
			k.paint(Color("e0b060"), 0.35, 0.8).ball(Vector3(2.55, 1.35, z), Vector3.ONE * 0.11, 8, 6)
		k.paint(Color("8a5a38"), 0.9).tube([Vector3(-2.95, 1.7, -0.72), Vector3(-2.95, 1.7, 0.72)], 0.06, 7)
		for i in 7:
			var z := -0.69 + i * 0.23
			k.paint(Color("9a6a44").darkened(0.08 * (i % 3)), 0.9)
			chamfer(k, Vector3(-0.1, 0.56, z), Vector3(4.7, 0.07, 0.20), 0.02)
		for i in 3:  # mantas
			k.paint([Color("a83f46"), Color("d8a24a"), Color("3f7a86")][i], 0.95)
			chamfer(k, Vector3(-1.5 + i * 1.35, 0.63, 0), Vector3(0.75, 0.09, 1.5), 0.04)
		k.paint(IRON, 0.45, 0.85).lathe_at(Vector3(2.35, 0.70, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.20, 0.02), Vector2(0.36, 0.22), Vector2(0.40, 0.34), Vector2(0.34, 0.32), Vector2(0, 0.24)], 16)
		return k.commit(prop(0.0)))

static func drift() -> Mesh:
	return _once("drift", func():
		var k := MeshKit.new()
		k.paint(FROST, 0.72)
		var rs := []
		for i in 13:
			var t := PI * 0.5 * i / 12.0
			var ring := PackedVector3Array()
			for j in 34:
				var a := TAU * j / 34.0
				var f := 1.0 + 0.10 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 8.0 + t * 3.0)
				ring.append(Vector3(cos(a) * cos(t) * 1.9 * f, -0.4 + sin(t) * (2.5 + 0.35 * sin(a * 2.0)), sin(a) * cos(t) * 6.6 * f))
			rs.append(ring)
		k.rings(rs)
		return k.commit(prop(0.0)))

static func ball() -> Mesh:
	return _once("ball", func():
		var k := MeshKit.new()
		k.paint(FROST, 0.72)
		var rs := []
		for i in 17:
			var t := PI * i / 16.0
			var ring := PackedVector3Array()
			for j in 24:
				var a := TAU * j / 24.0
				var f := 1.0 + 0.06 * sin(a * 5.0 + t * 7.0) + 0.05 * sin(a * 3.0 - t * 11.0)
				ring.append(Vector3(cos(a) * sin(t), -cos(t), sin(a) * sin(t)) * f)
			rs.append(ring)
		k.rings(rs)
		for i in 5:
			k.paint(DARK, 0.9).tube([Vector3(cos(i * 2.0), sin(i * 1.7) * 0.5, sin(i * 2.0)).normalized() * 0.8, Vector3(cos(i * 2.0), sin(i * 1.7) * 0.5, sin(i * 2.0)).normalized() * 1.25], [0.04, 0.02], 5)
		return k.commit(prop(0.0)))

static func hoop() -> Mesh:
	return _once("hoop", func():
		var k := MeshKit.new()
		for q in [[3.5, 0.20, Color("7dffc0"), 0.9], [3.85, 0.09, Color("b48cff"), 0.9], [3.17, 0.09, Color("ffe28a"), 0.8]]:
			k.paint(q[2], 0.3, 0.0, q[3]).tube(RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, q[0], 0, TAU, 54), q[1], 7)
		for i in 8:
			var a := TAU * i / 8.0
			k.paint(Color("d8fff0"), 0.2, 0.0, 0.6)
			shard(k, Vector3(cos(a), sin(a), 0) * 3.5, Vector3(cos(a), sin(a), 0), 0.13, 0.75, 6)
		return k.commit(prop(0.0)))

## Rampa de nieve con borde de hielo; se sube yendo hacia -Z.
static func ramp() -> Mesh:
	return _once("ramp", func():
		var k := MeshKit.new()
		k.paint(FROST, 0.72)
		var rs := []
		for i in 9:
			var t := i / 8.0
			var y := 2.1 * t * t
			rs.append(PackedVector3Array([Vector3(-3.5, y, 5.0 - t * 7.5), Vector3(-3.7, y - 0.5, 5.0 - t * 7.5), Vector3(-3.7, -1.0, 5.0 - t * 7.5), Vector3(3.7, -1.0, 5.0 - t * 7.5), Vector3(3.7, y - 0.5, 5.0 - t * 7.5), Vector3(3.5, y, 5.0 - t * 7.5)]))
		k.rings(rs)
		for sg in [-1.0, 1.0]:
			for i in 5:
				k.paint(Color("8affd0"), 0.3, 0.0, 0.7)
				shard(k, Vector3(sg * 3.6, 2.1 * pow(i / 4.0, 2.0) - 0.1, 5.0 - i * 1.85), Vector3(sg * 0.3, 1, -0.2), 0.14, 0.9, 6)
		for i in 3:
			var z := 2.6 - i * 2.0
			var y := 2.1 * pow((5.0 - z) / 7.5, 2.0) + 0.07
			k.paint(Color("8affd0"), 0.3, 0.0, 0.8).tube([Vector3(-1.3, y - 0.18, z + 0.8), Vector3(0, y + 0.02, z), Vector3(1.3, y - 0.18, z + 0.8)], 0.08, 5)
		return k.commit(prop(0.0)))

## Púas que brotan del suelo.
static func spikes_up() -> Mesh:
	return _once("spikes_up", func():
		var k := MeshKit.new()
		for i in 11:
			var a := i * 2.4
			var q := 0.42 * sqrt(i)
			k.paint(Color("8ec8ff") if i % 2 == 0 else ICE)
			shard(k, Vector3(cos(a) * q, -0.6, sin(a) * q), Vector3(cos(a) * q * 0.35, 1, sin(a) * q * 0.35), 0.42 - 0.02 * i, 4.6 - 0.27 * i, 6, a)
		return k.commit(ice(0.05, 2.4, false)))

static func imp() -> Mesh:
	return _once("imp", func():
		var k := MeshKit.new()
		k.paint(Color("a8dcff"))
		for i in 13:
			var a := i * 2.4
			var y := 1.0 - 1.5 * (i + 0.5) / 13.0
			var q := sqrt(maxf(0.0, 1.0 - y * y))
			var d := Vector3(cos(a) * q, y, sin(a) * q - 0.25).normalized()
			shard(k, Vector3(0, 0.62, 0) + d * 0.28, d, 0.13, 0.46, 5, a)
		k.ball(Vector3(0, 0.62, 0), Vector3(0.42, 0.40, 0.42), 14, 9)
		return k.commit(ice(0.0, 2.4, false, Color(0.12, 0.55, 0.70))))

static func imp_face() -> Mesh:
	return _once("imp_face", func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			k.paint(Color("ffffff"), 0.2, 0.0, 0.7).ball(Vector3(sg * 0.16, 0.70, 0.40), Vector3(0.10, 0.12, 0.05), 10, 7)
			k.paint(Color("10182c"), 0.2).ball(Vector3(sg * 0.15, 0.69, 0.445), Vector3(0.045, 0.06, 0.02), 8, 5)
			k.paint(Color("2b4a78"), 0.6).tube([Vector3(sg * 0.27, 0.90, 0.36), Vector3(sg * 0.07, 0.83, 0.43)], 0.03, 5)
			k.paint(Color("5f9ad0"), 0.5).tube([Vector3(sg * 0.17, 0.30, 0), Vector3(sg * 0.20, 0.0, 0.04), Vector3(sg * 0.20, -0.02, 0.14)], 0.055, 6)
		return k.commit(prop(0.0)))

# ---------------------------------------------------------------- lobos

## Lobo de montar (alto de cadera 1): gris plata, lomo oscuro, pecho claro, con montura del color
## de quien lo lleva. `pup` = el lobezno, más cabezón.
static func wolf(coat: int, pup := false) -> Mesh:
	return _once("wolf%d%s" % [coat, pup], func():
		var k := MeshKit.new()
		var back: Color = [Color("6f7a8c"), Color("4c515e"), Color("a59a8c"), Color("d6dbe4")][coat % 4]
		var belly: Color = [Color("d5dbe4"), Color("a9aebb"), Color("e9dfd0"), Color("f7f9fc")][coat % 4]
		var fat := 1.12 if pup else 1.0
		var big := 1.32 if pup else 1.0
		k.color = back
		flesh(k, 0, [Vector3(0, 1.16, -0.98), Vector3(0, 1.14, -0.66), Vector3(0, 1.12, -0.15), Vector3(0, 1.10, 0.42), Vector3(0, 1.20, 0.80)],
			[Vector2(0.15, 0.17), Vector2(0.27, 0.32), Vector2(0.245, 0.29), Vector2(0.30, 0.39), Vector2(0.21, 0.30)].map(func(q): return q * fat), 20, 5)
		var c := Vector3(0, 1.32, 0.86)
		var head := []
		for q in [Vector3(0, 1.20, 0.58), Vector3(0, 1.42, 0.90), Vector3(0, 1.62, 1.12), Vector3(0, 1.67, 1.30), Vector3(0, 1.58, 1.50), Vector3(0, 1.53, 1.70), Vector3(0, 1.51, 1.84)]:
			head.append(q if q.z < 1.0 else c + (q - c) * (0.94 if pup else 1.0))
		flesh(k, 5, head, [Vector2(0.27, 0.35), Vector2(0.24, 0.30), Vector2(0.215 * big, 0.215 * big), Vector2(0.19 * big, 0.175 * big), Vector2(0.115 * big, 0.115 * big), Vector2(0.085 * big, 0.080 * big), Vector2(0.065 * big, 0.060 * big)], 18, 5)
		var top := c + (Vector3(0, 1.67, 1.30) - c) * (0.94 if pup else 1.0)
		for sg in [-1.0, 1.0]:
			k.color = back.darkened(0.12)
			var e := top + Vector3(sg * 0.135 * big, 0.13 * big, -0.10)
			flesh(k, 7, [e, e + Vector3(sg * 0.03, 0.14, -0.01) * big, e + Vector3(sg * 0.035, 0.27, 0.0) * big], [Vector2(0.085, 0.045) * big, Vector2(0.06, 0.03) * big, Vector2(0.008, 0.008)], 10, 3)
			_bit(k, 8, 0.0, func():
				k.paint(Color("1a1a20"), 0.2).ball(top + Vector3(sg * 0.135 * big, 0.015, 0.105 * big), Vector3(0.036, 0.040, 0.030) * big, 10, 7)
				k.paint(Color("ffc060"), 0.12, 0.0, 0.10).ball(top + Vector3(sg * 0.142 * big, 0.018, 0.120 * big), Vector3(0.026, 0.029, 0.022) * big, 10, 7)
				k.paint(Color("08080c"), 0.08).ball(top + Vector3(sg * 0.148 * big, 0.018, 0.138 * big), Vector3(0.013, 0.016, 0.010) * big, 8, 5))
			k.color = belly.lerp(back, 0.35)
			flesh(k, 1.0 if sg > 0 else 2.0, [Vector3(sg * 0.17, 1.02, 0.60), Vector3(sg * 0.19, 0.76, 0.58), Vector3(sg * 0.18, 0.50, 0.58), Vector3(sg * 0.175, 0.26, 0.62), Vector3(sg * 0.175, 0.07, 0.62), Vector3(sg * 0.175, 0.045, 0.72)],
				[Vector2(0.12, 0.17), Vector2(0.10, 0.12), Vector2(0.075, 0.080), Vector2(0.055, 0.055), Vector2(0.055, 0.052), Vector2(0.065, 0.045)].map(func(q): return q * fat), 12, 4)
			flesh(k, 3.0 if sg > 0 else 4.0, [Vector3(sg * 0.15, 1.05, -0.62), Vector3(sg * 0.20, 0.78, -0.56), Vector3(sg * 0.185, 0.52, -0.66), Vector3(sg * 0.175, 0.33, -0.84), Vector3(sg * 0.175, 0.08, -0.76), Vector3(sg * 0.175, 0.045, -0.66)],
				[Vector2(0.14, 0.22), Vector2(0.12, 0.17), Vector2(0.075, 0.095), Vector2(0.050, 0.055), Vector2(0.050, 0.050), Vector2(0.065, 0.045)].map(func(q): return q * fat), 12, 4)
		_bit(k, 8, 0.0, func():
			k.paint(Color("15151a"), 0.25).ball(head[6] + Vector3(0, 0.035 * big, 0.045 * big), Vector3(0.042, 0.032, 0.032) * big, 10, 7))
		k.color = back.darkened(0.08)
		flesh(k, 6, [Vector3(0, 1.20, -0.95), Vector3(0, 1.16, -1.22), Vector3(0, 1.00, -1.50), Vector3(0, 0.82, -1.74)], [Vector2(0.07, 0.07), Vector2(0.115, 0.115), Vector2(0.12, 0.12), Vector2(0.03, 0.03)], 12, 5)
		for i in k.v.size():  # panza, pecho y hocico claros; lomo oscuro
			if k.uv[i].x < 7.5 and k.c[i].a == 0.0:
				var n := k.n[i]
				var p := k.v[i]
				var part := k.uv[i].x
				if part < 0.5 or part == 5.0:
					var low := smoothstep(0.35, -0.45, n.y + (0.25 if part < 0.5 else 0.0))
					if part == 5.0:
						low = maxf(low, smoothstep(0.62, 0.95, k.uv[i].y) * smoothstep(0.75, 0.2, n.y))
					k.c[i] = Color(back.darkened(0.22 * smoothstep(0.5, 1.0, n.y)).lerp(belly, low), 0.0)
				elif part == 6.0:
					k.c[i] = Color(back.lerp(back.darkened(0.45), smoothstep(-1.45, -1.72, p.z)), 0.0)
		return k.commit(null))

## Montura: manta con guarda y pretal, del color de cada persona.
static func saddle(c: Color) -> Mesh:
	return _once("saddle%s" % c.to_html(), func():
		var k := MeshKit.new()
		var rs := []
		k.paint(c.lerp(Color("5a4a48"), 0.25), 0.88)
		for i in 9:
			var z := lerpf(-0.46, 0.36, i / 8.0)
			var ring := PackedVector3Array()
			for j in 15:
				var a := lerpf(-0.55, PI + 0.55, j / 14.0)
				ring.append(Vector3(cos(a) * 0.37, 1.12 + sin(a) * 0.385 + 0.03 * absf(z), z))
			rs.append(ring)
		k.rings(rs, false)
		for z in [-0.46, 0.36]:
			k.paint(Color("f0c874"), 0.45, 0.5).tube(RaceProps.arc(Vector3(0, 1.12 + 0.03 * absf(z), z), Vector3.RIGHT, Vector3.UP, 0.385, -0.55, PI + 0.55, 18), 0.022, 6)
		k.paint(Color("5b3a28"), 0.8).tube(RaceProps.arc(Vector3(0, 1.12, -0.05), Vector3.RIGHT, Vector3.UP, 0.395, 0, TAU, 26), 0.022, 6)
		k.ball(Vector3(0, 1.53, -0.06), Vector3(0.22, 0.05, 0.30), 14, 8)
		var m := prop(0.0)
		var mesh := k.commit(m)
		return mesh)

# ---------------------------------------------------------------- el coloso

## Bestia lanuda enorme: joroba, flecos hasta el piso, cabeza baja y cuernos anchos que se
## abren como un balcón. Escalada por HIP.
static func colossus() -> Mesh:
	return _once("colossus", func():
		var k := MeshKit.new()
		k.xf = Transform3D(Basis().scaled(Vector3.ONE * HIP), Vector3.ZERO)
		var wool := Color("a37c60")
		var pale := Color("e6cba6")
		k.color = wool
		flesh(k, 0, [Vector3(0, 1.22, -1.22), Vector3(0, 1.22, -0.80), Vector3(0, 1.30, -0.20), Vector3(0, 1.46, 0.36), Vector3(0, 1.36, 0.82)],
			[Vector2(0.34, 0.34), Vector2(0.60, 0.62), Vector2(0.66, 0.70), Vector2(0.76, 0.86), Vector2(0.52, 0.60)], 34, 8)
		k.color = wool.darkened(0.08)
		flesh(k, 5, [Vector3(0, 1.38, 0.62), Vector3(0, 1.36, 1.02), Vector3(0, 1.30, 1.34), Vector3(0, 1.12, 1.62), Vector3(0, 0.92, 1.78)], [Vector2(0.50, 0.56), Vector2(0.44, 0.48), Vector2(0.36, 0.36), Vector2(0.25, 0.24), Vector2(0.17, 0.14)], 26, 7)
		for sg in [-1.0, 1.0]:
			k.color = wool.darkened(0.22)
			flesh(k, 1.0 if sg > 0 else 2.0, [Vector3(sg * 0.42, 1.10, 0.60), Vector3(sg * 0.46, 0.78, 0.60), Vector3(sg * 0.45, 0.50, 0.61), Vector3(sg * 0.45, 0.24, 0.62), Vector3(sg * 0.45, 0.07, 0.64)], [Vector2(0.28, 0.32), Vector2(0.25, 0.27), Vector2(0.21, 0.22), Vector2(0.20, 0.20), Vector2(0.24, 0.24)], 18, 5)
			flesh(k, 3.0 if sg > 0 else 4.0, [Vector3(sg * 0.38, 1.05, -0.72), Vector3(sg * 0.42, 0.76, -0.70), Vector3(sg * 0.41, 0.50, -0.70), Vector3(sg * 0.41, 0.24, -0.70), Vector3(sg * 0.41, 0.07, -0.68)], [Vector2(0.28, 0.34), Vector2(0.24, 0.28), Vector2(0.20, 0.21), Vector2(0.19, 0.19), Vector2(0.23, 0.23)], 18, 5)
			k.color = wool.lightened(0.05)
			var e := Vector3(sg * 0.40, 1.34, 1.20)
			flesh(k, 7, [e, e + Vector3(sg * 0.22, -0.05, -0.03), e + Vector3(sg * 0.40, -0.17, -0.04)], [Vector2(0.10, 0.06), Vector2(0.09, 0.05), Vector2(0.02, 0.02)], 10, 3)
			_bit(k, 8, 1.0, func():
				k.paint(Color("20181a"), 0.3).ball(Vector3(sg * 0.275, 1.27, 1.52), Vector3(0.060, 0.066, 0.052), 14, 9)
				k.paint(Color("bfe8ff"), 0.1, 0.0, 0.8).ball(Vector3(sg * 0.292, 1.272, 1.545), Vector3(0.040, 0.046, 0.034), 14, 9)
				k.paint(Color("0a0a10"), 0.05).ball(Vector3(sg * 0.306, 1.272, 1.568), Vector3(0.018, 0.026, 0.014), 10, 7)
				# cuernos: nacen de una placa en la frente y se abren hacia los costados
				var horn := [Vector3(sg * 0.10, 1.58, 1.30), Vector3(sg * 0.42, 1.66, 1.26), Vector3(sg * 0.78, 1.50, 1.24), Vector3(sg * 0.98, 1.20, 1.36), Vector3(sg * 0.96, 0.98, 1.62), Vector3(sg * 0.84, 1.02, 1.84)]
				k.paint(Color("d9c9ae"), 0.55).smooth_tube(horn, [0.17, 0.16, 0.135, 0.105, 0.065, 0.004], 14, 5)
				for q in 4:
					k.paint(Color("8d7860"), 0.7).tube(RaceProps.arc((horn[0] as Vector3).lerp(horn[1], 0.25 + q * 0.3), Vector3.UP, Vector3.BACK, 0.168 - 0.004 * q, 0, TAU, 16), 0.012, 5))
		_bit(k, 8, 1.0, func():
			k.paint(Color("2a2024"), 0.35).ball(Vector3(0, 0.96, 1.90), Vector3(0.13, 0.09, 0.07), 14, 9))
		k.color = pale
		flesh(k, 5, [Vector3(0, 0.98, 1.40), Vector3(0, 0.72, 1.44), Vector3(0, 0.46, 1.50)], [Vector2(0.20, 0.16), Vector2(0.15, 0.12), Vector2(0.03, 0.03)], 14, 4)
		k.color = wool.darkened(0.1)
		flesh(k, 6, [Vector3(0, 1.30, -1.40), Vector3(0, 1.05, -1.62), Vector3(0, 0.75, -1.66)], [Vector2(0.09, 0.09), Vector2(0.11, 0.11), Vector2(0.03, 0.03)], 10, 4)
		for i in k.v.size():
			if k.uv[i].x < 0.5:
				var n := k.n[i]
				k.c[i] = Color(wool.lerp(pale, 0.65 * smoothstep(0.55, 1.0, n.y) * smoothstep(-0.2 * HIP, 0.4 * HIP, k.v[i].z)).darkened(0.25 * smoothstep(0.1, -0.8, n.y)), 0.0)
		k.xf = Transform3D.IDENTITY
		return k.commit(null))

## Lana larga que cuelga de los flancos: flecos sueltos que mueve el viento.
static func fringe() -> Mesh:
	return _once("fringe", func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 4
		for sg in [-1.0, 1.0]:
			for i in 74:
				var t := i / 73.0
				var z := lerpf(-1.10, 0.82, t)
				var wide := 0.60 + 0.12 * sin(PI * t)
				var top := Vector3(sg * wide, 0.98 + r.randf_range(-0.12, 0.2), z + r.randf_range(-0.03, 0.03))
				var long := r.randf_range(0.42, 0.66)
				k.color = Color("5f4537").lerp(Color("a88968"), r.randf() * 0.6)
				var tip := top + Vector3(sg * r.randf_range(-0.10, 0.06), -long, r.randf_range(-0.08, 0.08))
				k.rough = 0.95
				k.tube([top * HIP, (top.lerp(tip, 0.5) + Vector3(sg * 0.035, 0, 0)) * HIP, tip * HIP], [0.055 * HIP, 0.05 * HIP, 0.004], 5)
		return k.commit(prop(0.55)))

## Armadura de hielo por piezas: 0 máscara y colmillos (va con la cabeza) · 1 hombros · 2 lomo.
static func armor(i: int) -> Mesh:
	return _once("armor%d" % i, func():
		var k := MeshKit.new()
		k.xf = Transform3D(Basis().scaled(Vector3.ONE * HIP), Vector3(0, -1.32, -0.86) * HIP if i == 0 else Vector3.ZERO)
		var r := RandomNumberGenerator.new()
		r.seed = 20 + i
		k.paint(Color("a8dcff"))
		match i:
			0:
				for sg in [-1.0, 1.0]:
					for q in 5:
						shard(k, Vector3(sg * (0.05 + 0.055 * q), 1.60 - 0.05 * q, 1.40 + 0.02 * q), Vector3(sg * 0.25 * q, 1.0, 0.55), 0.10, 0.52 - 0.06 * q, 6, q)
					for q in 4:
						shard(k, Vector3(sg * 0.26, 1.18 - 0.09 * q, 1.52 + 0.08 * q), Vector3(sg * 1.0, 0.25, 0.7), 0.085, 0.26, 6, q)
					shard(k, Vector3(sg * 0.17, 0.98, 1.72), Vector3(sg * 0.35, -0.45, 1.0), 0.10, 0.80, 7, 1.0)
				for q in 5:
					shard(k, Vector3(0, 1.52 - 0.13 * q, 1.52 + 0.085 * q), Vector3(0, 0.55, 1.0), 0.13, 0.26, 6, q)
			1:
				for sg in [-1.0, 1.0]:
					for q in 13:
						var a := lerpf(-0.35, 1.25, (q % 5) / 4.0)
						var z := 0.62 - 0.26 * (q / 5) + r.randf_range(-0.04, 0.04)
						var d := Vector3(sg * cos(a), sin(a), 0.12)
						shard(k, Vector3(0, 1.42, z) + d * Vector3(0.70, 0.78, 1), d + Vector3(0, 0.35, 0.1), r.randf_range(0.13, 0.20), r.randf_range(0.28, 0.60), 6, q)
				for q in 6:  # el pecho, cerrado sobre el corazón
					var a := TAU * q / 6.0
					shard(k, Vector3(cos(a) * 0.24, 1.02 + sin(a) * 0.24, 1.12), Vector3(cos(a) * 0.5, sin(a) * 0.5, 1.0), 0.15, 0.36, 6, q)
			2:
				for q in 24:
					var z := lerpf(0.30, -1.10, q / 23.0)
					var a := PI * 0.5 + (q % 4 - 1.5) * 0.42
					var d := Vector3(cos(a), sin(a), -0.15)
					shard(k, Vector3(0, 1.36 + 0.1 * (z + 0.4), z) + d * Vector3(0.62, 0.70, 1), d, r.randf_range(0.12, 0.20), r.randf_range(0.35, 0.95) * (1.0 - 0.3 * absf(z + 0.2)), 6, q)
		k.xf = Transform3D.IDENTITY
		return k.commit(ice(0.05, 2.4, false)))

## El cristal que late en el pecho.
static func core() -> Mesh:
	return _once("core", func():
		var k := MeshKit.new()
		k.paint(Color("ff7ad8"), 0.15, 0.0, 0.8)
		for i in 9:
			var a := TAU * i / 8.0
			var d := Vector3(0, 0, 1) if i == 8 else Vector3(cos(a), sin(a), 0.55)
			shard(k, d * 0.12, d, 0.26, 0.85 if i == 8 else 0.62, 6, i)
		return k.commit(prop(0.0)))
