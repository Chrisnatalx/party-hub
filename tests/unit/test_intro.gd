## Tests de la presentación de Pantomik al abrir.
extends TestCase

var ended := 0

func _intro() -> Intro:
	ended = 0
	var i := Intro.new()
	add_child(i)
	i.set_process(false)
	i.done.connect(func(): ended += 1)
	return i

func _key(i: Intro, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	i._input(e)

func test_termina_sola_una_vez_y_ocupa_toda_la_pantalla() -> void:
	var i := _intro()
	assert_true(i.size.x > 0.0 and i.size.y > 0.0, str(i.size))
	while i.t < Intro.LENGTH:
		i.advance(1.0 / 60.0)
	i.advance(1.0)
	assert_eq(ended, 1)
	assert_true(i.is_queued_for_deletion())

func test_una_tecla_la_saltea() -> void:
	var i := _intro()
	i.advance(0.5)
	_key(i, KEY_SPACE)
	i.advance(0.4)
	assert_eq(ended, 1)

func test_pantalla_completa_no_la_saltea() -> void:
	var i := _intro()
	i.advance(0.5)
	_key(i, KEY_F11)
	assert_true(i.t < 1.0)
	i.queue_free()
