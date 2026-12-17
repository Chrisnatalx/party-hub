## Juego falso que registra lo que Session le manda.
extends PartyGame

var inputs: Array = []
var disconnected: Array = []
var reconnected: Array = []

func on_input(player_id: int, input: Dictionary) -> void:
	inputs.append([player_id, input])

func on_player_disconnected(player_id: int) -> void:
	disconnected.append(player_id)

func on_player_reconnected(player_id: int) -> void:
	reconnected.append(player_id)
