## Peluches de película: cuerpo de una sola piel con pelo por capas, ropa de lana, dos brazos con
## mano, botas y una capa que se simula de verdad (se atrasa, flamea y se posa).
## Uso: `var c := CineHero.new(); c.dress(cuerpo_de_AdventureStage, persona)` y en cada cuadro
## `c.move(dt, now, viento, distancia_a_la_cámara)` después de `super._draw_hero`.
class_name CineHero
extends RefCounted

const FUR := [Color("f0701c"), Color("6f86b4"), Color("a9602c"), Color("d9b48a"), Color("7a4d32"), Color("d9cdef"), Color("74b84a"), Color("c98a52")]
const COLS := 7
const ROWS := 6
const LAYERS := [6, 10, 15, 20]  # capas de pelo de cerca, según la calidad

var _b: Dictionary
var _h: AdventureBase.Hero
var _pelts: Array = []  # MultiMeshInstance3D
var _skins: Array = []
var _arms: Array = []
var _swing := [0.0, 0.0]
var _lift := [0.0, 0.0]
var _cape := MeshInstance3D.new()
var _cloth: ShaderMaterial
var _p := PackedVector3Array()
var _q := PackedVector3Array()
var _rest := PackedFloat32Array()  # largo de cada tramo horizontal, por fila
var _pin := PackedVector3Array()
var _left := 0.0
var _was := Transform3D()
var _level := 3
var tip := Node3D.new()  # punta de la varita

static func _mat(file: String, params: Dictionary, limb: int) -> ShaderMaterial:
	params.merge({"wool_c": CineKit.tex("wool_c"), "wool_n": CineKit.tex("wool_n"), "limb": limb})
	return CineKit._shader(file, params)

func dress(b: Dictionary, h: AdventureBase.Hero) -> void:
	_b = b
	_h = h
	var fur: Color = FUR[h.kind].srgb_to_linear()
	var cloth: Color = h.color.srgb_to_linear()
	cloth = cloth.lerp(Color(cloth.get_luminance(), cloth.get_luminance(), cloth.get_luminance()), 0.10) * 0.82  # tela teñida, no plástico
	var dye := Vector3(cloth.r, cloth.g, cloth.b)
	var coat := Vector3(fur.r, fur.g, fur.b)
	var body: MeshInstance3D = b.body
	var skin := _mat("skin", {"dye": dye, "lid": coat * 0.62}, 1)
	body.mesh = CineKit.mesh("plush", h.kind)
	body.material_override = skin
	_skins.append(body)
	_skins.append(_part(load("res://games/cine/mesh/tunic.res"), skin, body))
	_pelt("pelt_plush_%d" % h.kind, Vector3.ONE, 1, body)
	# brazos: cuelgan del hombro
	var still := _mat("skin", {"dye": dye}, 0)
	b.arm.queue_free()
	for i in 2:
		var arm := MeshInstance3D.new()
		arm.mesh = load("res://games/cine/mesh/paw_%d.res" % i)
		arm.set_surface_override_material(0, _coat(coat))
		arm.set_surface_override_material(1, still)
		arm.position = Vector3([-0.235, 0.235][i], 0.965, 0.02)
		body.add_child(arm)
		_pelt("pelt_paw_%d" % i, coat, 0, arm)
		_arms.append(arm)
		_skins.append(arm)
	b.arm = _arms[1]
	var wand := _part(_wand(h.color), still, _arms[1])
	wand.position = Vector3(0.205, -0.115, 0.425)
	wand.rotation = Vector3(0.20, 0.0, -0.10)
	_skins.append(wand)
	wand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tip.position = Vector3(0, 0.80, 0)
	wand.add_child(tip)
	for i in 2:
		var f: MeshInstance3D = b.feet[i]
		f.mesh = load("res://games/cine/mesh/boot.res")
		f.material_override = still
		f.position.x = [-0.175, 0.175][i]
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # las tapa la túnica
		_skins.append(f)
	_cloth = CineKit._shader("cape", {"wool_c": CineKit.tex("wool_c"), "wool_n": CineKit.tex("wool_n"), "dye": dye})
	_cape.mesh = _sheet()
	_cape.material_override = _cloth
	_cape.custom_aabb = AABB(Vector3(-2, -0.5, -2.5), Vector3(4, 3.5, 5))
	_cape.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	b.root.add_child(_cape)
	_skins.append(_cape)
	for y in ROWS:
		for x in COLS:
			var a := lerpf(-2.05, 2.05, x / float(COLS - 1))
			var r := 0.42 + 0.05 * y
			_pin.append(Vector3(sin(a) * r, 1.135 - 0.158 * y, -cos(a) * r))
		_rest.append((_pin[y * COLS + 1] - _pin[y * COLS]).length())
	set_layers(3)
	for s: GeometryInstance3D in _skins:
		s.layers = 3

static func _coat(c: Vector3) -> ShaderMaterial:
	return RaceLook._once("cine_coat%s" % c, func(): return CineKit._shader("skin", {"wool_c": CineKit.tex("wool_c"), "wool_n": CineKit.tex("wool_n"), "limb": 0, "hide": c}))

func _part(m: Mesh, mat: Material, parent: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(n)
	return n

## Todas las capas de pelo en un solo dibujo.
func _pelt(mesh: String, coat: Vector3, limb: int, parent: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://games/cine/mesh/%s.res" % mesh)
	mm.instance_count = LAYERS[3]
	for i in LAYERS[3]:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = CineKit._shader("fur", {"strand_tex": load(CineKit.TEX + "strand.png"), "limb": limb, "dye": coat, "layers": float(LAYERS[3]), "length_": 0.105 if limb == 1 else 0.075})
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.layers = 3
	parent.add_child(n)
	_pelts.append(n)

func set_layers(level: int) -> void:
	_level = level
	_fluff(LAYERS[level])

func _fluff(n: int) -> void:
	for p: MultiMeshInstance3D in _pelts:
		if p.multimesh.visible_instance_count != n:
			p.multimesh.visible_instance_count = n
			p.material_override.set_shader_parameter("layers", float(n))

static func _sheet() -> Mesh:
	return RaceLook._once("cine_cape", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for y in 19:
			for x in 49:
				st.set_uv(Vector2(x / 48.0, y / 18.0))
				st.set_normal(Vector3.BACK)
				st.set_tangent(Plane(1, 0, 0, 1))
				st.add_vertex(Vector3(x / 48.0, -y / 18.0, 0))
		for y in 18:
			for x in 48:
				var o := y * 49 + x
				for k in [o, o + 1, o + 49, o + 1, o + 50, o + 49]:
					st.add_index(k)
		return st.commit())

## Varita: rama torcida, tiento de cuero y un cristal en bruto que la madera abraza.
static func _wand(c: Color) -> Mesh:
	return RaceLook._once("cine_wand" + c.to_html(), func():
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

# ---------------------------------------------------------------- cada cuadro

func move(dt: float, now: float, wind: Vector3, far: float) -> void:
	var b := _b
	var foot: float = b.foot
	var body: MeshInstance3D = b.body
	var tunic: MeshInstance3D = _skins[1]
	for q in ["hang", "pose", "beat"]:
		var v: Variant = body.get_instance_shader_parameter(q)
		if v != null:
			tunic.set_instance_shader_parameter(q, v)
			_pelts[0].set_instance_shader_parameter(q, v)
	# el brazo libre hamaquea contra la pierna; el de la varita, menos, y sube al usarla
	var air := 0.0 if _h.ground else 1.0
	var idle := 1.0 - foot
	var ease_ := smoothstep(0.0, 1.0, b.cast)
	var fly := clampf(_h.v.y * 0.10, -0.6, 0.8) * air
	var up := 1.0 if _h.carry == "flame" else 0.0
	AdventureStage.spring(_swing, -sin(b.walk) * 0.95 * foot + 0.05 * sin(now * 1.7 + _h.id) * idle + b.hang[0].z * 1.6 - 0.9 * air * absf(fly), 120.0, 12.0, dt)
	AdventureStage.spring(_lift, sin(b.walk) * 0.42 * foot - 1.05 * ease_ - 0.22 * up + 0.04 * sin(now * 1.5 + _h.id * 2.0) * idle - 0.35 * fly, 150.0, 13.0, dt)
	_arms[0].rotation = Vector3(_swing[0], 0.0, -0.10 - 0.75 * air - 0.10 * foot + b.hang[0].x * 1.5)
	_arms[1].rotation = Vector3(_lift[0], -0.12 * foot * cos(b.walk), 0.06 + 0.35 * air * (1.0 - up) + b.hang[0].x * 0.8)
	_fluff(clampi(int(LAYERS[_level] * lerpf(1.0, 0.38, smoothstep(5.5, 19.0, far))), 5, LAYERS[_level]))
	_drape(dt, now, wind)

func _drape(dt: float, now: float, wind: Vector3) -> void:
	var t: Transform3D = b_root() * Transform3D((_b.body as Node3D).basis, (_b.body as Node3D).position)
	var pins := t * _pin
	if _p.is_empty() or _p[0].distance_to(pins[0]) > 2.5:  # apareció en otro lado
		_p = pins
		_q = pins.duplicate()
		_was = t
	# La tela viaja casi pegada al cuerpo y sólo se atrasa un poco: con toda la inercia, el rebote
	# de cada paso la hacía un bollo contra la nuca. Lo que la levanta al correr es el aire.
	var lag := t * _was.affine_inverse()
	_was = t
	for i in range(COLS, COLS * ROWS):
		var keep := 0.93 - 0.10 * (i / COLS) / float(ROWS - 1)
		_p[i] = _p[i].lerp(lag * _p[i], keep)
		_q[i] = _q[i].lerp(lag * _q[i], keep)
	_left = minf(_left + dt, 0.05)
	var core := t.origin
	var turn := t.basis.orthonormalized()
	var back := turn.inverse()
	var air := wind - _h.v * Vector3(1.25, 0.55, 1.25)
	while _left >= 0.0166:
		_left -= 0.0166
		now += 0.0166
		var speed := clampf(air.length() * 0.10, 0.15, 1.0)
		for i in range(COLS, COLS * ROWS):
			var p := _p[i]
			var v := (p - _q[i]) * 0.955
			_q[i] = p
			var w := sin(now * 7.1 + (i % COLS) * 0.9 - (i / COLS) * 1.3) * 0.6 + sin(now * 11.3 + i * 0.8) * 0.4  # ondas que bajan
			_p[i] = p + v + (Vector3(0, -14.0, 0) + air * (1.0 + 0.35 * w) + turn * Vector3(w * 2.6, 0, -absf(w) * 1.5) * speed) * 0.000276
		for i in COLS:
			_p[i] = pins[i]
		for pass_ in 4:
			for y in range(1, ROWS):
				var row := y * COLS
				for x in COLS:
					var i := row + x
					var d := _p[i] - _p[i - COLS]
					d *= 1.0 - 0.165 / maxf(d.length(), 0.001)
					if y > 1:
						_p[i] -= d * 0.6
						_p[i - COLS] += d * 0.4
					else:
						_p[i] -= d
				for x in COLS - 1:
					var i := row + x
					var d := _p[i + 1] - _p[i]
					d *= 0.5 * (1.0 - _rest[y] / maxf(d.length(), 0.001))
					_p[i] += d
					_p[i + 1] -= d
		for i in range(COLS, COLS * ROWS):  # no atraviesa el cuerpo ni la cola
			var o := back * (_p[i] - core)
			var low := clampf((0.62 - o.y) / 0.42, 0.0, 1.0)
			var r := 0.435 + 0.22 * low - 0.04 * clampf((o.y - 0.62) / 0.44, 0.0, 1.0)
			var flat := Vector2(o.x, o.z)
			var l := flat.length()
			if l < r:
				flat *= r / maxf(l, 0.001)
				_p[i] = core + turn * Vector3(flat.x, o.y, flat.y)
	_cloth.set_shader_parameter("knots", b_root().affine_inverse() * _p)

func b_root() -> Transform3D:
	return (_b.root as Node3D).transform
