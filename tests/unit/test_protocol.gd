## Tests de Protocol: lo que llega del celular se valida y normaliza.
extends TestCase

func test_join_valido() -> void:
	assert_eq(Protocol.parse('{"t":"join","name":"Ana","token":"abc"}'), {"t": "join", "name": "Ana", "token": "abc"})

func test_join_sin_token_usa_vacio() -> void:
	assert_eq(Protocol.parse('{"t":"join","name":"Ana"}'), {"t": "join", "name": "Ana", "token": ""})

func test_join_token_largo_es_invalido() -> void:
	assert_eq(Protocol.parse('{"t":"join","name":"Ana","token":"%s"}' % "x".repeat(65)), {})

func test_json_roto_es_invalido() -> void:
	assert_eq(Protocol.parse("{no es json"), {})

func test_no_objeto_es_invalido() -> void:
	assert_eq(Protocol.parse("[1,2]"), {})

func test_tipo_desconocido_es_invalido() -> void:
	assert_eq(Protocol.parse('{"t":"hackear"}'), {})

func test_input_se_recorta_a_menos1_y_1() -> void:
	assert_eq(Protocol.parse('{"t":"input","x":5,"y":-3,"a":true}'), {"t": "input", "x": 1.0, "y": -1.0, "a": true, "b": false})

func test_input_campos_faltantes_o_raros() -> void:
	assert_eq(Protocol.parse('{"t":"input","x":"mucho","a":"si"}'), {"t": "input", "x": 0.0, "y": 0.0, "a": false, "b": false})

func test_input_con_boton_b() -> void:
	assert_eq(Protocol.parse('{"t":"input","x":0,"y":0,"a":false,"b":true}'), {"t": "input", "x": 0.0, "y": 0.0, "a": false, "b": true})

func test_input_sin_b_o_b_invalido_es_false() -> void:
	assert_eq(Protocol.parse('{"t":"input","x":0,"y":0,"a":true}').b, false)
	assert_eq(Protocol.parse('{"t":"input","b":"si"}').b, false)

func test_start_requiere_juego() -> void:
	assert_eq(Protocol.parse('{"t":"start"}'), {})
	assert_eq(Protocol.parse('{"t":"start","game":"arena"}'), {"t": "start", "game": "arena"})

func test_ping() -> void:
	assert_eq(Protocol.parse('{"t":"ping"}'), {"t": "ping"})

func test_texto_demasiado_largo_es_invalido() -> void:
	assert_eq(Protocol.parse('{"t":"ping","x":"%s"}' % "x".repeat(3000)), {})

func test_encode() -> void:
	assert_eq(Protocol.encode({"t": "pong"}), '{"t":"pong"}')

func test_pausa_y_menu() -> void:
	assert_eq(Protocol.parse('{"t":"pause"}'), {"t": "pause"})
	assert_eq(Protocol.parse('{"t":"menu","do":"leave"}'), {"t": "menu", "do": "leave"})
	assert_eq(Protocol.parse('{"t":"menu","do":"quit"}'), {}, "el programa se cierra sólo desde la PC")
	assert_eq(Protocol.parse('{"t":"menu","do":5}'), {})
