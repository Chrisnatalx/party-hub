## El cuerpo que se ve de un personaje: una sola malla con huesos (piel, ropa, cara y capa), el
## pelo por capas en un solo dibujo, una malla liviana para la sombra y la varita.
##
## La postura la calcula `HeroMotion`; acá va a una textura con los huesos de todos, un renglón por
## persona, que se manda una vez por cuadro (`Crew.flush`). Doblar la malla lo hace la placa.
class_name HeroRig
extends RefCounted

const DIR := "res://games/aventura/hero/"
const FUR := [Color("f0701c"), Color("6f86b4"), Color("a9602c"), Color("d9b48a"), Color("7a4d32"), Color("d9cdef"), Color("74b84a"), Color("c98a52")]
const LAYERS := [0, 6, 12, 18]  # capas de pelo de cerca, según la calidad
const WIDE := 128  # huesos (29 x 4) y datos de la cara
const DATA := 116
const CHEST := Vector3(0, 0.91, 0)  # REST

## Lo que comparten todos los que están en la misma pantalla.
class Crew:
	extends RefCounted
	var rigs: Array = []
	var level := 2
	var skin := ShaderMaterial.new()
	var fur := ShaderMaterial.new()
	var _tex: ImageTexture
	var _fill := Color.BLACK

	func _init() -> void:
		skin.shader = load(DIR + "shaders/hero_skin.gdshader")
		fur.shader = load(DIR + "shaders/hero_fur.gdshader")
		fur.render_priority = -1  # antes que el polvo, el humo y el agua: si no, el pelo queda por delante de todo
		for m in [skin, fur]:
			m.set_shader_parameter("noise_tex", RaceLook.noise())
		skin.set_shader_parameter("wool_c", CineKit.tex("wool_c"))
		skin.set_shader_parameter("wool_n", CineKit.tex("wool_n"))
		fur.set_shader_parameter("strand_tex", load(CineKit.TEX + "strand.png"))

	## Manda la postura de todos a la placa de video. Una vez por cuadro.
	func flush() -> void:
		if rigs.is_empty():
			return
		var all := PackedVector3Array()
		for r: HeroRig in rigs:
			all.append_array(r.row)
		var img := Image.create_from_data(WIDE, rigs.size(), false, Image.FORMAT_RGBF, all.to_byte_array())
		if _tex == null or _tex.get_height() != rigs.size():
			_tex = ImageTexture.create_from_image(img)
			for m in [skin, fur]:
				m.set_shader_parameter("bones_tex", _tex)
		else:
			_tex.update(img)

	## Con mucha gente cada uno se ve más chico: menos capas, que son lo que más pesa.
	func set_level(l: int) -> void:
		level = l
		skin.set_shader_parameter("bare", 1.0 if LAYERS[l] == 0 else 0.0)
		_lit()

	## Relleno sólo para los personajes. En Ultra la luz rebotada casi no llega a lo que se mueve: va entero.
	func fill_with(c: Color) -> void:
		_fill = c
		_lit()

	func _lit() -> void:
		var c := _fill * (1.0 if level >= 3 else 0.5)
		for m in [skin, fur]:
			m.set_shader_parameter("fill", Vector3(c.r, c.g, c.b))

	func layers(far: float) -> int:
		var n: float = LAYERS[level]
		n *= 1.0 if rigs.size() < 5 else (0.85 if rigs.size() < 7 else 0.72)
		return 0 if n < 1.0 else maxi(4, roundi(n * lerpf(1.0, 0.45, smoothstep(7.0, 24.0, far))))

var motion := HeroMotion.new()
var row := PackedVector3Array()
var cold := 0.0  # escarcha, 0..1
var tip := Vector3.ZERO  # punta de la varita, en el mundo
var body := Node3D.new()  # sigue al pecho; sus hijos se ponen como si el personaje estuviera parado en 0
var headpiece := Node3D.new()  # sigue a la cabeza, igual
var wand := MeshInstance3D.new()
var _crew: Crew
var _root: Node3D
var _skin := MeshInstance3D.new()
var _shade := MeshInstance3D.new()
var _pelt := MultiMeshInstance3D.new()
var _rest: PackedVector3Array
var _lid := Vector3.ZERO
var _count := -1

func dress(root: Node3D, crew: Crew, h: AdventureBase.Hero) -> void:
	_root = root
	_crew = crew
	var i := crew.rigs.size()
	crew.rigs.append(self)
	var mesh: Mesh = load(DIR + "mesh/hero_%d.res" % h.kind)
	_rest = mesh.get_meta("rest")
	motion.setup(_rest, h.kind, fmod(h.id * 0.377, 1.0), atan2(h.face.x, h.face.y))
	row.resize(WIDE)
	var lid: Color = FUR[h.kind].srgb_to_linear()
	_lid = Vector3(lid.r, lid.g, lid.b)
	var dye: Color = h.color.srgb_to_linear()
	var grey := dye.get_luminance()
	dye = dye.lerp(Color(grey, grey, grey), 0.08) * 0.9  # tela teñida, no plástico
	_skin.mesh = mesh
	_skin.material_override = crew.skin
	_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.mesh = load(DIR + "mesh/shade_%d.res" % h.kind)
	_shade.material_override = crew.skin
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load(DIR + "mesh/pelt_%d.res" % h.kind)
	mm.instance_count = LAYERS[-1]
	for k in LAYERS[-1]:
		mm.set_instance_transform(k, Transform3D.IDENTITY)
	_pelt.multimesh = mm
	_pelt.material_override = crew.fur
	_pelt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wand.mesh = _wand(h.color)
	wand.material_override = CineKit.skin()
	wand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n: GeometryInstance3D in [_skin, _shade, _pelt]:
		n.set_instance_shader_parameter("who", float(i))
	_skin.set_instance_shader_parameter("dye", Vector3(dye.r, dye.g, dye.b))
	for n: Node3D in [_skin, _shade, _pelt, wand, body, headpiece]:
		if n is GeometryInstance3D:
			n.layers = 3
			n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(n)

## Un cuadro a pie: el cuerpo se dibuja en `at`.
func foot(h: AdventureBase.Hero, at: Vector3, v: Vector3, ground: Callable, dt: float, now: float, far: float) -> void:
	motion.foot(h, at, v, ground, dt, now)
	_root.transform = Transform3D(Basis(Vector3.UP, motion.yaw), at + Vector3(0, motion.lift, 0))
	_show(far)

## Un cuadro montado. `_root` ya lo puso la montura.
func ride(h: AdventureBase.Hero, seat: Dictionary, sway: Vector2, beat: float, dt: float, now: float, far: float) -> void:
	motion.ride(h, seat, sway, beat, dt, now)
	_show(far)

func _show(far: float) -> void:
	row = motion.pal.duplicate()  # copia entera: de a un hueso tardaba más
	row.resize(WIDE)
	var f := motion.face
	row[DATA] = Vector3(f.x, f.y, f.z)
	row[DATA + 1] = Vector3(f.w, motion.mouth.x, motion.mouth.y)
	row[DATA + 2] = Vector3(cold, 0, 0)
	row[DATA + 3] = motion.drag[0]
	row[DATA + 4] = _lid
	var n := _crew.layers(far)
	if n != _count:
		_count = n
		_pelt.visible = n > 0
		_pelt.multimesh.visible_instance_count = n
		_pelt.set_instance_shader_parameter("layers", float(maxi(n, 1)))
	if body.get_child_count() > 0:
		body.transform = motion.chest * Transform3D(Basis(), -_rest[HeroMotion.CHEST])
	if headpiece.get_child_count() > 0:
		headpiece.transform = motion.head * Transform3D(Basis(), -_rest[HeroMotion.HEAD])
	# la varita va parada al costado; al nadar, tirar magia o colgarse acompaña a la mano
	var hand: Transform3D = motion.hand[1]
	var free := hand.basis.orthonormalized() * Basis(Vector3.RIGHT, 2.05 - 0.75 * smoothstep(0.0, 0.5, motion.cast))
	var tall := motion.chest.basis.orthonormalized() * Basis.from_euler(Vector3(0.20, 0.0, -0.12))
	wand.transform = Transform3D(free.slerp(tall, motion.staff), hand * Vector3(0, -0.02, 0.02))
	tip = _root.transform * (wand.transform * Vector3(0, 0.80, 0))

## Varita: rama torcida, tiento de cuero y un cristal en bruto que la madera abraza.
static func _wand(c: Color) -> Mesh:
	return RaceLook._once("hero_wand" + c.to_html(), func():
		var k := MeshKit.new()
		var path := []
		var fat := []
		for i in 15:
			var t := i / 14.0
			path.append(Vector3(sin(t * 7.0) * 0.020 * (1.2 - t), lerpf(-0.36, 0.64, t), cos(t * 5.5) * 0.018))
			fat.append(lerpf(0.030, 0.024, t) * (1.0 + 0.16 * sin(t * 31.0)))
		k.paint(Color("5e4028"), 0.72).smooth_tube(path, fat, 9, 3)
		var hold := []
		for i in 34:
			var t := i / 33.0
			hold.append(Vector3(cos(t * 40.0) * 0.033, lerpf(-0.12, 0.10, t), sin(t * 40.0) * 0.033))
		k.paint(Color("2f1b10"), 0.47).tube(hold, 0.009, 5)
		for i in 4:  # raíces que agarran el cristal
			var a := TAU * i / 4.0
			var d := Vector3(cos(a), 0, sin(a))
			var e := Vector3(cos(a + 0.9), 0, sin(a + 0.9))
			k.paint(Color("5e4028"), 0.72).smooth_tube([Vector3(0, 0.60, 0), d * 0.060 + Vector3(0, 0.665, 0), e * 0.075 + Vector3(0, 0.755, 0), e * 0.030 + Vector3(0, 0.86 + 0.02 * i, 0)], [0.020, 0.017, 0.012, 0.002], 6, 4)
		k.paint(c.lightened(0.45), 0.10, 0.0, 0.62)
		k.lathe_at(Vector3(0, 0.665, 0), Vector3(0.1, 1, 0.05), [Vector2(0.012, 0), Vector2(0.044, 0.045), Vector2(0.040, 0.13), Vector2(0.0, 0.20)], 6)
		k.lathe_at(Vector3(0.012, 0.675, 0.012), Vector3(0.6, 1, 0.4), [Vector2(0.008, 0), Vector2(0.022, 0.03), Vector2(0.018, 0.075), Vector2(0.0, 0.11)], 5)
		return k.commit(null))


## Sogas de la hoja a las dos manos, en el espacio del pecho.
static func ropes() -> Mesh:
	return RaceLook._once("hero_ropes", func():
		var k := MeshKit.new()
		k.paint(Color("8a6a42"), 0.72)
		for s in [-1.0, 1.0]:
			k.tube([Vector3(s * 0.54, 1.28, 0.06), Vector3(s * 0.60, 2.2, 0.08), Vector3(s * 0.72, 3.26, 0.10)], 0.016, 5)
			k.tube([Vector3(s * 0.45, 1.32, 0.06), Vector3(s * 0.64, 1.32, 0.06)], 0.026, 6)
		return k.commit(AdventureModels.mat()))
