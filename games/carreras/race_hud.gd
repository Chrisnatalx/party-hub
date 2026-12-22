## HUD de una pantalla: puesto, vuelta, nombre, velocidad, carga de derrape y mensajes.
class_name RaceHud
extends Control

var kart: KartSim
var player_name := ""
var color := Color.WHITE
var place := 1
var lap := 1
var laps := 3
var message := ""
var _shown := ""
var _msg_t := 0.0
var _speed := 0.0

static var _font: FontVariation

static func font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 0.9
		_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.16, 1), Vector2.ZERO)
	return _font

func _process(dt: float) -> void:
	if message != _shown:
		_shown = message
		_msg_t = 0.0
	_msg_t += dt
	if kart != null:
		_speed = lerpf(_speed, absf(kart.speed()) * 4.6, 1.0 - exp(-10.0 * dt))
	queue_redraw()

static func text(c: CanvasItem, at: Vector2, s: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	at.x -= w * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	c.draw_string_outline(f, at + Vector2(0, px * 0.05), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(px * 0.28), Color(0.02, 0.04, 0.12, 0.85))
	c.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

func _draw() -> void:
	if kart == null:
		return
	# Escala con la altura y el ancho de esta pantalla, no de la tele.
	var u := minf(size.y / 540.0, size.x / 800.0)
	var m := 26.0 * u
	var medal: Color = [Color("ffd04a"), Color("dfe8f5"), Color("f0a060")][place - 1] if place <= 3 else Color.WHITE
	text(self, Vector2(m, size.y - m), "%d°" % place, int(92 * u), medal)
	text(self, Vector2(m, m + 30 * u), "VUELTA %d/%d" % [lap, laps], int(30 * u), Color.WHITE)
	var chip := Rect2(m, m + 42 * u, 6 * u, 26 * u)
	draw_rect(chip, color)
	text(self, Vector2(m + 14 * u, m + 64 * u), player_name, int(23 * u), color.lightened(0.35))
	var r := Vector2(size.x - m, size.y - m)
	text(self, r - Vector2(0, 20 * u), "%d" % roundi(_speed), int(58 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	text(self, r, "km/h", int(19 * u), Color("b9cdf0"), HORIZONTAL_ALIGNMENT_RIGHT)
	# Barra de derrape: celeste = turbo chico, naranja = turbo grande
	var bar := Rect2(r.x - 190 * u, r.y - 86 * u, 190 * u, 10 * u)
	var fill := clampf(kart.charge / KartSim.CHARGE_TIMES[1], 0, 1)
	if kart.boost > 0.0:
		fill = kart.boost / KartSim.BOOST_TIMES[1]
	if fill > 0.0:
		draw_rect(bar.grow(3 * u), Color(0.02, 0.04, 0.12, 0.7))
		var c: Color = [Color("9fb3d6"), Color("4fc3ff"), Color("ff9a3a")][kart.charge_level()]
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), Color("ffe27a") if kart.boost > 0.0 else c)
	if message != "":
		var pop := 1.0 + 0.7 * exp(-_msg_t * 9.0)
		text(self, Vector2(size.x * 0.5, size.y * 0.40), message, int((120 if message.length() <= 3 else 58) * u * pop), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
