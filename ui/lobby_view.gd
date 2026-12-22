## Pantalla de lobby en la tele: QR + URL, 8 lugares de jugador, ayuda y errores.
class_name LobbyView
extends Control

const QRCode := preload("res://addons/kenyoni/qr_code/qr_code.gd")
const SLOT_COUNT := 8

var _qr := TextureRect.new()
var _url := Label.new()
var _slots: Array = []  # [{panel: PanelContainer, label: Label}]
var _error := Label.new()
var _ip_hint := Label.new()
var _help := Label.new()
var _selected_name := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color("#14162b")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 80)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(left)
	left.add_child(_title("Party Hub", 96))
	left.add_child(_title("Escaneá el QR con el celular", 40))
	_qr.custom_minimum_size = Vector2(480, 480)
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(_qr)
	_url.add_theme_font_size_override("font_size", 44)
	_url.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_url)
	_ip_hint.add_theme_font_size_override("font_size", 24)
	_ip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ip_hint.modulate = Color(1, 1, 1, 0.6)
	left.add_child(_ip_hint)

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 14)
	root.add_child(right)
	right.add_child(_title("Jugadores", 56))
	for i in SLOT_COUNT:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(520, 72)
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 40)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel.add_child(label)
		right.add_child(panel)
		_slots.append({"panel": panel, "label": label})
	_help.add_theme_font_size_override("font_size", 24)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_help)
	_update_help()

	_error.add_theme_font_size_override("font_size", 36)
	_error.add_theme_color_override("font_color", Color("#ff6b6b"))
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_error)
	_error.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_error.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_error.position.y -= 60
	set_players([], -1)

func set_url(url: String, has_other_ips: bool) -> void:
	_url.text = url
	_ip_hint.text = "¿No conecta? Tab = probar otra dirección" if has_other_ips else ""
	var qr := QRCode.new(QRCode.ErrorCorrection.MEDIUM)
	qr.put_byte(url.to_utf8_buffer())
	_qr.texture = ImageTexture.create_from_image(QRCode.generate_image(qr.encode(), 1))

func set_players(players: Array, host_id: int) -> void:
	for i in SLOT_COUNT:
		var slot: Dictionary = _slots[i]
		var p: Dictionary = {}
		for candidate in players:
			if candidate.id == i + 1:
				p = candidate
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(14)
		style.content_margin_left = 24
		if p.is_empty():
			style.bg_color = Color(1, 1, 1, 0.06)
			slot.label.text = "—"
			slot.label.modulate = Color(1, 1, 1, 0.3)
		else:
			style.bg_color = Color(p.color) if p.connected else Color(p.color).lerp(Color("#555555"), 0.75)
			slot.label.text = ("★ " if p.id == host_id else "") + p.name
			slot.label.modulate = Color(1, 1, 1, 1.0 if p.connected else 0.45)
		slot.panel.add_theme_stylebox_override("panel", style)

## Nombre del juego que arranca Enter (lo elige main.gd con las teclas 1 y 2).
func set_selected_game(display_name: String) -> void:
	_selected_name = display_name
	_update_help()

func help_text() -> String:
	return _help.text

func _update_help() -> void:
	var enter := "Enter = empezar (%s)" % _selected_name if _selected_name != "" else "Enter = empezar"
	_help.text = "★ = anfitrión elige desde el celular  ·  1 = Arena  2 = Fútbol  3 = Carreras  ·  " + enter

func show_error(text: String) -> void:
	_error.text = text

func _title(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
