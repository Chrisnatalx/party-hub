## Objetos con los que se juega en los capítulos 1, 2 y 3: piedra y metal gastados, esmalte, nácar
## y cristal engarzado. Ocupan lo mismo que los de juguete a los que reemplazan.
class_name Relics
extends RefCounted

const GOLD := Color("e8b75a")
const IRON := Color("4c5060")
const VIOLET := Color("a45cff")

static func _once(key: String, make: Callable) -> Mesh:
	return RaceProps._once("reliquia_" + key, make)

# ---------------------------------------------------------------- herramientas

## Torneado de caras planas con canto propio: piedra o metal tallado, no arcilla.
static func prism(k: MeshKit, profile: Array, sides: int, turn := 0.0) -> void:
	for i in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var nor2 := Vector2(q.y - p.y, p.x - q.x)
		for j in sides:
			var a := turn + TAU * j / sides
			var b := turn + TAU * (j + 1) / sides
			var m := (a + b) * 0.5
			var nor := Vector3(cos(m) * nor2.x, nor2.y, sin(m) * nor2.x)
			var v0 := Vector3(cos(a) * p.x, p.y, sin(a) * p.x)
			var v1 := Vector3(cos(b) * p.x, p.y, sin(b) * p.x)
			var v2 := Vector3(cos(b) * q.x, q.y, sin(b) * q.x)
			var v3 := Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
			if q.x < 0.001:
				var o := k.vert(v0, nor)
				k.vert(v1, nor)
				k.vert(v2, nor)
				k.tri(o, o + 1, o + 2)
			elif p.x < 0.001:
				var o := k.vert(v0, nor)
				k.vert(v2, nor)
				k.vert(v3, nor)
				k.tri(o, o + 1, o + 2)
			else:
				k.quad(v0, v1, v2, v3, nor)

## Hoja o pétalo de dos caras: sale hacia `out`, se levanta `up` y se curva `curl`.
static func leaf(k: MeshKit, at: Vector3, out: Vector3, up: Vector3, long: float, wide: float, curl: float, root: Color, tip: Color, glow := 0.0, steps := 4) -> void:
	var side := out.cross(up).normalized() * wide
	var rows := []
	for i in steps + 1:
		var t := float(i) / steps
		var mid := at + out * long * t * (1.0 - 0.25 * curl * t) + up * long * (sin(t * PI * 0.5) * 0.35 + curl * t * t)
		var w := sin(PI * clampf(0.16 + t * 0.84, 0.0, 1.0))
		rows.append([mid - side * w, mid - up * wide * 0.30 * w, mid + side * w])
	for face in [1.0, -1.0]:
		var o := k.v.size()
		for i in steps + 1:
			var along: Vector3 = rows[mini(i + 1, steps)][1] - rows[maxi(i - 1, 0)][1]
			var nor: Variant = side.cross(along).normalized() * face
			if nor.dot(up) * face < 0.0:
				nor = -nor
			var c := root.lerp(tip, float(i) / steps)
			for j in 3:
				k.color = c
				k.glow = glow * float(i) / steps
				k.vert(rows[i][j], nor + side.normalized() * (j - 1.0) * -0.45 * face)
		for i in steps:
			for j in 2:
				var a := o + i * 3 + j
				k.tri(a, a + 1, a + 3)
				k.tri(a + 1, a + 4, a + 3)

static func _ring(k: MeshKit, at: Vector3, x: Vector3, y: Vector3, r: float, fat: float, segs := 36, sides := 7) -> void:
	k.tube(RaceProps.arc(at, x, y, r, 0, TAU, segs), fat, sides)

## Una valva acanalada, con bandas de crecimiento y borde festoneado. Bisagra en el origen, abre hacia +Z.
## Gemas chicas talladas en la misma superficie que su engarce: no suman dibujos.
## Cada una: [lugar, hacia dónde, radio, largo, color, dos puntas]
static func jewels(k: MeshKit, list: Array, glow := 0.38) -> void:
	var was := k.xf
	for q in list:
		var y: Vector3 = (q[1] as Vector3).normalized()
		var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		k.xf = was * Transform3D(Basis(x, y, x.cross(y)), q[0])
		k.paint(q[4], 0.07, 0.0, glow)
		var r: float = q[2]
		var h: float = q[3]
		prism(k, [Vector2(0.0 if q.size() > 5 and q[5] else r * 0.8, 0.0), Vector2(r, h * 0.32), Vector2(r * 0.9, h * 0.62), Vector2(0, h)], 6)
	k.xf = was

static func valve(k: MeshKit, up: float, r: float, tall: float, tone: Color, inner: Color, glow := 0.0, ribs := 11, fine := 1.0) -> void:
	var nt := int(10 * fine)
	var na := ribs * (4 if fine > 0.8 else 3)
	for side in [1.0, 0.84]:
		var rs := []
		for i in nt + 1:
			var t := float(i) / nt
			var ring := PackedVector3Array()
			for j in na + 1:
				var a := lerpf(-1.35, 1.35, float(j) / na)
				var rib := cos(TAU * j * ribs / na)
				var long := r * t * (1.0 + 0.028 * rib * t) * (1.0 - 0.12 * a * a)
				ring.append(Vector3(sin(a) * long * 0.95, up * side * (tall * sin(t * PI * 0.86) * (1.0 + 0.11 * rib * smoothstep(0.1, 0.7, t)) + 0.03 * r * (1.0 + rib * t)), cos(a) * long))
			rs.append(ring)
		var from := k.v.size()
		k.blink = Vector2.ZERO if side > 0.9 else Vector2(0, -0.9)
		k.paint(tone if side > 0.9 else inner, 0.5 if side > 0.9 else 0.22).rings(rs, false)
		for q in range(from, k.v.size()):
			if (k.n[q].y * up > 0.0) != (side > 0.9):
				k.n[q] = -k.n[q]
			if side > 0.9:
				var j := (q - from) % (na + 1)
				var t := k.v[q].length() / r
				var rib := 0.5 + 0.5 * cos(TAU * j * ribs / na)
				var band := smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(t * 26.0 + sin(j * 0.7)))
				var c := tone.darkened(0.42 * (1.0 - rib)).lerp(tone.lightened(0.45), band * 0.35 * rib).lerp(tone.lightened(0.6), smoothstep(0.88, 1.0, t) * 0.6)
				k.c[q] = Color(c.r, c.g, c.b, glow * (0.3 + 0.7 * rib))
	k.blink = Vector2.ZERO
	ReefModels._fix(k)

# ---------------------------------------------------------------- para todos

## Estrella escondida: metal dorado de dos cantos con una piedra clara en el medio.
static func star() -> Mesh:
	return _once("star", func():
		var k := MeshKit.new()
		for sg in [1.0, -1.0]:
			for i in 10:
				var pts := []
				for q in [i, i + 1]:
					var a: float = TAU * q / 10.0 + PI * 0.5
					var r: float = 0.58 if q % 2 == 0 else 0.27
					pts.append(Vector3(cos(a) * r, sin(a) * r, 0.05 * sg))
					pts.append(Vector3(cos(a) * r * 0.80, sin(a) * r * 0.80, 0.11 * sg))
				var top := Vector3(0, 0, 0.21 * sg)
				k.paint(GOLD.lightened(0.15), 0.25, 0.6, 0.45)
				var n0: Vector3 = (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
				k.quad(pts[0], pts[2], pts[3], pts[1], n0 * (1.0 if n0.z * sg > 0.0 else -1.0))
				var n1: Vector3 = (pts[3] - pts[1]).cross(top - pts[1]).normalized()
				n1 *= 1.0 if n1.z * sg > 0.0 else -1.0
				k.paint(Color("ffd66a"), 0.22, 0.45, 0.60)
				var o := k.vert(pts[1], n1)
				k.vert(pts[3], n1)
				k.vert(top, n1)
				k.tri(o, o + 1, o + 2)
		for i in 10:  # canto
			var a := TAU * i / 10.0 + PI * 0.5
			var b := TAU * (i + 1) / 10.0 + PI * 0.5
			var p := Vector3(cos(a), sin(a), 0) * (0.58 if i % 2 == 0 else 0.27)
			var q := Vector3(cos(b), sin(b), 0) * (0.27 if i % 2 == 0 else 0.58)
			k.paint(GOLD, 0.3, 0.6, 0.40)
			k.quad(p + Vector3(0, 0, 0.05), q + Vector3(0, 0, 0.05), q - Vector3(0, 0, 0.05), p - Vector3(0, 0, 0.05), (p + q).normalized())
		jewels(k, [[Vector3(0, 0, -0.30), Vector3.BACK, 0.13, 0.60, Color("fff0b0"), true]])
		return k.commit(CrystalKit.relic("valle")))

## Marca de "acá, de a dos": dos medias lunas de piedra con vidrio violeta y un par de huellas a cada lado.
static func duo() -> Mesh:
	return _once("duo", func():
		var k := MeshKit.new()
		for sd in [-1.0, 1.0]:
			var from := 0.16 if sd > 0.0 else PI + 0.16
			for q in [[1.90, 1.60, 0.055, Color("8d86a0"), 0.9, 0.0], [1.82, 1.68, 0.085, VIOLET, 0.2, 0.75]]:  # piedra y, encima, la luz
				k.paint(q[3], q[4], 0.0, q[5])
				var trim: float = 0.05 if q[5] > 0.0 else 0.0
				for i in 16:
					var a: float = lerpf(from + trim, from + PI - 0.32 - trim, i / 16.0)
					var b: float = lerpf(from + trim, from + PI - 0.32 - trim, (i + 1) / 16.0)
					var da := Vector3(cos(a), 0, sin(a))
					var db := Vector3(cos(b), 0, sin(b))
					var y := Vector3(0, q[2] + 0.03, 0)
					k.quad(da * q[1] + y, db * q[1] + y, db * q[0] + y, da * q[0] + y, Vector3.UP)
					k.quad(da * q[0] + y, db * q[0] + y, db * (q[0] + 0.05), da * (q[0] + 0.05), da + Vector3(0, 0.6, 0))
					k.quad(da * q[1] + y, db * q[1] + y, db * (q[1] - 0.05), da * (q[1] - 0.05), -da + Vector3(0, 0.6, 0))
			for sg in [-1.0, 1.0]:  # huellas de patita: planta y tres dedos
				var at := Vector3(sd * 2.35 + sg * 0.24, 0.07, 0.10 * sg)
				k.paint(VIOLET.lightened(0.15), 0.2, 0.0, 0.70).ball(at, Vector3(0.15, 0.05, 0.19), 12, 6)
				for t in 3:
					k.ball(at + Vector3((t - 1) * 0.125, 0.0, 0.25 - 0.045 * absf(t - 1.0)), Vector3(0.055, 0.045, 0.07), 8, 5)
		return k.commit(CrystalKit.relic("valle")))

# ---------------------------------------------------------------- capítulo 1

## Luz perdida: una semilla de cristal con dos aros finos y pétalos de luz.
static func wisp() -> Mesh:
	return _once("wisp", func():
		var k := MeshKit.new()
		k.paint(GOLD, 0.25, 0.9, 0.25)
		for i in 2:
			_ring(k, Vector3.ZERO, Vector3(cos(i * PI * 0.5), 0.3, sin(i * PI * 0.5)).normalized(), Vector3(-0.25, 1, 0.1 * i).normalized(), 0.42 + 0.05 * i, 0.018, 24, 5)
		k.paint(Color("fff3c4"), 0.25)
		for i in 5:
			var a := TAU * i / 5.0
			leaf(k, Vector3(cos(a) * 0.10, -0.24, sin(a) * 0.10), Vector3(cos(a), 0.15, sin(a)).normalized(), Vector3.UP, 0.46, 0.13, 0.55, Color("ffc95a"), Color("fff6d2"), 0.75, 3)
		return CrystalKit.set_into(k.commit(CrystalKit.relic("valle")), [[Vector3(0, -0.34, 0), Vector3.UP, 0.19, 0.74, Color("ffd45e"), true]], CrystalKit.lamp()))

## Farol del camino: basa de piedra tallada, fuste, jaula de hierro y adentro un cristal que se enciende.
static func lantern(lit: bool) -> Mesh:
	return _once("lantern%s" % lit, func():
		var k := MeshKit.new()
		var stone := Color("8a90a4")
		k.paint(stone.darkened(0.12), 0.92)
		prism(k, [Vector2(0.80, -0.35), Vector2(0.80, 0.10), Vector2(0.74, 0.17), Vector2(0.58, 0.17)], 8)
		k.paint(stone, 0.92)
		prism(k, [Vector2(0.58, 0.17), Vector2(0.56, 0.36), Vector2(0.48, 0.44), Vector2(0.27, 0.50), Vector2(0.22, 0.62), Vector2(0.18, 1.52), Vector2(0.23, 1.58), Vector2(0.23, 1.66), Vector2(0.46, 1.86), Vector2(0.52, 1.90), Vector2(0.52, 1.99), Vector2(0.0, 2.0)], 8)
		k.paint(GOLD, 0.3, 0.85)
		prism(k, [Vector2(0.24, 0.62), Vector2(0.27, 0.66), Vector2(0.27, 0.72), Vector2(0.23, 0.76)], 8)
		k.paint(IRON, 0.4, 0.9)
		for i in 4:  # rejas que se comban y ménsulas
			var a := TAU * i / 4.0 + PI / 4.0
			var d := Vector3(cos(a), 0, sin(a))
			k.tube([d * 0.40 + Vector3(0, 1.98, 0), d * 0.50 + Vector3(0, 2.36, 0), d * 0.40 + Vector3(0, 2.78, 0)], 0.032, 5)
			k.tube([d * 0.20 + Vector3(0, 1.36, 0), d * 0.40 + Vector3(0, 1.48, 0), d * 0.44 + Vector3(0, 1.82, 0)], [0.022, 0.026, 0.022], 5)
		for y in [2.02, 2.36, 2.76]:
			_ring(k, Vector3(0, y, 0), Vector3.RIGHT, Vector3.BACK, 0.42 if y != 2.36 else 0.50, 0.024, 16, 5)
		prism(k, [Vector2(0.86, 2.70), Vector2(0.90, 2.76), Vector2(0.56, 2.96), Vector2(0.24, 3.28), Vector2(0.13, 3.34)], 8)  # techito
		prism(k, [Vector2(0.20, 2.72), Vector2(0.86, 2.70)], 8)
		k.paint(GOLD, 0.3, 0.85).lathe([Vector2(0.13, 3.33), Vector2(0.16, 3.38), Vector2(0.06, 3.46), Vector2(0.11, 3.54), Vector2(0.0, 3.66)], 10)
		var c := Color("ffa63c") if lit else Color("8c98b8")
		var tips := [[Vector3(0, 1.99, 0), Vector3.UP, 0.17, 0.66, c]]
		for i in 4:
			var a := i * 1.7
			tips.append([Vector3(cos(a) * 0.12, 1.98, sin(a) * 0.12), Vector3(cos(a) * 0.6, 1, sin(a) * 0.6), 0.09, 0.34 + 0.05 * (i % 2), c])
		if not (lit):  # apagado: sin luz adentro no hace falta el cristal caro
			jewels(k, tips, 0.05)
			return k.commit(CrystalKit.relic("valle"))
		return CrystalKit.set_into(k.commit(CrystalKit.relic("valle")), tips, CrystalKit.lamp()))

## Perla en su concha abierta.
static func pearl() -> Mesh:
	return _once("pearl", func():
		var k := MeshKit.new()
		k.xf = Transform3D(Basis(), Vector3(0, 0.12, -0.55))
		valve(k, -1.0, 1.25, 0.20, Color("e07fae"), Color("ffe3ee"), 0.0, 9, 0.7)
		k.xf = Transform3D(Basis(Vector3.RIGHT, -1.05), Vector3(0, 0.05, -0.55))
		valve(k, 1.0, 1.25, 0.34, Color("e07fae"), Color("ffe3ee"), 0.0, 9, 0.7)
		k.xf = Transform3D.IDENTITY
		k.paint(Color("f29ab4"), 0.4).ball(Vector3(0, 0.0, 0.02), Vector3(0.52, 0.13, 0.42), 16, 7)  # almohadita
		k.blink = Vector2(0, -1.0)
		k.paint(Color("f6dfe8"), 0.10, 0.0, 0.10).ball(Vector3(0, 0.33, 0.02), Vector3.ONE * 0.33, 20, 13)
		return k.commit(CrystalKit.relic("mar")))

## Frutas de dragón. Se distinguen por color y por silueta: roja redonda con escamas abiertas,
## azul alargada con escamas apretadas, amarilla achatada con gajos.
static func fruit(kind := 0) -> Mesh:
	return _once("fruit%d" % kind, func():
		var k := MeshKit.new()
		var main: Color = [Color("ff2f3c"), Color("2a6fff"), Color("ffd61e")][kind]
		var deep: Color = [Color("a80f3a"), Color("2a22b0"), Color("f0a800")][kind]
		var tip: Color = [Color("ffd98a"), Color("a8f0ff"), Color("fff6b0")][kind]
		var fat: Vector3 = [Vector3(0.56, 0.60, 0.56), Vector3(0.43, 0.76, 0.43), Vector3(0.82, 0.38, 0.82)][kind]
		var mid := Vector3(0, 0.5, 0)
		var rs := []
		var segs := 32 if kind == 2 else 20
		for i in 13:
			var t := PI * i / 12.0
			var ring := PackedVector3Array()
			for j in segs:
				var a := TAU * j / segs
				var w := sin(t) * (1.0 - (0.13 * absf(cos(a * 4.0)) if kind == 2 else 0.0)) * (1.0 + 0.10 * cos(t))
				ring.append(mid + Vector3(cos(a) * w * fat.x, -cos(t) * fat.y * (0.82 if kind == 2 and i > 9 else 1.0), sin(a) * w * fat.z))
			rs.append(ring)
		k.paint(main, 0.28, 0.0, 0.05).rings(rs)
		for i in k.v.size():
			var h := clampf((k.v[i].y - mid.y) / fat.y * 0.5 + 0.5, 0.0, 1.0)
			var g := deep.lerp(main, smoothstep(0.0, 0.55, h)).lerp(tip, smoothstep(0.75, 1.0, h) * 0.35)
			if kind == 2:
				g = g.lerp(deep, 0.75 * (1.0 - smoothstep(0.62, 0.75, Vector2(k.v[i].x, k.v[i].z).length() / maxf(0.01, sqrt(maxf(0.0, 1.0 - pow((k.v[i].y - mid.y) / fat.y, 2.0))) * fat.x) - 0.17)))
			k.c[i] = Color(g.r, g.g, g.b, 0.07)
		k.paint(main, 0.35)
		if kind < 2:
			var rows := 3 if kind == 0 else 4
			for row in rows:
				var y := lerpf(-0.45, 0.62, float(row) / (rows - 1))
				var many := 5 if kind == 0 else 6
				for i in many:
					var a := TAU * (i + 0.5 * (row % 2)) / many
					var w := sqrt(1.0 - y * y)
					var d := Vector3(cos(a), 0, sin(a))
					var out := (d * (0.42 if kind == 0 else 0.24) + Vector3(0, 0.55 + y * 0.25, 0)).normalized()
					leaf(k, mid + Vector3(d.x * w * fat.x, y * fat.y, d.z * w * fat.z) * 1.0 - out * 0.05, out, (d + Vector3(0, 0.2, 0)).normalized(), 0.30 if kind == 0 else 0.38, 0.17, 0.25 if kind == 0 else 0.10, main.lightened(0.05), tip, 0.10, 3)
		k.paint(Color("3f9a4a"), 0.5)
		for i in 7:  # corona de hojitas y cabo
			var a := i * 2.4
			leaf(k, mid + Vector3(cos(a) * 0.05, fat.y * 0.93, sin(a) * 0.05), Vector3(cos(a), 0.5 + 0.25 * (i % 2), sin(a)).normalized(), Vector3.UP, 0.46 if kind < 2 else 0.26, 0.10, 0.35, Color("2f7f42"), Color("a8e06a"), 0.0, 3)
		k.paint(Color("7a5a3a"), 0.8).tube([mid + Vector3(0, fat.y * 0.9, 0), mid + Vector3(0.03, fat.y + 0.16, 0), mid + Vector3(0.10, fat.y + 0.27, 0.02)], [0.05, 0.04, 0.05], 6)
		return k.commit(CrystalKit.relic("valle")))

## Flor que canta: pétalos de verdad en tres vueltas y un corazón de cristal de su nota.
static func pad(i: int) -> Mesh:
	return _once("pad%d" % i, func():
		var k := MeshKit.new()
		var c: Color = AdventureModels.NOTES[i]
		k.paint(Color("3f8a48"), 0.6)
		for q in 7:
			var a := TAU * (q + 0.3) / 7.0
			leaf(k, Vector3(cos(a) * 0.4, 0.02, sin(a) * 0.4), Vector3(cos(a), 0.02, sin(a)), Vector3.UP, 1.45, 0.34, 0.02, Color("2c6a3c"), Color("7cc05a"), 0.0, 3)
		k.paint(Color("4f9a4c"), 0.7).lathe([Vector2(1.0, -0.3), Vector2(0.95, 0.12), Vector2(0.5, 0.26), Vector2(0, 0.28)], 14)
		k.paint(c, 0.34)
		for ring in 3:
			var many := 9 - ring * 2
			for q in many:
				var a := TAU * (q + ring * 0.5) / many
				var d := Vector3(cos(a), 0, sin(a))
				leaf(k, d * 0.28 + Vector3(0, 0.20 + 0.05 * ring, 0), (d + Vector3(0, 0.05 + 0.20 * ring, 0)).normalized(), Vector3.UP, 1.42 - 0.34 * ring, 0.46 - 0.10 * ring, 0.10 + 0.10 * ring, c.darkened(0.42), c.lerp(Color.WHITE, 0.16 * ring), 0.36, 4)
		k.paint(Color("ffe9a0"), 0.5, 0.0, 0.35)
		for q in 10:
			var a := q * 2.4
			k.ball(Vector3(cos(a) * 0.32, 0.46 + 0.03 * (q % 3), sin(a) * 0.32), Vector3.ONE * 0.055, 6, 4)
		jewels(k, [[Vector3(0, 0.18, 0), Vector3.UP, 0.20, 0.56, c.lerp(Color.WHITE, 0.15), true]])
		return k.commit(CrystalKit.relic("valle")))

## Aro del vuelo: metal dorado con facetas y piedras de cristal engarzadas.
static func hoop() -> Mesh:
	return _once("hoop", func():
		var k := MeshKit.new()
		k.paint(Color("ffcf52"), 0.25, 0.8, 0.40)
		_ring(k, Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.3, 0.15, 44, 7)
		k.paint(Color("fff0b8"), 0.2, 0.3, 0.75)
		_ring(k, Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.13, 0.045, 44, 4)
		var tips := []
		for i in 10:
			var a := TAU * i / 10.0
			var d := Vector3(cos(a), sin(a), 0)
			k.paint(GOLD, 0.3, 0.9, 0.12).lathe_at(d * 3.36, d, [Vector2(0.26, -0.1), Vector2(0.24, 0.10), Vector2(0.17, 0.16)], 8)
			tips.append([d * 3.42, d, 0.19, 0.72 if i % 2 == 0 else 0.46, Color("7de8ff") if i % 2 == 0 else Color("fff0a0"), true])
		jewels(k, tips)
		return k.commit(CrystalKit.relic("valle")))

# ---------------------------------------------------------------- capítulo 2

## Coral farol. Dormido: brazos cerrados sobre un cristal apagado. Despierto: se abre y alumbra.
static func coral_lamp(v: int, lit: bool) -> Mesh:
	return _once("coral%d%s" % [v % 6, lit], func():
		var k := MeshKit.new()
		var c: Color = ReefModels.TONES[v % 6]
		var skin := c if lit else c.lerp(Color("4c587a"), 0.72)
		k.paint(skin.darkened(0.45), 0.9).lathe([Vector2(0.40, -0.55), Vector2(0.24, -0.25), Vector2(0.27, -0.05), Vector2(0.44, 0.08), Vector2(0.40, 0.16), Vector2(0.0, 0.14)], 14)
		for i in 9:  # percebes y ramitas en el pie
			var a := i * 2.4
			k.paint(skin.darkened(0.25).lightened(0.1 * (i % 3)), 0.8).lathe_at(Vector3(cos(a) * 0.30, -0.42 + 0.045 * i, sin(a) * 0.30), Vector3(cos(a), 0.5, sin(a)), [Vector2(0.09, 0), Vector2(0.06, 0.12), Vector2(0.03, 0.10), Vector2(0, 0.05)], 6)
		for ring in 2:
			var many := 9 if ring == 0 else 6
			for i in many:
				var a := TAU * (i + ring * 0.5) / many
				var d := Vector3(cos(a), 0, sin(a))
				var from := k.v.size()
				var path: Array
				if lit:
					var out := 1.02 if ring == 0 else 0.66
					path = [d * 0.30 + Vector3(0, 0.05, 0), d * out * 0.68 + Vector3(0, 0.22 + 0.22 * ring, 0), d * out + Vector3(0, 0.60 + 0.24 * ring, 0), d * out * 0.92 + Vector3(0, 0.90 + 0.24 * ring, 0)]
				else:
					path = [d * 0.30 + Vector3(0, 0.05, 0), d * (0.46 - 0.1 * ring) + Vector3(0, 0.40, 0), d * 0.30 + Vector3(0, 0.78, 0), d * 0.10 + Vector3(0, 0.98 + 0.08 * ring, 0)]
				k.paint(skin, 0.45)
				k.smooth_tube(path, [0.13, 0.115, 0.085, 0.02], 7, 3)
				for q in range(from, k.v.size()):
					var t := smoothstep(0.1, 1.05, k.v[q].y)
					var g := skin.darkened(0.25).lerp(skin.lightened(0.40 if lit else 0.55), t)
					k.c[q] = Color(g.r, g.g, g.b, 0.30 + 0.70 * t if lit else 0.0)
		var tint := c.lerp(Color("fff0b0"), 0.35) if lit else c.lerp(Color("66708c"), 0.55)
		var tips := [[Vector3(0, 0.05, 0), Vector3.UP, 0.20, 0.92 if lit else 0.74, tint]]
		for i in 4:
			var a := i * 1.6 + 0.4
			tips.append([Vector3(cos(a) * 0.12, 0.06, sin(a) * 0.12), Vector3(cos(a) * 0.5, 1, sin(a) * 0.5), 0.10, 0.44 + 0.07 * (i % 2), tint])
		if not (lit):  # apagado: sin luz adentro no hace falta el cristal caro
			jewels(k, tips, 0.05)
			return k.commit(CrystalKit.relic("mar"))
		return CrystalKit.set_into(k.commit(CrystalKit.relic("mar")), tips, CrystalKit.lamp()))

## Luz guardada en la almeja: perla encendida entre aros de oro viejo.
static func orb() -> Mesh:
	return _once("orb", func():
		var k := MeshKit.new()
		k.blink = Vector2(0, -1.0)
		k.paint(Color("ffdf9a"), 0.12, 0.0, 0.40).ball(Vector3.ZERO, Vector3.ONE * 0.33, 22, 15)
		k.blink = Vector2.ZERO
		for i in 3:
			var x := Vector3.RIGHT.rotated(Vector3(0.3, 1, 0.2 * i).normalized(), i * 1.05)
			k.paint(GOLD.lightened(0.1), 0.28, 0.6, 0.38)
			_ring(k, Vector3.ZERO, x, Vector3(0.12 * (i - 1), 1, 0).normalized(), 0.60 - 0.05 * i, 0.026, 30, 6)
			k.paint(Color("fff2c8"), 0.2, 0.2, 0.6).ball(x * (0.60 - 0.05 * i), Vector3.ONE * 0.05, 8, 5)
		return k.commit(CrystalKit.relic("mar")))

static func shell(top: bool, tone: Color, glow: float) -> Mesh:
	return _once("shell%s%s%.2f" % [top, tone.to_html(), glow], func():
		var k := MeshKit.new()
		valve(k, 1.0 if top else -1.0, 2.1, 0.62, tone, Color("ffe6f0"), glow * 0.45, 13, 1.0)
		return k.commit(CrystalKit.relic("mar")))

## Timón de la ciudad: bronce con cardenillo, cachas de madera y flechas de vidrio para dónde empujar.
static func wheel(sister: bool) -> Mesh:
	return _once("wheel%s" % sister, func():
		var k := MeshKit.new()
		var lamp := VIOLET if sister else Color("5ff0dc")
		k.paint(Color("d9a24e"), 0.32, 0.9)
		_ring(k, Vector3(0, 1.5, 0), Vector3.RIGHT, Vector3.BACK, 3.0, 0.23, 48, 9)
		_ring(k, Vector3(0, 1.5, 0), Vector3.RIGHT, Vector3.BACK, 1.2, 0.17, 28, 8)
		k.paint(Color("c08a3c"), 0.32, 0.9)
		prism(k, [Vector2(0.75, 0.9), Vector2(0.86, 1.06), Vector2(0.86, 1.60), Vector2(0.70, 1.78), Vector2(0.42, 1.86), Vector2(0.36, 2.06), Vector2(0.0, 2.10)], 12)
		for i in 8:
			var a := TAU * i / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			var up := Vector3(0, 1.5, 0)
			k.paint(Color("d9a24e"), 0.32, 0.9).tube([d * 0.6 + up, d * 1.9 + up, d * 3.3 + up], [0.18, 0.12, 0.15], 7)
			k.lathe_at(d * 3.0 + up, Vector3.UP, [Vector2(0.17, 0.18), Vector2(0.15, 0.29), Vector2(0.0, 0.31)], 8)  # remache
			k.paint(Color("6e4428"), 0.72).lathe_at(d * 3.22 + up, d, [Vector2(0.10, 0.0), Vector2(0.17, 0.12), Vector2(0.15, 0.5), Vector2(0.24, 0.86), Vector2(0.17, 1.04), Vector2(0, 1.10)], 9)
			var m := a + PI / 8.0  # chapa con flecha, entre rayo y rayo
			var o := Vector3(cos(m), 0, sin(m)) * 2.1 + Vector3(0, 1.60, 0)
			var f := Vector3(-sin(m), 0, cos(m))
			var s := Vector3(cos(m), 0, sin(m))
			for q in [[0.0, 0.52, Color("a87434"), 0.32, 0.9, 0.0, 0.0], [0.05, 0.40, lamp, 0.15, 0.0, 0.95, 0.03]]:
				k.paint(q[2], q[3], q[4], q[5])
				var z: float = q[1]
				var y := Vector3(0, q[0], 0)
				for sg in [-1.0, 1.0]:  # punta partida en dos brazos
					k.quad(o + y + f * (z * 1.25), o + y + f * (z * 0.45), o + y - f * z * 0.75 + s * sg * z, o + y - f * z * 0.05 + s * sg * z * 1.12, Vector3.UP + s * sg * 0.25)
		k.paint(lamp, 0.15, 0.0, 0.7)
		if sister:
			_ring(k, Vector3(0, 1.74, 0), Vector3.RIGHT, Vector3.BACK, 3.0, 0.085, 48, 6)
		jewels(k, [[Vector3(0, 1.95, 0), Vector3.UP, 0.30, 0.85, lamp, true]])
		return k.commit(CrystalKit.relic("mar")))

## Aro de nácar: coral claro con perlas.
static func pearl_hoop() -> Mesh:
	return _once("pearlhoop", func():
		var k := MeshKit.new()
		k.paint(Color("ffb48c"), 0.8, 0.0, 0.22)
		_ring(k, Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.3, 0.16, 44, 8)
		k.paint(GOLD, 0.28, 0.9, 0.2)
		for i in 14:
			var a := TAU * i / 14.0
			var d := Vector3(cos(a), sin(a), 0)
			k.blink = Vector2(0, -1.0)
			k.paint(Color("f8e2ec"), 0.1, 0.0, 0.40).ball(d * 3.3, Vector3.ONE * (0.33 if i % 2 == 0 else 0.21), 11, 7)
			k.blink = Vector2.ZERO
		return k.commit(CrystalKit.relic("mar")))

# ---------------------------------------------------------------- capítulo 3

const SAND := Color("d9a878")
const TURQ := Color("2fd0c4")

## Gajo del reloj de sol: chapa gruesa con canto, rayos grabados y turquesas engarzadas.
static func piece() -> Mesh:
	return _once("piece", func():
		var k := MeshKit.new()
		k.paint(Color("f0b848"), 0.28, 0.9, 0.10)
		var prof := [Vector2(2.2, 0.0), Vector2(2.2, 0.17), Vector2(2.28, 0.24), Vector2(4.22, 0.24), Vector2(4.3, 0.17), Vector2(4.3, 0.0), Vector2(2.2, 0.0)]
		var at := func(p: Vector2, a: float) -> Vector3: return Vector3(sin(a) * p.x, p.y, cos(a) * p.x - 3.2)
		for i in prof.size() - 1:
			var p: Vector2 = prof[i]
			var q: Vector2 = prof[i + 1]
			for j in 8:
				var a := lerpf(-0.34, 0.34, j / 8.0)
				var b := lerpf(-0.34, 0.34, (j + 1) / 8.0)
				var m := (a + b) * 0.5
				var nor := Vector3(sin(m) * (p.y - q.y), q.x - p.x, cos(m) * (p.y - q.y))
				k.quad(at.call(p, a), at.call(p, b), at.call(q, b), at.call(q, a), nor)
		for sg in [-1.0, 1.0]:  # tapas de los costados
			var nor := Vector3(cos(0.34) * sg, 0, -sin(0.34))
			k.quad(at.call(prof[0], 0.34 * sg), at.call(prof[5], 0.34 * sg), at.call(prof[4], 0.34 * sg), at.call(prof[1], 0.34 * sg), nor)
			k.quad(at.call(prof[1], 0.34 * sg), at.call(prof[4], 0.34 * sg), at.call(prof[3], 0.34 * sg), at.call(prof[2], 0.34 * sg), nor)
		k.paint(Color("fff0b4"), 0.25, 0.7, 0.30)
		for q in [2.45, 4.05]:  # filetes y rayos en relieve
			var path := []
			for j in 9:
				path.append(at.call(Vector2(q, 0.25), lerpf(-0.30, 0.30, j / 8.0)))
			k.tube(path, 0.028, 4)
		for j in 5:
			var a := lerpf(-0.25, 0.25, j / 4.0)
			k.tube([at.call(Vector2(3.62, 0.24), a), at.call(Vector2(3.95, 0.25), a)], [0.05, 0.012], 4)
		k.paint(Color("a87a2c"), 0.35, 0.9).lathe_at(Vector3(0, 0.20, 0.0), Vector3.UP, [Vector2(0.46, 0.0), Vector2(0.44, 0.09), Vector2(0.34, 0.11)], 14)
		jewels(k, [[Vector3(0, -0.02, 0.0), Vector3.UP, 0.34, 0.56, TURQ, true], [Vector3(-0.60, 0.05, 0.42), Vector3.UP, 0.13, 0.34, TURQ, true], [Vector3(0.60, 0.05, 0.42), Vector3.UP, 0.13, 0.34, TURQ, true]])
		return k.commit(CrystalKit.relic("arena")))

## Montículo: arena removida, y asoma el canto de una pieza de oro.
static func mound() -> Mesh:
	return _once("mound", func():
		var k := MeshKit.new()
		var rs := []
		for q in [[1.75, -0.25], [1.45, 0.02], [1.05, 0.24], [0.62, 0.42], [0.25, 0.50], [0.0, 0.51]]:
			var ring := PackedVector3Array()
			for j in 24:
				var a := TAU * j / 24.0
				var w: float = q[0] * (1.0 + 0.10 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 7.0))
				ring.append(Vector3(cos(a) * w, q[1] + 0.03 * sin(a * 5.0 + q[0] * 9.0), sin(a) * w))
			rs.append(ring)
		k.paint(Color("ffe2b4"), 0.96).rings(rs)
		for i in 8:  # terrones
			var a := i * 2.4
			AdventureLook.rock(k, Vector3(cos(a) * (0.9 + 0.09 * i), 0.10, sin(a) * (0.9 + 0.09 * i)), Vector3.ONE * (0.10 + 0.03 * (i % 3)), Color("e8b888"), 0.3, 7, 5, 0.95)
		k.paint(Color("f0b848"), 0.25, 0.9, 0.30)
		k.xf = Transform3D(Basis(Vector3(0.4, 0, 1).normalized(), 0.5) * Basis(Vector3.UP, 0.6), Vector3(0.05, 0.40, 0.05))
		k.box(Vector3(0, 0.10, 0), Vector3(0.62, 0.42, 0.10))
		k.xf = Transform3D.IDENTITY
		jewels(k, [[Vector3(0.10, 0.34, 0.22), Vector3(-0.35, 1, 0.5), 0.12, 0.42, TURQ, true]])
		return k.commit(CrystalKit.relic_wild("arena")))

## Pedestal tallado en gradas: lo comparten la lente, la flor y las bases de los espejos.
static func _pedestal(k: MeshKit, r: float, top: float, stone := SAND) -> void:
	k.paint(stone.darkened(0.10), 0.93)
	prism(k, [Vector2(r, -0.3), Vector2(r, 0.20), Vector2(r * 0.94, 0.27), Vector2(r * 0.80, 0.27)], 8, PI / 8.0)
	k.paint(stone, 0.93)
	prism(k, [Vector2(r * 0.80, 0.27), Vector2(r * 0.80, 0.40), Vector2(r * 0.74, 0.46), Vector2(r * 0.60, 0.46), Vector2(r * 0.52, top - 0.32), Vector2(r * 0.72, top - 0.14), Vector2(r * 0.78, top - 0.12), Vector2(r * 0.78, top), Vector2(0, top)], 8, PI / 8.0)
	k.paint(GOLD, 0.3, 0.9)
	prism(k, [Vector2(r * 0.60, 0.46), Vector2(r * 0.62, 0.50), Vector2(r * 0.61, 0.58), Vector2(r * 0.57, 0.60)], 8, PI / 8.0)
	prism(k, [Vector2(r * 0.785, top - 0.10), Vector2(r * 0.81, top - 0.075), Vector2(r * 0.785, top - 0.03)], 8, PI / 8.0)

## De acá sale la luz (lente: sol de cristal en aros) o acá tiene que llegar (flor de cristal).
static func source(lens: bool, lit := true) -> Mesh:
	return _once("source%s%s" % [lens, lit], func():
		var k := MeshKit.new()
		_pedestal(k, 1.15, 1.2)
		var tips := []
		if lens:
			k.paint(GOLD, 0.26, 0.9, 0.10)
			for i in 3:
				var a := i * PI / 3.0
				_ring(k, Vector3(0, 1.95, 0), Vector3(cos(a), 0, sin(a)), Vector3.UP, 0.80 - 0.04 * i, 0.045, 30, 6)
			k.tube([Vector3(0, 1.15, 0), Vector3(0, 1.36, 0)], [0.16, 0.05], 8)
			for i in 10:
				var y := 1.0 - 2.0 * (i + 0.5) / 10.0
				var w := sqrt(1.0 - y * y)
				var d := Vector3(cos(i * 2.4) * w, y, sin(i * 2.4) * w)
				tips.append([Vector3(0, 1.95, 0) + d * 0.06, d, 0.17, 0.60, Color("ffd878")])
		else:
			k.paint(GOLD.darkened(0.1), 0.3, 0.9).lathe([Vector2(0.44, 1.18), Vector2(0.50, 1.28), Vector2(0.36, 1.34), Vector2(0.0, 1.35)], 12)
			for ring in 2:
				var many := 7 if ring == 0 else 5
				for i in many:
					var a := TAU * (i + 0.5 * ring) / many
					var d := Vector3(cos(a), 0, sin(a))
					var open := (0.95 - 0.45 * ring) if lit else (0.24 - 0.12 * ring)
					tips.append([Vector3(0, 1.22, 0) + d * (0.24 - 0.10 * ring), d * open + Vector3.UP, 0.19 - 0.03 * ring, 1.22 - 0.20 * ring, Color("ffbf4a").lerp(Color("ff8f6a"), 0.4 * ring) if lit else Color("8f9cc4")])
			tips.append([Vector3(0, 1.22, 0), Vector3.UP, 0.15, 1.05 if lit else 0.8, Color("fff0b8") if lit else Color("a8b4d8")])
		if lens or not lit:  # la lente va adentro de la jaula y lo apagado no tiene luz: alcanza con la gema barata
			jewels(k, tips, 0.70 if lens else 0.05)
			return k.commit(CrystalKit.relic("arena"))
		return CrystalKit.set_into(k.commit(CrystalKit.relic("arena")), tips, CrystalKit.lamp()))

static func mirror_base() -> Mesh:
	return _once("mirrorbase", func():
		var k := MeshKit.new()
		k.paint(SAND.darkened(0.08), 0.93)
		prism(k, [Vector2(1.06, -0.25), Vector2(1.06, 0.18), Vector2(0.99, 0.26), Vector2(0.80, 0.26), Vector2(0.76, 0.40), Vector2(0.54, 0.46), Vector2(0.50, 0.60), Vector2(0.0, 0.60)], 12)
		k.paint(GOLD, 0.3, 0.9).lathe([Vector2(0.52, 0.56), Vector2(0.56, 0.63), Vector2(0.44, 0.72), Vector2(0.24, 0.76), Vector2(0, 0.77)], 18)
		for i in 12:
			var a := TAU * (i + 0.5) / 12.0
			k.paint(TURQ, 0.2, 0.0, 0.35).ball(Vector3(cos(a) * 0.89, 0.265, sin(a) * 0.89), Vector3(0.07, 0.045, 0.07), 7, 4)
		return k.commit(CrystalKit.relic_wild("arena")))

## Disco del espejo: marco de sol, biselado de los dos lados. Gira alrededor de Y.
static func mirror_face() -> Mesh:
	return _once("mirrorface", func():
		var k := MeshKit.new()
		var c := Vector3(0, 1.9, 0)
		k.paint(GOLD.lightened(0.1), 0.26, 0.7, 0.30)
		_ring(k, c, Vector3.RIGHT, Vector3.UP, 1.13, 0.12, 32, 6)
		k.paint(Color("fff0b4"), 0.24, 0.8, 0.18)
		for sg in [-1.0, 1.0]:
			_ring(k, c + Vector3(0, 0, 0.07 * sg), Vector3.RIGHT, Vector3.UP, 1.06, 0.03, 32, 3)
		k.paint(GOLD.lightened(0.1), 0.26, 0.7, 0.30)
		for i in 16:  # rayos chatos, uno largo y uno corto
			var a := TAU * i / 16.0
			var d := Vector3(cos(a), sin(a), 0)
			var s := Vector3(-sin(a), cos(a), 0) * (0.13 if i % 2 == 0 else 0.08)
			var tip := c + d * (1.62 if i % 2 == 0 else 1.42)
			for sg in [-1.0, 1.0]:
				var ridge := c + d * 1.2 + Vector3(0, 0, 0.09 * sg)
				for h in [-1.0, 1.0]:
					var o := k.vert(c + d * 1.18 + s * h, Vector3(0, 0, sg) + s.normalized() * h * 0.6)
					k.vert(tip, Vector3(0, 0, sg) + s.normalized() * h * 0.6)
					k.vert(ridge, Vector3(0, 0, sg) + s.normalized() * h * 0.6)
					k.tri(o, o + 1, o + 2)
		k.paint(GOLD.darkened(0.12), 0.3, 0.9).lathe_at(Vector3(0, 0.62, 0), Vector3.UP, [Vector2(0.30, 0), Vector2(0.16, 0.10), Vector2(0.12, 0.26), Vector2(0.22, 0.36)], 10)
		k.paint(Color("dfe8f4"), 0.08, 2.0)  # 2 = vidrio espejado
		for sg in [-1.0, 1.0]:
			var o := k.vert(c + Vector3(0, 0, sg * 0.035), Vector3(0, 0, sg))
			for i in 33:
				var a := TAU * i / 32.0
				k.vert(c + Vector3(cos(a), sin(a), 0) * 1.07 + Vector3(0, 0, sg * 0.03), Vector3(0, 0, sg))
			for i in 32:
				k.tri(o, o + 1 + i, o + 2 + i)
		return k.commit(CrystalKit.relic("arena")))

## Bloque para empujar o treparse: sillar tallado con guarda dorada y signos.
static func block() -> Mesh:
	return _once("block", func():
		var k := MeshKit.new()
		k.paint(SAND.darkened(0.08), 0.93)
		prism(k, [Vector2(2.0, -0.25), Vector2(2.0, 0.24), Vector2(1.92, 0.34), Vector2(1.80, 0.34)], 8)
		k.paint(SAND, 0.93)
		prism(k, [Vector2(1.80, 0.34), Vector2(1.80, 1.02), Vector2(1.90, 1.10), Vector2(1.95, 1.12), Vector2(1.95, 1.23), Vector2(1.88, 1.30), Vector2(0, 1.30)], 8)
		k.paint(GOLD, 0.3, 0.9)
		prism(k, [Vector2(1.81, 0.62), Vector2(1.86, 0.66), Vector2(1.86, 0.78), Vector2(1.81, 0.82)], 8)
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			k.paint(TURQ, 0.2, 0.0, 0.30).lathe_at(Vector3(cos(a), 0, sin(a)) * 1.72 + Vector3(0, 0.72, 0), Vector3(cos(a), 0, sin(a)), [Vector2(0.15, 0.0), Vector2(0.12, 0.05), Vector2(0, 0.07)], 6)
		return k.commit(CrystalKit.relic_wild("arena")))

## Losa que se pisa. Dorada: se apaga sola. Violeta con huellas: hay que quedarse.
static func plate(lit: bool, stay: bool) -> Mesh:
	return _once("plate%s%s" % [lit, stay], func():
		var k := MeshKit.new()
		var on := VIOLET if stay else Color("ffae38")
		k.paint(SAND.darkened(0.05), 0.93)
		prism(k, [Vector2(1.74, -0.1), Vector2(1.74, 0.06), Vector2(1.68, 0.11), Vector2(1.56, 0.11)], 16)
		k.paint(GOLD, 0.28, 0.9, 0.05).lathe([Vector2(1.58, 0.05), Vector2(1.56, 0.16), Vector2(1.48, 0.19), Vector2(1.40, 0.15), Vector2(1.38, 0.05)], 32)
		for i in 32:  # vidrio tallado en gajos: cada uno mira para otro lado
			var a := TAU * i / 32.0
			var b := TAU * (i + 1) / 32.0
			var m := (a + b) * 0.5
			var c := on.lightened(0.10 * (i % 3)) if lit else on.darkened(0.50 - 0.07 * (i % 3))
			k.paint(c, 0.14, 0.0, (0.50 + 0.10 * (i % 2)) if lit else 0.10)
			var n0 := Vector3(cos(m + (0.8 if i % 2 == 0 else -0.8)) * 0.22, 1, sin(m + (0.8 if i % 2 == 0 else -0.8)) * 0.22)
			k.quad(Vector3(cos(a), 0, sin(a)) * 0.62 + Vector3(0, 0.15, 0), Vector3(cos(b), 0, sin(b)) * 0.62 + Vector3(0, 0.15, 0), Vector3(cos(b), 0, sin(b)) * 1.40 + Vector3(0, 0.11, 0), Vector3(cos(a), 0, sin(a)) * 1.40 + Vector3(0, 0.11, 0), n0)
		k.paint(GOLD, 0.28, 0.9, 0.10)
		_ring(k, Vector3(0, 0.15, 0), Vector3.RIGHT, Vector3.BACK, 0.62, 0.035, 24, 5)
		k.paint(on if lit else on.darkened(0.35), 0.14, 0.0, 0.75 if lit else 0.20)
		prism(k, [Vector2(0.60, 0.13), Vector2(0.42, 0.19), Vector2(0, 0.20)], 12)
		k.paint(Color("fff6d8"), 0.2, 0.0, 0.85 if lit else 0.40)
		if stay:
			for sg in [-1.0, 1.0]:  # huellas de patita
				var at := Vector3(sg * 0.22, 0.21, -0.06)
				k.ball(at, Vector3(0.13, 0.04, 0.17), 12, 6)
				for t in 3:
					k.ball(at + Vector3((t - 1) * 0.105, 0, 0.22 - 0.04 * absf(t - 1.0)), Vector3(0.045, 0.035, 0.06), 7, 5)
		else:
			for i in 8:  # solcito
				var a := TAU * i / 8.0
				k.tube([Vector3(cos(a) * 0.20, 0.21, sin(a) * 0.20), Vector3(cos(a) * 0.42, 0.205, sin(a) * 0.42)], [0.04, 0.012], 5)
			k.ball(Vector3(0, 0.20, 0), Vector3(0.15, 0.05, 0.15), 12, 6)
		return k.commit(CrystalKit.relic("arena")))

## Reloj de sol: plataforma de losas con canaletas de oro y aguja.
static func dial() -> Mesh:
	return _once("dial", func():
		var k := MeshKit.new()
		k.paint(SAND.darkened(0.08), 0.93)
		prism(k, [Vector2(5.0, -0.8), Vector2(5.0, 0.12), Vector2(4.90, 0.20), Vector2(4.62, 0.22)], 32)
		for ring in [[4.62, 2.10, 16], [2.10, 0.0, 8]]:  # losas, cada una con su tono
			for i in ring[2]:
				var a: float = TAU * i / ring[2] + 0.004
				var steps := 4
				k.paint(SAND.darkened(0.13 * fposmod(i * 0.37, 1.0)), 0.93)
				for s in steps:
					var t0: float = a + (TAU / ring[2] - 0.012) * s / steps
					var t1: float = a + (TAU / ring[2] - 0.012) * (s + 1) / steps
					var o := k.vert(Vector3(cos(t0) * ring[0], 0.24, sin(t0) * ring[0]), Vector3.UP)
					k.vert(Vector3(cos(t1) * ring[0], 0.24, sin(t1) * ring[0]), Vector3.UP)
					k.vert(Vector3(cos(t1) * ring[1], 0.26, sin(t1) * ring[1]), Vector3.UP)
					k.vert(Vector3(cos(t0) * ring[1], 0.26, sin(t0) * ring[1]), Vector3.UP)
					k.tri(o, o + 1, o + 2)
					if ring[1] > 0.0:
						k.tri(o, o + 2, o + 3)
		k.paint(GOLD, 0.3, 0.9, 0.05)
		for r0 in [4.45, 2.1]:
			_ring(k, Vector3(0, 0.27, 0), Vector3.RIGHT, Vector3.BACK, r0, 0.07, 48, 5)
		for i in 8:
			var a := TAU * i / 8.0 + PI / 8.0
			k.tube([Vector3(cos(a) * 2.1, 0.28, sin(a) * 2.1), Vector3(cos(a) * 4.45, 0.28, sin(a) * 4.45)], 0.045, 5)
		prism(k, [Vector2(0.80, 0.25), Vector2(0.76, 0.36), Vector2(0.50, 0.42)], 8)
		k.xf = Transform3D(Basis(Vector3.RIGHT, -0.337), Vector3(0, 0.2, 0))
		prism(k, [Vector2(0.52, 0.0), Vector2(0.36, 0.55), Vector2(0.15, 3.3), Vector2(0.20, 3.38), Vector2(0.10, 3.50)], 6)
		k.xf = Transform3D.IDENTITY
		var up := Vector3(0, 1, -0.35).normalized()
		jewels(k, [[Vector3(0, 0.2, 0) + up * 3.36, up, 0.20, 0.85, Color("ffcf5a"), true]])
		return k.commit(CrystalKit.relic_wild("arena")))

## Aro de la bajada: oro viejo con puntas de cristal turquesa.
static func sun_hoop() -> Mesh:
	return _once("sunhoop", func():
		var k := MeshKit.new()
		k.paint(Color("ffc850"), 0.26, 0.85, 0.30)
		_ring(k, Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.3, 0.14, 48, 7)
		k.paint(Color("fff0b8"), 0.2, 0.3, 0.7)
		_ring(k, Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.14, 0.04, 48, 4)
		var tips := []
		for i in 12:
			var a := TAU * i / 12.0
			var d := Vector3(cos(a), sin(a), 0)
			k.paint(GOLD, 0.3, 0.9, 0.10).lathe_at(d * 3.36, d, [Vector2(0.22, -0.1), Vector2(0.23, 0.08), Vector2(0.16, 0.15)], 7)
			tips.append([d * 3.40, d, 0.17, 0.80 if i % 2 == 0 else 0.52, Color("3fe8d8") if i % 2 == 0 else Color("ffdc80"), false])
		jewels(k, tips)
		return k.commit(CrystalKit.relic("arena")))

## Aguijón: el corazón de cristal que hay que tocar. Racimo rosa engarzado en garras de oro, con la punta hacia +Z.
static func stinger() -> Mesh:
	return _once("stinger", func():
		var k := MeshKit.new()
		k.paint(GOLD, 0.26, 0.9, 0.08)
		_ring(k, Vector3(0, 0, 0.42), Vector3.RIGHT, Vector3.UP, 0.90, 0.12, 24, 7)
		k.lathe_at(Vector3(0, 0, -1.15), Vector3.BACK, [Vector2(0.0, 0.0), Vector2(0.55, 0.10), Vector2(0.78, 0.42), Vector2(0.70, 0.62)], 16)
		for i in 5:  # garras
			var a := TAU * i / 5.0 + 0.3
			var d := Vector3(cos(a), sin(a), 0)
			k.tube([d * 0.66 - Vector3(0, 0, 0.75), d * 1.12 - Vector3(0, 0, 0.1), d * 0.92 + Vector3(0, 0, 0.55), d * 0.62 + Vector3(0, 0, 0.95)], [0.13, 0.12, 0.09, 0.01], 6)
		var tips := [[Vector3(0, 0.12, -0.55), Vector3(0, -0.30, 1), 0.50, 3.05, Color("ff8fd8")]]
		for i in 7:
			var a := TAU * i / 7.0
			var d := Vector3(cos(a), sin(a), 0)
			tips.append([Vector3(0, 0, -0.45) + d * 0.22, d * (0.62 + 0.22 * (i % 2)) + Vector3.BACK, 0.30, 1.45 + 0.22 * (i % 3), Color("ff5fc4").lerp(Color("c86bff"), 0.3 * (i % 3))])
		return CrystalKit.set_into(k.commit(CrystalKit.relic("arena")), tips, CrystalKit.alive()))
