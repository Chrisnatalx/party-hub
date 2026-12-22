## Pueblo navideño: calle principal, plaza con el árbol gigante, bosque y lago helado.
extends RaceWorld

const PLAZA := Vector2(6, 34)
const LAKE := Vector2(-76, -14)
const LAKE_R := 27.0
const LAKE_Y := -0.75

func _init() -> void:
	title = "PARTY HUB  ·  GRAN PREMIO DE NAVIDAD"
	mountain_mat = RaceLook.shader_mat("snow", {"detail": 1.6})

func relief(x: float, z: float) -> float:
	return 11.0 * smoothstep(30.0, 75.0, Vector2(x, z).distance_to(PLAZA))

func shape(x: float, z: float, _d: float, h: float) -> float:
	return lerpf(-2.2, h, smoothstep(LAKE_R - 6.0, LAKE_R + 7.0, Vector2(x, z).distance_to(LAKE)))

func _scenery() -> void:
	_mountains()
	_lake()
	_village()
	_forest()
	_fence_lights()
	_tunnel()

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
	_scatter([[RaceProps.pine(1, 0), RaceProps.pine(0, 0)], [RaceProps.pine(1, 1), RaceProps.pine(0, 1)]], 1150, func(x: float, z: float, d: float) -> bool:
		if d < 15.5 or Vector2(x, z).distance_to(PLAZA) < 36.0 or Vector2(x, z).distance_to(LAKE) < LAKE_R + 8.0:
			return false
		if z > 45.0 and z < 112.0 and x > -75.0 and x < 72.0 and d < 34.0:
			return false  # la calle principal
		return rng.randf() <= smoothstep(70.0, 22.0, d) + 0.18)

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
