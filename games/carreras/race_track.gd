## Geometría de la pista: circuito cerrado muestreado cada 1 m. Sin nodos ni render:
## lo usan la física, los bots, la cámara y el armado del mundo.
class_name RaceTrack
extends RefCounted

const HALF_W := 7.0  # medio ancho del asfalto helado
const EDGE := 8.3  # hasta dónde llega un kart: ahí está el banco de nieve
## (x, z, altura). La largada es el primer punto, en una recta hacia +X. Las demás pistas
## están en race_tracks.gd.
const POINTS := [
	Vector3(-20, 82, 0), Vector3(35, 80, 0), Vector3(80, 64, 1), Vector3(101, 28, 4),
	Vector3(86, -10, 7), Vector3(50, -24, 8), Vector3(18, -16, 6.5), Vector3(-10, -12, 4),
	Vector3(-28, -32, 2.5), Vector3(-30, -62, 1), Vector3(-56, -88, 0), Vector3(-102, -74, 0),
	Vector3(-120, -24, 0), Vector3(-115, 34, 0), Vector3(-72, 76, 0),
]

var points: Array
var length := 0.0
var count := 0
var pos := PackedVector3Array()
var fwd := PackedVector3Array()  # tangente unitaria (con pendiente)

func _init(p_points: Array = POINTS) -> void:
	points = p_points
	var curve := Curve3D.new()
	curve.bake_interval = 0.25
	var m := points.size()
	for i in m + 1:
		var h := (_p(i + 1) - _p(i - 1)) / 6.0
		curve.add_point(_p(i), -h, h)
	length = curve.get_baked_length()
	count = int(length)
	for i in count:
		pos.append(curve.sample_baked(length * i / count, true))
	for i in count:
		fwd.append((pos[(i + 1) % count] - pos[(i - 1 + count) % count]).normalized())

func _p(i: int) -> Vector3:
	var q: Vector3 = points[posmod(i, points.size())]
	return Vector3(q.x, q.z, q.y)

func at(s: float) -> Vector3:
	var f := fposmod(s / length, 1.0) * count
	var i := int(f) % count
	return pos[i].lerp(pos[(i + 1) % count], f - floorf(f))

func dir(s: float) -> Vector3:
	var f := fposmod(s / length, 1.0) * count
	var i := int(f) % count
	return fwd[i].lerp(fwd[(i + 1) % count], f - floorf(f)).normalized()

## Hacia la derecha del que corre, horizontal.
func right(s: float) -> Vector3:
	var d := dir(s)
	return Vector3(-d.z, 0, d.x).normalized()

func point(s: float, lateral: float) -> Vector3:
	return at(s) + right(s) * lateral

## Curvatura con signo (rad/m, + = dobla a la derecha), promediada en span metros.
func bend(s: float, span := 8.0) -> float:
	var a := dir(s - span * 0.5)
	var b := dir(s + span * 0.5)
	return Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)) / span

## Dónde está p sobre la pista: x = s, y = lateral. Busca cerca de near (metros);
## near < 0 busca en toda la vuelta.
func locate(p: Vector3, near := -1.0) -> Vector2:
	var best := 0
	var bd := INF
	var from := 0
	var n := count
	if near >= 0.0:
		from = int(near / length * count) - 12
		n = 25
	for k in n:
		var i := posmod(from + k, count)
		var d := Vector2(p.x - pos[i].x, p.z - pos[i].z).length_squared()
		if d < bd:
			bd = d
			best = i
	var t := fwd[best]
	var along := Vector2(p.x - pos[best].x, p.z - pos[best].z).dot(Vector2(t.x, t.z).normalized())
	var s := fposmod(float(best) * length / count + along, length)
	return Vector2(s, (p - at(s)).dot(right(s)))
