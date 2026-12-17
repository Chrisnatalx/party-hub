## Tests de HttpServer: rutas permitidas y respuestas de error.
extends TestCase

func _resp(req: String) -> String:
	return HttpServer.build_response(req).get_string_from_utf8()

func test_raiz_devuelve_html() -> void:
	var r := _resp("GET / HTTP/1.1\r\nHost: x\r\n\r\n")
	assert_true(r.begins_with("HTTP/1.1 200 OK"), "status")
	assert_true(r.contains("Content-Type: text/html; charset=utf-8"), "mime")
	assert_true(r.contains("<!DOCTYPE html>"), "body")

func test_query_string_se_ignora() -> void:
	assert_true(_resp("GET /?v=2 HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 200"))

func test_js_y_css() -> void:
	assert_true(_resp("GET /app.js HTTP/1.1\r\n\r\n").contains("text/javascript"))
	assert_true(_resp("GET /style.css HTTP/1.1\r\n\r\n").contains("text/css"))

func test_ruta_desconocida_o_traversal_da_404() -> void:
	assert_true(_resp("GET /../project.godot HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 404"))
	assert_true(_resp("GET /main.gd HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 404"))

func test_post_da_405() -> void:
	assert_true(_resp("POST / HTTP/1.1\r\n\r\n").begins_with("HTTP/1.1 405"))

func test_basura_da_400() -> void:
	assert_true(_resp("hola\r\n\r\n").begins_with("HTTP/1.1 400"))

func test_servidor_real_responde() -> void:
	var server := HttpServer.new()
	add_child(server)
	assert_eq(server.listen(18080), OK)
	var client := StreamPeerTCP.new()
	client.connect_to_host("127.0.0.1", 18080)
	var got := ""
	var sent := false
	for i in 120:
		await get_tree().process_frame
		client.poll()
		if client.get_status() == StreamPeerTCP.STATUS_CONNECTED and not sent:
			client.put_data("GET / HTTP/1.1\r\n\r\n".to_utf8_buffer())
			sent = true
		if client.get_available_bytes() > 0:
			got += client.get_utf8_string(client.get_available_bytes())
		if got.contains("</html>"):
			break
	assert_true(got.begins_with("HTTP/1.1 200"), "respuesta real")
	server.stop()
