## Arma el mundo de la carrera alrededor de la pista: terreno, banco de nieve, pueblo,
## bosque, lago, montañas, luces y cielo. Solo visual: nada de acá choca con los karts.
class_name RaceWorld
extends Node3D

const CELL := 2.5
const ORIGIN := Vector2(-200, -170)
const NX := 156
const NZ := 138
const PLAZA := Vector2(6, 34)
const LAKE := Vector2(-76, -14)
const LAKE_R := 27.0
const LAKE_Y := -0.75

var track: RaceTrack
var env: Environment
var moon: DirectionalLight3D
var snowfall: MultiMesh
var rng := RandomNumberGenerator.new()
var _h := PackedFloat32Array()  # alturas del terreno
var _road := PackedFloat32Array()  # distancia de cada punto a la pista (tope 60)

func build(t: RaceTrack) -> void:
	track = t
	rng.seed = 2412
	_heights()
	_terrain()
	_road_and_banks()
	_mountains()
	_lake()
	_village()
	_forest()
	_fence_lights()
	_tunnel()
	_gate()
	_sky_and_lights()
	_snowfall()

func _add(mesh: Mesh, at: Transform3D, shadow := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.transform = at
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func _lamp(p: Vector3, color: Color, energy: float, reach: float, fog := 1.0) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.light_size = 0.15
	l.light_volumetric_fog_energy = fog
	l.distance_fade_enabled = true
	l.distance_fade_begin = 110.0
	l.distance_fade_length = 30.0
	add_child(l)

# --- Terreno ---

func _heights() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	_h.resize(NX * NZ)
	_road.resize(NX * NZ)
	_road.fill(3600.0)
	var sum := PackedFloat32Array()
	sum.resize(NX * NZ)
	var sw := PackedFloat32Array()
	sw.resize(NX * NZ)
	const R := 50.0
	var rc := int(R / CELL)
	for i in range(0, track.count, 4):
		var q := track.pos[i]
		var ci := int((q.x - ORIGIN.x) / CELL)
		var cj := int((q.z - ORIGIN.y) / CELL)
		for j in range(maxi(0, cj - rc), mini(NZ, cj + rc + 1)):
			var dz := ORIGIN.y + j * CELL - q.z
			for k in range(maxi(0, ci - rc), mini(NX, ci + rc + 1)):
				var dx := ORIGIN.x + k * CELL - q.x
				var d2 := dx * dx + dz * dz
				var o := j * NX + k
				if d2 < _road[o]:
					_road[o] = d2
				var w := 1.0 / (d2 * d2 + 4.0)
				sum[o] += q.y * w
				sw[o] += w
	for j in NZ:
		for k in NX:
			var o := j * NX + k
			var x := ORIGIN.x + k * CELL
			var z := ORIGIN.y + j * CELL
			var d := sqrt(_road[o])
			_road[o] = d
			var flat := smoothstep(30.0, 75.0, Vector2(x, z).distance_to(PLAZA))
			var rim := maxf(0.0, maxf(absf(x + 8.0) - 135.0, absf(z) - 105.0))
			var nat := 0.5 + (noise.get_noise_2d(x, z) + 0.25) * 11.0 * flat + rim * 0.28
			var th := sum[o] / sw[o] if sw[o] > 0.0 else nat
			var near := lerpf(th - 0.9, th + 0.15, smoothstep(10.0, 15.0, d))
			var h := lerpf(near, nat, smoothstep(15.0, 46.0, d))
			var ld := Vector2(x, z).distance_to(LAKE)
			h = lerpf(-2.2, h, smoothstep(LAKE_R - 6.0, LAKE_R + 7.0, ld))
			_h[o] = h

func ground(x: float, z: float) -> float:
	return _grid(_h, x, z)

func road_dist(x: float, z: float) -> float:
	return _grid(_road, x, z)

func _grid(g: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x - ORIGIN.x) / CELL, 0.0, NX - 1.001)
	var fz := clampf((z - ORIGIN.y) / CELL, 0.0, NZ - 1.001)
	var i := int(fx)
	var j := int(fz)
	var o := j * NX + i
	return lerpf(lerpf(g[o], g[o + 1], fx - i), lerpf(g[o + NX], g[o + NX + 1], fx - i), fz - j)

func _terrain() -> void:
	# 6 x 6 pedazos, para que cada cámara dibuje solo lo que ve.
	var mat := RaceLook.shader_mat("snow")
	var sx := 26
	var sz := 23
	for cj in range(0, NZ - 1, sz):
		for ci in range(0, NX - 1, sx):
			var k := MeshKit.new()
			k.paint(Color.BLACK)
			var w := mini(sx, NX - 1 - ci)
			var d := mini(sz, NZ - 1 - cj)
			for j in d + 1:
				for i in w + 1:
					var a := ci + i
					var b := cj + j
					var dx := _h[b * NX + mini(a + 1, NX - 1)] - _h[b * NX + maxi(a - 1, 0)]
					var dz := _h[mini(b + 1, NZ - 1) * NX + a] - _h[maxi(b - 1, 0) * NX + a]
					k.vert(Vector3(ORIGIN.x + a * CELL, _h[b * NX + a], ORIGIN.y + b * CELL), Vector3(-dx, CELL * 2.0, -dz))
			for j in d:
				for i in w:
					var o := j * (w + 1) + i
					k.tri(o, o + 1, o + w + 1)
					k.tri(o + 1, o + w + 2, o + w + 1)
			_add(k.commit(mat), Transform3D())

func _road_and_banks() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var road_mat := RaceLook.shader_mat("road")
	var snow_mat := RaceLook.shader_mat("snow")
	var chunks := int(track.length / 48.0)
	var per := int(ceil(track.length / chunks / 2.0))
	const ROAD := [-7.6, -5.0, -2.5, 0.0, 2.5, 5.0, 7.6]
	const BANK := [6.9, 7.5, 8.2, 9.0, 9.9, 11.0, 12.4, 14.6]
	const RISE := [-0.12, 0.03, 0.3, 0.85, 1.15, 1.0, 0.45, 0.0]
	for q in chunks:
		var s0 := track.length * q / chunks
		var ds := track.length / chunks / per
		var k := MeshKit.new()
		for i in per + 1:
			var s := s0 + ds * i
			var up := track.right(s).cross(track.dir(s)).normalized()
			for x in ROAD:
				k.vert(track.point(s, x), up, Vector2(x, fposmod(s, track.length) if i > 0 or q > 0 else 0.0))
		_strip(k, per, ROAD.size())
		_add(k.commit(road_mat), Transform3D(), false).layers = 1 | 2  # capa 2: recibe la sombra de los karts
		for side in [-1.0, 1.0]:
			var b := MeshKit.new()
			b.paint(Color.BLACK)
			var rows := []
			for i in range(-1, per + 2):
				var s := s0 + ds * i
				var row := []
				for x in BANK.size():
					var p := track.point(s, BANK[x] * side)
					var bump := 1.0 + 0.55 * noise.get_noise_2d(p.x * 1.5, p.z * 1.5)
					p.y += RISE[x] * bump
					if x == BANK.size() - 1:
						p.y = ground(p.x, p.z) - 0.15
					elif x == BANK.size() - 2:
						p.y = lerpf(p.y, ground(p.x, p.z) + 0.25, 0.5)
					row.append(p)
				rows.append(row)
			for i in range(1, per + 2):
				for x in BANK.size():
					var along: Vector3 = rows[i + 1][x] - rows[i - 1][x]
					var across: Vector3 = rows[i][mini(x + 1, BANK.size() - 1)] - rows[i][maxi(x - 1, 0)]
					var nor := across.cross(along)
					b.vert(rows[i][x], nor * signf(nor.y))
			_strip(b, per, BANK.size())
			_add(b.commit(snow_mat), Transform3D())
	_curbs()

func _strip(k: MeshKit, rows: int, cols: int) -> void:
	for i in rows:
		for j in cols - 1:
			var o := i * cols + j
			k.tri(o, o + 1, o + cols)
			k.tri(o + 1, o + cols + 1, o + cols)

## Cordones bastón de caramelo en las curvas y en la recta del pueblo.
func _curbs() -> void:
	var k := MeshKit.new()
	var step := 1.25
	var n := int(track.length / step)
	const PROFILE := [Vector2(6.72, -0.02), Vector2(6.82, 0.1), Vector2(7.05, 0.17), Vector2(7.28, 0.1), Vector2(7.4, -0.02)]
	for i in n:
		var s := track.length * i / n
		var s1 := track.length * (i + 1) / n
		if absf(track.bend(s, 24.0)) < 0.011 and s > 70.0 and s < track.length - 50.0:
			if not k.v.is_empty() and i % 40 == 0:
				_add(k.commit(RaceLook.prop(0.0, 0.7)), Transform3D(), false)
				k = MeshKit.new()
			continue
		k.paint(RaceProps.RED if i % 2 == 0 else RaceProps.WHITE, 0.3)
		for side in [-1.0, 1.0]:
			var o := k.v.size()
			for ss in [s, s1]:
				var r := track.right(ss)
				var c := track.at(ss)
				for j in PROFILE.size():
					var f := float(j) / (PROFILE.size() - 1) * 2.0 - 1.0
					k.vert(c + r * side * PROFILE[j].x + Vector3.UP * PROFILE[j].y, Vector3.UP + r * side * f * 1.2)
			for j in PROFILE.size() - 1:
				var b := o + j
				k.tri(b, b + 1, b + PROFILE.size())
				k.tri(b + 1, b + PROFILE.size() + 1, b + PROFILE.size())
	if not k.v.is_empty():
		_add(k.commit(RaceLook.prop(0.0, 0.7)), Transform3D(), false)

func _mountains() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.0055
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.38
	const SEG := 300
	const RINGS := 44
	var hs := PackedVector3Array()
	for r in RINGS + 1:
		var t := float(r) / RINGS
		var rad := 215.0 + 300.0 * t
		for a in SEG:
			var ang := TAU * a / SEG
			var x := cos(ang) * rad * 1.08 - 5.0
			var z := sin(ang) * rad * 0.95
			var ridge := noise.get_noise_2d(x, z) * 0.5 + 0.5
			var env_h := smoothstep(0.0, 0.55, t) * (0.65 + 0.35 * sin(ang * 3.0 + 1.0))
			hs.append(Vector3(x, 8.0 * (1.0 - t) - 10.0 + pow(ridge, 1.35) * 95.0 * env_h, z))
	for part in 5:
		var k := MeshKit.new()
		var a0 := SEG / 5 * part
		var w := SEG / 5
		for r in RINGS + 1:
			for a in w + 1:
				var o := r * SEG + (a0 + a) % SEG
				var u := hs[r * SEG + (a0 + a + 1) % SEG] - hs[r * SEG + (a0 + a - 1 + SEG) % SEG]
				var g := hs[mini(r + 1, RINGS) * SEG + (a0 + a) % SEG] - hs[maxi(r - 1, 0) * SEG + (a0 + a) % SEG]
				var nor := u.cross(g).normalized()
				nor *= signf(nor.y)
				k.color = Color(smoothstep(0.80, 0.52, nor.y), 0, 0)
				k.vert(hs[o], nor)
		_strip(k, RINGS, w + 1)
		_add(k.commit(RaceLook.shader_mat("snow", {"detail": 1.6})), Transform3D(), false)

func _lake() -> void:
	var k := MeshKit.new()
	k.vert(Vector3.ZERO, Vector3.UP, Vector2(0, -50))
	for i in 49:
		var a := TAU * i / 48.0
		k.vert(Vector3(cos(a), 0, sin(a)) * (LAKE_R + 4.0), Vector3.UP, Vector2(0, -50))
	for i in 48:
		k.tri(0, i + 1, i + 2)
	_add(k.commit(RaceLook.shader_mat("road", {"all_ice": 1.0})), Transform3D(Basis(), Vector3(LAKE.x, LAKE_Y, LAKE.y)), false)
	for i in 9:  # faroles alrededor
		var a := TAU * i / 9.0 + 0.2
		var p := LAKE + Vector2(cos(a), sin(a)) * (LAKE_R + 5.0)
		_cane(Vector3(p.x, ground(p.x, p.y), p.y), Vector3(-cos(a), 0, -sin(a)), 1.0)
	for q in [Vector2(-8, 6), Vector2(5, -9)]:
		_add(RaceProps.snowman(), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.1), Vector3(LAKE.x + q.x, LAKE_Y, LAKE.y + q.y)))

# --- Pueblo ---

func _cane(p: Vector3, toward: Vector3, power := 1.0) -> void:
	var x := Vector3(toward.x, 0, toward.z).normalized()
	var b := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	_add(RaceProps.cane_lamp(), Transform3D(b, p))
	_lamp(p + b * Vector3(1.24, 3.0, 0), Color("ffab57"), 3.4 * power, 13.0, 1.6)

func _house(p: Vector2, facing: Vector2, style: int, size := 1.0) -> void:
	var z := Vector3(facing.x, 0, facing.y).normalized()
	var b := Basis(Vector3.UP.cross(z), Vector3.UP, z).scaled(Vector3.ONE * size)
	var y := minf(ground(p.x, p.y), ground(p.x + z.x * 3.0, p.y + z.z * 3.0)) - 0.1
	var o := Vector3(p.x, y, p.y)
	_add(RaceProps.house(style), Transform3D(b, o))
	_lamp(o + b * Vector3(1.0, 2.4, 5.0), Color("ff9d4a"), 2.6, 10.0, 0.8)
	for i in 2:
		var side := b * Vector3((i * 2 - 1) * rng.randf_range(2.6, 3.6), 0, rng.randf_range(4.2, 5.2))
		var q := o + side
		if road_dist(q.x, q.z) > 12.0 and rng.randf() < 0.6:
			var s := rng.randf_range(0.6, 1.1)
			_add(RaceProps.gift(rng.randi() % 5), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), Vector3(q.x, ground(q.x, q.z) - 0.05, q.z)))

func _village() -> void:
	var style := 0
	for side in [-1.0, 1.0]:  # calle principal
		var s := -62.0
		while s < 104.0:
			var d := 20.5 + rng.randf_range(0.0, 3.0)
			var p := track.point(s, d * side)
			if road_dist(p.x, p.z) > 17.0:
				var f: Vector3 = -track.right(s) * side
				_house(Vector2(p.x, p.z), Vector2(f.x, f.z).rotated(rng.randf_range(-0.12, 0.12)), style % 6, 1.15)
				style += 1
			s += rng.randf_range(11.0, 13.5)
	for i in 9:  # ronda de la plaza
		var a := TAU * i / 9.0 + 0.5
		var p := PLAZA + Vector2(cos(a), sin(a)) * 25.0
		if road_dist(p.x, p.y) > 20.0 and sin(a) < 0.55:
			_house(p, -Vector2(cos(a), sin(a)), (i + 2) % 6)
	for q in [[190.0, 21.0, 0], [330.0, -22.0, 5], [420.0, 20.0, 3], [470.0, -22.0, 0]]:  # cabañas del bosque
		var p := track.point(q[0], q[1])
		var f: Vector3 = -track.right(q[0]) * signf(q[1])
		if road_dist(p.x, p.z) > 16.0:
			_house(Vector2(p.x, p.z), Vector2(f.x, f.z), q[2])
	var tree_y := ground(PLAZA.x, PLAZA.y)
	var tp := Vector3(PLAZA.x, tree_y - 0.3, PLAZA.y)
	_add(RaceProps.giant_tree(), Transform3D(Basis(), tp))
	_add(RaceProps.pine(1, 0), Transform3D(Basis().scaled(Vector3(3.35, 3.15, 3.35)), tp))
	_add(RaceProps.pine(1, 1), Transform3D(Basis(Vector3.UP, 1.0).scaled(Vector3(3.3, 3.1, 3.3)), tp + Vector3.UP * 0.5))
	_lamp(tp + Vector3(0, 27, 0), Color("ffd070"), 9.0, 26.0, 2.0)
	for i in 5:
		var a := TAU * i / 5.0
		_lamp(tp + Vector3(cos(a) * 10.0, 3.5, sin(a) * 10.0), RaceProps.BULBS[i].lerp(Color("ffb060"), 0.45), 4.0, 15.0, 1.2)
	for i in 30:
		var a := rng.randf() * TAU
		var r := rng.randf_range(4.5, 9.5)
		var s := rng.randf_range(0.7, 1.7)
		var x := PLAZA.x + cos(a) * r
		var z := PLAZA.y + sin(a) * r
		_add(RaceProps.gift(i % 5), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), Vector3(x, ground(x, z) - 0.05, z)))
	# Faroles: tupidos en el pueblo, espaciados en el resto
	var s := -60.0
	var side := 1.0
	while s < track.length - 62.0:
		var town := s < 105.0
		var p := track.point(s, 10.6 * side)
		p.y += 0.95
		_cane(p, -track.right(s) * side)
		if town:
			var p2 := track.point(s, -10.6 * side)
			p2.y += 0.95
			_cane(p2, track.right(s) * side)
		side = -side
		s += 16.0 if town else 26.0
	for i in 16:  # muñecos de nieve que miran la carrera
		var ss := track.length * (i + 0.5) / 16.0
		var sg := 1.0 if i % 2 == 0 else -1.0
		var p := track.point(ss, sg * 14.0)
		var f := -track.right(ss) * sg
		_add(RaceProps.snowman(), Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f).scaled(Vector3.ONE * rng.randf_range(0.8, 1.15)), Vector3(p.x, ground(p.x, p.z), p.z)))

func _forest() -> void:
	const TILE := 52.0
	var tiles := {}
	var tries := 0
	var placed := 0
	while placed < 1150 and tries < 9000:
		tries += 1
		var x := rng.randf_range(-190, 180)
		var z := rng.randf_range(-160, 160)
		var d := road_dist(x, z)
		if d < 15.5 or Vector2(x, z).distance_to(PLAZA) < 36.0 or Vector2(x, z).distance_to(LAKE) < LAKE_R + 8.0:
			continue
		if z > 45.0 and z < 112.0 and x > -75.0 and x < 72.0 and d < 34.0:
			continue  # la calle principal
		if rng.randf() > smoothstep(70.0, 22.0, d) + 0.18:
			continue
		var sc := rng.randf_range(0.75, 1.5)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.25), sc)), Vector3(x, ground(x, z) - 0.2, z))
		var key := Vector3i(int(floor(x / TILE)), int(floor(z / TILE)), placed % 2)
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(xf)
		placed += 1
	for key in tiles:
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = RaceProps.pine(1 - lod, key.z)
			mm.instance_count = tiles[key].size()
			var center := Vector3((key.x + 0.5) * TILE, 0, (key.y + 0.5) * TILE)
			for i in tiles[key].size():
				var xf: Transform3D = tiles[key][i]
				xf.origin -= center
				mm.set_instance_transform(i, xf)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = center
			if lod == 0:
				mi.visibility_range_end = 85.0
			else:
				mi.visibility_range_begin = 85.0
			add_child(mi)

func _fence_lights() -> void:
	var step := 9.0
	var n := int(track.length / step)
	for side in [-1.0, 1.0]:
		var k := MeshKit.new()
		for i in n + 1:
			var s := track.length * i / n
			var a := track.point(s, 9.7 * side) + Vector3.UP * 0.8
			var b := track.point(track.length * (i + 1) / n, 9.7 * side) + Vector3.UP * 0.8
			if i < n:
				k.paint(RaceProps.WOOD, 0.9).tube([a + Vector3.DOWN, a + Vector3.UP * 1.45], [0.08, 0.06], 6)
				k.paint(Color("dfe8f7"), 0.7).ball(a + Vector3.UP * 1.48, Vector3(0.13, 0.09, 0.13), 8, 5)
				RaceProps.garland(k, a + Vector3.UP * 1.35, b + Vector3.UP * 1.35, 0.42, 0.75, 0.085, RaceProps.BULBS, i)
			if i % 8 == 7 or i == n:
				if not k.v.is_empty():
					_add(k.commit(RaceLook.prop(0.0)), Transform3D(), false)
				k = MeshKit.new()

func _tunnel() -> void:
	var s0 := track.locate(Vector3(-120, 0, -20)).x
	var n := 15
	for i in n:
		var s := s0 + i * 3.6
		var f := track.dir(s)
		var z := -Vector3(f.x, 0, f.z).normalized()
		_add(RaceProps.light_arch(i), Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), track.at(s)), false)
		if i % 2 == 0:
			_lamp(track.at(s) + Vector3.UP * 5.2, Color("ffcf86") if i % 6 < 3 else Color("8fd8ff"), 4.2, 13.0, 1.4)

func _gate() -> void:
	var f := track.dir(0.0)
	var z := -Vector3(f.x, 0, f.z).normalized()
	var b := Basis(Vector3.UP.cross(z), Vector3.UP, z)
	_add(RaceProps.start_gate(), Transform3D(b, track.at(1.2)))
	for sg in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "PARTY HUB  ·  GRAN PREMIO DE NAVIDAD"
		l.font_size = 120
		l.pixel_size = 0.0062
		l.outline_size = 16
		l.modulate = Color(1.7, 1.45, 0.95)
		l.outline_modulate = Color("3a0509")
		l.transform = Transform3D(b.rotated(Vector3.UP, 0.0 if sg > 0 else PI), track.at(1.2) + Vector3.UP * 6.3 + b.z * 0.27 * sg)
		add_child(l)
	_lamp(track.at(-3.0) + Vector3.UP * 5.0, Color("ffc878"), 5.0, 16.0)

# --- Cielo, luz y nevada ---

func _sky_and_lights() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var moon_dir := Vector3(-0.42, 0.50, -0.76).normalized()
	sky.sky_material = RaceLook.shader_mat("sky", {"moon_dir": moon_dir})
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color("4a68a8")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	for i in 7:
		env.set_glow_level(i, [0.0, 0.6, 1.0, 0.9, 0.6, 0.35, 0.0][i])
	env.fog_enabled = true
	env.fog_light_color = Color("101c40")
	env.fog_density = 0.0024
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color("b9c8e8")
	env.volumetric_fog_emission = Color("050a1c")
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.12
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.5
	env.ssil_enabled = true
	env.ssil_intensity = 1.2
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("9db8ff")
	moon.light_energy = 0.42
	moon.shadow_enabled = true
	moon.shadow_blur = 1.2
	moon.directional_shadow_max_distance = 110.0
	moon.light_volumetric_fog_energy = 0.6
	moon.look_at_from_position(moon_dir, Vector3.ZERO)
	add_child(moon)

func _snowfall() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm.mesh = q
	mm.instance_count = 4500
	mm.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	var mi := MultiMeshInstance3D.new()
	snowfall = mm
	mi.multimesh = mm
	mi.material_override = RaceLook.shader_mat("snowfall")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
