## Reglas del Fútbol sin física: reloj (4 min reales = 0'..90'), goles, gol de oro,
## qué saque corresponde y resultado. Rojo ataca hacia +X y Azul hacia -X.
class_name FutbolRules
extends RefCounted

const MATCH_SECONDS := 240.0

var score := {"red": 0, "blue": 0}
var elapsed := 0.0
var clock_running := true
var golden_goal := false
var over := false

func tick(delta: float) -> void:
	if over or not clock_running:
		return
	elapsed += delta
	if not golden_goal and elapsed >= MATCH_SECONDS:
		if score.red == score.blue:
			golden_goal = true
		else:
			over = true

func goal(team: String) -> void:
	assert(score.has(team), "equipo desconocido: %s" % team)
	if over:
		return
	score[team] += 1
	if golden_goal:
		over = true

func display_minute() -> int:
	return mini(90, int(elapsed / MATCH_SECONDS * 90.0))

func winner() -> String:
	if score.red > score.blue:
		return "red"
	if score.blue > score.red:
		return "blue"
	return ""

## [{id, place}] de los humanos: ganadores place 1, perdedores place 2 (empate: todos 1).
func results(humans_by_team: Dictionary) -> Array:
	var w := winner()
	var out := []
	for key in ([w, FutbolTeams.other(w)] if w != "" else ["red", "blue"]):
		for id in humans_by_team.get(key, []):
			out.append({"id": id, "place": 1 if (w == "" or key == w) else 2})
	return out

static func attack_sign(team: String) -> int:
	return 1 if team == "red" else -1

## exit: "side" | "end". end_x_sign: signo de x por donde salió (solo "end").
## Devuelve {kind: "throw_in"|"goal_kick"|"corner", team}.
static func restart_for_exit(exit: String, end_x_sign: int, last_touch_team: String) -> Dictionary:
	if exit == "side":
		return {"kind": "throw_in", "team": FutbolTeams.other(last_touch_team)}
	var defender := "blue" if end_x_sign > 0 else "red"
	if last_touch_team == defender:
		return {"kind": "corner", "team": FutbolTeams.other(defender)}
	return {"kind": "goal_kick", "team": defender}
