## Contrato que cumple todo juego.
##
## Ciclo de vida:
## - Session crea el juego con la fábrica registrada y emite `game_started`; main.gd lo
##   agrega al árbol ANTES de que Session llame a start(), así que _ready() corre primero.
## - Las subclases que redefinen start() tienen que llamar a super.start(p_players).
## - players = [{id: int, name: String, color: "#rrggbb"}]. Un jugador que se desconecta
##   sigue en la lista (se avisa con on_player_disconnected / on_player_reconnected).
## - on_input recibe {x: float, y: float, a: bool, b: bool} con x, y en [-1, 1]. y positivo =
##   joystick hacia abajo = +Z en el mundo (hacia la cámara). a = botón A apretado;
##   b = segundo botón (false si el layout no lo tiene).
## - `finished` se emite UNA sola vez con [{id, place}] del 1.º al último (otras claves,
##   como score, se ignoran). Después main libera el juego.
## - team_game = true en juegos por equipos (Fútbol): el resultado al celular lleva
##   team: true y place 1 = ganó su equipo, place 2 = perdió (of sigue siendo la
##   cantidad de jugadores de la partida, que no sirve como "de N" en ese caso).
## - El juego arma su propia cámara, entorno y HUD (CanvasLayer); main no pone nada en 3D.
## - on_controller_ready(player_id): ver su comentario; es donde se mandan labels y team.
## - controller_layout() puede devolver "joystick_button" o "joystick_2buttons".
## - El juego puede mandar a un jugador {"t":"labels","a":"Pase","b":"Tiro"} (texto de los
##   botones) y {"t":"team","color":"#rrggbb","name":"Rojo"} (barra de color del equipo).
## - Pausa (Escape o el celular): main congela el árbol, así que _process, _physics_process y
##   los tweens del juego se detienen solos, y Session suelta los mandos. No uses el reloj del
##   sistema (Time.get_ticks_msec) para la lógica: seguiría corriendo en pausa.
## - Para que aparezca en el lobby se registra en main.gd:
##   session.register_game("id", "Nombre", func() -> PartyGame: return MiJuego.new())
##   (ver games/arena/arena.gd como ejemplo).
class_name PartyGame
extends Node3D

## results: [{id: int, place: int, ...}] ordenado del 1.º al último.
signal finished(results: Array)

var players: Array = []  # [{id, name, color}]
var send: Callable = Callable()  # (player_id: int, msg: Dictionary) -> void
var team_game := false  # ver el contrato arriba

func controller_layout() -> String:
	return "joystick_button"

func start(p_players: Array) -> void:
	players = p_players

func on_input(_player_id: int, _input: Dictionary) -> void:
	pass

## Session la llama justo después de CADA mensaje "layout" enviado a ese jugador (inicio de
## la partida, reconexión, o join sobre un socket viejo). El celular resetea textos de botones
## y barra de equipo con el layout, así que acá se manda todo lo que deba mostrar
## ({"t":"labels",...}, {"t":"team",...}). Tiene que ser idempotente. En una reconexión real
## se llama DESPUÉS de on_player_reconnected.
func on_controller_ready(_player_id: int) -> void:
	pass

func on_player_disconnected(_player_id: int) -> void:
	pass

func on_player_reconnected(_player_id: int) -> void:
	pass

func send_to_player(player_id: int, msg: Dictionary) -> void:
	if send.is_valid():
		send.call(player_id, msg)

## Manda el mismo mensaje a todos los jugadores de la partida (los desconectados se descartan en Session).
func broadcast(msg: Dictionary) -> void:
	for p in players:
		send_to_player(p.id, msg)
