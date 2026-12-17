## Juego falso que registra lo que Session le manda.
extends PartyGame

var inputs: Array = []
var disconnected: Array = []
var reconnected: Array = []
var controller_ready: Array = []

func on_controller_ready(player_id: int) -> void:
	controller_ready.append(player_id)
	# Marca en el flujo de mensajes para poder verificar que va DESPUÉS del layout.
	send_to_player(player_id, {"t": "ready_probe"})

func on_input(player_id: int, input: Dictionary) -> void:
	inputs.append([player_id, input])

func on_player_disconnected(player_id: int) -> void:
	disconnected.append(player_id)

func on_player_reconnected(player_id: int) -> void:
	reconnected.append(player_id)
