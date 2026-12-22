## Catálogo de pistas: trazado, mundo y foto para la votación.
class_name RaceTracks
extends RefCounted

const VILLAGE := preload("res://games/carreras/worlds/world_village.gd")
const TOYS := preload("res://games/carreras/worlds/world_toys.gd")
const ICE := preload("res://games/carreras/worlds/world_ice.gd")
const CANDY := preload("res://games/carreras/worlds/world_candy.gd")
const BEACH := preload("res://games/carreras/worlds/world_beach.gd")

const IDS := ["village", "toys", "ice", "candy", "beach"]
const NAMES := {"village": "Pueblo nevado", "toys": "Fábrica de juguetes", "ice": "Cueva de hielo", "candy": "Mundo de golosinas", "beach": "Playa navideña"}

## (x, z, altura), igual que RaceTrack.POINTS.
const POINTS := {
	"village": RaceTrack.POINTS,
	"toys": [
		Vector3(-24, 84, 0), Vector3(36, 84, 0), Vector3(88, 76, 0), Vector3(112, 44, 0.5), Vector3(94, 12, 1.5),
		Vector3(50, 14, 2), Vector3(8, 24, 2), Vector3(-26, 10, 1.5), Vector3(-22, -24, 1), Vector3(18, -36, 1.5),
		Vector3(62, -34, 2), Vector3(93, -42, 1.5), Vector3(103, -68, 1), Vector3(82, -90, 0.5), Vector3(36, -92, 0),
		Vector3(-16, -82, 0), Vector3(-66, -72, 0), Vector3(-106, -46, 0), Vector3(-119, 4, 0), Vector3(-108, 56, 0), Vector3(-74, 82, 0),
	],
	"ice": [
		Vector3(-20, 86, 0), Vector3(45, 86, 2), Vector3(98, 70, 8), Vector3(119, 25, 15), Vector3(104, -25, 20),
		Vector3(64, -60, 24), Vector3(12, -62, 25), Vector3(-16, -30, 22), Vector3(-11, 10, 17), Vector3(-40, 34, 12),
		Vector3(-72, 14, 9), Vector3(-79, -22, 7), Vector3(-101, -37, 4.5), Vector3(-123, -24, 3), Vector3(-127, 12, 1.5),
		Vector3(-118, 56, 0), Vector3(-76, 82, 0),
	],
	"candy": [
		Vector3(-24, 84, 0), Vector3(40, 86, 0), Vector3(92, 68, 1), Vector3(96, 26, 3), Vector3(60, 2, 5),
		Vector3(56, -34, 5), Vector3(82, -63, 3), Vector3(73, -93, 1), Vector3(30, -94, 0), Vector3(0, -62, 1),
		Vector3(-14, -22, 3), Vector3(-44, -14, 4), Vector3(-66, -32, 3), Vector3(-92, -47, 1.5), Vector3(-118, -32, 0.5),
		Vector3(-119, 2, 0), Vector3(-110, 28, 0), Vector3(-110, 57, 0), Vector3(-78, 82, 0),
	],
	"beach": [
		Vector3(-30, 86, 0), Vector3(40, 86, 0), Vector3(100, 76, 0), Vector3(122, 36, 1), Vector3(98, 0, 3),
		Vector3(106, -42, 5), Vector3(74, -78, 5), Vector3(20, -80, 3), Vector3(-18, -48, 1.5), Vector3(-58, -46, 1),
		Vector3(-90, -59, 1), Vector3(-117, -42, 1), Vector3(-119, -6, 0.5), Vector3(-114, 24, 0), Vector3(-117, 55, 0), Vector3(-86, 82, 0),
	],
}

static func track(id: String) -> RaceTrack:
	return RaceTrack.new(POINTS[id])

static func world(id: String) -> RaceWorld:
	return {"village": VILLAGE, "toys": TOYS, "ice": ICE, "candy": CANDY, "beach": BEACH}[id].new()

static func photo(id: String) -> Texture2D:
	var path := "res://games/carreras/fotos/%s.jpg" % id
	return load(path) if ResourceLoader.exists(path) else null
