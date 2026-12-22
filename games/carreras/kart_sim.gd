## Manejo arcade de un kart, sin motor de física: rápido, predecible y testeable.
## Acelera solo; se dobla con el stick, se derrapa con A (soltar da turbo) y se frena con B.
class_name KartSim
extends RefCounted

const MAX_SPEED := 27.0
const ACCEL := 17.0
const BRAKE := 34.0
const TURN := 1.75  # rad/s con el stick a fondo
const GRIP := 7.0
const DRIFT_GRIP := 2.3
const DRIFT_MIN_SPEED := 12.0
const BOOST_SPEED := 1.32
const CHARGE_TIMES := [0.7, 1.6]  # segundos derrapando para turbo chico y grande
const BOOST_TIMES := [0.7, 1.4]
const RADIUS := 1.05

var track: RaceTrack
var p := Vector3.ZERO
var vel := Vector2.ZERO  # XZ
var heading := 0.0  # 0 = +X, crece hacia la derecha
var s := 0.0
var lateral := 0.0
var progress := 0.0  # metros desde la largada (negativo en la grilla)
var steer := 0.0
var drift := 0  # -1, 0, 1
var charge := 0.0
var boost := 0.0
var power := 1.0  # tope relativo (los bots van un poco por debajo)
var hit := 0.0  # fuerza del último golpe, para sacudir la cámara
var _wrong := 0.0

func _init(t: RaceTrack, start_progress: float, lane: float) -> void:
	track = t
	progress = start_progress
	s = fposmod(start_progress, track.length)
	lateral = lane
	p = track.point(s, lane)
	_align()

func _align() -> void:
	var d := track.dir(s)
	heading = atan2(d.z, d.x)
	vel = Vector2.ZERO

func forward() -> Vector2:
	return Vector2(cos(heading), sin(heading))

func speed() -> float:
	return vel.dot(forward())

func charge_level() -> int:
	return 0 if charge < CHARGE_TIMES[0] else (1 if charge < CHARGE_TIMES[1] else 2)

func offroad() -> bool:
	return absf(lateral) > RaceTrack.HALF_W

func step(dt: float, x: float, brake: bool, slide: bool) -> void:
	steer = move_toward(steer, clampf(x, -1, 1), dt * 9.0)
	hit = move_toward(hit, 0.0, dt * 3.0)
	boost = maxf(0.0, boost - dt)
	var vf := speed()
	if drift == 0 and slide and absf(x) > 0.35 and vf > DRIFT_MIN_SPEED:
		drift = int(signf(x))
		charge = 0.0
	elif drift != 0 and (not slide or vf < DRIFT_MIN_SPEED * 0.6):
		if not slide and charge_level() > 0:
			boost = BOOST_TIMES[charge_level() - 1]
		drift = 0
		charge = 0.0
	var turn := steer
	if drift != 0:
		charge += dt
		turn = drift * 0.95 + steer * 0.55
	else:  # sin tocar el stick, endereza de a poco hacia la pista
		var d := track.dir(s)
		var off := wrapf(atan2(d.z, d.x) - heading, -PI, PI)
		turn += clampf(off, -1, 1) * 0.35 * (1.0 - minf(1.0, absf(x) * 3.0))
	heading += turn * TURN * clampf(vf / 9.0, -1.0, 1.0) * dt
	var f := forward()
	var r := Vector2(-f.y, f.x)
	vf = vel.dot(f)
	var vl := vel.dot(r) * exp(-(DRIFT_GRIP if drift != 0 else GRIP) * dt)
	# En bajada va más rápido y en subida afloja.
	var top := MAX_SPEED * power * (1.0 - clampf(track.dir(s).y, -0.2, 0.2) * 0.7) * (BOOST_SPEED if boost > 0.0 else (0.6 if offroad() else 1.0))
	if brake:
		vf = move_toward(vf, -7.0, BRAKE * dt)
	elif vf > top:
		vf = move_toward(vf, top, 14.0 * dt)
	else:
		var a := ACCEL * (2.2 if boost > 0.0 else 1.0) * (1.0 - 0.75 * clampf(vf / top, 0, 1))
		vf = minf(top, vf + a * dt)
	vel = f * vf + r * vl
	p.x += vel.x * dt
	p.z += vel.y * dt
	_follow(dt)

## Ubica el kart en la pista, lo frena contra el banco de nieve y suma avance.
func _follow(dt: float) -> void:
	var q := track.locate(p, s)
	if absf(q.y) > RaceTrack.EDGE:
		var side := signf(q.y)
		var out := track.right(q.x) * side
		var o2 := Vector2(out.x, out.z)
		p -= out * (absf(q.y) - RaceTrack.EDGE)
		var vn := vel.dot(o2)
		if vn > 0.0:
			vel -= o2 * vn * 1.35
			vel *= 1.0 - minf(0.35, vn * 0.03)
			hit = maxf(hit, minf(1.0, vn / 12.0))
		q.y = side * RaceTrack.EDGE
	progress += wrapf(q.x - s, -track.length * 0.5, track.length * 0.5)
	s = q.x
	lateral = q.y
	p.y = track.at(s).y
	var d := track.dir(s)
	_wrong = _wrong + dt if forward().dot(Vector2(d.x, d.z)) < -0.2 else 0.0
	if _wrong > 2.0:  # quedó al revés: lo da vuelta
		_align()
		_wrong = 0.0

## Separa dos karts que se tocan e intercambia la velocidad del choque.
static func bump(a: KartSim, b: KartSim) -> void:
	var d := Vector2(b.p.x - a.p.x, b.p.z - a.p.z)
	var dist := d.length()
	if dist >= RADIUS * 2.0 or absf(a.p.y - b.p.y) > 2.0:
		return
	var nor := d / dist if dist > 0.001 else Vector2.RIGHT
	var push := (RADIUS * 2.0 - dist) * 0.5
	a.p -= Vector3(nor.x, 0, nor.y) * push
	b.p += Vector3(nor.x, 0, nor.y) * push
	var rel := (a.vel - b.vel).dot(nor)
	if rel > 0.0:
		a.vel -= nor * rel * 0.8
		b.vel += nor * rel * 0.8
		a.hit = maxf(a.hit, minf(1.0, rel / 12.0))
		b.hit = maxf(b.hit, minf(1.0, rel / 12.0))

## Bot: apunta a un punto más adelante, en su carril. Devuelve el stick.
func bot_steer(lane: float) -> float:
	var ahead := 9.0 + maxf(0.0, speed()) * 0.45
	var t := track.point(s + ahead, lane)
	var want := atan2(t.z - p.z, t.x - p.x)
	return clampf(wrapf(want - heading, -PI, PI) * 2.6, -1, 1)
