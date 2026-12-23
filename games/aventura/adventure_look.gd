## Materiales y texturas de la aventura: hojas, pelo, escamas, piedra y nubes. Todo por código.
class_name AdventureLook
extends RefCounted

const FUR_LAYERS := 9

static func _once(key: String, make: Callable) -> Variant:
	return RaceLook._once("aventura_" + key, make)

static func shader(file: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(AdventureModels.DIR + file + ".gdshader")
	m.set_shader_parameter("noise_tex", RaceLook.noise())
	if file != "cloudvol" and file != "grass" and file != "fur" and file != "fall" and file != "toy":
		m.set_shader_parameter("nrm_tex", RaceLook.normals())
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static func leaf() -> ShaderMaterial:
	return _once("leaf", func(): return shader("leaf", {"leaf_tex": leaf_sheet()}))

static func waterfall() -> ShaderMaterial:
	return _once("waterfall", func(): return shader("fall"))

## Las mismas hojas para lo que no es del valle (guardián, islas): no hace falta otro material.
static func scaly() -> ShaderMaterial:
	return _once("scaly", func(): return shader("beast", {"scales": 1.0, "limb": 2}))

static func rocky() -> ShaderMaterial:
	return _once("rocky", func(): return shader("beast", {"stone": 1.0}))

## Criaturas blandas y brillantes: `limb` elige cómo se doblan (ver flexion.gdshaderinc).
static func toy(limb: int, coat := 0.0) -> ShaderMaterial:
	return _once("toy%d_%s" % [limb, coat], func(): return shader("toy", {"limb": limb, "coat": coat}))

## Felpa para los personajes. Con `fur` se suman las capas de pelo (calidad Ultra).
static func plush(fur: bool) -> ShaderMaterial:
	return _once("plush%s" % fur, func():
		var m := shader("beast", {"plush": 1.0, "limb": 1})
		var last := m
		for i in FUR_LAYERS if fur else 0:
			var f := shader("fur", {"shell": (i + 1.0) / FUR_LAYERS, "limb": 1})
			last.next_pass = f
			last = f
		return m)

## Lámina de hojas: un ramillete con hojas sueltas en el borde. r = luz de cada hoja, a = recorte.
static func leaf_sheet() -> Texture2D:
	return _once("leaf_sheet", func():
		var n := 256
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.35, 0.35, 0.35, 0.0))
		var r := RandomNumberGenerator.new()
		r.seed = 11
		var total := 95
		for i in total:  # de afuera hacia adentro: las del centro quedan arriba
			var t := float(i) / total
			var away := sqrt(1.0 - t) * 98.0
			var a := i * 2.39996
			var c := Vector2(128, 128) + Vector2.from_angle(a) * away
			var dir := Vector2.from_angle(a + r.randf_range(-0.8, 0.8))
			var long := r.randf_range(19.0, 27.0)
			var wide := long * r.randf_range(0.36, 0.48)
			var tone := lerpf(0.30, 0.85, t) + r.randf_range(-0.16, 0.16)
			for y in range(maxi(0, int(c.y - long)), mini(n, int(c.y + long) + 1)):
				for x in range(maxi(0, int(c.x - long)), mini(n, int(c.x + long) + 1)):
					var d := Vector2(x, y) - c
					var u := d.dot(dir) / long
					if absf(u) >= 1.0:
						continue
					var w := absf(d.cross(dir)) / (wide * (1.0 - u * u) * (1.0 - 0.25 * u))
					if w < 1.0:
						var v := tone + 0.16 * u - 0.14 * w * w + (0.10 if w < 0.10 else 0.0)
						img.set_pixel(x, y, Color(v, v, v, 1.0))
		for y in range(124, 133):  # corazón tapado: lo usa el relleno de la copa
			for x in range(124, 133):
				img.set_pixel(x, y, Color(0.5, 0.5, 0.5, 1.0))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img))

## Copa mullida: un relleno oscuro y planchitas de hojas alrededor, con las normales de la copa
## entera (`heart`), para que la luz la bañe como a un solo volumen.
static func tuft(k: MeshKit, c: Vector3, s: Vector3, color: Color, r: RandomNumberGenerator, cards := 16, heart := Vector3.INF, sway := 1.0) -> void:
	k.paint(color.darkened(0.25), 0.50, sway)
	var from := k.v.size()
	k.ball(c, s * 0.80, 8, 6)
	for j in range(from, k.v.size()):
		k.uv[j] = Vector2(0.5, 0.5)
	var size := (s.x + s.y + s.z) / 3.0 * 0.72
	for i in cards:
		var y := 1.0 - 1.75 * (i + 0.5) / cards
		var ring := sqrt(maxf(0.0, 1.0 - y * y))
		var a := i * 2.4 + r.randf() * 0.7
		var d := Vector3(cos(a) * ring, y, sin(a) * ring)
		var p := c + d * s * 0.86
		var nor := d if heart == Vector3.INF else (d * 0.55 + (p - heart).normalized() * 0.75).normalized()
		var face := (d + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.38).normalized()
		var u := face.cross(Vector3.UP if absf(face.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := u.cross(face)
		var turn := r.randf() * TAU
		var uu := (u * cos(turn) + v * sin(turn)) * size
		var vv := (v * cos(turn) - u * sin(turn)) * size
		k.paint(color.lightened(maxf(0.0, y) * 0.16 + r.randf() * 0.10).darkened(maxf(0.0, -y) * 0.18), lerpf(0.66, 1.0, smoothstep(-0.7, 0.6, y)), sway)
		var o := k.vert(p - uu - vv, nor, Vector2(0, 0))
		k.vert(p + uu - vv, nor, Vector2(1, 0))
		k.vert(p + uu + vv, nor, Vector2(1, 1))
		k.vert(p - uu + vv, nor, Vector2(0, 1))
		k.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])

## Peñasco tallado: superelipsoide con facetas y mordidas.
static func rock(k: MeshKit, c: Vector3, r: Vector3, color: Color, bite := 0.16, segs := 30, stacks := 20, square := 0.62) -> void:
	var f: FastNoiseLite = _once("chisel", func():
		var q := FastNoiseLite.new()
		q.noise_type = FastNoiseLite.TYPE_CELLULAR
		q.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		q.frequency = 0.22
		q.fractal_octaves = 3
		return q)
	k.paint(color, 0.92)
	var rs := []
	for i in stacks + 1:
		var t := PI * i / stacks
		var ring := PackedVector3Array()
		for j in segs:
			var a := TAU * j / segs
			var d := Vector3(cos(a) * sin(t), -cos(t), sin(a) * sin(t))
			var p := Vector3(signf(d.x) * pow(absf(d.x), square), signf(d.y) * pow(absf(d.y), square), signf(d.z) * pow(absf(d.z), square)) * r
			ring.append(c + p * (1.0 - bite * clampf(f.get_noise_3dv((c + p) * 1.6) + 0.75, 0.0, 1.0)))
		rs.append(ring)
	k.rings(rs)

## Ruido 3D con forma de borlas, para las nubes con volumen.
static func puffs() -> ImageTexture3D:
	return _once("puffs", func():
		var f := FastNoiseLite.new()
		f.noise_type = FastNoiseLite.TYPE_CELLULAR
		f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		f.frequency = 0.085
		f.fractal_octaves = 3
		f.seed = 7
		var n := 48
		var slices := f.get_seamless_image_3d(n, n, n, true)
		var t := ImageTexture3D.new()
		t.create(slices[0].get_format(), n, n, n, false, slices)
		return t)
