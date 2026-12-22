## Kart-trineo con su corredor. Mira hacia -Z, apoya en y = 0. Todo por código.
## Personajes: Noel, Duende, Reno y Nieve (originales; la elección viene en la próxima etapa).
class_name KartModel
extends Node3D

const CHARACTERS := ["Noel", "Duende", "Reno", "Nieve"]
const GOLD := RaceProps.GOLD
const SKIN := Color("eab692")

var spray_color := Color(0.88, 0.93, 1.0, 0.62)  # lo define la pista, antes de setup()
var body: Node3D  # se inclina; las ruedas quedan apoyadas
var _wheels: Array[Node3D] = []
var _front: Array[Node3D] = []
var _head: MeshInstance3D
var _spray: Array[GPUParticles3D] = []
var _flames: Array[MeshInstance3D] = []
var _flame_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D
var _sparks: Array[GPUParticles3D] = []
var _t := 0.0

func setup(character: int, color: Color, headlights := true) -> void:
	body = Node3D.new()
	add_child(body)
	_mesh(body, _chassis(color))
	_mesh(body, _torso(character))
	_head = _mesh(body, _head_mesh(character))
	_head.position = Vector3(0, 1.42, 0.28)
	for z in [-0.86, 0.82]:
		for x in [-0.84, 0.84]:
			var pivot := Node3D.new()
			pivot.position = Vector3(x, 0.36 if z < 0 else 0.42, z)
			pivot.scale = Vector3.ONE * (1.0 if z < 0 else 1.17)
			add_child(pivot)
			_wheels.append(_mesh(pivot, _wheel()))
			if z < 0:
				_front.append(pivot)
	var shade := Decal.new()  # sombra de contacto: de noche la de la luna no alcanza
	shade.size = Vector3(2.5, 0.8, 4.1)
	shade.texture_albedo = RaceLook.contact_shadow()
	shade.cull_mask = 2
	shade.distance_fade_enabled = true
	shade.distance_fade_begin = 60.0
	add_child(shade)
	_effects()
	if headlights:
		var l := SpotLight3D.new()
		l.position = Vector3(0, 0.75, -1.75)
		l.rotation.x = -0.13
		l.light_color = Color("ffe2b0")
		l.light_energy = 5.0
		l.spot_range = 26.0
		l.spot_angle = 34.0
		l.spot_angle_attenuation = 1.4
		l.light_volumetric_fog_energy = 0.7
		add_child(l)

func _mesh(parent: Node3D, m: Mesh) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	parent.add_child(i)
	return i

## Se llama en cada cuadro dibujado. lean: -1..1.
func animate(dt: float, speed: float, steer: float, drift: int, charge: int, boosting: bool) -> void:
	_t += dt
	for w in _wheels:
		w.rotation.x -= speed * dt / 0.38
	for f in _front:
		f.rotation.y = lerp_angle(f.rotation.y, -steer * 0.42, 1.0 - exp(-14.0 * dt))
	var k := 1.0 - exp(-8.0 * dt)
	body.rotation.z = lerpf(body.rotation.z, (steer * 0.05 + drift * 0.09) * clampf(speed / 15.0, 0, 1), k)
	body.rotation.x = lerpf(body.rotation.x, 0.06 if boosting else 0.0, k)
	body.position.y = sin(_t * 31.0) * 0.006 + absf(sin(_t * 9.0)) * 0.012 * clampf(speed / 20.0, 0, 1)
	_head.rotation.y = lerpf(_head.rotation.y, -steer * 0.45, k)
	_head.rotation.z = lerpf(_head.rotation.z, -steer * 0.12, k)
	for p in _spray:
		p.emitting = speed > 8.0
		p.amount_ratio = clampf((speed - 6.0) / 24.0, 0.05, 0.35) if drift == 0 else 1.0
	for p in _sparks:
		p.emitting = drift != 0 and charge > 0
	_spark_mat.albedo_color = Color(0.5, 1.6, 3.4) if charge < 2 else Color(3.6, 1.3, 0.35)
	for f in _flames:
		f.visible = boosting
		f.scale = Vector3(1, 1, 0.85 + 0.3 * sin(_t * 47.0 + f.position.x * 9.0))

func _effects() -> void:
	var soft := RaceLook.dot("dot", Color(1, 1, 1, 0.9))
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flame_mat.albedo_color = Color(0.9, 1.9, 4.0)
	for x in [-0.84, 0.84]:
		var p := GPUParticles3D.new()
		p.position = Vector3(x, 0.12, 1.15)
		p.amount = 70
		p.lifetime = 0.75
		p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 8, 16))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ParticleProcessMaterial.new()
		m.direction = Vector3(signf(x) * 0.35, 0.75, 1)
		m.spread = 24.0
		m.initial_velocity_min = 2.5
		m.initial_velocity_max = 6.5
		m.gravity = Vector3(0, -7.5, 0)
		m.scale_min = 0.35
		m.scale_max = 1.2
		m.scale_curve = _curve(0.35, 1.0)
		m.color_ramp = _fade()
		p.process_material = m
		var q := QuadMesh.new()
		q.size = Vector2(0.42, 0.42)
		var qm := StandardMaterial3D.new()
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qm.albedo_texture = soft
		qm.albedo_color = spray_color
		qm.vertex_color_use_as_albedo = true
		qm.roughness = 1.0
		q.material = qm
		p.draw_pass_1 = q
		p.emitting = false
		add_child(p)
		_spray.append(p)
		var s := GPUParticles3D.new()
		s.position = Vector3(x, 0.1, 1.1)
		s.amount = 36
		s.lifetime = 0.35
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ParticleProcessMaterial.new()
		sm.direction = Vector3(signf(x) * 0.5, 0.8, 0.8)
		sm.spread = 38.0
		sm.initial_velocity_min = 3.0
		sm.initial_velocity_max = 8.0
		sm.gravity = Vector3(0, -14, 0)
		sm.scale_curve = _curve(1.0, 0.0)
		s.process_material = sm
		var b := BoxMesh.new()
		b.size = Vector3(0.05, 0.05, 0.05)
		b.material = _spark_mat
		s.draw_pass_1 = b
		s.emitting = false
		add_child(s)
		_sparks.append(s)
		var f := MeshInstance3D.new()
		var k := MeshKit.new()
		k.tube([Vector3(0, 0, 0), Vector3(0, 0, 0.16), Vector3(0, 0.02, 0.5), Vector3(0, 0.04, 1.05)], [0.07, 0.13, 0.08, 0.0], 10)
		f.mesh = k.commit(_flame_mat)
		f.position = Vector3(signf(x) * 0.3, 0.62, 1.62)
		f.visible = false
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(f)
		_flames.append(f)

static func _curve(a: float, b: float) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	var t := CurveTexture.new()
	t.curve = c
	return t

static func _fade() -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func _wheel() -> Mesh:
	return RaceProps._once("wheel", func():
		var k := MeshKit.new()
		k.xf = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
		k.paint(Color("15161a"), 0.75).lathe([Vector2(0.2, -0.15), Vector2(0.31, -0.16), Vector2(0.36, -0.11), Vector2(0.375, 0.0), Vector2(0.36, 0.11), Vector2(0.31, 0.16), Vector2(0.2, 0.15)], 24)
		k.paint(GOLD, 0.25, 0.95)
		for sg in [-1.0, 1.0]:
			k.lathe([Vector2(0.0, 0.10 * sg), Vector2(0.2, 0.12 * sg), Vector2(0.23, 0.155 * sg), Vector2(0.2, 0.165 * sg)], 20)
			k.ball(Vector3(0, 0.13 * sg, 0), Vector3(0.07, 0.06, 0.07), 10, 6)
			for i in 6:  # copo de nieve en la llanta
				var a := TAU * i / 6.0
				var keep := k.xf
				k.xf = keep * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
				k.box(Vector3(0.11, 0.135 * sg, 0), Vector3(0.17, 0.03, 0.03))
				k.xf = keep
		k.paint(Color("aeb6c4"), 0.3, 0.9)
		for i in 14:  # clavos para el hielo
			for y in [-0.07, 0.07]:
				var a := TAU * (i + (0.5 if y > 0 else 0.0)) / 14.0
				k.box(Vector3(cos(a) * 0.375, y, sin(a) * 0.375), Vector3(0.035, 0.035, 0.035))
		return k.commit(RaceLook.prop(0.0, 0.15)))

static func _chassis(color: Color) -> Mesh:
	return RaceProps._once("chassis" + color.to_html(), func():
		var k := MeshKit.new()
		var dark := color.darkened(0.55)
		# Casco: proa de trineo levantada, cintura y cola ancha
		k.paint(color, 0.22, 0.25)
		k.loft([[-1.86, 0.02, 0.62, 0.66, 2.2], [-1.82, 0.16, 0.52, 0.74, 2.3], [-1.66, 0.34, 0.40, 0.78, 2.5], [-1.35, 0.50, 0.28, 0.80, 2.8], [-0.95, 0.56, 0.22, 0.80, 3.0], [-0.55, 0.58, 0.20, 0.76, 3.2], [-0.2, 0.60, 0.20, 0.66, 3.4], [0.5, 0.62, 0.20, 0.64, 3.4], [1.0, 0.62, 0.24, 0.74, 3.2], [1.35, 0.54, 0.34, 0.80, 2.8], [1.5, 0.36, 0.46, 0.74, 2.4], [1.54, 0.02, 0.58, 0.62, 2.2]], 32)
		# Costados altos que suben hacia el respaldo, como un trineo
		for sg in [-1.0, 1.0]:
			var side := []
			for i in 15:
				var t := i / 14.0
				side.append(Vector3(sg * (0.55 + 0.10 * sin(t * PI)), 0.72 + 0.62 * pow(t, 2.1), lerpf(-0.62, 1.22, t) + 0.08 * sin(t * PI)))
			var fat := []
			for i in 15:
				fat.append(0.055 + 0.085 * sin(PI * minf(1.0, i / 14.0 + 0.12)))
			k.paint(color, 0.22, 0.25).tube(side, fat, 12)
			var trim := []
			for q in side:
				trim.append(q + Vector3(sg * 0.02, 0.115, 0))
			k.paint(GOLD, 0.22, 0.95).tube(trim, 0.032, 8)
			# Patines dorados con rulo adelante
			var run := [Vector3(sg * 0.66, 0.17, 1.25), Vector3(sg * 0.67, 0.12, 0.6), Vector3(sg * 0.67, 0.11, -0.3), Vector3(sg * 0.64, 0.13, -1.05), Vector3(sg * 0.6, 0.24, -1.55)]
			for i in 14:
				var a := -0.9 + i * 0.36
				var r := 0.30 - i * 0.015
				run.append(Vector3(sg * 0.58, 0.66 + sin(a) * r * 1.15, -1.80 - cos(a) * r * 0.75 + 0.12))
			k.tube(run, 0.042, 8)
			for z in [-0.75, 0.35, 0.95]:
				k.tube([Vector3(sg * 0.66, 0.12, z), Vector3(sg * 0.5, 0.36, z)], 0.028, 6)
			# Eje de rueda, faro, luz de freno y escape
			k.paint(Color("3a3f4a"), 0.4, 0.8)
			for z in [-0.86, 0.82]:
				k.tube([Vector3(sg * 0.45, 0.4, z), Vector3(sg * 0.82, 0.38, z)], 0.05, 8)
			k.paint(GOLD, 0.22, 0.95).tube([Vector3(sg * 0.3, 0.66, -1.40), Vector3(sg * 0.31, 0.68, -1.66)], [0.11, 0.155], 16)
			k.paint(Color("fff0cf"), 0.1, 0.0, 1.0).ball(Vector3(sg * 0.31, 0.68, -1.655), Vector3(0.13, 0.13, 0.06), 14, 8)
			k.paint(Color("ff2418"), 0.15, 0.0, 0.8).ball(Vector3(sg * 0.43, 0.60, 1.46), Vector3(0.10, 0.07, 0.05), 12, 7)
			k.paint(GOLD, 0.25, 0.95).tube([Vector3(sg * 0.3, 0.5, 1.2), Vector3(sg * 0.3, 0.56, 1.45), Vector3(sg * 0.3, 0.62, 1.66)], [0.07, 0.075, 0.1], 14)
			k.paint(Color("0a0a0c"), 0.9).ball(Vector3(sg * 0.3, 0.622, 1.655), Vector3(0.078, 0.078, 0.02), 12, 5)
			# Guardabarros con nieve
			k.paint(color, 0.22, 0.25)
			for z in [-0.86, 0.82]:
				var big := 1.0 if z < 0 else 1.17
				var fl := []
				for i in 11:
					var a := lerpf(0.35, PI - 0.25, i / 10.0)
					fl.append(Vector3(sg * 0.84, 0.38 + sin(a) * 0.47 * big, z - cos(a) * 0.47 * big))
				var keep := k.xf
				k.xf = Transform3D(Basis().scaled(Vector3(2.4, 1, 1)), Vector3(-sg * 0.84 * 1.4, 0, 0))
				k.tube(fl, [0.02, 0.05, 0.062, 0.066, 0.068, 0.068, 0.068, 0.066, 0.062, 0.05, 0.02], 10)
				k.xf = keep
		# Franja, tablero, volante y butaca capitoné
		k.paint(Color("f4efe4"), 0.25, 0.1).loft([[-1.80, 0.02, 0.68, 0.74, 2.4], [-1.66, 0.08, 0.68, 0.80, 2.4], [-1.3, 0.12, 0.70, 0.825, 2.4], [-0.95, 0.14, 0.70, 0.825, 2.4], [-0.5, 0.13, 0.6, 0.785, 2.4]], 16)
		k.paint(dark, 0.5).loft([[-0.52, 0.44, 0.6, 0.86, 2.6], [-0.42, 0.5, 0.6, 0.97, 2.6], [-0.3, 0.46, 0.6, 0.9, 2.6]], 20)
		k.paint(Color("101216"), 0.5).tube(RaceProps.arc(Vector3(0, 1.0, -0.24), Vector3.RIGHT, Vector3(0, 0.88, 0.47), 0.19, 0, TAU, 20), 0.028, 8)
		k.paint(Color("5a1420"), 0.65)
		k.loft([[0.62, 0.44, 0.55, 1.10, 3.0], [0.74, 0.50, 0.55, 1.38, 2.8], [0.90, 0.50, 0.55, 1.42, 2.8], [1.02, 0.42, 0.6, 1.30, 2.8]], 24)
		k.loft([[-0.2, 0.42, 0.55, 0.70, 3.0], [0.7, 0.44, 0.55, 0.74, 3.0]], 20)
		k.paint(GOLD, 0.22, 0.95)
		for y in [0.88, 1.12]:
			for x in [-0.24, 0.0, 0.24]:
				k.ball(Vector3(x, y, 0.665 + (y - 0.88) * 0.1), Vector3(0.03, 0.03, 0.02), 8, 5)
		k.tube(RaceProps.arc(Vector3(0, 1.0, 0.84), Vector3.RIGHT, Vector3.UP, 0.5, 0.25, PI - 0.25, 18), 0.04, 8)
		# Bolsa y regalos atrás
		k.paint(Color("6d4a2c"), 0.95).ball(Vector3(-0.12, 0.98, 1.18), Vector3(0.36, 0.34, 0.27), 16, 10)
		k.paint(GOLD, 0.4, 0.8).tube([Vector3(-0.22, 1.27, 1.16), Vector3(-0.02, 1.27, 1.16)], 0.05, 8)
		var g := [[Vector3(0.28, 0.90, 1.18), 0.27, RaceProps.GREEN, RaceProps.RED], [Vector3(0.24, 1.12, 1.18), 0.19, Color("2b56b8"), Color("e6ecf5")]]
		for q in g:
			k.paint(q[2], 0.3, 0.1).box(q[0], Vector3.ONE * q[1])
			k.paint(q[3], 0.3, 0.4).box(q[0], Vector3(q[1] * 1.04, q[1] * 1.04, q[1] * 0.2))
			k.box(q[0], Vector3(q[1] * 0.2, q[1] * 1.04, q[1] * 1.04))
		return k.commit(RaceLook.prop(0.0, 1.0)))

static func _torso(who: int) -> Mesh:
	return RaceProps._once("torso%d" % who, func():
		var k := MeshKit.new()
		var coat: Color = [Color("c01226"), Color("17803f"), Color("7a4a2a"), Color("e8effa")][who]
		var cuff: Color = [Color("f4f1ea"), Color("f0c23c"), Color("5b341c"), Color("d5dfef")][who]
		var glove: Color = [Color("1b1b20"), Color("c8142b"), Color("3a2114"), Color("1f56b8")][who]
		k.xf = Transform3D(Basis(), Vector3(0, 0, 0.3))
		k.paint(coat, 0.85)
		var fat: float = [1.12, 0.9, 1.0, 1.12][who]
		k.lathe([Vector2(0.0, 0.62), Vector2(0.30 * fat, 0.64), Vector2(0.36 * fat, 0.78), Vector2(0.33 * fat, 0.95), Vector2(0.25 * fat, 1.12), Vector2(0.12, 1.22), Vector2(0.0, 1.24)], 20, Vector2(1.0, 0.85))
		if who == 0:
			k.paint(Color("111116"), 0.5).tube(RaceProps.arc(Vector3(0, 0.80, 0), Vector3.RIGHT, Vector3(0, 0, 0.87), 0.405, 0, TAU, 20), 0.045, 6)
			k.paint(GOLD, 0.2, 0.95).box(Vector3(0, 0.80, -0.38), Vector3(0.13, 0.11, 0.05))
			k.paint(cuff, 0.95).tube([Vector3(0, 0.86, -0.33), Vector3(0, 1.0, -0.28), Vector3(0, 1.14, -0.19)], 0.055, 8)
		elif who == 1:
			k.paint(cuff, 0.6)
			for i in 9:  # cuello en picos con cascabeles
				var a := TAU * i / 9.0
				var d := Vector3(cos(a), 0, sin(a))
				k.tube([d * 0.1 + Vector3(0, 1.17, 0), d * 0.27 + Vector3(0, 1.06, 0), d * 0.34 + Vector3(0, 0.98, 0)], [0.09, 0.07, 0.01], 6)
				k.paint(GOLD, 0.2, 0.95).ball(d * 0.35 + Vector3(0, 0.965, 0), Vector3.ONE * 0.032, 8, 5)
				k.paint(cuff, 0.6)
		else:
			k.paint(Color("c8142b") if who == 2 else Color("1f56b8"), 0.9)
			k.tube(RaceProps.arc(Vector3(0, 1.17, 0), Vector3.RIGHT, Vector3.BACK, 0.2, 0, TAU, 16), 0.085, 10)
			k.tube([Vector3(0.12, 1.15, 0.15), Vector3(0.22, 1.16, 0.42), Vector3(0.24, 1.22, 0.72), Vector3(0.20, 1.18, 0.98)], [0.08, 0.09, 0.085, 0.06], 8)
		for sg in [-1.0, 1.0]:
			k.paint(coat, 0.85).tube([Vector3(sg * 0.27, 1.04, 0), Vector3(sg * 0.42, 0.90, -0.14), Vector3(sg * 0.33, 0.93, -0.36), Vector3(sg * 0.22, 1.0, -0.47)], [0.11, 0.115, 0.1, 0.085], 10)
			k.paint(cuff, 0.95).tube([Vector3(sg * 0.25, 0.98, -0.43), Vector3(sg * 0.21, 1.005, -0.49)], 0.105, 10)
			k.paint(glove, 0.6).ball(Vector3(sg * 0.18, 1.02, -0.54), Vector3(0.09, 0.09, 0.095), 12, 8)
		return k.commit(RaceLook.prop(0.0)))

static func _head_mesh(who: int) -> Mesh:
	return RaceProps._once("head%d" % who, func():
		var k := MeshKit.new()
		var c := Vector3(0, 0.12, 0)
		if who == 3:
			k.paint(Color("eaf1fb"), 0.7).ball(c, Vector3(0.35, 0.34, 0.35), 22, 14)
			k.xf = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			RaceProps.snowman_face(k, c, 0.35)
			return k.commit(RaceLook.prop(0.0))
		if who == 2:
			var fur := Color("8a5631")
			k.paint(fur, 0.9).ball(c, Vector3(0.30, 0.32, 0.31), 20, 14)
			k.paint(Color("c79a6c"), 0.9).ball(c + Vector3(0, -0.09, -0.27), Vector3(0.2, 0.155, 0.2), 16, 10)
			k.paint(Color("ff1c14"), 0.15, 0.0, 0.75).ball(c + Vector3(0, -0.02, -0.46), Vector3(0.088, 0.078, 0.07), 14, 9)
			for sg in [-1.0, 1.0]:
				k.paint(fur, 0.9).tube([c + Vector3(sg * 0.24, 0.12, 0.02), c + Vector3(sg * 0.40, 0.16, 0.03), c + Vector3(sg * 0.54, 0.10, 0.04)], [0.06, 0.09, 0.015], 8)
				k.paint(Color("d9c09a"), 0.6)
				k.tube([c + Vector3(sg * 0.12, 0.28, 0.04), c + Vector3(sg * 0.22, 0.48, 0.07), c + Vector3(sg * 0.40, 0.62, 0.06), c + Vector3(sg * 0.46, 0.80, 0.02)], [0.045, 0.042, 0.035, 0.012], 8)
				k.tube([c + Vector3(sg * 0.22, 0.48, 0.07), c + Vector3(sg * 0.17, 0.66, 0.02)], [0.036, 0.01], 7)
				k.tube([c + Vector3(sg * 0.36, 0.60, 0.06), c + Vector3(sg * 0.54, 0.66, 0.04)], [0.032, 0.01], 7)
			_eyes(k, c + Vector3(0, 0.08, 0), 0.115, 0.27)
			k.paint(Color("2f5fb8"), 0.4, 0.2).tube(RaceProps.arc(c + Vector3(0, 0.17, 0), Vector3.RIGHT, Vector3.BACK, 0.305, 0, TAU, 20), 0.035, 7)
			return k.commit(RaceLook.prop(0.0))
		k.paint(SKIN, 0.7).ball(c, Vector3(0.29, 0.30, 0.29), 20, 14)
		k.paint(Color("e58a76"), 0.7).ball(c + Vector3(0, -0.02, -0.30), Vector3(0.06, 0.055, 0.06), 12, 8)
		for sg in [-1.0, 1.0]:
			k.paint(Color("e8967f"), 0.8).ball(c + Vector3(sg * 0.15, -0.05, -0.235), Vector3(0.06, 0.05, 0.035), 10, 6)
		_eyes(k, c + Vector3(0, 0.055, 0), 0.105, 0.265)
		var hat := Color("c01226") if who == 0 else Color("17803f")
		var brim := Color("f4f1ea") if who == 0 else Color("c8142b")
		if who == 0:  # barba y bigote en mechones
			k.paint(Color("f3f3f5"), 0.95)
			for i in 11:
				var a := lerpf(-1.5, 1.5, i / 10.0)
				for j in 3:
					k.ball(c + Vector3(sin(a) * (0.255 - j * 0.045), -0.13 - j * 0.085 - 0.03 * cos(a), -cos(a) * (0.255 - j * 0.02)), Vector3(0.085, 0.10, 0.08), 9, 6)
			for sg in [-1.0, 1.0]:
				k.tube([c + Vector3(0, -0.085, -0.31), c + Vector3(sg * 0.1, -0.095, -0.30), c + Vector3(sg * 0.2, -0.06, -0.24)], [0.05, 0.055, 0.015], 8)
		else:
			for sg in [-1.0, 1.0]:  # orejas en punta
				k.paint(SKIN, 0.7).tube([c + Vector3(sg * 0.25, 0.0, 0.0), c + Vector3(sg * 0.38, 0.05, 0.02), c + Vector3(sg * 0.54, 0.15, 0.05)], [0.075, 0.07, 0.008], 9)
			k.paint(Color("a83a2c"), 0.7).tube(RaceProps.arc(c + Vector3(0, -0.07, -0.265), Vector3.RIGHT, Vector3(0, -1, 0), 0.075, 0.35, PI - 0.35, 8), 0.013, 5)
			k.paint(Color("b5541f"), 0.9)
			for i in 6:
				var a := lerpf(-0.9, 0.9, i / 5.0)
				k.ball(c + Vector3(sin(a) * 0.27, 0.17, -cos(a) * 0.26), Vector3(0.07, 0.06, 0.05), 8, 5)
		k.paint(brim, 0.95).tube(RaceProps.arc(c + Vector3(0, 0.17, 0), Vector3.RIGHT, Vector3.BACK, 0.29, 0, TAU, 22), 0.075, 10)
		var tip := Vector3(0.12, 0.42, 0.52) if who == 0 else Vector3(-0.06, 0.92, 0.30)
		var mid := Vector3(0.02, 0.50, 0.14) if who == 0 else Vector3(0.0, 0.52, 0.03)
		var path := []
		var rad := []
		for i in 9:
			var t := i / 8.0
			path.append((c + Vector3(0, 0.16, 0)).lerp(c + mid, t).lerp((c + mid).lerp(c + tip, t), t))
			rad.append(0.285 * pow(1.0 - t, 0.8) + 0.02)
		k.paint(hat, 0.85).tube(path, rad, 18)
		if who == 0:
			k.paint(Color("f7f5f0"), 0.95).ball(c + tip, Vector3.ONE * 0.095, 12, 8)
		else:
			k.paint(GOLD, 0.18, 0.95).ball(c + tip, Vector3.ONE * 0.075, 12, 8)
		return k.commit(RaceLook.prop(0.0)))

static func _eyes(k: MeshKit, c: Vector3, x: float, z: float) -> void:
	for sg in [-1.0, 1.0]:
		k.paint(Color("fbfbfd"), 0.25).ball(c + Vector3(sg * x, 0, -z), Vector3(0.062, 0.078, 0.035), 12, 8)
		k.paint(Color("1a120e"), 0.1).ball(c + Vector3(sg * x * 0.94, -0.004, -z - 0.022), Vector3(0.036, 0.048, 0.02), 10, 7)
		k.paint(Color.WHITE, 0.1, 0.0, 0.35).ball(c + Vector3(sg * x * 0.94 + 0.013, 0.018, -z - 0.04), Vector3.ONE * 0.011, 6, 4)
