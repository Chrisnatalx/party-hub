## Cristales de verdad para todos los capítulos: puntas talladas irregulares que nacen en racimo
## de una roca, con profundidad, vetas y luz adentro. Una sola superficie por racimo.
##
##   CrystalKit.attach(mundo)             una vez, al armar el mundo: ola de color, sol y cielo
##   CrystalKit.hero(color)               el que se toca o se gana (reacciona, flota)
##   CrystalKit.cluster(v, tonos, r, h)   racimo del paisaje, nace del piso y duerme con el resto
##   CrystalKit.gem(color, r)             piedra chica de dos puntas (para engarzar)
##   CrystalKit.pool(padre, lugar, ...)   luz de color que cae en el piso (calcomanía, no suma dibujos)
##   CrystalKit.react(nodo, cerca, carga, destello)
class_name CrystalKit
extends RefCounted

const DIR := "res://games/aventura/cristal/"
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
static var clear := true  # refracción de verdad en los que se tocan: sólo de calidad Alta para arriba

# ---------------------------------------------------------------- materiales

static func _mat(file: String, params: Dictionary) -> ShaderMaterial:
	return RaceLook._once("crystal_%s%s" % [file, params], func():
		var m := ShaderMaterial.new()
		m.shader = load(DIR + file + ".gdshader")
		m.set_shader_parameter("noise_tex", RaceLook.noise())
		m.set_shader_parameter("nrm_tex", RaceLook.normals())
		for q in params:
			m.set_shader_parameter(q, params[q])
		return m)

## Los del paisaje: duermen y despiertan con la ola de color.
static func wild() -> ShaderMaterial: return _mat("crystal", {"heart": 0.62, "warm": 0.16})
## Los que se tocan: siempre despiertos, responden a `react`.
static func alive() -> ShaderMaterial: return _mat("crystal_touch", {"wakes": 0.0, "heart": 0.75})
## Piezas chicas engarzadas en otra cosa.
static func small() -> ShaderMaterial: return _mat("crystal_touch", {"wakes": 0.0, "heart": 0.9, "focus_depth": 0.0})

## Piedra, metal y esmalte gastados para lo que se toca y no es cristal. `kind`: "valle", "mar" o "arena".
static func relic(kind: String) -> ShaderMaterial:
	var q: Array = {
		"valle": ["res://games/aventura/tex_aurora/rock", Color(0.38, 0.275, 0.192), Vector3(0.09, 0.20, 0.13), 0.40, Vector3(0.10, 0.09, 0.05)],
		"mar": [DIR + "tex/marmol", Color(0.694, 0.616, 0.475), Vector3(0.05, 0.26, 0.22), 0.30, Vector3(0.16, 0.20, 0.17)],
		"arena": [DIR + "tex/arenisca", Color(0.82, 0.631, 0.451), Vector3(0.20, 0.13, 0.07), 0.45, Vector3(0.52, 0.31, 0.16)],
	}[kind]
	var mean := (q[1] as Color).srgb_to_linear()
	return _mat("relic", {"stone_c": load(q[0] + "_c.webp"), "stone_n": load(q[0] + "_n.webp"), "metal_c": load(DIR + "tex/metal_c.webp"), "metal_n": load(DIR + "tex/metal_n.webp"),
		"stone_mean": Vector3(mean.r, mean.g, mean.b), "rust": q[2], "scale": q[3], "soil": q[4], "wakes": 0.0})

## Lo mismo pero duerme y despierta con la ola de color (bases, marcos, lo que es del paisaje).
static func relic_wild(kind: String) -> ShaderMaterial:
	return RaceLook._once("crystal_wild_" + kind, func():
		var m: ShaderMaterial = relic(kind).duplicate()
		m.set_shader_parameter("wakes", 1.0)
		return m)

## Con luz propia: faroles, corales y flores ya encendidos.
static func lamp() -> ShaderMaterial: return _mat("crystal_touch", {"wakes": 0.0, "heart": 1.5, "warm": 0.35})

## Apagado: todavía no se encendió. Deja ver las caras pero no tiene luz adentro.
static func off() -> ShaderMaterial: return _mat("crystal", {"wakes": 0.0, "heart": 0.05})

## Hielo de la montaña: el mismo cristal con nieve arriba y la luz de la aurora. `tall`: alto de la malla.
static func ice() -> ShaderMaterial: return _mat("crystal_ice", {"heart": 0.55, "retreat": Vector3(1.5, 4.0, 1.0), "sky_tone": Vector3(0.30, 0.52, 0.86), "high_tone": Vector3(0.05, 0.16, 0.42), "ground_tone": Vector3(0.10, 0.22, 0.40), "sun_tone": Vector3(0.45, 0.65, 0.95), "sun_dir": Vector3(-0.41, 0.41, -0.81)})

static func _all() -> Array: return [wild(), alive(), small(), off(), lamp()]

## Suma los materiales al mundo (ola de color, viento) y les cuenta de qué color es la luz del lugar.
static func attach(world: AdventureWorld) -> void:
	for m in _all():
		if not world._mats.has(m):
			world._mats.append(m)
		m.set_shader_parameter("ripple", Vector4(0, 0, 0, -1))
	tune(world)

## Cada cuadro (barato): el cielo que se ve en las caras es el del lugar donde se está.
static func tune(world: AdventureWorld) -> void:
	var e := world.env
	if e == null:
		return
	var fog := e.fog_light_color.srgb_to_linear()
	var far := Vector3(fog.r, fog.g, fog.b)
	var bright := clampf(world.sun.light_energy / 1.9, 0.15, 1.2)
	var s := world.sun.light_color.srgb_to_linear()
	var up: Vector3 = world.sun.basis.z
	for q in ["valle", "mar", "arena"]:
		if RaceLook._cache.has("crystal_wild_" + q) and not world._mats.has(RaceLook._cache["crystal_wild_" + q]):
			world._mats.append(RaceLook._cache["crystal_wild_" + q])
	var all := _all()
	if RaceLook._cache.has("crystal_relic_arena"):  # los espejos
		all.append(RaceLook._cache["crystal_relic_arena"])
	for m: ShaderMaterial in all:
		m.set_shader_parameter("sky_tone", far * (0.55 + 0.75 * bright) + Vector3.ONE * 0.10 * bright)
		m.set_shader_parameter("high_tone", far.lerp(Vector3(0.10, 0.22, 0.60), 0.55) * (0.45 + 0.5 * bright))
		m.set_shader_parameter("ground_tone", far * 0.22 + Vector3(0.05, 0.04, 0.035) * bright)
		m.set_shader_parameter("sun_tone", Vector3(s.r, s.g, s.b) * bright)
		m.set_shader_parameter("sun_dir", up)

static func set_quality(level: int) -> void:
	clear = level >= 2
	alive().shader = load(DIR + ("crystal_clear" if clear else "crystal_touch") + ".gdshader")

## Festejo: una ola de luz que sale de `from` y prende a su paso cada cristal del lugar.
static func ripple(from: Vector3, r: float, tone: Color) -> void:
	for m: ShaderMaterial in _all():
		m.set_shader_parameter("ripple", Vector4(from.x, from.y, from.z, r))
		m.set_shader_parameter("ripple_tone", Vector3(tone.r, tone.g, tone.b))

static func react(n: GeometryInstance3D, near: float, charge: float, flash := 0.0, phase := 0.0) -> void:
	n.set_instance_shader_parameter("react", Vector4(near, charge, flash, phase))

# ---------------------------------------------------------------- armado

class Cut extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var idx := PackedInt32Array()

	func _vert(p: Vector3, nor: Vector3, tan: Vector3, tone: Color, a: Vector2, b: Vector2, inside: Vector3, tall: float, q: Quaternion) -> void:
		v.append(p)
		n.append(nor)
		t.append_array([tan.x, tan.y, tan.z, 1.0])
		c.append(tone)
		uv.append(a)
		uv2.append(b)
		c0.append_array([inside.x, inside.y, inside.z, tall])
		c1.append_array([q.x, q.y, q.z, q.w])

	func _face(p0: int, p1: int, p2: int) -> void:
		if (v[p1] - v[p0]).cross(v[p2] - v[p0]).dot(n[p0]) > 0.0:
			idx.append_array([p0, p2, p1])
		else:
			idx.append_array([p0, p1, p2])

	## Una punta: prisma de seis caras desparejas que se afina abajo, con remate corrido.
	## `both` = termina en punta de los dos lados (las que flotan).
	func point(at: Vector3, up: Vector3, r: float, h: float, tone: Color, rng: RandomNumberGenerator, both := false) -> void:
		var y := up.normalized()
		var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized().rotated(y, rng.randf() * TAU)
		var b := Basis(x, y, x.cross(y))
		var q := b.get_rotation_quaternion()
		var tall := h / r
		var luck := rng.randf()
		var low := []
		var high := []
		for i in 6:
			var a := TAU * (i + rng.randf_range(-0.16, 0.16)) / 6.0
			var w := r * (rng.randf_range(0.80, 0.94) if i % 2 == 0 else rng.randf_range(0.96, 1.10))
			var d := Vector3(cos(a), 0, sin(a)) * w
			high.append(d * rng.randf_range(0.90, 1.0) + Vector3(0, h * (0.70 if i % 2 == 0 else 0.62) + h * rng.randf_range(-0.05, 0.07), 0))
			low.append(d * (0.97 if both else rng.randf_range(0.72, 0.86)) + Vector3(0, h * (0.27 + rng.randf_range(-0.05, 0.05)) if both else 0.0, 0))
		var tip := Vector3(r * rng.randf_range(-0.30, 0.30), h, r * rng.randf_range(-0.30, 0.30))
		var foot := Vector3(r * rng.randf_range(-0.2, 0.2), 0, r * rng.randf_range(-0.2, 0.2))
		for i in 6:
			var j := (i + 1) % 6
			_plane(at, b, q, r, tall, Color(tone.r, tone.g, tone.b, luck), low[i], low[j], high[i], high[j], 1.0)
			_plane(at, b, q, r, tall, Color(tone.r, tone.g, tone.b, luck), high[i], high[j], tip, tip, -1.0)
			if both:
				_plane(at, b, q, r, tall, Color(tone.r, tone.g, tone.b, luck), low[i], low[j], foot, foot, -1.0)

	## Una cara, con cuánto falta hasta cada filo. bend: 1 = costado, -1 = faceta de la punta.
	func _plane(at: Vector3, b: Basis, q: Quaternion, r: float, tall: float, tone: Color, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, bend: float) -> void:
		var mid := (p0 + p1) * 0.5
		var top := (p2 + p3) * 0.5
		var nor := (p1 - p0).cross(top - mid).normalized()
		if nor.dot(mid + top - Vector3(0, mid.y + top.y, 0)) < 0.0:
			nor = -nor
		var side := (p1 - p0).normalized()
		var rise := nor.cross(side)
		if rise.dot(top - mid) < 0.0:  # que "arriba" de la cara vaya siempre hacia el filo del medio o la punta
			side = -side
			rise = -rise
		var o := v.size()
		var long := (top - mid).dot(rise)
		for p: Vector3 in [p0, p1, p2, p3]:
			var up := (p - mid).dot(rise)
			var end := p == p2 or p == p3
			var wide := (p3 - p2 if end else p1 - p0).length() * 0.5
			var across := (p - (top if end else mid)).dot(side)
			var edge := (long - up) if bend > 0.0 else up
			_vert(at + b * p, (b * nor).normalized(), (b * side).normalized(), tone, Vector2(across, wide) / r, Vector2(maxf(edge, 0.0) / r, bend), p / r, tall, q)
			if p2 == p3 and end:
				break
		_face(o, o + 1, o + 2)
		if p2 != p3:
			_face(o + 1, o + 3, o + 2)

	## Roca madre: un terrón partido, para que el racimo nazca de algo.
	func lump(at: Vector3, s: Vector3, tone: Color, rng: RandomNumberGenerator) -> void:
		var o := v.size()
		var segs := 7
		var luck := rng.randf() * 9.0
		var yaw := rng.randf() * TAU
		for i in 5:
			var a := PI * 0.5 * i / 4.0
			for j in segs:
				var e := yaw + TAU * j / segs + 0.3 * (i % 2)
				var d := Vector3(cos(e) * cos(a), sin(a), sin(e) * cos(a))
				var w := 1.0 + 0.22 * sin(j * 2.3 + luck + i) + 0.12 * sin(j * 5.1 + luck * 2.0)
				var p := d * s * (w if i < 4 else 1.0) - Vector3(0, s.y * 0.35 if i == 0 else 0.0, 0)
				_vert(at + p, (d / s).normalized(), Vector3.RIGHT, tone, Vector2.ZERO, Vector2.ZERO, Vector3(d.x, d.y, d.z), -1.0, Quaternion.IDENTITY)
		for i in 4:
			for j in segs:
				var k := o + i * segs + j
				var l := o + i * segs + (j + 1) % segs
				_face(k, l, k + segs)
				_face(l, l + segs, k + segs)

	func done(mat: Material, mesh: ArrayMesh = null) -> ArrayMesh:
		var out := mesh if mesh != null else ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = t
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_CUSTOM0] = c0
		arr[Mesh.ARRAY_CUSTOM1] = c1
		arr[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, FORMAT)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		return out

static func _once(key: String, make: Callable) -> Mesh:
	return RaceProps._once("cristal_" + key, make)

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 900 + s
	return r

## Vecinos del mismo tono: ningún racimo es de un color parejo.
static func _near(c: Color, r: RandomNumberGenerator) -> Color:
	var q := c
	q.h = fposmod(c.h + r.randf_range(-0.035, 0.035), 1.0)
	q.s = clampf(c.s * r.randf_range(0.82, 1.15), 0.0, 1.0)
	q.v = clampf(c.v * r.randf_range(0.86, 1.06), 0.0, 1.0)
	return q

## El cristal que se toca o se gana: una punta grande de dos remates y un ramo que le nace del
## medio. Ocupa lo mismo que el de siempre: unos 0,8 de radio y de -0,2 a 1,9 de alto.
static func hero(c: Color, v := 0) -> Mesh:
	return _once("hero%s_%d" % [c.to_html(), v], func():
		var r := _rng(v)
		var k := Cut.new()
		k.point(Vector3(0, -0.42, 0), Vector3(0.05, 1, 0.03), 0.40, 2.36, c, r, true)
		for i in 9:
			var a := i * 2.4 + r.randf_range(-0.3, 0.3)
			var open := r.randf_range(0.55, 1.05)
			var h := r.randf_range(0.62, 1.28) * (1.12 - 0.3 * open)
			var d := Vector3(cos(a) * open, 1.0 if i % 4 < 3 else -0.7, sin(a) * open)
			k.point(Vector3(cos(a) * 0.12, 0.10 + 0.05 * (i % 3), sin(a) * 0.12), d, r.randf_range(0.11, 0.21), h, _near(c, r), r)
		return k.done(alive()))

## Estallido: puntas que salen de un centro hacia el frente (+Z) y los costados.
static func burst(c: Color, r0 := 0.85) -> Mesh:
	return _once("burst%s_%.2f" % [c.to_html(), r0], func():
		var r := _rng(5)
		var k := Cut.new()
		k.point(Vector3(0, 0, -0.25) * r0, Vector3(0.05, 0.08, 1), 0.34 * r0, 1.45 * r0, c, r)
		for i in 10:
			var a := TAU * i / 10.0 + r.randf_range(-0.12, 0.12)
			var d := Vector3(cos(a), sin(a), 0.35 if i % 2 == 0 else 0.95)
			k.point(Vector3(cos(a), sin(a), 0) * 0.10 * r0, d, (0.22 if i % 2 == 0 else 0.17) * r0, r0 * r.randf_range(0.80, 1.05), _near(c, r), r)
		return k.done(alive()))

## Racimo del paisaje: puntas de hasta `h` de alto dentro de un radio `r0`, sobre su roca.
static func cluster(v: int, tones: Array, r0: float, h: float, many := 9, mat: ShaderMaterial = null) -> Mesh:
	return _once("cluster%d_%.1f_%.1f_%d_%s_%d" % [v, r0, h, many, tones, mat.get_instance_id() if mat != null else 0], func():
		var r := _rng(40 + v)
		var k := Cut.new()
		for i in many:
			var t := float(i) / maxf(1.0, many - 1.0)  # del centro alto al borde petiso
			var a := i * 2.4 + r.randf_range(-0.35, 0.35)
			var out := 0.0 if i == 0 else r0 * lerpf(0.30, 0.86, t) * r.randf_range(0.85, 1.12)
			var tall := h if i == 0 else h * lerpf(0.72, 0.20, t) * r.randf_range(0.75, 1.2)
			var fat := r0 * (0.40 if i == 0 else lerpf(0.30, 0.13, t) * r.randf_range(0.85, 1.2))
			var lean := Vector3(cos(a), 0, sin(a)) * (0.06 if i == 0 else lerpf(0.22, 0.75, t))
			k.point(Vector3(cos(a) * out, -0.28 - fat * 0.4, sin(a) * out), lean + Vector3.UP, fat, tall + 0.3, _near(tones[(i + i / 3) % tones.size()], r), r)
		for i in 3:
			var a := i * 2.1 + 1.0
			k.lump(Vector3(cos(a) * r0 * 0.58, -0.12, sin(a) * r0 * 0.58), Vector3(r0 * 0.72, minf(0.60, r0 * 0.40) * r.randf_range(0.7, 1.25), r0 * 0.62), tones[i % tones.size()], r)
		return k.done(mat if mat != null else wild()))

## Muro de cristales que cierra el paso (cruza en Z, como las otras puertas).
static func fence(v: int, tones: Array) -> Mesh:
	return _once("fence%d" % v, func():
		var r := _rng(v)
		var k := Cut.new()
		for i in 15:
			var tall := r.randf_range(2.8, 5.6) if i % 2 == 0 else r.randf_range(1.2, 2.6)
			k.point(Vector3(r.randf_range(-0.5, 0.5), -0.5, -4.7 + i * 0.67), Vector3(r.randf_range(-0.3, 0.3), 1, r.randf_range(-0.35, 0.35)), tall * 0.10 + 0.16, tall + 0.3, _near((tones[i % tones.size()] as Color).lerp(Color("7a5aff"), 0.35), r), r)
		for i in 7:
			k.lump(Vector3(r.randf_range(-0.2, 0.2), -0.15, -4.4 + i * 1.45), Vector3(0.9, 0.55 * r.randf_range(0.7, 1.2), 0.95), tones[i % tones.size()], r)
		return k.done(wild()))

## Piedra suelta de dos puntas, de radio `r`, centrada en el origen.
static func gem(c: Color, r := 0.24) -> Mesh:
	return _once("gem%s_%.2f" % [c.to_html(), r], func():
		var k := Cut.new()
		k.point(Vector3(0, -r * 1.5, 0), Vector3.UP, r, r * 3.0, c, _rng(7), true)
		return k.done(small()))

## Agrega una punta engarzada a una malla que ya existe (segunda superficie).
static func set_into(mesh: ArrayMesh, points: Array, mat: ShaderMaterial = null) -> ArrayMesh:
	var k := Cut.new()
	var r := _rng(int(points.size()) + 60)
	for q in points:  # [dónde, hacia dónde, radio, largo, color, dos puntas]
		k.point(q[0], q[1], q[2], q[3], q[4], r, q.size() > 5 and q[5])
	return k.done(mat if mat != null else small(), mesh)

# ---------------------------------------------------------------- luz en el piso

static func _paint(key: String, n: int, f: Callable) -> Texture2D:
	return RaceLook._once("cristal_tex_" + key, func():
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / n * 2.0 - Vector2.ONE
				var a := clampf(f.call(p), 0.0, 1.0)
				img.set_pixel(x, y, Color(a, a, a, a))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img))

## Charco de luz con los rayitos que deja un cristal: anillos partidos y agujas.
static func _caustic() -> Texture2D:
	return _paint("caustic", 128, func(p: Vector2) -> float:
		var d := p.length()
		var n := RaceLook._once("cristal_waves", func():
			var f := FastNoiseLite.new()
			f.noise_type = FastNoiseLite.TYPE_CELLULAR
			f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			f.frequency = 1.0
			f.domain_warp_enabled = true
			f.domain_warp_amplitude = 0.35
			f.domain_warp_frequency = 1.4
			return f) as FastNoiseLite
		var web := pow(1.0 - clampf(n.get_noise_2d(p.x * 3.4, p.y * 3.4) + 1.0, 0.0, 1.0), 5.0)  # la red de luz que deja el agua o un vidrio
		return (exp(-d * d * 6.5) * 0.50 + web * 0.75 * exp(-d * d * 2.6)) * smoothstep(1.0, 0.6, d))

## Aro que marca lo que se toca. De a dos: partido en dos mitades.
static func _halo(pair: bool) -> Texture2D:
	return _paint("halo%s" % pair, 256, func(p: Vector2) -> float:
		var d := p.length()
		var a := p.angle()
		var line := exp(-pow((d - 0.80) * 30.0, 2.0)) + exp(-pow((d - 0.80) * 7.0, 2.0)) * 0.16
		if pair:
			line *= smoothstep(0.10, 0.20, absf(sin(a)))
			for sg in [-1.0, 1.0]:  # un punto por persona
				line += exp(-pow((p - Vector2(sg * 0.80, 0)).length() * 14.0, 2.0)) * 1.2
		else:
			for i in 4:  # cuatro puntas que miran al centro
				var q := p.rotated(PI * 0.5 * i + PI * 0.25)
				line += smoothstep(0.035, 0.0, absf(q.y) - 0.05 * (q.x - 0.60)) * smoothstep(0.58, 0.62, q.x) * smoothstep(0.76, 0.70, q.x)
		return line * smoothstep(1.0, 0.92, d))

static func _decal(parent: Node, tex: Texture2D, at: Vector3, r: float, c: Color, energy: float) -> Decal:
	var d := Decal.new()
	d.size = Vector3(r * 2.0, 2.4, r * 2.0)
	d.texture_albedo = tex
	d.texture_emission = tex
	d.albedo_mix = 0.0
	d.modulate = c
	d.emission_energy = energy
	d.normal_fade = 0.25
	d.upper_fade = 0.6
	d.lower_fade = 0.6
	d.distance_fade_enabled = true
	d.distance_fade_begin = 55.0
	d.distance_fade_length = 15.0
	d.position = at
	parent.add_child(d)
	return d

## Luz de color que cae al pie de un cristal. No suma dibujos ni triángulos.
static func pool(parent: Node, at: Vector3, r: float, c: Color, energy := 1.0) -> Decal:
	return _decal(parent, _caustic(), at, r, c, energy)

static func halo(parent: Node, at: Vector3, r: float, c: Color, pair := false) -> Decal:
	return _decal(parent, _halo(pair), at, r, c, 0.0)
