## Ayudas de pase y tiro (funciones puras sobre el plano XZ como Vector2(x, z)).
## Toleran el retraso de la tele: el pase va al compañero mejor alineado y el
## tiro siempre apunta al arco.
class_name PassLogic
extends RefCounted

const MAX_PASS_DIST := 25.0
const PASS_CONE_DEG := 45.0
const SHOT_SIDE_Z := 1.8
const SHOT_LOW_Y := 0.5
const OVERCHARGE_FROM := 0.9

## mates: [{id, pos: Vector2}]. dir: joystick; si es casi cero se usa attack_dir.
## Devuelve el id del receptor o -1.
static func pick_receiver(from: Vector2, dir: Vector2, attack_dir: Vector2, mates: Array) -> int:
	if dir.length() < 0.2:
		return _closest_ahead(from, attack_dir, mates)
	var d := dir.normalized()
	var best := -1
	var best_angle := INF
	var best_dist := INF
	for m in mates:
		var to: Vector2 = m.pos - from
		var dist := to.length()
		if dist < 0.5 or dist > MAX_PASS_DIST:
			continue
		var angle := rad_to_deg(absf(d.angle_to(to)))
		if angle > PASS_CONE_DEG:
			continue
		if angle < best_angle - 5.0 or (absf(angle - best_angle) <= 5.0 and dist < best_dist):
			best = m.id
			best_angle = angle
			best_dist = dist
	return best

## Sin joystick: el compañero más cercano que está hacia adelante.
static func _closest_ahead(from: Vector2, attack_dir: Vector2, mates: Array) -> int:
	var best := -1
	var best_dist := INF
	for m in mates:
		var to: Vector2 = m.pos - from
		var dist := to.length()
		if dist < 0.5 or dist > MAX_PASS_DIST or to.dot(attack_dir) <= 0.0:
			continue
		if dist < best_dist:
			best = m.id
			best_dist = dist
	return best

static func pass_speed(dist: float) -> float:
	return clampf(6.0 + dist * 0.6, 8.0, 18.0)

## stick_z: componente Z del joystick (elige palo). rng: valor en [0,1) para el error.
static func shot_target(goal_x: float, stick_z: float, charge: float, rng: float) -> Vector3:
	var z := 0.0
	if stick_z < -0.3:
		z = -SHOT_SIDE_Z
	elif stick_z > 0.3:
		z = SHOT_SIDE_Z
	var y := SHOT_LOW_Y + maxf(0.0, charge - OVERCHARGE_FROM) * 25.0
	var over := clampf((charge - OVERCHARGE_FROM) / (1.0 - OVERCHARGE_FROM), 0.0, 1.0)
	z += (rng - 0.5) * 1.2 * over
	return Vector3(goal_x, y, z)

static func shot_speed(charge: float) -> float:
	return lerpf(14.0, 26.0, clampf(charge, 0.0, 1.0))
