## Contrato que cumple todo juego. Session lo crea, lo agrega al árbol,
## llama a start() y le reenvía inputs. El juego avisa el final con `finished`.
class_name PartyGame
extends Node3D

## results: [{id: int, place: int, ...}] ordenado del 1.º al último.
signal finished(results: Array)

var players: Array = []  # [{id, name, color}]
var send: Callable = Callable()  # (player_id: int, msg: Dictionary) -> void

func controller_layout() -> String:
	return "joystick_button"

func start(p_players: Array) -> void:
	players = p_players

func on_input(_player_id: int, _input: Dictionary) -> void:
	pass

func on_player_disconnected(_player_id: int) -> void:
	pass

func on_player_reconnected(_player_id: int) -> void:
	pass

func send_to_player(player_id: int, msg: Dictionary) -> void:
	if send.is_valid():
		send.call(player_id, msg)
