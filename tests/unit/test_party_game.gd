## Tests del contrato base PartyGame.
extends TestCase

func test_broadcast_manda_a_todos_los_jugadores() -> void:
	var game := PartyGame.new()
	add_child(game)
	var sent := []
	game.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	game.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 3, "name": "Caro", "color": "#ffbe0b"}])
	game.broadcast({"t": "state", "text": "hola"})
	assert_eq(sent, [[1, {"t": "state", "text": "hola"}], [3, {"t": "state", "text": "hola"}]])

func test_broadcast_sin_send_no_falla() -> void:
	var game := PartyGame.new()
	add_child(game)
	game.start([{"id": 1, "name": "Ana", "color": "#e63946"}])
	game.broadcast({"t": "state", "text": "hola"})
	assert_true(true)
