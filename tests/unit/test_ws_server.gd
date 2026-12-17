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
	var replied := false
	for i in 300:
		await get_tree().process_frame
		client.poll()
		if client.get_ready_state() == WebSocketPeer.STATE_OPEN and not sent:
			client.send_text("{basura")
			client.send_text('{"t":"ping"}')
			sent = true
		if received.size() == 1 and reply.is_empty() and not replied:
			server.send(received[0][0], {"t": "pong"})
			replied = true
		while client.get_available_packet_count() > 0:
			reply = client.get_packet().get_string_from_utf8()
		if not reply.is_empty():
			break
	assert_eq(received.size(), 1, "solo el mensaje válido")
	if received.is_empty():
		server.stop()
		return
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

func test_peer_que_no_responde_pings_se_desconecta() -> void:
	var server := WsServer.new()
	server.heartbeat_seconds = 0.5
	add_child(server)
	assert_eq(server.listen(18081), OK)
	var opened := []
	var closed := []
	server.message_received.connect(func(peer_id, _msg): opened.append(peer_id))
	server.peer_disconnected.connect(func(peer_id): closed.append(peer_id))
	var client := WebSocketPeer.new()
	client.connect_to_url("ws://127.0.0.1:18081")
	# Cliente vivo hasta que abre; después deja de hacer poll (no contesta pings).
	for i in 300:
		await get_tree().process_frame
		client.poll()
		if client.get_ready_state() == WebSocketPeer.STATE_OPEN:
			client.send_text('{"t":"ping"}')
			client.poll()
			break
	for i in 30:
		await get_tree().process_frame
	assert_eq(opened.size(), 1, "el peer llegó a abrir")
	var deadline := Time.get_ticks_msec() + 8000
	while closed.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	assert_eq(closed.size(), 1, "el peer mudo se detecta como desconectado")
	server.stop()

func test_tcp_sin_handshake_se_descarta_sin_avisar() -> void:
	var server := WsServer.new()
	server.handshake_timeout_ms = 300
	add_child(server)
	assert_eq(server.listen(18081), OK)
	var closed := []
	server.peer_disconnected.connect(func(peer_id): closed.append(peer_id))
	var raw := StreamPeerTCP.new()
	raw.connect_to_host("127.0.0.1", 18081)
	for i in 20:
		await get_tree().process_frame
		raw.poll()
	assert_eq(server._peers.size(), 1, "queda pendiente")
	var deadline := Time.get_ticks_msec() + 3000
	while not server._peers.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		raw.poll()
	assert_eq(server._peers.size(), 0, "se descartó por timeout")
	assert_eq(closed.size(), 0, "no emite peer_disconnected")
	server.stop()

func test_frame_binario_se_descarta() -> void:
	var server := WsServer.new()
	add_child(server)
	assert_eq(server.listen(18081), OK)
	var received := []
	server.message_received.connect(func(peer_id, msg): received.append(msg))
	var client := WebSocketPeer.new()
	client.connect_to_url("ws://127.0.0.1:18081")
	var sent := false
	for i in 300:
		await get_tree().process_frame
		client.poll()
		if client.get_ready_state() == WebSocketPeer.STATE_OPEN and not sent:
			client.send('{"t":"ping"}'.to_utf8_buffer())  # binario
			client.send_text('{"t":"ping"}')
			sent = true
		if not received.is_empty():
			break
	assert_eq(received.size(), 1, "solo el texto")
	client.close()
	server.stop()
