## Tests de WsServer con un cliente WebSocket real dentro de Godot.
extends TestCase

func test_recibe_valida_responde_y_detecta_cierre() -> void:
	var server := WsServer.new()
	add_child(server)
	assert_eq(server.listen(18081), OK)
	var received := []
	var closed := []
	server.message_received.connect(func(peer_id, msg): received.append([peer_id, msg]))
	server.peer_disconnected.connect(func(peer_id): closed.append(peer_id))

	var client := WebSocketPeer.new()
	client.connect_to_url("ws://127.0.0.1:18081")
	var sent := false
	var reply := ""
	for i in 300:
		await get_tree().process_frame
		client.poll()
		if client.get_ready_state() == WebSocketPeer.STATE_OPEN and not sent:
			client.send_text("{basura")
			client.send_text('{"t":"ping"}')
			sent = true
		if received.size() == 1 and reply.is_empty():
			server.send(received[0][0], {"t": "pong"})
		while client.get_available_packet_count() > 0:
			reply = client.get_packet().get_string_from_utf8()
		if not reply.is_empty():
			break
	assert_eq(received.size(), 1, "solo el mensaje válido")
	assert_eq(received[0][1], {"t": "ping"})
	assert_eq(reply, '{"t":"pong"}')

	client.close()
	for i in 300:
		await get_tree().process_frame
		client.poll()
		if not closed.is_empty():
			break
	assert_eq(closed, [received[0][0]])
	server.stop()
