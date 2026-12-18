## Ubicaciones del Fútbol para saques (funciones estáticas, sin física): lugar
## libre lejos de la pelota, posición de cada uno en el saque inicial, quién saca
## una reanudación y hacia dónde mira. futbol.gd las aplica con place_at.
class_name FutbolPlacement
extends RefCounted

const HUMAN_TAKER_DIST := 10.0
const MATE_DIST := 1.5            # compañeros: no encima de la pelota
const SPACING := 0.9              # entre dos ubicados

static func attack_dir(team: String) -> Vector2:
	return Vector2(FutbolRules.attack_sign(team), 0.0)

## Lugar a ≥ min_d de center, cerca de la dirección preferida, dentro de la
## cancha y a ≥ SPACING de los ya ubicados. half_sign != 0: solo en esa mitad
## (x * half_sign >= 0).
static func free_spot(center: Vector2, pref: Vector2, min_d: float, placed: Array, half_sign := 0.0) -> Vector2:
	var base_angle := pref.angle() if pref.length() > 0.01 else (PI if center.x > 0.0 else 0.0)
	# Si el anillo a min_d está lleno (p. ej. en una esquina), se prueba más lejos.
	for ring in 6:
		var r := min_d + ring * SPACING
		for i in 48:
			var off := (i + 1) / 2 * (PI / 24.0) * (1.0 if i % 2 == 0 else -1.0)
			var p := center + Vector2.from_angle(base_angle + off) * r
			if absf(p.x) > FutbolField.HALF_L - 0.5 or absf(p.y) > FutbolField.HALF_W - 0.5:
				continue
			if half_sign != 0.0 and p.x * half_sign < 0.0:
				continue
			if placed.any(func(q: Vector2) -> bool: return q.distance_to(p) < SPACING):
				continue
			return p
	# Sin lugar (no pasa en la práctica): hacia el centro de la cancha.
	return center + (Vector2.ZERO - center).normalized() * min_d if center.length() > 0.01 else Vector2(-half_sign * min_d, 0.0)

## Posición en el saque inicial de un futbolista (dict como en AiBrain) que NO
## es el que saca: arquero en su línea, el resto en su base y en su mitad; los
## rivales del que saca a ≥ rival_dist del medio.
static func kickoff_spot(me: Dictionary, kicking_team: String, rival_dist: float, placed: Array) -> Vector2:
	if me.role == "gk":
		return AiBrain.gk_target(me, Vector2.ZERO)
	var att := float(FutbolRules.attack_sign(me.team))
	var p := AiBrain.base_pos(me, Vector2.ZERO)
	if p.x * att > -1.0:
		p.x = -att  # cada uno en su mitad
	var min_d := rival_dist if me.team != kicking_team else MATE_DIST
	if p.length() < min_d or placed.any(func(q: Vector2) -> bool: return q.distance_to(p) < SPACING):
		p = free_spot(Vector2.ZERO, Vector2(-att, 0.0), maxf(min_d, p.length()), placed, -att)
	return p

## Quién saca: el humano conectado del equipo más cercano a ≤ HUMAN_TAKER_DIST;
## si no, la IA de campo más cercana (el arquero en el saque de arco). Si el
## equipo no tiene IA de campo (4 humanos), el humano más cercano. Los caídos o
## barriendo no sacan.
static func pick_taker(kind: String, team: String, p: Vector2, footballers: Array) -> Footballer:
	# Los caídos o barriendo no sacan.
	var mine := footballers.filter(func(f: Footballer) -> bool: return f.team == team \
		and f.state != Footballer.State.DOWN and f.state != Footballer.State.SLIDING)
	if kind == "goal_kick":
		for f in mine:
			if f.role == "gk":
				return f
	var humans := mine.filter(func(f: Footballer) -> bool: return not f.is_ai() and f.role != "gk")
	var h := _closest(humans, p)
	if h != null and h.plane_pos().distance_to(p) <= HUMAN_TAKER_DIST:
		return h
	var ai := _closest(mine.filter(func(f: Footballer) -> bool: return f.is_ai() and f.role != "gk"), p)
	if ai != null:
		return ai
	return h if h != null else _closest(mine, p)

## Hacia dónde mira el que saca: lateral hacia adentro, córner hacia el centro,
## el resto hacia el arco rival.
static func restart_facing(kind: String, team: String, p: Vector2) -> Vector2:
	match kind:
		"throw_in":
			return Vector2(0.0, -signf(p.y) if p.y != 0.0 else 1.0)
		"corner":
			return (Vector2.ZERO - p).normalized()
	return attack_dir(team)

static func _closest(list: Array, p: Vector2) -> Footballer:
	var best: Footballer = null
	var best_d := INF
	for f in list:
		var d: float = f.plane_pos().distance_to(p)
		if d < best_d:
			best = f
			best_d = d
	return best
