## Reglas del Arena sin física: rondas, eliminaciones, puntaje y ranking.
## Gana la ronda el último en pie y la partida el primero en llegar a 3.
## Con 1 jugador es práctica: 3 caídas y termina.
class_name ArenaRules
extends RefCounted

const PRACTICE_ROUNDS := 3
const MAX_ROUNDS := 9

var player_ids: Array
var rounds_to_win: int
var practice: bool
var scores := {}  # id -> int
var alive: Array = []
var rounds_played := 0
var round_over := false
var last_round_winner := -1

func _init(ids: Array, p_rounds_to_win := 3) -> void:
	player_ids = ids.duplicate()
	rounds_to_win = p_rounds_to_win
	practice = ids.size() == 1
	for id in ids:
		scores[id] = 0

func start_round() -> void:
	alive = player_ids.duplicate()
	round_over = false
	last_round_winner = -1

func eliminate(id: int) -> void:
	if round_over or not alive.has(id):
		return
	alive.erase(id)
	if practice:
		if alive.is_empty():
			_finish_round(-1)
	elif alive.size() <= 1:
		_finish_round(alive[0] if alive.size() == 1 else -1)

func timeout_round() -> void:
	if not round_over:
		_finish_round(-1)

func is_match_over() -> bool:
	if rounds_played >= MAX_ROUNDS:
		return true
	if practice:
		return rounds_played >= PRACTICE_ROUNDS
	for id in scores:
		if scores[id] >= rounds_to_win:
			return true
	return false

## [{id, place, score}] de mayor a menor puntaje. Empates comparten puesto.
func ranking() -> Array:
	var ids := player_ids.duplicate()
	ids.sort_custom(func(a, b): return scores[a] > scores[b] or (scores[a] == scores[b] and a < b))
	var out := []
	var place := 0
	var prev := -1
	for i in ids.size():
		var s: int = scores[ids[i]]
		if s != prev:
			place = i + 1
			prev = s
		out.append({"id": ids[i], "place": place, "score": s})
	return out

func _finish_round(winner: int) -> void:
	round_over = true
	rounds_played += 1
	last_round_winner = winner
	if winner != -1:
		scores[winner] += 1
