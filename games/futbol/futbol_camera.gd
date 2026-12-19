## Cámara del Fútbol: al costado (+Z), cerca y en altura, siguiendo la pelota.
## El encuadre es puro y testeable (frame): elige un foco en el piso (sigue la
## pelota en X y un poco en Z, tirando un poco hacia el centro de los humanos)
## y la escala mínima (alejarse, 1 a MAX_SCALE) con la que la pelota y los
## humanos entran en el cuadro, proyectando por el frustum real (fov vertical y
## aspecto de la pantalla, como Camera3D con KEEP_HEIGHT). El nodo lo suaviza
## en _process (cada frame dibujado, no a 60 Hz de física).
class_name FutbolCamera
extends Camera3D

const HEIGHT := 12.5         # a escala 1
const BACK := 15.0           # distancia horizontal en +Z desde el foco
const FOV := 45.0            # vertical
const LOOK_AHEAD := 2.0      # mira esto más allá del foco (-Z): menos pasto vacío abajo
const MAX_X := FutbolField.HALF_L - 7.0  # el foco nunca se corre más que esto
const HUMAN_PULL := 0.3      # cuánto tira el centro de los humanos del foco (0 = solo pelota)
const Z_FOLLOW := 0.55       # fracción de la Z que sigue
const MIN_Z := -4.0
const MAX_Z := 9.5
const MAX_SCALE := 1.25
const SMOOTH := 2.5          # 1/s, foco
const ZOOM_SMOOTH := 1.0     # 1/s, alejar/acercar (más lento: no "respira")
## Zona segura en NDC (-1..1): pies y marca de cada humano adentro de esto.
## Arriba queda lugar para el marcador.
const SAFE_X := 0.9
const SAFE_BOTTOM := -0.9
const SAFE_TOP := 0.7
## Alto (m) del punto de arriba de cada humano que tiene que entrar (chevron).
const MARK_TOP := 3.0
const BALL_SAFE := 0.8       # la pelota, más adentro todavía

var _ball: Node3D
var _humans: Array = []      # Footballer (solo humanos)
var _focus := Vector3.ZERO
var _scale := 1.0
var _snap := true

func _init() -> void:
	fov = FOV
	far = 300.0
	keep_aspect = Camera3D.KEEP_HEIGHT

## ball y los futbolistas humanos (los desconectados no cuentan para el encuadre).
func track(ball: Node3D, humans: Array) -> void:
	_ball = ball
	_humans = humans
	_snap = true

func _process(delta: float) -> void:
	if not is_instance_valid(_ball):
		return
	var pts := []
	for f in _humans:
		if f.human_connected:
			pts.append(f.global_position)
	var size := get_viewport().get_visible_rect().size
	var target := frame(_ball.global_position, pts, size.x / maxf(size.y, 1.0))
	if _snap:
		_snap = false
		_focus = target.focus
		_scale = target.scale
	else:
		_focus = _focus.lerp(target.focus, 1.0 - exp(-SMOOTH * delta))
		_scale = lerpf(_scale, target.scale, 1.0 - exp(-ZOOM_SMOOTH * delta))
	transform = rig_transform(_focus, _scale)

# --- Puro ---

## Transform de la cámara para un foco (en el piso) y una escala. Escalar
## alrededor del foco es una semejanza: un punto p entra a escala s si
## focus + (p - focus) / s entra a escala 1.
static func rig_transform(focus: Vector3, scale: float) -> Transform3D:
	var origin := focus + Vector3(0.0, HEIGHT, BACK) * scale
	var look := focus + Vector3(0.0, 0.0, -LOOK_AHEAD) * scale
	return Transform3D(Basis.IDENTITY, origin).looking_at(look, Vector3.UP)

## (x, y) en NDC (-1..1, y hacia arriba) y z = profundidad (> 0 delante).
static func project(xf: Transform3D, aspect: float, p: Vector3, fov_deg := FOV) -> Vector3:
	var q := xf.affine_inverse() * p
	var depth := -q.z
	if depth <= 0.001:
		return Vector3(INF, INF, depth)
	var t := tan(deg_to_rad(fov_deg) / 2.0)
	return Vector3(q.x / (depth * t * aspect), q.y / (depth * t), depth)

static func _inside(xf: Transform3D, aspect: float, p: Vector3, x_lim: float, bottom: float, top: float) -> bool:
	var n := project(xf, aspect, p)
	return n.z > 0.0 and absf(n.x) <= x_lim and n.y >= bottom and n.y <= top

## Pies y marca de cada humano, y la pelota, en la zona segura.
static func fits(xf: Transform3D, aspect: float, ball: Vector3, humans: Array) -> bool:
	var b := Vector3(ball.x, 0.0, ball.z)
	if not _inside(xf, aspect, b, BALL_SAFE, -BALL_SAFE, BALL_SAFE):
		return false
	for h in humans:
		if not _inside(xf, aspect, Vector3(h.x, 0.0, h.z), SAFE_X, SAFE_BOTTOM, SAFE_TOP):
			return false
		if not _inside(xf, aspect, Vector3(h.x, MARK_TOP, h.z), SAFE_X, SAFE_BOTTOM, SAFE_TOP):
			return false
	return true

## {focus: Vector3 (en el piso), scale: float en [1, MAX_SCALE]}.
## humans: posiciones (Vector3). aspect: ancho / alto de la pantalla.
static func frame(ball: Vector3, humans: Array, aspect := 16.0 / 9.0) -> Dictionary:
	var b := Vector3(ball.x, 0.0, ball.z)
	var center := Vector2(ball.x, ball.z)
	if not humans.is_empty():
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for h in humans:
			var p := Vector2(h.x, h.z)
			lo = lo.min(p)
			hi = hi.max(p)
		center = (lo + hi) / 2.0
	var focus := Vector3(lerpf(ball.x, center.x, HUMAN_PULL), 0.0, lerpf(ball.z, center.y, HUMAN_PULL) * Z_FOLLOW)
	# Si la pelota no entra a escala 1, el foco se acerca a ella lo justo.
	if not fits(rig_transform(focus, 1.0), aspect, b, []):
		var lo_t := 0.0
		var hi_t := 1.0
		for i in 16:
			var mid := (lo_t + hi_t) / 2.0
			if fits(rig_transform(focus.lerp(b, mid), 1.0), aspect, b, []):
				hi_t = mid
			else:
				lo_t = mid
		focus = focus.lerp(b, hi_t)
	focus.x = clampf(focus.x, -MAX_X, MAX_X)
	focus.z = clampf(focus.z, MIN_Z, MAX_Z)
	# Escala mínima con la que entra todo (búsqueda binaria: al alejarse, lo que
	# entra sigue entrando). Si no entra ni con la máxima, la máxima.
	var s := 1.0
	if not fits(rig_transform(focus, 1.0), aspect, b, humans):
		if not fits(rig_transform(focus, MAX_SCALE), aspect, b, humans):
			s = MAX_SCALE
		else:
			var lo_s := 1.0
			var hi_s := MAX_SCALE
			for i in 16:
				var mid := (lo_s + hi_s) / 2.0
				if fits(rig_transform(focus, mid), aspect, b, humans):
					hi_s = mid
				else:
					lo_s = mid
			s = hi_s
	return {"focus": focus, "scale": s}

static func target(ball: Vector3, humans: Array, aspect := 16.0 / 9.0) -> Transform3D:
	var f := frame(ball, humans, aspect)
	return rig_transform(f.focus, f.scale)
