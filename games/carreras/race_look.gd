## Materiales y texturas del juego de carreras. Todo por código; se crean una sola vez.
class_name RaceLook
extends RefCounted

const DIR := "res://games/carreras/shaders/"
static var _cache := {}

static func _once(key: String, make: Callable) -> Variant:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]

static func _noise_image(freq: float, octaves: int, size: int) -> Image:
	var f := FastNoiseLite.new()
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = freq
	f.fractal_octaves = octaves
	f.seed = 24
	return f.get_seamless_image(size, size)

static func noise() -> Texture2D:
	return _once("noise", func():
		var img := _noise_image(0.012, 5, 512)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img))

static func normals() -> Texture2D:
	return _once("normals", func():
		var img := _noise_image(0.03, 4, 512)
		img.convert(Image.FORMAT_RGBA8)
		img.bump_map_to_normal_map(5.0)
		img.generate_mipmaps(true)
		return ImageTexture.create_from_image(img))

## Mancha redonda que se desvanece (copos levantados, sombra de contacto).
static func dot(key: String, color: Color) -> Texture2D:
	return _once(key, func():
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([color, Color(color, 0.0)])
		return g)

static func contact_shadow() -> Texture2D:
	return dot("shadow", Color(0.01, 0.015, 0.04, 0.92))

static func shader_mat(file: String, params := {}) -> ShaderMaterial:
	return _once(file + str(params), func():
		var m := ShaderMaterial.new()
		m.shader = load(DIR + file + ".gdshader")
		m.set_shader_parameter("noise_tex", noise())
		if file in ["snow", "road", "water"]:
			m.set_shader_parameter("nrm_tex", normals())
		for k in params:
			m.set_shader_parameter(k, params[k])
		return m)

## Objetos comunes. snow = cuánta nieve junta arriba; coat = barniz (pintura de auto, adornos).
static func prop(snow := 0.0, coat := 0.0) -> ShaderMaterial:
	return shader_mat("prop", {"snow": snow, "coat": coat})
