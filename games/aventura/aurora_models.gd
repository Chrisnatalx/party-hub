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
const HIP := 5.2  # alto de cadera del coloso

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

## Como `prop`, pero nunca se vuelve trama: sin su marco, la campana de adelante parecía flotar.
static func post() -> ShaderMaterial:
	return _once("m_post", func(): return shader("prop", {"snow": 0.6, "yields": 0.0, "g_c": CineKit.tex("bark_c"), "g_n": CineKit.tex("bark_n")}))

static func flame() -> ShaderMaterial:
	return _once("m_flame", func(): return shader("flame"))

## Todos los que se despiertan con la magia.
static func waking() -> Array:
	return [snow(), needles(), solid("bark", 0.55, Color(0.62, 0.60, 0.62), 1.0), solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55)), solid("rocks_b", 0.85, Color(1.1, 1.2, 1.35)), solid("log", 0.6, Color(0.72, 0.68, 0.66)),
		ice(), ice(0.1, 2.3), ice(0.0, 3.4), ice(0.0, 2.2), ice(0.05, 2.4, false), ice(0.30, 1.7, false, Color(0.16, 0.50, 0.78)), post(), ice(0.0, 2.4, false, Color(0.42, 0.16, 0.80)), prop(), prop(0.0)]

static func pelt(level: int, hip: float, long_: float) -> ShaderMaterial:
	return _once("m_pelt%d_%s" % [level, hip], func():
		var first := shader("beast", {"hip": hip, "giant": 0.0 if hip < 2.0 else 1.0})
		var last := first
		var layers: int = [5, 9, 14, 20][level]
		for i in layers:
			var f := shader("beastfur", {"hip": hip, "shell": (i + 1.0) / layers, "long_": long_, "fine": 90.0 if hip < 2.0 else 120.0, "giant": 0.0 if hip < 2.0 else 1.0})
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

## Estalagmita de la cueva: agua que se heló gota a gota, en capas, con luz adentro. Termina en
## punta y a la vista: de piso a techo, y con la cámara alta, parecía el tronco de un árbol.
static func stalagmite(v: int) -> Mesh:
	return _once("stalagmite%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 90 + v
		var tone: Color = [Color("a8e4ff"), Color("8fd0ff"), Color("b9c4ff"), Color("9af0ee")][v % 4]
		for q in 5:
			var a := q * 2.4 + v
			var out := 0.0 if q == 0 else r.randf_range(0.75, 1.15)
			var tall := r.randf_range(4.8, 5.8) if q == 0 else r.randf_range(1.0, 2.7)
			var fat := 1.12 if q == 0 else r.randf_range(0.34, 0.52)
			var lean := Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3))
			var rs := []
			var many := 26 if q == 0 else 14
			var sides := 22 if q == 0 else 12
			for i in many + 1:
				var t := i / float(many)
				var ring := PackedVector3Array()
				var step := 1.0 + (0.13 if q == 0 else 0.10) * absf(sin(t * 15.0 + v + q))  # labios de cada capa
				var wide := fat * (0.10 + 0.90 * pow(1.0 - t, 0.85)) * step if t < 0.98 else 0.02
				for j in sides:
					var b := TAU * j / sides
					var f := 1.0 + 0.10 * sin(b * 5.0 + v + q) * (1.0 - t) + 0.05 * sin(b * 9.0 - t * 4.0)
					ring.append(Vector3(cos(a) * out, -0.3, sin(a) * out) + lean * t * t + Vector3(cos(b) * wide * f, t * tall, sin(b) * wide * f))
				rs.append(ring)
			k.paint(tone, 0.2, 0.0, 0.05 if q == 0 else 0.02)
			k.rings(rs)
		return k.commit(ice(0.0, 3.4)))

## Cortina de carámbanos que cruza la cueva entre sala y sala: tubos de órgano que bajan del
## techo y dejan un arco en el medio. Cierra el cuadro y deja pasar la luz de atrás.
static func curtain(v: int) -> Mesh:
	return _once("curtain%d" % v, func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 130 + v
		for row in 2:
			var z := -23.5 + row * 0.4
			while z < 23.5:
				var side := absf(z)
				var low := lerpf(6.6, 4.3, smoothstep(0.0, 8.0, side)) * smoothstep(14.0, 8.5, side) - 0.5 * smoothstep(12.0, 14.0, side)
				if low > 0.3:
					low += r.randf_range(-1.3, 2.6) + 0.9 * sin(z * 0.9 + v) * smoothstep(1.0, 6.0, side)
				var fat := lerpf(0.26, 1.05, pow(r.randf(), 1.6))
				var x := side * side * -0.012 + 0.9 * sin(z * 0.6 + v) + row * 0.9 + r.randf_range(-0.55, 0.55)
				var tip := low > 0.3
				k.paint([Color("a8e4ff"), Color("86ccff"), Color("c3ecff")][r.randi() % 3], 0.15, 0.0, 0.03 if row == 1 else 0.0)
				var prof := []
				for i in 7:
					var t := i / 6.0
					prof.append(Vector2(fat * (1.05 - 0.25 * t) * (1.0 + 0.10 * sin(t * 14.0 + z)) if not tip or t < 0.7 else fat * 0.85 * pow((1.0 - t) / 0.3, 0.8), lerpf(13.0, low, t)))
				k.xf = Transform3D(Basis.IDENTITY, Vector3(x + 1.5 * sin(z * 0.27 + v * 2.0), 0, z))
				var from := k.v.size()
				k.lathe(prof, 9)
				var own := r.randf_range(0.45, 1.15)
				for i in range(from, k.v.size()):  # oscura arriba, encendida en las puntas
					var up := k.v[i].y
					var dim := own * lerpf(1.0, 0.22, smoothstep(5.0, 11.5, up))
					k.c[i] = Color(k.c[i].r * dim, k.c[i].g * dim, k.c[i].b, 0.22 * smoothstep(low + 1.9, low, up) if tip else 0.05)
				z += fat * 1.25
		k.xf = Transform3D.IDENTITY
		return k.commit(ice(0.0, 2.2)))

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
			# cantos encendidos: el bloque se recorta contra el piso de hielo
			k.paint(c, 0.3, 0.0, 0.45).tube([Vector3(-1.22, 2.56, 1.26), Vector3(1.22, 2.56, 1.26)], 0.035, 5)
			k.tube([Vector3(1.26, 0.1, 1.26), Vector3(1.26, 2.5, 1.26)], 0.03, 5)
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
		k.paint(c.darkened(0.2), 0.5, 0.0, 0.16).box(Vector3(0, 0.02, 0), Vector3(2.8, 0.03, 2.8))
		for q in 2:  # cuadrados uno adentro del otro: "acá va algo"
			var h := 1.0 - q * 0.45
			for sg in [-1.0, 1.0]:
				k.paint(c, 0.4, 0.0, 0.7).box(Vector3(sg * h, 0.05, 0), Vector3(0.07, 0.03, h * 2.0 + 0.07))
				k.box(Vector3(0, 0.05, sg * h), Vector3(h * 2.0 + 0.07, 0.03, 0.07))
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
		return k.commit(post()))

## Campana tallada en hielo; cuelga del origen hacia abajo.
static func bell() -> Mesh:
	return _once("bell", func():
		var k := MeshKit.new()
		k.paint(Color("c4ecff"), 0.1)
		k.lathe([Vector2(0.0, 0.0), Vector2(0.20, -0.05), Vector2(0.34, -0.22), Vector2(0.42, -0.60), Vector2(0.52, -0.98), Vector2(0.76, -1.28), Vector2(0.80, -1.36), Vector2(0.72, -1.38), Vector2(0.50, -1.10), Vector2(0.36, -0.6), Vector2(0.0, -0.2)], 28)
		for i in 7:
			var a := TAU * i / 7.0
			shard(k, Vector3(cos(a) * 0.47, -0.92, sin(a) * 0.47), Vector3(cos(a), 0.9, sin(a)), 0.07, 0.24, 5)
		for q in [[0.82, -1.355, 0.055], [0.545, -0.98, 0.028], [0.36, -0.24, 0.035]]:  # aros que dibujan la forma
			k.paint(Color("ffe0a0"), 0.3, 0.0, 0.34).tube(RaceProps.arc(Vector3(0, q[1], 0), Vector3.RIGHT, Vector3.BACK, q[0], 0, TAU, 30), q[2], 6)
		return k.commit(ice(0.0, 2.4, false, Color(0.12, 0.55, 0.70))))

static func clapper() -> Mesh:
	return _once("clapper", func():
		var k := MeshKit.new()
		k.paint(Color("e8f6ff"), 0.2, 0.0, 0.3).tube([Vector3(0, -0.3, 0), Vector3(0, -1.35, 0)], 0.03, 6)
		k.ball(Vector3(0, -1.42, 0), Vector3.ONE * 0.17, 12, 8)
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
		return k.commit(ice(0.30, 1.7, false, Color(0.16, 0.50, 0.78))))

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
				k.paint(Color("1a1a20"), 0.2).ball(top + Vector3(sg * 0.138 * big, 0.018, 0.115 * big), Vector3(0.050, 0.040, 0.052) * big, 10, 7)
				k.paint(Color("d99a3a"), 0.12, 0.0, 0.05).ball(top + Vector3(sg * 0.152 * big, 0.018, 0.130 * big), Vector3(0.036, 0.029, 0.038) * big, 10, 7)
				k.paint(Color("08080c"), 0.08).ball(top + Vector3(sg * 0.170 * big, 0.019, 0.148 * big), Vector3(0.020, 0.021, 0.022) * big, 8, 5))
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
## Copia el contorno del lomo (alto del centro, ancho, alto) a la altura `z`, con lugar para el pelo.
static func _back(z: float) -> Vector3:
	var a := Vector3(1.14, 0.27, 0.32).lerp(Vector3(1.12, 0.245, 0.29), smoothstep(-0.66, -0.15, z))
	return a.lerp(Vector3(1.10, 0.30, 0.39), smoothstep(-0.15, 0.42, z)) + Vector3(0, 0.030, 0.030)

static func saddle(c: Color) -> Mesh:
	return _once("saddle%s" % c.to_html(), func():
		var k := MeshKit.new()
		var hoop := func(z: float, a0: float, a1: float, many: int, more: float) -> Array:
			var q := _back(z)
			return range(many + 1).map(func(j):
				var a := lerpf(a0, a1, j / float(many))
				return Vector3(cos(a) * (q.y + more), q.x + sin(a) * (q.z + more), z))
		var rs := []
		k.paint(c.lerp(Color("5a4a48"), 0.25), 0.88)
		for i in 11:
			rs.append(PackedVector3Array(hoop.call(lerpf(-0.44, 0.24, i / 10.0), -0.35, PI + 0.35, 16, 0.0)))
		k.rings(rs, false)
		for z in [-0.44, 0.24]:
			k.paint(c.lerp(Color("ffe2a8"), 0.65), 0.6).tube(hoop.call(z, -0.37, PI + 0.37, 20, 0.004), 0.016, 6)
		for z in [-0.06, 0.32]:
			k.paint(Color("4b3226"), 0.8).tube(hoop.call(z, 0, TAU, 28, 0.004), 0.015, 6)
		k.paint(c.darkened(0.25), 0.85).ball(Vector3(0, 1.435, -0.08), Vector3(0.17, 0.045, 0.22), 14, 8)
		for i in k.uv.size():
			k.uv[i] = Vector2(0.0, CLAW)  # sin pelo, pero se mueve con el lomo
		return k.commit(null))

# ---------------------------------------------------------------- el coloso

const NECK := Vector3(0, 1.62, 0.72)  # de dónde gira la cabeza, por HIP
const JAW := Vector3(0, 1.42, 1.16)
const CHEST := Vector3(0, 0.88, 1.17)  # donde late el corazón
const CLAW := 2.0  # se suma al avance: sin pelo

## Guardián de la montaña: brazos como columnas apoyados bien abiertos, hombros enormes, lomo
## que baja hacia atrás, cara oscura en medio de una melena de escarcha y cuernos en medialuna.
## De frente se ven, separados, la cabeza, los hombros y las patas. Escalado por HIP.
static func colossus() -> Mesh:
	return _once("colossus", func():
		var k := MeshKit.new()
		k.xf = Transform3D(Basis().scaled(Vector3.ONE * HIP), Vector3.ZERO)
		var wool := Color("5d6b85")
		var pale := Color("dbe6f4")
		var dark := Color("20283a")
		k.color = wool
		flesh(k, 0, [Vector3(0, 1.02, -1.15), Vector3(0, 1.12, -0.80), Vector3(0, 1.26, -0.25), Vector3(0, 1.36, 0.30), Vector3(0, 1.22, 0.78)],
			[Vector2(0.26, 0.28), Vector2(0.44, 0.44), Vector2(0.50, 0.52), Vector2(0.64, 0.64), Vector2(0.46, 0.50)], 30, 6)
		flesh(k, 0, [Vector3(0, 1.55, -0.55), Vector3(0, 1.82, -0.05), Vector3(0, 1.90, 0.32), Vector3(0, 1.70, 0.66)], [Vector2(0.20, 0.16), Vector2(0.42, 0.26), Vector2(0.50, 0.28), Vector2(0.36, 0.24)], 20, 5)
		for sg in [-1.0, 1.0]:
			var fore := 1.0 if sg > 0 else 2.0
			var hind := 3.0 if sg > 0 else 4.0
			k.color = wool.lightened(0.05)
			flesh(k, 0, [Vector3(sg * 0.42, 1.66, 0.30), Vector3(sg * 0.80, 1.70, 0.34), Vector3(sg * 1.10, 1.50, 0.38)], [Vector2(0.40, 0.40), Vector2(0.44, 0.44), Vector2(0.34, 0.34)], 20, 5)
			k.color = wool
			flesh(k, fore, [Vector3(sg * 0.98, 1.62, 0.36), Vector3(sg * 1.16, 1.22, 0.34), Vector3(sg * 1.17, 0.84, 0.44), Vector3(sg * 1.10, 0.46, 0.58), Vector3(sg * 1.08, 0.16, 0.66)],
				[Vector2(0.36, 0.40), Vector2(0.32, 0.36), Vector2(0.26, 0.29), Vector2(0.29, 0.31), Vector2(0.33, 0.33)], 20, 5)
			flesh(k, hind, [Vector3(sg * 0.36, 1.05, -0.82), Vector3(sg * 0.58, 0.80, -0.70), Vector3(sg * 0.60, 0.48, -0.84), Vector3(sg * 0.58, 0.14, -0.78)],
				[Vector2(0.30, 0.38), Vector2(0.27, 0.33), Vector2(0.20, 0.22), Vector2(0.25, 0.26)], 16, 5)
			for q in 4:  # dedos de hueso y garras de hielo
				var x: float = sg * 1.08 + (q - 1.5) * 0.165
				k.blink = Vector2(fore, CLAW + 1.0)
				k.paint(dark.lightened(0.10), 0.6).ball(Vector3(x, 0.10, 0.93 - 0.03 * absf(q - 1.5)), Vector3(0.095, 0.10, 0.15), 10, 7)
				k.paint(Color("d8f2ff"), 0.15, 0.0, 0.10).smooth_tube([Vector3(x, 0.13, 1.02), Vector3(x, 0.12, 1.16), Vector3(x, 0.0, 1.27)], [0.055, 0.042, 0.002], 7, 3)
				if q < 3:
					k.blink = Vector2(hind, CLAW + 1.0)
					k.paint(Color("d8f2ff"), 0.15, 0.0, 0.10).smooth_tube([Vector3(sg * 0.58 + (q - 1) * 0.15, 0.12, -0.56), Vector3(sg * 0.58 + (q - 1) * 0.15, 0.0, -0.40)], [0.05, 0.004], 6, 3)
				k.blink = Vector2.ZERO
		# cuello y melena: la corona clara recorta la cara
		k.color = pale
		flesh(k, 5, [Vector3(0, 1.58, 0.55), Vector3(0, 1.62, 0.86), Vector3(0, 1.62, 1.06)], [Vector2(0.54, 0.54), Vector2(0.56, 0.58), Vector2(0.44, 0.46)], 26, 5)
		var skull := k.v.size()
		k.color = dark
		flesh(k, 5, [Vector3(0, 1.66, 1.00), Vector3(0, 1.68, 1.22), Vector3(0, 1.58, 1.42), Vector3(0, 1.48, 1.60), Vector3(0, 1.46, 1.70)], [Vector2(0.37, 0.34), Vector2(0.37, 0.29), Vector2(0.27, 0.20), Vector2(0.225, 0.135), Vector2(0.185, 0.10)], 24, 5)
		for i in range(skull, k.v.size()):  # la cara no se atrasa: va toda con la cabeza, y casi sin pelo
			k.uv[i].y = maxf(0.86, k.uv[i].y)
		k.color = dark.lightened(0.05)
		var jaw := k.v.size()
		flesh(k, 9, [Vector3(0, 1.41, 1.12), Vector3(0, 1.36, 1.34), Vector3(0, 1.345, 1.54), Vector3(0, 1.365, 1.62)], [Vector2(0.24, 0.10), Vector2(0.19, 0.085), Vector2(0.135, 0.07), Vector2(0.085, 0.05)], 18, 4)
		for i in range(jaw, k.v.size()):
			k.uv[i].y = 0.9
		k.color = pale  # barba que cuelga de la quijada
		flesh(k, 9, [Vector3(0, 1.30, 1.30), Vector3(0, 1.08, 1.40), Vector3(0, 0.90, 1.44)], [Vector2(0.17, 0.12), Vector2(0.12, 0.08), Vector2(0.02, 0.02)], 14, 4)
		_bit(k, 8, 1.0, func():  # adentro de la boca: luz fría, se ve cuando toma aire
			k.paint(Color("7fe4ff"), 0.4, 0.0, 0.9).ball(Vector3(0, 1.41, 1.42), Vector3(0.17, 0.05, 0.20), 14, 8))
		for sg in [-1.0, 1.0]:
			_bit(k, 8, 1.0, func():
				# ceja de hueso, ojo hundido y brillante
				k.paint(dark.lightened(0.16), 0.55).smooth_tube([Vector3(sg * 0.04, 1.700, 1.60), Vector3(sg * 0.17, 1.800, 1.52), Vector3(sg * 0.35, 1.860, 1.30)], [0.05, 0.085, 0.05], 9, 4)
				k.paint(Color("0a0e16"), 0.4).ball(Vector3(sg * 0.190, 1.690, 1.480), Vector3(0.105, 0.080, 0.050), 14, 9)
				k.paint(Color("8fe9ff"), 0.1, 0.0, 1.0).ball(Vector3(sg * 0.190, 1.685, 1.515), Vector3(0.076, 0.048, 0.032), 14, 9)
				k.paint(Color("f4feff"), 0.1, 0.0, 1.0).ball(Vector3(sg * 0.182, 1.685, 1.542), Vector3(0.022, 0.034, 0.010), 10, 7)
				k.paint(Color("0a0e16"), 0.5).ball(Vector3(sg * 0.075, 1.515, 1.765), Vector3(0.036, 0.028, 0.03), 8, 6)
				# cuernos en medialuna: salen de la sien, se abren y suben por encima de los hombros
				var horn := [Vector3(sg * 0.22, 1.86, 1.06), Vector3(sg * 0.54, 1.98, 1.00), Vector3(sg * 0.90, 2.12, 1.02), Vector3(sg * 1.12, 2.42, 1.10), Vector3(sg * 1.08, 2.76, 1.20), Vector3(sg * 0.90, 3.00, 1.28)]
				k.paint(Color("c9bfae"), 0.5).smooth_tube(horn, [0.17, 0.165, 0.145, 0.11, 0.065, 0.004], 14, 5)
				for q in 7:  # anillos
					var t := 0.25 + q * 0.38
					var i := int(t)
					var at: Vector3 = (horn[i] as Vector3).lerp(horn[i + 1], t - i)
					var along: Vector3 = ((horn[i + 1] as Vector3) - horn[i]).normalized()
					var side := along.cross(Vector3.BACK).normalized()
					k.paint(Color("6f675e"), 0.7).tube(RaceProps.arc(at, side, along.cross(side), 0.172 - 0.011 * q, 0, TAU, 16), 0.013, 5))
			k.color = wool.lightened(0.1)
			var e := Vector3(sg * 0.40, 1.68, 1.02)
			flesh(k, 7, [e, e + Vector3(sg * 0.22, -0.04, -0.04), e + Vector3(sg * 0.40, -0.16, -0.06)], [Vector2(0.09, 0.06), Vector2(0.10, 0.05), Vector2(0.02, 0.02)], 10, 3)
		for i in k.v.size():
			var part := k.uv[i].x
			if k.uv[i].y > 1.5:
				continue
			if part < 0.5:  # lomo escarchado, panza en sombra
				var n := k.n[i]
				k.c[i] = Color(k.c[i].lerp(pale, 0.80 * smoothstep(0.25, 0.95, n.y)).lerp(dark, 0.75 * smoothstep(0.0, -0.75, n.y)), 0.0)
			elif part < 4.5:  # patas: se oscurecen hacia abajo, con el puño claro
				k.c[i] = Color(k.c[i].lerp(dark, 0.6 * smoothstep(0.45, 1.0, k.uv[i].y)).lerp(pale, 0.35 * smoothstep(0.35, 0.0, k.uv[i].y)), 0.0)
		k.xf = Transform3D.IDENTITY
		return k.commit(null))

## Abanico en el piso que avisa por dónde va el soplido. Radio 1, hacia +X. `line` = sólo el borde.
static func fan(half: float, line: bool) -> Mesh:
	return _once("fan%s%s" % [half, line], func():
		var k := MeshKit.new()
		var many := 24
		if line:
			for sg in [-1.0, 1.0]:
				var d := Vector3(cos(half), 0, sg * sin(half))
				var side := Vector3(-d.z, 0, d.x) * 0.006
				k.color = Color(0.45, 0.85, 1.0, 1.0)
				k.quad(d * 0.2 - side, d * 0.2 + side, d + side, d - side, Vector3.UP)
		else:
			k.color = Color(0.35, 0.75, 1.0, 1.0)
			for i in many:
				var a := lerpf(-half, half, i / float(many))
				var b := lerpf(-half, half, (i + 1.0) / many)
				var p := Vector3(cos(a), 0, sin(a))
				var q := Vector3(cos(b), 0, sin(b))
				k.quad(p * 0.2, q * 0.2, q, p, Vector3.UP)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		m.albedo_color = Color(0.45, 0.90, 1.0, 0.85) if line else Color(0.20, 0.55, 0.95, 0.30)
		return k.commit(m))

## Placa de hielo tallada: contorno irregular, borde en bisel y una cresta que atrapa la luz.
static func slab(k: MeshKit, out: Vector3, up: Vector3, wide: float, tall: float, thick: float, r: RandomNumberGenerator, point := 0.35) -> void:
	var z := out.normalized()
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	var many := 10
	var rim := []
	var top := []
	for i in many:
		var a := TAU * (i + r.randf_range(-0.22, 0.22)) / many
		var p := Vector2(cos(a), sin(a))
		p.x *= 1.0 - point * maxf(0.0, p.y)  # más angosta hacia la punta
		p *= r.randf_range(0.88, 1.08)
		var flat := x * p.x * wide * 0.5 + y * p.y * tall * 0.5
		rim.append(flat - z * thick * (0.30 + 0.9 * p.length_squared() * 0.35))  # abraza el cuerpo
		top.append(flat * 0.74 + z * thick * r.randf_range(0.35, 0.60))
	var peak := y * tall * r.randf_range(-0.05, 0.12) + x * wide * r.randf_range(-0.08, 0.08) + z * thick
	var face := func(a: Vector3, b: Vector3, c: Vector3, away: Vector3) -> void:
		var n := (b - a).cross(c - a).normalized()
		if n.dot(away) < 0.0:
			n = -n
		var o := k.vert(a, n)
		k.vert(b, n)
		k.vert(c, n)
		k.tri(o, o + 1, o + 2)
	for i in many:
		var j := (i + 1) % many
		face.call(top[i], top[j], peak, z)
		face.call(rim[i], rim[j], top[j], (rim[i] + rim[j]) + z * 0.2)
		face.call(rim[i], top[j], top[i], (rim[i] + rim[j]) + z * 0.2)
		face.call(rim[i], rim[j], -z * thick * 0.5, -z)

## Armadura: cada placa va suelta para poder caerse. Por pieza: 0 máscara (va con la cabeza) ·
## 1 hombros y pecho · 2 lomo. Cada placa = [lugar, hacia afuera, hacia arriba, ancho, alto, grosor, punta].
static func plates(i: int) -> Array:
	var out := []
	match i:
		0:
			out.append([Vector3(0, 2.06, 1.30), Vector3(0, 0.45, 1), Vector3.UP, 0.62, 0.74, 0.18, 0.75])  # frente
			for sg in [-1.0, 1.0]:
				out.append([Vector3(sg * 0.42, 1.46, 1.30), Vector3(sg * 1.0, -0.05, 0.75), Vector3(sg * -0.35, 1, 0.2), 0.36, 0.56, 0.13, -0.5])
				out.append([Vector3(sg * 0.98, 2.24, 1.16), Vector3(sg * 0.35, 0.1, 1), Vector3(sg * 0.6, 1, 0), 0.34, 0.86, 0.15, 0.8])
		1:
			for sg in [-1.0, 1.0]:
				out.append([Vector3(sg * 0.86, 2.02, 0.36), Vector3(sg * 0.45, 1, 0.45), Vector3(sg * 0.9, 0.9, -0.6), 0.92, 1.05, 0.24, 0.75])
				out.append([Vector3(sg * 1.22, 1.72, 0.52), Vector3(sg * 0.9, 0.45, 0.75), Vector3(sg * 0.55, 1, -0.1), 0.82, 0.92, 0.22, 0.6])
				out.append([Vector3(sg * 1.32, 1.28, 0.58), Vector3(sg * 0.8, 0.0, 0.9), Vector3(sg * 0.15, 1, 0.0), 0.66, 0.78, 0.18, 0.4])
				out.append([Vector3(sg * 0.32, 0.98, 1.10), Vector3(sg * 0.40, -0.12, 1), Vector3(sg * 0.25, 1, 0.1), 0.62, 0.80, 0.20, -0.4])
		2:
			for q in 6:  # cresta: velas de hielo cada vez más bajas
				var t := q / 5.0
				var sg := -1.0 if q % 2 == 0 else 1.0
				out.append([Vector3(sg * (0.30 - 0.12 * t), 2.42 - 0.95 * t, 0.22 - 1.10 * t), Vector3(sg * 0.35, 0.25, 1), Vector3(sg * 0.42, 1, -0.45), 0.62 - 0.16 * t, 1.45 - 0.55 * t, 0.17, 0.85])
			out.append([Vector3(0, 2.62, 0.10), Vector3(0, 0.3, 1), Vector3(0, 1, -0.3), 0.56, 1.50, 0.18, 0.9])
	if i > 0:  # por afuera de la lana, si no el pelo se las traga
		for q in out:
			q[0] += (q[1] as Vector3).normalized() * 0.13
	return out

static func plate(i: int, j: int) -> Mesh:
	return _once("plate%d_%d" % [i, j], func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 200 + i * 20 + j
		var q: Array = plates(i)[j]
		k.paint(Color("cfeeff"), 0.1, 0.0, 0.05)
		slab(k, q[1], q[2], q[3] * HIP, q[4] * HIP, q[5] * HIP, r, q[6])
		for s in 3:  # astillas en el borde
			var a := r.randf() * TAU
			var x: Vector3 = (q[2] as Vector3).cross(q[1]).normalized()
			var y: Vector3 = (q[2] as Vector3).normalized()
			var d := x * cos(a) + y * sin(a)
			shard(k, d * Vector3(q[3], q[4], q[3]) * HIP * 0.30, d + (q[1] as Vector3).normalized() * 0.5, 0.09 * HIP * r.randf_range(0.6, 1.0), 0.30 * HIP * r.randf_range(0.6, 1.0), 6, a)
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
