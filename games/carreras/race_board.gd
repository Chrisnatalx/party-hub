## Con 3 jugadores sobra un cuarto de pantalla: mapa de la pista y posiciones.
class_name RaceBoard
extends Control

var game: Node

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a1230"))
	var t: RaceTrack = game.track
	var box := AABB(t.pos[0], Vector3.ZERO)
	for p in t.pos:
		box = box.expand(p)
	var area := Rect2(size * Vector2(0.06, 0.10), size * Vector2(0.56, 0.80))
	var k := minf(area.size.x / box.size.x, area.size.y / box.size.z)
	var to_map := func(p: Vector3) -> Vector2: return area.get_center() + Vector2(p.x - box.get_center().x, p.z - box.get_center().z) * k
	var line := PackedVector2Array()
	for i in range(0, t.count + 4, 4):
		line.append(to_map.call(t.pos[i % t.count]))
	draw_polyline(line, Color("2c3f78"), 18.0, true)
	draw_polyline(line, Color("dbe7ff"), 9.0, true)
	draw_circle(to_map.call(t.pos[0]), 9.0, Color("c8142b"))
	var y := size.y * 0.2
	for r in game.ranking():
		draw_circle(to_map.call(r.sim.p), 12.0, Color("0a1230"))
		draw_circle(to_map.call(r.sim.p), 9.0, r.color)
		RaceHud.text(self, Vector2(size.x * 0.68, y), "%d°  %s" % [r.place, r.name], int(size.y * 0.055), Color.WHITE if r.id >= 0 else Color("8fa3cc"))
		y += size.y * 0.11
