## Tests de PlayerRegistry: slots, host, reconexión, nombres.
extends TestCase

var reg: PlayerRegistry

func _init() -> void:
	reg = PlayerRegistry.new()

func test_primer_jugador_ocupa_slot_1_con_su_color() -> void:
	var r := reg.join(100, "Ana", "")
	assert_eq(r.status, "new")
	assert_eq(r.player.id, 1)
	assert_eq(r.player.color, PlayerRegistry.COLORS[0])
	assert_eq(r.player.token.length(), 32)

func test_noveno_jugador_recibe_full() -> void:
	for i in 8:
		assert_eq(reg.join(100 + i, "J%d" % i, "").status, "new")
	assert_eq(reg.join(200, "Nueve", "").status, "full")

func test_nombre_saneado() -> void:
	assert_eq(PlayerRegistry.sanitize_name("  <b>Ana</b>  "), "bAna/b")
	assert_eq(PlayerRegistry.sanitize_name(""), "Jugador")
	assert_eq(PlayerRegistry.sanitize_name("Maximiliano Gonzalez"), "Maximiliano ")

func test_reconexion_con_token_conserva_slot() -> void:
	var p: Dictionary = reg.join(100, "Ana", "").player
	reg.disconnect_peer(100)
	var r := reg.join(101, "Otro nombre", p.token)
	assert_eq(r.status, "reconnected")
	assert_eq(r.player.id, 1)
	assert_eq(r.player.name, "Ana")
	assert_true(r.player.connected)
	assert_eq(reg.get_by_peer(101).id, 1)

func test_desconexion_de_peer_viejo_tras_reconectar_no_afecta() -> void:
	var p: Dictionary = reg.join(100, "Ana", "").player
	reg.join(101, "Ana", p.token)  # reconecta sin que el viejo haya cerrado
	assert_eq(reg.disconnect_peer(100), -1)
	assert_true(reg.get_player(1).connected)

func test_host_es_el_menor_slot_conectado() -> void:
	reg.join(100, "Ana", "")
	reg.join(101, "Beto", "")
	assert_eq(reg.host_id(), 1)
	reg.disconnect_peer(100)
	assert_eq(reg.host_id(), 2)
	reg.disconnect_peer(101)
	assert_eq(reg.host_id(), -1)

func test_host_no_se_pierde_si_entra_alguien_en_un_slot_menor() -> void:
	reg.join(100, "Ana", "")
	reg.join(101, "Beto", "")
	reg.disconnect_peer(100)
	assert_eq(reg.host_id(), 2)
	reg.prune_disconnected()  # libera el slot 1
	var r := reg.join(102, "Caro", "")
	assert_eq(r.player.id, 1)
	assert_eq(reg.host_id(), 2, "Beto sigue siendo host")

func test_host_no_se_pierde_si_vuelve_el_host_anterior() -> void:
	var ana: Dictionary = reg.join(100, "Ana", "").player
	reg.join(101, "Beto", "")
	reg.disconnect_peer(100)
	assert_eq(reg.host_id(), 2)
	reg.join(103, "Ana", ana.token)
	assert_eq(reg.host_id(), 2, "Ana vuelve pero Beto sigue siendo host")
	reg.disconnect_peer(101)
	assert_eq(reg.host_id(), 1, "si Beto se va, pasa al menor conectado")

func test_sala_llena_libera_slots_desconectados_fuera_de_partida() -> void:
	for i in 8:
		reg.join(100 + i, "J%d" % i, "")
	reg.disconnect_peer(103)
	var r := reg.join(200, "Nuevo", "")
	assert_eq(r.status, "new")
	assert_eq(r.player.id, 4)

func test_desconectado_en_partida_no_se_libera() -> void:
	for i in 8:
		reg.join(100 + i, "J%d" % i, "")
	reg.get_player(4).in_match = true
	reg.disconnect_peer(103)
	assert_eq(reg.join(200, "Nuevo", "").status, "full")

func test_all_ordenado_por_slot() -> void:
	reg.join(100, "Ana", "")
	reg.join(101, "Beto", "")
	var ids := []
	for p in reg.all():
		ids.append(p.id)
	assert_eq(ids, [1, 2])

func test_mismo_peer_no_ocupa_otro_slot() -> void:
	for i in 8:
		var r := reg.join(100, "Ana", "")
		assert_eq(r.player.id, 1)
		assert_eq(r.status, "new" if i == 0 else "reconnected")
	assert_eq(reg.all().size(), 1)
	assert_eq(reg.join(101, "Beto", "").status, "new")
	assert_eq(reg.all().size(), 2)

func test_nombre_sin_invisibles_ni_controles() -> void:
	assert_eq(PlayerRegistry.sanitize_name("A" + char(0x200B) + "n" + char(0x202E) + "a" + char(0x7F) + char(0x85) + char(0x2066)), "Ana")
	assert_eq(PlayerRegistry.sanitize_name(char(0x200B) + char(0x202E) + char(0x2069) + char(0x9F)), "Jugador")
