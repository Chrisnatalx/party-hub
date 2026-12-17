## Arma los dos equipos del Fútbol: 1 arquero IA + 4 de campo por lado.
## Los humanos se alternan Rojo/Azul (el primero a Rojo) y ocupan primero
## delantero y medios; la IA completa. Un slot es:
## {slot, team, role, number, human_id (-1 = IA), name, ring ("" = sin aro)}.
class_name FutbolTeams
extends RefCounted

const ROLES: Array[String] = ["gk", "def", "mid", "mid", "fwd"]
const NUMBERS: Array[int] = [1, 2, 6, 8, 9]
## Orden en que los humanos ocupan los índices de campo (fwd, mid, mid, def).
const HUMAN_ORDER: Array[int] = [4, 3, 2, 1]
const TEAM_COLORS := {"red": "#d62828", "blue": "#1d4ed8"}
const TEAM_NAMES := {"red": "Rojo", "blue": "Azul"}

static func build(humans: Array) -> Dictionary:
	var teams := {"red": [], "blue": []}
	var slot_id := 0
	for key in ["red", "blue"]:
		for i in ROLES.size():
			teams[key].append({"slot": slot_id, "team": key, "role": ROLES[i], "number": NUMBERS[i],
				"human_id": -1, "name": "CPU %d" % NUMBERS[i], "ring": ""})
			slot_id += 1
	var used := {"red": 0, "blue": 0}
	for i in mini(humans.size(), 8):
		var key := "red" if i % 2 == 0 else "blue"
		var s: Dictionary = teams[key][HUMAN_ORDER[used[key]]]
		used[key] += 1
		s.human_id = humans[i].id
		s.name = humans[i].name
		s.ring = humans[i].color
	return teams

static func other(team: String) -> String:
	return "blue" if team == "red" else "red"

## {"red": [ids], "blue": [ids]} de los humanos, en el orden en que ocuparon los slots.
static func human_ids_by_team(teams: Dictionary) -> Dictionary:
	var out := {"red": [], "blue": []}
	for key in ["red", "blue"]:
		for idx in HUMAN_ORDER:
			var id: int = teams[key][idx].human_id
			if id != -1:
				out[key].append(id)
	return out
