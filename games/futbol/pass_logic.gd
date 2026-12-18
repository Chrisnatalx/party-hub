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

## mates: [{id, pos: Vector2}]. dir: joystick; si es casi cero se usa el compañero
## más cercano hacia adelante (attack_dir). Devuelve el id del receptor o -1
## (-1 = el que llama hace el pase hacia adelante).
## Con joystick: entre los del cono y el alcance, los de ángulo a menos de 5° del
## mejor compiten por cercanía; a igual distancia gana el id menor.
static func pick_receiver(from: Vector2, dir: Vector2, attack_dir: Vector2, mates: Array) -> int:
	if dir.length() < 0.2:
		return _closest_ahead(from, attack_dir, mates)
	var d := dir.normalized()
	var cands := []
	var min_angle := INF
	for m in mates:
		var to: Vector2 = m.pos - from
		var dist := to.length()
		if dist < 0.5 or dist > MAX_PASS_DIST:
			continue
		var angle := rad_to_deg(absf(d.angle_to(to)))
		if angle > PASS_CONE_DEG:
			continue
		cands.append({"id": m.id, "angle": angle, "dist": dist})
		min_angle = minf(min_angle, angle)
	var best := -1
	var best_dist := INF
	for c in cands:
		if c.angle > min_angle + 5.0:
			continue
		if c.dist < best_dist or (c.dist == best_dist and c.id < best):
			best = c.id
			best_dist = c.dist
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
		if dist < best_dist or (dist == best_dist and m.id < best):
			best = m.id
			best_dist = dist
	return best

## Velocidad para que llegue a dist con PASS_ARRIVE_SPEED de sobra: la pelota
## (ball.gd) frena ~PASS_DECEL m/s por metro. Acotada a 8..18 m/s (spec 4.3).
const PASS_ARRIVE_SPEED := 3.0
const PASS_DECEL := 0.6

static func pass_speed(dist: float) -> float:
	return clampf(PASS_ARRIVE_SPEED + dist * PASS_DECEL, 8.0, 18.0)

## Devuelve el punto al que apuntar (la gravedad la resuelve quien dispara).
## stick_z: componente Z del joystick (elige palo). rng: valor en [0,1) para el error.
static func shot_target(goal_x: float, stick_z: float, charge: float, rng: float) -> Vector3:
	charge = clampf(charge, 0.0, 1.0)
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
