## Mallas de la ambientación navideña (casas, pinos, faroles, árbol gigante, muñecos...).
## Cada función devuelve una malla de una superficie, con la base en y = 0.
class_name RaceProps
extends RefCounted

const RED := Color("c8142b")
const WHITE := Color("f4f1ea")
const GREEN := Color("0f6b3a")
const GOLD := Color("e8b04a")
const WOOD := Color("4a2f20")
const DARK_WOOD := Color("2c1b13")
const WARM := Color("ffb45e")
const BULBS := [Color("ff2a2a"), Color("ffc53a"), Color("2bff6a"), Color("3a8bff"), Color("ff5ad1")]

static var _done := {}

static func _once(key: String, make: Callable) -> Mesh:
	if not _done.has(key):
		_done[key] = make.call()
	return _done[key]

static func arc(center: Vector3, u: Vector3, w: Vector3, r: float, from: float, to: float, steps: int) -> Array:
	var out := []
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		out.append(center + (u * cos(a) + w * sin(a)) * r)
	return out

## Guirnalda que cuelga de a hasta b, con una lamparita cada spacing metros.
static func garland(k: MeshKit, a: Vector3, b: Vector3, sag: float, spacing := 0.8, size := 0.075, colors: Array = BULBS, seed_i := 0) -> void:
	var path := []
	for i in 9:
		var t := i / 8.0
		path.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	k.blink = Vector2.ZERO
	k.paint(Color("10140f"), 0.8).tube(path, 0.014, 4)
	var count := maxi(2, int(a.distance_to(b) / spacing))
	for i in count:
		var t := (i + 0.5) / count
		var p := a.lerp(b, t) + Vector3.DOWN * (sag * 4.0 * t * (1.0 - t) + size * 1.2)
		k.blink = Vector2(fmod((i + seed_i) * 0.37, 1.0), 0.55)
		k.paint(colors[(i + seed_i) % colors.size()], 0.3, 0.0, 0.85).bulb(p, size)
	k.blink = Vector2.ZERO

static func pine(detail: int, variant := 0) -> Mesh:
	return _once("pine%d_%d" % [detail, variant], func():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + variant
		var k := MeshKit.new()
		var height := 8.0
		k.paint(DARK_WOOD, 0.9)
		k.glow = 0.0
		k.lathe([Vector2(0.24, -0.4), Vector2(0.2, 1.0), Vector2(0.06, height * 0.8)], 6)
		var tiers := 11 if detail > 0 else 6
		var fronds := 13 if detail > 0 else 7
		for t in tiers:
			var f := float(t) / tiers
			var y := 0.9 + f * (height - 1.3)
			var reach := 2.35 * pow(1.0 - f, 0.85) + 0.18
			var m := maxi(5, int(fronds * (1.0 - f * 0.5)))
			var off := rng.randf() * TAU
			for j in m:
				var a := off + TAU * (j + rng.randf_range(-0.22, 0.22)) / m
				var d := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-d.z, 0, d.x)
				var len_j := reach * rng.randf_range(0.82, 1.1)
				var w := len_j * 0.36 * (13.0 / fronds)
				var droop := len_j * rng.randf_range(0.34, 0.5)
				# Rama: lomo que baja y se levanta en la punta, con los bordes caídos.
				var spine := [Vector3(0, y + 0.42, 0), d * len_j * 0.5 + Vector3(0, y + 0.18 - droop * 0.4, 0), d * len_j + Vector3(0, y - droop * 0.8, 0)]
				var green := Color("0d3324").lerp(Color("1d5a3c"), rng.randf())
				var o := k.v.size()
				for i in 3:
					var ww: float = [0.25, 1.0, 0.0][i] * w
					k.color = green.darkened(0.45 * (1.0 - i * 0.5))
					k.glow = [0.15, 0.62, 0.72][i]  # alfa = cuánta nieve agarra
					k.vert(spine[i] - side * ww + Vector3.DOWN * ww * 0.55, (Vector3.UP * 0.8 + d * 0.4 - side * 0.8))
					k.vert(spine[i], Vector3.UP + d * 0.45)
					k.vert(spine[i] + side * ww + Vector3.DOWN * ww * 0.55, (Vector3.UP * 0.8 + d * 0.4 + side * 0.8))
				for i in 2:
					for q in 2:
						var b := o + i * 3 + q
						k.tri(b, b + 1, b + 3)
						k.tri(b + 1, b + 4, b + 3)
		return k.commit(RaceLook.shader_mat("pine")))

static func _window(k: MeshKit, c: Vector3, right: Vector3, out: Vector3, w: float, h: float, lit: bool) -> void:
	var up := Vector3.UP
	var pane := Color("ffb14f") if lit else Color("1c2738")
	var o := c + out * 0.03
	# Vidrio en 2 tonos: más claro abajo, como si hubiera una lámpara adentro.
	for part in 2:
		var y0 := -h * 0.5 + part * h * 0.5
		k.paint(pane if part == 0 else pane.darkened(0.22), 0.12, 0.0, (0.42 if part == 0 else 0.26) if lit else 0.0)
		k.quad(o - right * w * 0.5 + up * y0, o + right * w * 0.5 + up * y0, o + right * w * 0.5 + up * (y0 + h * 0.5), o - right * w * 0.5 + up * (y0 + h * 0.5), out)
	k.paint(WHITE, 0.6)
	var b := Basis(right, up, right.cross(up))
	var keep := k.xf
	k.xf = keep * Transform3D(b, c)
	var z := 0.06 * signf(b.z.dot(out))
	for x in [-w * 0.5, 0.0, w * 0.5]:
		k.box(Vector3(x, 0, z), Vector3(0.09, h + 0.12, 0.1))
	for y in [-h * 0.5, 0.0, h * 0.5]:
		k.box(Vector3(0, y, z), Vector3(w + 0.12, 0.09, 0.1))
	k.box(Vector3(0, -h * 0.5 - 0.1, z * 2.2), Vector3(w + 0.4, 0.09, 0.3))
	k.paint(Color("dfe8f7"), 0.7).ball(Vector3(0, -h * 0.5 - 0.02, z * 2.4), Vector3(w * 0.55, 0.1, 0.16), 10, 5)
	k.xf = keep

## Casa de pueblo con frente hacia +Z. style 0..5 cambia medidas, colores y techo.
## skin: "" = pueblo nevado, "candy" = jengibre con glasé, "beach" = parador encalado con techo de paja.
static func house(style: int, skin := "") -> Mesh:
	return _once("house%d%s" % [style, skin], func():
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + style
		var k := MeshKit.new()
		var w: float = [6.5, 7.5, 6.0, 8.5, 7.0, 5.6][style]
		var d: float = [6.5, 6.0, 7.0, 6.5, 6.0, 6.0][style]
		var h: float = [3.4, 5.6, 5.2, 3.6, 5.4, 3.3][style]
		var rise: float = w * [0.62, 0.55, 0.72, 0.5, 0.62, 0.75][style]
		var wall: Color = [Color("9c4a34"), Color("d8b98a"), Color("7d2f35"), Color("c98f5a"), Color("5f7f86"), Color("b5683d")][style]
		var beam := DARK_WOOD
		var roof := DARK_WOOD
		var cover := Color("dbe6f6")
		var cap := Color("dfe8f7")
		if skin == "candy":
			wall = [Color("a8744a"), Color("c0915f"), Color("8a5c3a"), Color("c99f70"), Color("9c6b45"), Color("b5855a")][style]
			beam = Color("fff3ea")
			roof = Color("7a4323")
			cover = [Color("ff9ec4"), Color("fff0e6"), Color("a8ecd0"), Color("ffd2e3"), Color("c9b0ff"), Color("fff0b8")][style]
			cap = cover
		elif skin == "beach":
			wall = [Color("f7efe0"), Color("8fd6d8"), Color("ffd9a0"), Color("f5a58c"), Color("e8f3f0"), Color("ffe9b8")][style]
			beam = Color("8a5a35")
			roof = Color("7a5230")
			cover = Color("c79a54")
			cap = Color("e8d3a4")
		var hw := w * 0.5
		var hd := d * 0.5
		k.paint(Color("55565c"), 0.9).box(Vector3(0, 0.0, 0), Vector3(w + 0.3, 1.0, d + 0.3))
		k.paint(wall, 0.85).box(Vector3(0, h * 0.5 + 0.2, 0), Vector3(w, h - 0.2, d))
		for z in [hd, -hd]:  # hastiales
			var nor := Vector3(0, 0, signf(z))
			var i := k.vert(Vector3(-hw, h, z), nor)
			k.vert(Vector3(hw, h, z), nor)
			k.vert(Vector3(0, h + rise, z), nor)
			k.tri(i, i + 1, i + 2)
		# Vigas a la vista
		k.paint(beam, 0.8)
		for x in [-hw, hw]:
			for z in [-hd, hd]:
				k.box(Vector3(x, h * 0.5 + 0.2, z), Vector3(0.26, h, 0.26))
		for y in [h, h * 0.5 + 0.15] if h > 4.5 else [h]:
			k.box(Vector3(0, y, hd), Vector3(w, 0.22, 0.2))
			k.box(Vector3(hw, y, 0), Vector3(0.2, 0.22, d))
			k.box(Vector3(-hw, y, 0), Vector3(0.2, 0.22, d))
		k.box(Vector3(0, h + rise * 0.42, hd), Vector3(w * 0.56, 0.18, 0.18))
		k.box(Vector3(0, h + rise * 0.45, hd), Vector3(0.2, rise * 0.9, 0.18))
		# Techo con alero y un colchón de nieve redondeado encima
		var slope := Vector2(hw, -rise).normalized()
		var over := 0.75
		for sg in [-1.0, 1.0]:
			var ridge := Vector3(0, h + rise + 0.1, 0)
			var eave := Vector3(sg * hw, h + 0.1, 0) + Vector3(sg * slope.x, slope.y, 0) * over
			var nor := Vector3(sg * rise, hw, 0).normalized()
			var mid := (ridge + eave) * 0.5
			var keep := k.xf
			var along := (eave - ridge).normalized()
			k.xf = keep * Transform3D(Basis(along, nor, along.cross(nor)), mid)
			var len_r := ridge.distance_to(eave)
			k.paint(roof, 0.85).box(Vector3(0, 0, 0), Vector3(len_r, 0.16, d + 1.3))
			k.paint(cover, 0.75 if skin != "candy" else 0.3)
			var secs := []
			for q in 9:
				var t := q / 8.0
				var bulge := pow(sin(PI * clampf(t, 0.02, 0.98)), 0.28)
				secs.append([(t - 0.5) * (d + 1.45), (len_r * 0.5 + 0.1) * (0.9 + 0.1 * bulge), 0.06, 0.12 + 0.36 * bulge + 0.05 * rng.randf(), 3.2])
			k.loft(secs, 20)
			k.xf = keep
			# Guirnalda en el alero
			var ev := Vector3(sg * (hw + slope.x * over), h + slope.y * over - 0.02, 0)
			garland(k, ev + Vector3(0, 0, -hd - 0.5), ev + Vector3(0, 0, hd + 0.5), 0.12, 0.42, 0.075, BULBS, style)
			garland(k, Vector3(0, h + rise - 0.05, hd + 0.68), Vector3(ev.x, ev.y, hd + 0.68), 0.1, 0.42, 0.075, BULBS, style + 2)
		# Chimenea
		var cx := hw * 0.45
		k.paint(Color("6e3a30"), 0.9).box(Vector3(cx, h + rise * 0.85, -hd * 0.35), Vector3(0.9, rise * 0.95, 0.9))
		k.paint(cap, 0.7).ball(Vector3(cx, h + rise * 1.34, -hd * 0.35), Vector3(0.62, 0.22, 0.62), 12, 6)
		# Puerta con corona
		var door_x: float = [0.0, -hw * 0.45, 0.0, hw * 0.4, 0.0, -hw * 0.3][style]
		k.paint(Color("8c1c24") if style % 2 == 0 else Color("1f4d38"), 0.45).box(Vector3(door_x, 1.55, hd + 0.03), Vector3(1.25, 2.3, 0.14))
		k.paint(DARK_WOOD, 0.8)
		k.box(Vector3(door_x, 2.78, hd + 0.08), Vector3(1.7, 0.22, 0.3))
		k.paint(Color("8a8f99"), 0.9).box(Vector3(door_x, 0.3, hd + 0.75), Vector3(1.9, 0.3, 1.3))
		k.paint(cap, 0.7).ball(Vector3(door_x, 2.92, hd + 0.12), Vector3(0.95, 0.13, 0.26), 10, 5)
		wreath(k, Vector3(door_x, 2.0, hd + 0.16), 0.36)
		k.paint(WARM, 0.2, 0.0, 1.0).ball(Vector3(door_x + 1.05, 2.25, hd + 0.22), Vector3(0.11, 0.17, 0.11), 8, 6)
		# Ventanas al frente, a los costados y en el hastial
		var rows := [1.75] if h < 4.5 else [1.75, 4.15]
		for y in rows:
			for x in [-hw * 0.6, 0.0, hw * 0.6]:
				if y < 3.0 and absf(x - door_x) < 1.6:
					continue
				_window(k, Vector3(x, y, hd), Vector3.RIGHT, Vector3.BACK, 1.1, 1.3, rng.randf() < 0.85)
			for z in [-hd * 0.5, hd * 0.5]:
				_window(k, Vector3(hw, y, z), Vector3.FORWARD, Vector3.RIGHT, 1.0, 1.25, rng.randf() < 0.75)
				_window(k, Vector3(-hw, y, z), Vector3.BACK, Vector3.LEFT, 1.0, 1.25, rng.randf() < 0.75)
		_window(k, Vector3(0, h + rise * 0.24, hd + 0.02), Vector3.RIGHT, Vector3.BACK, 0.9, 0.9, true)
		return k.commit(RaceLook.prop(0.75 if skin == "" else 0.0)))

static func wreath(k: MeshKit, c: Vector3, r: float) -> void:
	k.paint(Color("155c34"), 0.9)
	k.tube(arc(c, Vector3.RIGHT, Vector3.UP, r, 0, TAU, 14), r * 0.3, 7)
	for i in 7:
		var a := TAU * i / 7.0
		k.paint(RED, 0.2, 0.0, 0.12).bulb(c + Vector3(cos(a) * r, sin(a) * r, r * 0.3), r * 0.15)
	k.paint(RED, 0.5).ball(c + Vector3(0, -r, r * 0.3), Vector3(r * 0.42, r * 0.24, r * 0.16), 8, 5)

static func cane_path(h: float, r: float) -> Array:
	var p := []
	for i in 31:
		p.append(Vector3(0, -0.3 + (h + 0.3) * i / 30.0, 0))
	p.append_array(arc(Vector3(r, h, 0), Vector3.LEFT, Vector3.UP, r, 0.1, PI * 1.08, 16))
	return p

## Farol bastón de caramelo: el gancho mira hacia +X y de ahí cuelga la lámpara.
static func cane_lamp() -> Mesh:
	return _once("cane", func():
		var k := MeshKit.new()
		k.paint(WHITE, 0.22).tube(cane_path(4.0, 0.62), 0.13, 20, [RED, RED, WHITE, WHITE, WHITE, RED, RED, WHITE, WHITE, WHITE], 0.5)
		k.paint(GOLD, 0.3, 0.9)
		k.xf = Transform3D(Basis(), Vector3(1.24, 3.05, 0))
		k.lathe([Vector2(0.0, 0.62), Vector2(0.05, 0.6), Vector2(0.28, 0.42), Vector2(0.3, 0.38), Vector2(0.0, 0.38)], 8)
		k.lathe([Vector2(0.0, -0.16), Vector2(0.16, -0.12), Vector2(0.2, -0.04), Vector2(0.0, -0.04)], 8)
		k.paint(Color("ffc06a"), 0.2, 0.0, 1.0).ball(Vector3(0, 0.16, 0), Vector3(0.19, 0.22, 0.19), 10, 7)
		k.xf = Transform3D()
		k.paint(Color("dfe8f7"), 0.7).ball(Vector3(0, 0, 0), Vector3(0.7, 0.28, 0.7), 12, 6)
		k.paint(RED, 0.5).ball(Vector3(0, 3.1, 0.13), Vector3(0.34, 0.16, 0.1), 8, 5)
		k.ball(Vector3(0, 3.1, 0.18), Vector3(0.1, 0.1, 0.08), 8, 5)
		return k.commit(RaceLook.prop(0.6)))

static func giant_tree() -> Mesh:
	return _once("giant", func():
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var k := MeshKit.new()
		var height := 25.0
		k.paint(DARK_WOOD, 0.9).lathe([Vector2(1.1, -1), Vector2(0.9, 3), Vector2(0.2, height * 0.8)], 10)
		# Guirnaldas en espiral, bolas y luces sobre el cono que forman las ramas
		var surf := func(t: float) -> float: return 7.9 * pow(1.0 - t, 0.92) + 0.25
		for turn in 2:
			var path := []
			for i in 220:
				var t := i / 219.0 * 0.97
				var a := t * TAU * 7.0 + turn * PI
				var r: float = surf.call(t)
				var p := Vector3(cos(a) * r, 2.4 + t * (height - 3.0), sin(a) * r)
				path.append(p)
				k.blink = Vector2(fmod(i * 0.21, 1.0), 0.35)
				k.paint(Color("ffd98a"), 0.3, 0.0, 0.8).bulb(p + Vector3(cos(a), 0.1, sin(a)) * 0.12, 0.12)
			k.blink = Vector2.ZERO
			k.paint(GOLD, 0.3, 0.9).tube(path, 0.07, 5)
		for i in 420:
			var t := pow(rng.randf(), 1.35) * 0.97
			var a := rng.randf() * TAU
			var r: float = surf.call(t) * rng.randf_range(0.93, 1.03)
			var p := Vector3(cos(a) * r, 2.0 + t * (height - 3.0), sin(a) * r)
			if i % 3 == 0:
				k.paint([RED, GOLD, Color("2f66d8"), Color("c9d3e6")][rng.randi() % 4], 0.12, 0.65).ball(p, Vector3.ONE * rng.randf_range(0.24, 0.42), 12, 8)
			else:
				k.blink = Vector2(rng.randf(), 0.8)
				k.paint(BULBS[rng.randi() % 5], 0.3, 0.0, 1.0).bulb(p, 0.15)
				k.blink = Vector2.ZERO
		# Estrella
		var c := Vector3(0, height + 1.0, 0)
		k.paint(Color("ffcf5a"), 0.2, 0.3, 0.75)
		for z in [0.42, -0.42]:
			for i in 10:
				var r0 := 1.75 if i % 2 == 0 else 0.72
				var r1 := 0.72 if i % 2 == 0 else 1.75
				var a0 := PI * 0.5 + TAU * i / 10.0
				var a1 := PI * 0.5 + TAU * (i + 1) / 10.0
				var p0 := c + Vector3(0, 0, z)
				var p1 := c + Vector3(cos(a0), sin(a0), 0) * r0
				var p2 := c + Vector3(cos(a1), sin(a1), 0) * r1
				var nn := (p1 - p0).cross(p2 - p0).normalized()
				nn *= signf(nn.z * z)
				var o := k.vert(p0, nn)
				k.vert(p1, nn)
				k.vert(p2, nn)
				k.tri(o, o + 1, o + 2)
		return k.commit(RaceLook.prop(0.35, 0.6)))

static func gift(style: int) -> Mesh:
	return _once("gift%d" % style, func():
		var k := MeshKit.new()
		var col: Color = [RED, Color("1f7a4a"), Color("2b56b8"), Color("e9e2d2"), Color("7a2a8c")][style]
		var rib: Color = [GOLD, RED, Color("e6ecf5"), RED, GOLD][style]
		k.paint(col, 0.28, 0.15).box(Vector3(0, 0.5, 0), Vector3(1, 1, 1))
		k.box(Vector3(0, 0.98, 0), Vector3(1.08, 0.22, 1.08))
		k.paint(rib, 0.25, 0.5)
		k.box(Vector3(0, 0.55, 0), Vector3(0.2, 1.12, 1.11))
		k.box(Vector3(0, 0.55, 0), Vector3(1.11, 1.12, 0.2))
		for a in [0.4, PI - 0.4, PI + 0.6, -0.6]:
			var d := Vector3(cos(a), 0, sin(a))
			k.tube([Vector3(0, 1.12, 0), d * 0.25 + Vector3(0, 1.42, 0), d * 0.48 + Vector3(0, 1.4, 0), d * 0.4 + Vector3(0, 1.18, 0), Vector3(0, 1.12, 0)], [0.05, 0.1, 0.11, 0.09, 0.04], 6)
		return k.commit(RaceLook.prop(0.55, 0.4)))

static func snowman() -> Mesh:
	return _once("snowman", func():
		var k := MeshKit.new()
		k.paint(Color("e6eefa"), 0.7)
		k.ball(Vector3(0, 0.7, 0), Vector3(0.95, 0.85, 0.95), 18, 12)
		k.ball(Vector3(0, 1.85, 0), Vector3(0.68, 0.64, 0.68), 16, 10)
		k.ball(Vector3(0, 2.75, 0), Vector3(0.48, 0.47, 0.48), 16, 10)
		snowman_face(k, Vector3(0, 2.75, 0), 0.48)
		k.paint(RED, 0.8).tube(arc(Vector3(0, 2.33, 0), Vector3.RIGHT, Vector3.BACK, 0.46, 0, TAU, 16), 0.12, 8)
		k.tube([Vector3(0.25, 2.3, 0.45), Vector3(0.32, 1.95, 0.62), Vector3(0.3, 1.6, 0.68)], [0.12, 0.13, 0.12], 6)
		k.paint(Color("0d0d10"), 0.5)
		for y in [1.6, 1.85, 2.1]:
			k.ball(Vector3(0, y, 0.67), Vector3.ONE * 0.07, 8, 5)
		k.paint(DARK_WOOD, 0.9)
		for sg in [-1.0, 1.0]:
			k.tube([Vector3(0.6 * sg, 1.95, 0), Vector3(1.1 * sg, 2.2, 0.1), Vector3(1.45 * sg, 2.6, 0.15)], [0.05, 0.045, 0.025], 5)
			k.tube([Vector3(1.25 * sg, 2.38, 0.12), Vector3(1.5 * sg, 2.4, 0.2)], 0.02, 4)
		return k.commit(RaceLook.prop(0.0)))

## Cara y galera compartidas con el corredor muñeco de nieve. Mira hacia +Z.
static func snowman_face(k: MeshKit, c: Vector3, r: float) -> void:
	k.paint(Color("0b0b0e"), 0.25)
	for sg in [-1.0, 1.0]:
		k.ball(c + Vector3(sg * 0.36, 0.22, 0.88) * r, Vector3.ONE * r * 0.13, 10, 7)
	for i in 5:
		var a := lerpf(-0.6, 0.6, i / 4.0)
		k.ball(c + Vector3(sin(a) * 0.7, -0.28 - 0.14 * cos(a * 2.2), cos(a) * 0.9) * r, Vector3.ONE * r * 0.07, 6, 4)
	k.paint(Color("f0701a"), 0.6).tube([c + Vector3(0, 0, 0.9) * r, c + Vector3(0, -0.02, 1.3) * r, c + Vector3(0, -0.08, 1.85) * r], [r * 0.18, r * 0.12, r * 0.02], 10)
	var keep := k.xf
	k.xf = keep * Transform3D(Basis(Vector3.BACK, -0.16).scaled(Vector3.ONE * r), c + Vector3(0.05, 0.78, 0) * r)
	k.paint(Color("17171d"), 0.55)
	k.lathe([Vector2(0.0, -0.02), Vector2(1.12, 0.0), Vector2(1.14, 0.06), Vector2(0.72, 0.1), Vector2(0.68, 0.9), Vector2(0.72, 1.02), Vector2(0.0, 1.04)], 20)
	k.paint(RED, 0.6).lathe([Vector2(0.735, 0.1), Vector2(0.73, 0.32), Vector2(0.6, 0.33)], 20)
	k.xf = keep

## Arco del túnel de luces; origen en el centro de la pista. hue mueve el color.
static func light_arch(i: int) -> Mesh:
	var q := i % 6
	return _once("arch%d" % q, func():
		var k := MeshKit.new()
		var path := arc(Vector3(0, 0.6, 0), Vector3.RIGHT, Vector3.UP, 1.0, -0.12, PI + 0.12, 30)
		for j in path.size():
			path[j] = Vector3(path[j].x * 9.4, 0.2 + (path[j].y - 0.6) * 7.4, 0)
		k.paint(Color("b9c4d6"), 0.3, 0.8).tube(path, 0.09, 6)
		var colr: Color = [Color("ffd27a"), Color("fff1d6"), Color("ffd27a"), Color("7fd4ff"), Color("dff4ff"), Color("7fd4ff")][q]
		for j in 60:
			var t := (j + 0.5) / 60.0 * (path.size() - 1)
			var p: Vector3 = path[int(t)].lerp(path[int(t) + 1], t - floorf(t))
			k.blink = Vector2(j / 12.0, 0.5)
			k.paint(colr, 0.3, 0.0, 0.8).bulb(p * Vector3(0.985, 0.985, 1) + Vector3(0, 0, 0.12), 0.1)
			k.bulb(p * Vector3(0.985, 0.985, 1) - Vector3(0, 0, 0.12), 0.1)
		return k.commit(RaceLook.prop(0.0)))

## Pórtico de largada, centrado en la pista y mirando a los que llegan (-Z local = avance).
static func start_gate(colors: Array) -> Mesh:
	return _once("gate" + str(colors), func():
		var k := MeshKit.new()
		var a0: Color = colors[0]
		var b0: Color = colors[1]
		var stripes := [a0, a0, b0, b0, a0, a0, b0, b0]
		for sg in [-1.0, 1.0]:
			var post := []
			for i in 48:
				post.append(Vector3(sg * 9.3, -0.5 + i * 7.65 / 47.0, 0))
			k.paint(WHITE, 0.2).tube(post, 0.42, 32, stripes, 0.28)
			k.paint(GOLD, 0.2, 0.95).ball(Vector3(sg * 9.3, 7.5, 0), Vector3.ONE * 0.68, 20, 14)
			k.paint(Color("dfe8f7"), 0.7).ball(Vector3(sg * 9.3, 0.3, 0), Vector3(1.4, 0.7, 1.4), 16, 8)
		k.paint(colors[2], 0.4).box(Vector3(0, 6.3, 0), Vector3(17.8, 1.7, 0.5))
		k.paint(GOLD, 0.25, 0.9)
		for y in [5.42, 7.18]:
			k.box(Vector3(0, y, 0), Vector3(18.0, 0.14, 0.62))
		k.paint(Color("e2eaf7"), 0.7)
		k.loft([[-0.45, 8.9, 7.2, 7.3, 3.0], [-0.3, 9.0, 7.2, 7.55, 3.0], [0.3, 9.0, 7.2, 7.55, 3.0], [0.45, 8.9, 7.2, 7.3, 3.0]], 24)
		for z in [0.36, -0.36]:
			for i in 36:
				var x := lerpf(-8.7, 8.7, i / 35.0)
				k.blink = Vector2(i * 0.5, 0.9)
				k.paint(Color("ffd98a"), 0.3, 0.0, 1.0)
				k.bulb(Vector3(x, 5.62, z), 0.085)
				k.bulb(Vector3(x, 6.98, z), 0.085)
			k.blink = Vector2.ZERO
		for i in 6:
			var x := lerpf(-7.4, 7.4, i / 5.0)
			k.paint([RED, GOLD, GREEN][i % 3], 0.12, 0.7).ball(Vector3(x, 4.75, 0), Vector3.ONE * 0.38, 16, 12)
			k.paint(GOLD, 0.3, 0.9).box(Vector3(x, 5.2, 0), Vector3(0.05, 0.5, 0.05))
		return k.commit(RaceLook.prop(0.3, 0.5)))
