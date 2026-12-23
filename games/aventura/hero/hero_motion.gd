## Cómo se mueve un personaje: con lo que pasa en las reglas calcula, cuadro a cuadro, dónde va
## cada hueso. No dibuja ni decide nada: el cuerpo ya se movió y acá se le busca la postura.
##
## Nada salta: las posturas se mezclan con pesos que cambian de a poco, los pies apoyados quedan
## clavados en el mundo y los demás llegan a su lugar corrigiendo la diferencia que traían.
##
## Uso: `setup(...)` una vez; por cuadro `foot(...)` (a pie, en el aire o nadando) o `ride(...)`
## (montado), y después se leen `pal`, `yaw` y los lugares `chest`, `head`, `hand`.
class_name HeroMotion
extends RefCounted

enum { HIPS, SPINE, CHEST, NECK, HEAD, EAR0, EAR1, TAIL0, TAIL1, TAIL2, TAIL3, ARM0, FORE0, HAND0, ARM1, FORE1, HAND1, LEG0, SHIN0, FOOT0, LEG1, SHIN1, FOOT1, SKIRT, SCARF, CAPE0, CAPE1, CAPE2, CAPE3 }
const COUNT := 29
const HIP := 0.635  # alto de la cadera en reposo
const ANKLE := 0.095
const LEG := 0.555  # de la cadera al tobillo, con la pierna estirada
const TOP := 7.2  # velocidad con la que la carrera es plena
const TOE := 0.13  # del tobillo a donde dobla la punta

## Cómo se sienta en cada montura, en el espacio del personaje (con los pies en y = 0 si estuviera
## parado): alto de la cadera, pies y manos a cada lado, cuánto se echa adelante y cuánto rebota.
const SEATS := {
	"dragon": {"hip": 0.30, "feet": Vector3(0.40, -0.10, 0.06), "hands": Vector3(0.17, 0.52, 0.42), "lean": 0.30, "bounce": 0.030, "out": 0.35, "wind": 6.5},
	"lobo": {"hip": 0.27, "feet": Vector3(0.40, -0.10, -0.02), "hands": Vector3(0.14, 0.42, 0.46), "lean": 0.50, "bounce": 0.055, "out": 0.25, "wind": 7.0, "toe": 0.35},
	"libelula": {"hip": 0.27, "feet": Vector3(0.40, -0.08, 0.04), "hands": Vector3(0.15, 0.50, 0.44), "lean": 0.34, "bounce": 0.012, "out": 0.3, "wind": 7.5, "toe": 0.3},
	"duna": {"hip": 0.50, "feet": Vector3(0.13, 0.0, 0.0), "hands": Vector3(0.40, 0.72, 0.16), "lean": 0.30, "bounce": 0.02, "out": 0.1, "wind": 7.0, "toe": 0.0, "free": true, "gaze": Vector2(-0.5, 0.0)},
	"trineo": {"hip": 0.20, "feet": Vector3(0.15, 0.03, 0.40), "hands": Vector3(0.27, 0.42, 0.36), "lean": 0.10, "bounce": 0.02, "out": 0.12, "wind": 5.0, "toe": -0.35}}

# lo que leen los demás
var pal := PackedVector3Array()  # por hueso: tres ejes y el origen, listos para la placa de video
var joint := PackedVector3Array()  # dónde quedó cada hueso, en el espacio del personaje
var yaw := 0.0
var chest := Transform3D.IDENTITY
var head := Transform3D.IDENTITY
var hand := [Transform3D.IDENTITY, Transform3D.IDENTITY]
var face := Vector4(0, 0, 0, 0)  # mirada x, y, párpados cerrados, humor (-1 bravo, 1 contento)
var mouth := Vector2(0.4, 0.0)  # sonrisa, abierta
var drag: Array = [Vector3.ZERO, Vector3.ZERO]  # para dónde se atrasa lo blando
var lift := 0.0  # saltito de festejo, que el cuerpo suma a su altura
var skid := 0.0  # 0..1: está frenando con derrape
var planted := [true, true]
var plant := [Vector3.ZERO, Vector3.ZERO]  # punta de cada pie apoyado, en el mundo
var stepped := -1  # pie que apoyó en este cuadro, o -1
var slide := false  # los pies patinan a propósito
# lo que le pide quien lo usa
var joy := 0.0  # segundos de festejo que quedan
var cast := 0.0  # 1 al tirar magia; baja solo
var shy := 0.0  # 0..1: tirita o está atrapado
var haul := false  # empuja algo
const OVERHEAD := ["fruit", "piece", "memory", "mote"]  # lo que se lleva en alto con las dos manos

var _rest := PackedVector3Array()
var _luck := 0.0  # para que no se muevan todos igual
var _kind := 0
var _trail := Vector3.ZERO  # la velocidad de hace un momento
var _was_p := Vector3.INF
var _turn := [0.0, 0.0]
var _lean := [Vector2.ZERO, Vector2.ZERO]
var _late := [Vector2.ZERO, Vector2.ZERO]  # el pecho llega después que la cadera
var _drop := [0.0, 0.0]  # se comprime al caer
var _phase := 0.0
var _go := 0.0
var _air := 0.0
var _wet := 0.0
var _swims := 0.0
var _deep := 0.0  # 0 = nada arriba, 1 = bucea
var _stroke := 0.0  # fase de la brazada
var _ball := 0.0  # adentro de la burbuja
var _shiver := 0.0
var _pace := 0.0  # rapidez y caída como las siente el cuerpo: sin los golpes de velocidad de un salto
var _sink := 0.0
var _whip := 0.0
var _hurt := 0.0
var _glide := 0.0
var _push := 0.0
var _hold := 0.0
var _torch := 0.0
var _lap := 0.0  # 1 = sentado: la falda se junta sobre los muslos
var staff := 0.0  # cuánto lleva la varita parada (1) o siguiendo a la mano (0)
var _joy := 0.0
var _still := 0.0  # segundos quieto
var _calm := 0.0
var _fear := 0.0
var _ouch := 0.0
var _hits := 0
var _air_t := 0.0
var _vy := 0.0
var _up := [-1.0, -1.0]  # avance del paso; -1 = apoyado
var _long := [0.2, 0.2]  # cuánto dura el paso
var _from := [Vector3.ZERO, Vector3.ZERO]
var _spot := [Vector3.ZERO, Vector3.ZERO]  # dónde se ve el pie ahora, en el mundo
var _err := [Vector3.ZERO, Vector3.ZERO]
var _toe := [0.0, 0.0]  # cabeceo del pie
var _way := [0.0, 0.0]  # hacia dónde apunta cada pie, en el mundo
var _tilt := [0.0, 0.0]  # pendiente bajo el pie
var _aim := [0.0, 0.0]
var _knee := [Vector3.BACK, Vector3.BACK]  # para dónde apunta cada rodilla
var _bend := [Vector3.ZERO, Vector3.ZERO]  # rodillas
var _slope := [0.0, 0.0]  # la que ya copió la bota
var _loose := false  # los pies venían en el aire
var _arm := [Vector3(0.1, 0.12, 0.3), Vector3(0.1, 0.12, 0.3)]  # balanceo, apertura, codo
var _grip := [Vector3.ZERO, Vector3.ZERO]
var _gripw := [0.0, 0.0]
var _look := [Vector2.ZERO, Vector2.ZERO]
var _ears := [Vector2.ZERO, Vector2.ZERO]
var _tail := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _cape := PackedVector2Array([Vector2(0.1, 0), Vector2(0.1, 0), Vector2(0.1, 0), Vector2(0.1, 0)])
var _capev := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _arm_inv := [Basis(), Basis()]
var _leg_inv := [Basis(), Basis()]
var _shin_inv := [Basis(), Basis()]
var _len := PackedFloat32Array()  # largos en reposo: brazo, antebrazo, muslo, pantorrilla
var _seat := [0.0, 0.0]
var _new := true
var _bf := Basis()
var _dt := 0.016
var _off := Vector3.ZERO

func setup(rest: PackedVector3Array, kind: int, luck: float, facing := 0.0) -> void:
	_rest = rest.duplicate()
	_kind = kind
	_luck = luck
	yaw = facing
	pal.resize(COUNT * 4)
	joint.resize(COUNT)
	for i in 2:
		_arm_inv[i] = _along(_rest[FORE0 + i * 3] - _rest[ARM0 + i * 3], Vector3.BACK).inverse()
		_leg_inv[i] = _along(_rest[SHIN0 + i * 3] - _rest[LEG0 + i * 3], Vector3.BACK).inverse()
		_shin_inv[i] = _along(_rest[FOOT0 + i * 3] - _rest[SHIN0 + i * 3], Vector3.BACK).inverse()
	_len = PackedFloat32Array([_rest[ARM0].distance_to(_rest[FORE0]), _rest[FORE0].distance_to(_rest[HAND0]), _rest[LEG0].distance_to(_rest[SHIN0]), _rest[SHIN0].distance_to(_rest[FOOT0])])

## Base con el eje Y a lo largo de `d` y Z lo más cerca posible de `front`.
static func _along(d: Vector3, front: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(front).normalized()
	return Basis(x, y, x.cross(y))

static func _spring(s: Array, to: Variant, stiff: float, damp: float, dt: float) -> Variant:
	return AdventureStage.spring(s, to, stiff, damp, dt)

func _put(i: int, b: Basis, p: Vector3) -> void:
	joint[i] = p
	var k := i * 4
	pal[k] = b.x
	pal[k + 1] = b.y
	pal[k + 2] = b.z
	pal[k + 3] = p - b * _rest[i]

## A pie, en el aire o en el agua. `at` = dónde se dibuja, `v` = velocidad que de verdad lleva,
## `ground` = alto del piso en un punto (x, z, desde qué altura).
func foot(h: AdventureBase.Hero, at: Vector3, v: Vector3, ground: Callable, dt: float, now: float) -> void:
	stepped = -1
	dt = minf(dt, 0.1)
	_dt = dt
	if _new or at.distance_to(_was_p) > 2.5 + v.length() * dt * 2.0:
		_appear(h, at, v, ground)
	var t := now + _luck * 7.3
	# ---- cómo viene
	var speed := Vector2(v.x, v.z).length()
	var soon := 1.0 - exp(-24.0 * dt)
	_pace += (speed - _pace) * soon
	_sink += (v.y - _sink) * soon
	var carried := at - _was_p - v * dt  # lo llevó un piso que se mueve
	_was_p = at
	var stick := Vector2(h.input.x, h.input.y)
	var push_ := stick.length()
	_trail = _trail.lerp(v, 1.0 - exp(-9.0 * dt))
	var want := atan2(h.face.x, h.face.y)
	var gap := angle_difference(yaw, want)
	if absf(gap) > 2.7 and _turn[1] * gap < 0.0 and absf(_turn[1]) > 1.0:
		gap -= signf(gap) * TAU  # sigue girando para el lado que ya venía
	_turn[0] = 0.0
	yaw = wrapf(yaw + float(_spring(_turn, gap, 420.0, 37.0, dt)), -PI, PI)
	var spin: float = _turn[1]
	var c := cos(yaw)
	var s := sin(yaw)
	var own := Vector3(v.x * c - v.z * s, v.y, v.x * s + v.z * c)
	var lead := v - _trail  # hacia dónde acelera
	lead = Vector3(lead.x * c - lead.z * s, lead.y, lead.x * s + lead.z * c)
	var air := not h.ground and not h.swim
	var runs := smoothstep(2.8, 6.2, _pace)
	_go += ((smoothstep(0.35, 1.5, speed) if h.ground else 0.0) - _go) * (1.0 - exp(-18.0 * dt))
	_wet += ((1.0 if h.swim and not h.ground else 0.0) - _wet) * (1.0 - exp(-7.0 * dt))
	_glide += ((1.0 if h.glide else 0.0) - _glide) * (1.0 - exp(-13.0 * dt))
	var blocked := h.ground and push_ > 0.5 and speed < 1.6 and shy <= 0.0 and h.carry != "load"
	_push += ((1.0 if haul or (blocked and _still > 0.12) else 0.0) - _push) * (1.0 - exp(-9.0 * dt))
	_hold += ((1.0 if h.carry in OVERHEAD else 0.0) - _hold) * (1.0 - exp(-11.0 * dt))
	_torch += ((1.0 if h.carry == "flame" else 0.0) - _torch) * (1.0 - exp(-11.0 * dt))
	_still = _still + dt if speed < 0.6 else 0.0
	_calm += ((1.0 if _still > 0.25 and h.ground and push_ < 0.2 and joy <= 0.0 else 0.0) - _calm) * (1.0 - exp(-(4.0 if _still > 0.25 else 14.0) * dt))
	joy = maxf(0.0, joy - dt)
	_joy += ((1.0 if joy > 0.0 and speed < 2.0 else 0.0) - _joy) * (1.0 - exp(-11.0 * dt))
	cast = maxf(0.0, cast - dt * 3.2)
	if h.hits != _hits:
		_hits = h.hits
		_ouch = 1.0
	_ouch = maxf(0.0, _ouch - dt * 2.4)
	_hurt += (smoothstep(0.0, 0.5, _ouch) - _hurt) * (1.0 - exp(-32.0 * dt))
	_lap *= exp(-10.0 * dt)
	_whip += (cast - _whip) * (1.0 - exp(-(38.0 if cast > _whip else 60.0) * dt))
	_shiver += (shy - _shiver) * (1.0 - exp(-9.0 * dt))
	_ball += ((1.0 if h.bubble > 0.0 else 0.0) - _ball) * (1.0 - exp(-14.0 * dt))
	_deep += ((1.0 if h.under else 0.0) - _deep) * (1.0 - exp(-7.0 * dt))
	_stroke += dt * lerpf(5.4, 4.2, _deep)
	var hurt := _hurt
	# frenar: el palito está suelto o apunta para atrás y todavía viene rápido
	var brake := h.ground and speed > 2.6 and (push_ < 0.2 or stick.dot(Vector2(v.x, v.z)) < -0.2 * speed * push_)
	skid += ((1.0 if brake else 0.0) - skid) * (1.0 - exp(-(34.0 if brake else 6.5) * dt))
	slide = skid > 0.3 and h.ground
	# ---- subir y caer
	if air:
		_air_t += dt
		_vy = v.y
	elif _loose:
		if h.ground:  # tocó el piso: cuanto más rápido venía, más se agacha
			_drop[1] -= clampf(-_vy * 0.20, 0.35, 2.3)
		_loose = false
	if not air:
		_air_t = 0.0
	else:
		_loose = true
	_air += ((1.0 if air else 0.0) - _air) * (1.0 - exp(-(22.0 if air else 26.0) * dt))
	var drop: float = clampf(_spring(_drop, 0.0, 260.0, 19.0, dt), -0.26, 0.10)
	var rise := smoothstep(0.5, 6.0, _sink) * _air
	var fall := smoothstep(0.5, -6.0, _sink) * _air * (1.0 - _glide)
	_fear += (smoothstep(-7.0, -13.0, v.y) * _air - _fear) * (1.0 - exp(-6.0 * dt))
	# ---- paso
	var duty := lerpf(0.62, 0.32, runs)
	var stride := lerpf(0.30, 0.78, clampf(speed / TOP, 0.0, 1.0))
	var cycle := clampf(stride / (maxf(speed, 0.5) * duty), 0.26, 0.85)
	if _go > 0.02 and h.ground:
		_phase = fposmod(_phase + dt / cycle * smoothstep(0.0, 0.3, _go), 1.0)
	# ---- postura del tronco: cadera primero, el pecho llega después
	var beat := TAU * (_phase - duty * 0.5)
	var gait := _go * (1.0 - skid)
	var lean_to := Vector2(0.10 * runs * _go + clampf(lead.z * 0.085, -0.34, 0.34), clampf(-spin * minf(speed, 7.0) * 0.0062 - lead.x * 0.035, -0.36, 0.36))
	var lean: Vector2 = _spring(_lean, lean_to, 210.0, 24.0, dt)
	var late: Vector2 = _spring(_late, lean_to, 95.0, 12.5, dt)
	var breath := sin(t * 1.9)
	var shift := sin(t * 0.43) * _calm  # descarga el peso en una pierna y después en la otra
	shift = signf(shift) * smoothstep(0.0, 0.6, absf(shift))
	var bob := cos(beat * 2.0) * lerpf(0.016, -0.040, runs) * gait
	var crouch := 0.012 + 0.030 * gait + 0.030 * runs * gait + 0.15 * skid + 0.05 * _push + 0.02 * absf(shift) + 0.05 * _hold * gait
	var hop := absf(sin(now * 5.6 + _luck * 3.0)) * _joy
	lift = hop * 0.30
	var pelvis := Vector3((0.026 - 0.012 * runs) * -cos(beat) * gait + 0.035 * shift, HIP - crouch + bob + drop + 0.004 * breath * _calm - 0.05 * (1.0 - hop) * _joy, -0.12 * skid - 0.02 * _push)
	var kick := cos(beat)
	var e0 := Vector3(lean.x * 0.55 + 0.05 * runs * gait - 0.42 * skid + 0.14 * fall - 0.12 * rise + 0.22 * _push, (0.17 + 0.05 * runs) * cos(TAU * (_phase + 0.02)) * gait, lean.y * 0.65 + 0.045 * kick * gait - 0.05 * shift)
	var e2 := Vector3(late.x * 1.05 + 0.10 * runs * gait - 0.10 * skid + 0.22 * fall - 0.20 * rise + 0.36 * _push - 0.10 * _hold - 0.22 * hurt, -e0.y * 1.35 + 0.05 * sin(t * 0.7) * _calm, late.y * 1.05 - 0.05 * kick * gait + 0.045 * shift)
	var whip := _whip * _whip
	e2 += Vector3(0.10 * whip, 0.42 * whip, 0.0)
	e2.x += 0.02 * breath * _calm - 0.10 * _joy * hop + 0.05 * sin(beat * 2.0 + 0.9) * gait * runs
	# ---- gestos de quien espera
	var g1 := 0.0
	var g2 := 0.0
	var g3 := 0.0
	if _calm > 0.01 and _hold + _torch + _joy < 0.1:
		var turn := fmod(t, 9.0)
		var wave_ := sin(PI * clampf((turn - 5.6) / 2.8, 0.0, 1.0))
		wave_ = smoothstep(0.0, 0.75, wave_) * _calm * (1.0 - _shiver) * clampf(1.0 - (_hold + _torch + _joy) * 10.0, 0.0, 1.0)
		match int(floorf(t / 9.0) + _kind) % 3:
			0: g1 = wave_  # mira la varita
			1: g2 = wave_  # se estira
			2: g3 = wave_  # se rasca la cabeza
	e2.x -= 0.24 * g2
	e2.y += 0.10 * g1
	e2.z += 0.10 * g3
	pelvis.y += 0.010 * g2
	# ---- nadar: el cuerpo se acuesta hacia donde va
	_swims += (_wet * smoothstep(0.5, 2.6, maxf(_pace, absf(_sink) * 0.8)) - _swims) * (1.0 - exp(-12.0 * dt))
	var swims := _swims
	var stroke := _stroke
	if _wet > 0.01:
		var dive := clampf(atan2(-_sink, maxf(_pace, 0.8)), -1.1, 1.1)
		var flat_ := lerpf(0.30, 1.30, swims) + dive * 0.75 * swims
		var wave2 := sin(stroke) * lerpf(0.05, 0.16, _deep)
		e0 = e0.lerp(Vector3(flat_ + wave2, 0.0, 0.26 * (1.0 - _deep) * sin(stroke) * swims + lean.y), _wet)
		e2 = e2.lerp(Vector3(flat_ - 0.10 - wave2 * 1.2, 0.0, 0.34 * (1.0 - _deep) * sin(stroke) * swims + late.y), _wet)
		pelvis = pelvis.lerp(Vector3(0, 0.66 + 0.05 * lerpf(sin(stroke * 2.0), sin(stroke), _deep) + 0.03 * sin(t * 2.1), -0.30 * swims), _wet)
	if _glide > 0.01:  # se hamaca colgado de la hoja
		var sway_ := sin(now * 2.7 + _luck)
		e0 += Vector3(0.10 + 0.13 * sway_, 0.10 * sin(now * 1.3), 0.10 * sin(now * 1.9 + _luck)) * _glide
		e2 += Vector3(0.05 * sway_, 0.0, 0.04 * sin(now * 1.9 + _luck - 0.5)) * _glide
	if _ball > 0.01:  # flota hecho un ovillo dentro de la burbuja
		e0 += Vector3(0.25 + 0.12 * sin(t * 1.3), 0, 0.22 * sin(t * 1.1)) * _ball
		e2 += Vector3(0.45 + 0.10 * sin(t * 1.3 + 0.6), 0, 0.22 * sin(t * 1.1 + 0.4)) * _ball
	if _shiver > 0.01:
		var chill := sin(now * 46.0 + _luck) * 0.022 * _shiver
		pelvis.x += chill * 0.6
		e2 += Vector3(0.14 * _shiver, chill * 2.0, chill)
	# ---- mirar: la cabeza se adelanta al giro
	var glance := Vector2.ZERO
	if _calm > 0.05:
		var k := floorf(t * 0.55)
		glance = Vector2(0.75 * sin(k * 7.1 + _luck * 11.0), 0.16 * sin(k * 3.7)) * _calm * (1.0 - g1)
	glance.x += clampf(gap * 0.75, -0.8, 0.8) * (1.0 - _wet)
	glance.y += clampf(-_sink * 0.03, -0.30, 0.38) * _air - 0.30 * g2 + 0.10 * _push + 0.12 * skid
	glance += Vector2(0.38, 0.20) * g1
	var look: Vector2 = _spring(_look, glance, 120.0, 19.0, dt)
	_pose(pelvis, e0, e2, look, dt, 0.35 * _wet * swims)
	# ---- lo blando
	_soft(own, lead, spin, speed, gait, now, dt)
	# ---- brazos
	var pump := cos(TAU * (_phase - 0.05))
	var swing := (0.42 + 0.72 * runs) * gait * pump
	var bend := lerpf(0.30, lerpf(0.55, 1.55, runs), _go) + 0.06 * breath * _calm
	var open := 0.27 + 0.07 * runs * gait + 0.26 * skid + 0.03 * _calm * breath
	var fast := 1.0 - exp(-26.0 * dt)
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var th := (-swing if i == 0 else swing * 0.80) * 1.18 + 0.10 + 0.10 * gait * runs
		var ab := open
		var el := bend + 0.28 * (th - 0.1) * gait
		# en el aire: suben al saltar, se abren y aletean al caer
		var ahead := 1.0 if i != int(_phase * 2.0) % 2 else 0.35
		th = lerpf(th, 1.75 * rise * ahead + 0.35 - 0.6 * fall, _air)
		ab = lerpf(ab, 0.60 + 0.15 * rise + 0.95 * fall + 0.16 * sin(now * 19.0 + i * 2.0) * _fear, _air)
		el = lerpf(el, 0.55 - 0.25 * fall, _air)
		th = lerpf(th, 0.75, skid * 0.8)
		ab = lerpf(ab, 0.85, skid * 0.8)
		el = lerpf(el, 0.35, skid * 0.8)
		if i == 1:
			# lleva la varita parada al costado: el codo doblado y menos vaivén, sobre todo caminando
			var firm := (0.85 - 0.45 * runs * _go) * (1.0 - _air * 0.6) * (1.0 - skid * 0.5)
			th = lerpf(th, 0.18, firm)
			ab = lerpf(ab, 0.58, firm)
			el = lerpf(el, 1.30, firm)
			th = lerpf(th, 0.55, _torch)
			el = lerpf(el, 1.35, _torch)
			var w := smoothstep(0.0, 0.35, _whip)
			th = lerpf(th, 1.50, w)
			el = lerpf(el, 0.12 + 0.9 * (1.0 - _whip), w)
			ab = lerpf(ab, 0.10, w)
			th = lerpf(th, 0.75, g1)
			el = lerpf(el, 1.75, g1)
			ab = lerpf(ab, 0.0, g1)
		th = lerpf(th, 0.35, hurt)
		ab = lerpf(ab, 1.15, hurt)
		var hold_ := _arm[i] as Vector3
		hold_ = hold_.lerp(Vector3(th, ab, el), fast)
		_arm[i] = hold_
		# lugares fijos: la hoja, la fruta, lo que empuja, el agua
		var w2 := maxf(maxf(_glide, _hold), maxf(_push, maxf(_wet, maxf(_joy, maxf(g2, g3 if i == 0 else 0.0)))))
		if i == 1:
			staff = (1.0 - smoothstep(0.0, 0.5, _whip)) * (1.0 - w2)
		_gripw[i] += (w2 - _gripw[i]) * (1.0 - exp(-20.0 * dt))
		if w2 > 0.01:
			var to := Vector3.ZERO
			var sum := 0.0001
			if _glide > 0.01:
				to += Vector3(side * 0.54, 0.36 + 0.02 * sin(now * 3.0 + _luck), 0.06) * _glide
				sum += _glide
			if _hold > 0.01:
				to += Vector3(side * 0.53, 0.36, 0.12) * _hold
				sum += _hold
			if _push > 0.01:
				to += Vector3(side * 0.17, 0.10, 0.44 + 0.02 * sin(beat * 2.0 + i)) * _push
				sum += _push
			if _joy > 0.01:
				to += Vector3(side * (0.53 + 0.04 * sin(now * 11.2)), 0.30 + 0.12 * hop, 0.10) * _joy
				sum += _joy
			if g2 > 0.01:
				to += Vector3(side * 0.53, 0.36, -0.02) * g2
				sum += g2
			if g3 > 0.01 and i == 0:
				to += Vector3(-0.55, 0.33 + 0.04 * sin(now * 17.0), 0.10) * g3
				sum += g3
			if _wet > 0.01:
				var a := stroke + PI * i * (1.0 - _deep)
				var tread := Vector3(side * (0.40 + 0.06 * sin(t * 3.1)), 0.02 + 0.05 * cos(t * 3.1), 0.20 + 0.14 * sin(t * 3.1 + 1.3))
				var pull := Vector3(side * 0.26, 0.12 + 0.36 * cos(a), 0.05 + 0.25 * sin(a)).lerp(Vector3(side * (0.14 + 0.32 * (0.5 - 0.5 * cos(a))), 0.10 + 0.36 * cos(a), 0.12 + 0.14 * sin(a)), _deep)
				to += tread.lerp(pull, swims) * _wet
				sum += _wet
			to /= sum
			_grip[i] = to if _gripw[i] < 0.03 else (_grip[i] as Vector3).lerp(to, 1.0 - exp(-24.0 * dt))
		_draw_arm(i, side)
	# ---- piernas
	if h.ground and carried.length_squared() > 0.000004 and speed < 0.5 and carried.length() < 0.5:
		for i in 2:
			plant[i] += carried
			_from[i] += carried
	_legs(h, at, v, speed, own, ground, dt, now, runs, duty, cycle, stride, air, rise, fall, swims, stroke, c, s)
	# ---- cara
	var blink := 1.0 - smoothstep(0.02, 0.085, absf(fmod(t, 2.9 + 0.31 * _kind) - 0.1))
	var happy := clampf(_joy + 0.5 * _glide + 0.35 * runs * _go * (1.0 - skid) - hurt - _fear, -1.0, 1.0)
	var grim := maxf(_push, maxf(smoothstep(0.0, 0.3, cast), 0.8 * skid))
	var f := Vector4(clampf(look.x * 0.9 + gap * 0.3, -1, 1), clampf(-look.y * 1.2, -1, 1), maxf(maxf(blink, hurt), 0.75 * g2 + 0.5 * _shiver), clampf(happy - grim, -1, 1))
	face += (f - face) * Vector4(minf(1, 22.0 * dt), minf(1, 22.0 * dt), minf(1, 60.0 * dt), minf(1, 9.0 * dt))
	var m := Vector2(clampf(0.35 + 0.65 * happy - 0.7 * grim - 1.2 * _fear - hurt, -1, 1), clampf(0.85 * _joy + 0.7 * hurt + 0.8 * _fear + 0.45 * rise + 0.9 * g2 + 0.35 * runs * _go * (0.6 + 0.4 * sin(beat * 2.0)) + 0.4 * _glide, 0.0, 1.0))
	mouth += (m - mouth) * minf(1.0, 14.0 * dt)
	_new = false

## Un golpe de abajo (cae la tabla, pisa fuerte la montura): se comprime y rebota.
func thud(much: float) -> void:
	_drop[1] -= much * 2.0

func _appear(h: AdventureBase.Hero, at: Vector3, v: Vector3, ground: Callable) -> void:
	if _new:
		yaw = atan2(h.face.x, h.face.y)
	_was_p = at - v * 0.001
	_trail = v
	_hits = h.hits
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	for i in 2:
		var p := at + side * (0.125 if i == 1 else -0.125) + Vector3(sin(yaw), 0, cos(yaw)) * TOE
		p.y = at.y
		if h.ground and ground.is_valid():
			p.y = _low(ground, p.x, p.z, at.y)
		plant[i] = p
		_spot[i] = p
		_err[i] = Vector3.ZERO
		_up[i] = -1.0
		_way[i] = yaw
		_aim[i] = yaw

## Cadera, columna, cuello y cabeza, con las posturas ya decididas.
func _pose(pelvis: Vector3, e0: Vector3, e2: Vector3, look: Vector2, dt: float, crane: float) -> void:
	var b0 := Basis.from_euler(e0)
	var b1 := Basis.from_euler((e0 + e2) * 0.5)
	var b2 := Basis.from_euler(e2)
	_put(HIPS, b0, pelvis)
	var p := pelvis + b0 * (_rest[SPINE] - _rest[HIPS])
	_put(SPINE, b1, p)
	p += b1 * (_rest[CHEST] - _rest[SPINE])
	_put(CHEST, b2, p)
	chest = Transform3D(b2, p)
	# la cabeza se queda casi derecha aunque el cuerpo se incline
	var e4 := Vector3(e2.x * 0.30 + look.y - crane * 2.0, e2.y * 0.25 + look.x, e2.z * -0.15 + look.x * -0.10)
	var b3 := Basis.from_euler(e2 * 0.5 + e4 * 0.5)
	p += b2 * (_rest[NECK] - _rest[CHEST])
	_put(NECK, b3, p)
	p += b3 * (_rest[HEAD] - _rest[NECK])
	var soft: float = clampf(_drop[0] * 0.5, -0.10, 0.06)  # la cabeza también se aplasta un poco
	var b4 := Basis.from_euler(e4) * Basis.from_scale(Vector3(1.0 - soft * 0.5, 1.0 + soft, 1.0 - soft * 0.5))
	_put(HEAD, b4, p)
	head = Transform3D(b4, p)

## Orejas, cola, falda, bufanda y capa: se atrasan, se pasan un poco y se acomodan.
func _soft(own: Vector3, lead: Vector3, spin: float, speed: float, gait: float, now: float, dt: float) -> void:
	var t := now + _luck * 5.0
	var hang: Vector3 = _spring(drag, Vector3(-own.x - spin * 0.35, -own.y * 0.8, -own.z).limit_length(10.0) * 0.030, 100.0, 9.0, dt)
	var step := sin(TAU * _phase * 2.0) * gait
	# orejas
	var b4 := head.basis
	var ear: Vector2 = _spring(_ears, Vector2(hang.z * 1.7 - absf(hang.y) * 0.3 + step * 0.10, -hang.x * 1.6), 170.0, 9.5, dt)
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var twitch := maxf(0.0, sin(t * 1.3 + i * 2.1) - 0.93) * 5.0 * sin(now * 34.0) * 0.5
		_put(EAR0 + i, b4 * Basis.from_euler(Vector3(clampf(ear.x, -1.0, 0.7), 0.0, clampf(ear.y, -0.7, 0.7) - side * (clampf(hang.y * 1.2, -0.25, 0.7) + twitch))), head * (_rest[EAR0 + i] - _rest[HEAD]))
	# cola: cada tramo persigue al anterior
	var b0 := Basis(pal[0], pal[1], pal[2])
	var p := joint[HIPS] + b0 * (_rest[TAIL0] - _rest[HIPS])
	var to := Vector2(1.0 * _swims + clampf(-hang.z * 0.9 - hang.y * 2.2 + step * 0.10, -0.7, 0.8), clampf(-hang.x * 2.2, -0.9, 0.9) + sin(t * 2.1) * (0.16 + 0.10 * minf(speed, 4.0) * 0.25) - 0.30 * lead.x * 0.2)
	var sum := Vector2.ZERO
	for i in 4:
		var goal := to * (0.45 + 0.2 * i) + Vector2(0.05 * sin(t * 1.7 - i * 0.8), 0.15 * sin(t * 2.1 - i * 0.9))
		_tail[i] = _tail[i].lerp(goal, 1.0 - exp(-(15.0 - 2.9 * i) * dt))
		sum += _tail[i] * 0.62
		_put(TAIL0 + i, b0 * Basis.from_euler(Vector3(-sum.x, sum.y, 0)), p)
		if i < 3:
			var k := (TAIL0 + i) * 4
			p += Basis(pal[k], pal[k + 1], pal[k + 2]) * (_rest[TAIL1 + i] - _rest[TAIL0 + i])
	# falda y punta de la bufanda: péndulos
	_put(SKIRT, b0 * Basis.from_euler(Vector3(clampf(-hang.z * 1.1, -0.25, 0.45) - 0.35 * _lap, 0, clampf(hang.x * 1.3, -0.4, 0.4))) * Basis.from_scale(Vector3(1.0, 1.0 - 0.55 * _lap, 1.0) + Vector3(1, 0, 1) * clampf(hang.y * 0.9, -0.10, 0.22)), joint[HIPS] + b0 * (_rest[SKIRT] - _rest[HIPS]))
	_put(SCARF, chest.basis * Basis.from_euler(Vector3(clampf(-hang.z * 0.5 - maxf(0.0, hang.y) * 5.0, -1.9, 0.10) - 0.12 - 0.12 * step, 0, clampf(hang.x * 2.6, -0.9, 0.9) + 0.08 * sin(t * 2.6))), chest * (_rest[SCARF] - _rest[CHEST]))
	# capa: el aire la levanta y cada tramo cuelga del de arriba
	var up := chest.basis
	var tip := atan2(up.y.z, up.y.y)  # cuánto está inclinada la espalda
	var blow := clampf(own.z * 0.145 - own.y * 0.10, -0.1, 1.45) + 0.05
	var lean_ := clampf(-own.x * 0.10 - spin * 0.035, -0.8, 0.8)
	p = chest * (_rest[CAPE0] - _rest[CHEST])
	for i in 4:
		var goal := Vector2(maxf(blow * (0.55 + 0.16 * i), 0.08 + maxf(0.0, -tip) * 0.6), lean_ * (0.4 + 0.25 * i))
		goal += Vector2(sin(now * (6.3 + speed * 0.5) - i * 1.25 + _luck), 0.7 * sin(now * 4.1 - i * 1.1 + _luck * 2.0)) * (0.025 + 0.018 * speed) * (0.4 + 0.3 * i)
		var left := dt
		while left > 0.0001:
			var q := minf(left, 0.0125)
			_capev[i] += ((goal - _cape[i]) * (120.0 - 22.0 * i) - _capev[i] * (11.0 - 1.4 * i)) * q
			_cape[i] += _capev[i] * q
			left -= q
		var a := clampf(_cape[i].x, maxf(0.02, 0.10 - tip * 0.8) if i < 3 else 0.0, 1.9)
		var b := Basis.from_euler(Vector3(a - 0.18, 0, clampf(_cape[i].y, -1.1, 1.1)))
		_put(CAPE0 + i, b, p)
		if i < 3:
			p += b * (_rest[CAPE1 + i] - _rest[CAPE0 + i])

## Brazo `i`: balanceo libre mezclado con el lugar donde tiene que estar la mano.
func _draw_arm(i: int, side: float) -> void:
	var q: Vector3 = _arm[i]
	var k := i * 3
	var bone := ARM0 + k
	var sh := chest * (_rest[bone] - _rest[CHEST])
	var ca := cos(q.y)
	var ab2 := q.y - 0.55 * minf(q.z, 1.2) * (1.0 - minf(q.y, 1.0) * 0.6)  # al doblar el codo la mano va para adentro
	var u := Vector3(side * sin(q.y), -ca * cos(q.x), ca * sin(q.x))
	var f := Vector3(side * sin(ab2), -cos(ab2) * cos(q.x + q.z), cos(ab2) * sin(q.x + q.z))
	var w: float = _gripw[i]
	var el := u * _len[0]
	var ha := el + f * _len[1]
	if w > 0.01:
		var to: Vector3 = _grip[i]
		var far := to.length()
		var reach := _len[0] + _len[1]
		var x := minf(far, reach * 1.18)  # estira un poco antes que quedar corto
		to = to / maxf(far, 0.001) * x
		var over := maxf(1.0, x / (reach * 0.985))
		var l0 := _len[0] * over
		var l1 := _len[1] * over
		var a := clampf((x * x + l0 * l0 - l1 * l1) / (2.0 * maxf(x, 0.05)), -l0, l0)
		var axis := to.normalized()
		var pole := Vector3(side * 0.9, -0.55, -0.35)
		pole = (pole - axis * pole.dot(axis)).normalized()
		var e2 := axis * a + pole * sqrt(maxf(0.0, l0 * l0 - a * a))
		el = el.lerp(e2, w)
		ha = ha.lerp(to, w)
	var cb := chest.basis
	var e := sh + cb * el
	var h := sh + cb * ha
	var up := e - sh
	var fo := h - e
	var front := (fo.normalized() + cb.z * 0.35 - up.normalized() * 0.2)
	var ba := _along(up, front)
	ba.y *= up.length() / _len[0]
	_put(bone, ba * _arm_inv[i], sh)
	var bf := _along(fo, cb.z * 0.7 + Vector3(0, 0.3, 0) - up * 0.8 + fo * 0.1)
	var bh: Variant = bf * _arm_inv[i]
	bf.y *= fo.length() / _len[1]
	_put(bone + 1, bf * _arm_inv[i], e)
	_put(bone + 2, bh, h)
	hand[i] = Transform3D(bh, h + fo.normalized() * 0.055)

func _home(i: int, at: Vector3, c: float, s: float, wide: float, ahead: float) -> Vector3:
	var x := wide if i == 1 else -wide
	return Vector3(at.x + x * c + ahead * s, at.y, at.z - x * s + ahead * c)

func _legs(h: AdventureBase.Hero, at: Vector3, v: Vector3, speed: float, own: Vector3, ground: Callable, dt: float, now: float, runs: float, duty: float, cycle: float, stride: float, air: bool, rise: float, fall: float, swims: float, stroke: float, c: float, s: float) -> void:
	var b0 := Basis(pal[0], pal[1], pal[2])
	var free := air or (h.swim and not h.ground) or h.bubble > 0.0 or _joy > 0.35
	var moving := speed > 0.7
	var way := v / maxf(speed, 0.01)
	var low := -INF
	if air and v.y < 1.0:  # estira las piernas para recibir el piso
		low = ground.call(at.x, at.z, at.y) if ground.is_valid() else -INF
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var hip := joint[HIPS] + b0 * (_rest[LEG0 + i * 3] - _rest[HIPS])
		var spot := Vector3.ZERO  # punta del pie, en el mundo
		var toe := 0.0
		var u: float = _up[i]
		if free and u < 0.0 and air and _air_t < 0.10 and v.y > 0.0:
			# recién despegó: la punta sigue en el piso hasta que la pierna se estira
			spot = plant[i]
			toe = 1.0
			if (spot - at - Vector3(hip.x * c + hip.z * s, hip.y, -hip.x * s + hip.z * c)).length() > LEG + 0.16:
				u = 2.0
				_up[i] = 2.0
				_err[i] = Vector3.ZERO
			planted[i] = false
		elif free:
			_up[i] = 2.0
			u = 2.0
		if free and u >= 2.0:
			planted[i] = false
			var q := Vector3(side * 0.12, -0.50, 0.02)
			if h.bubble > 0.0:
				q = Vector3(side * 0.13, -0.30, 0.20)
				toe = 0.5
			elif _wet > 0.4:
				var a := stroke * 2.0 + PI * i
				var kick := Vector3(side * 0.09, -0.53, 0.17 * sin(a)).lerp(Vector3(side * (0.10 + 0.12 * maxf(0.0, cos(stroke))), -0.53 + 0.16 * maxf(0.0, cos(stroke)), 0.10 * sin(stroke - 0.6)), _deep)
				q = Vector3(side * 0.13, -0.47, 0.08 + 0.13 * sin(now * 5.0 + PI * i)).lerp(kick, swims)
				toe = lerpf(0.5, 2.35 + 0.35 * sin(a), swims)
			elif _joy > 0.35 and not air:
				q = Vector3(side * 0.13, -HIP + ANKLE + 0.02, 0.01)
				q.y = -hip.y + ANKLE + 0.02
				toe = 0.6 * smoothstep(0.02, 0.2, lift)
			else:  # sube con una rodilla adelante; arriba junta las piernas; al caer las baja
				var one := 1.0 if i == int(_phase * 2.0) % 2 else -1.0
				var spread := clampf(speed / TOP, 0.25, 1.0)
				var top_ := (1.0 - rise) * (1.0 - fall)
				q = Vector3(side * 0.12, -0.42 + 0.15 * one * rise + 0.12 * top_, (0.36 * one * spread) * maxf(rise, 0.55) - 0.02)
				q = q.lerp(Vector3(side * 0.16, -0.52, 0.12 + 0.14 * one * spread), fall)
				q = q.lerp(Vector3(side * 0.10, -0.50, -0.16 + 0.10 * sin(now * 3.0 + _luck) + 0.07 * sin(now * 4.3 + i * 1.7)), _glide)
				toe = 0.55 + (0.45 - 0.55 * one) * rise - 0.65 * fall + 0.25 * _glide
			var foot_ := hip + (b0 * q if _wet > 0.4 or h.bubble > 0.0 else q)  # tobillo
			_toe[i] = lerpf(_toe[i], toe, 1.0 - exp(-16.0 * dt))
			_heel(_toe[i], clampf(angle_difference(yaw, _way[i]), -1.0, 1.0), 0.0)
			var local := foot_ - _off
			spot = at + Vector3(local.x * c + local.z * s, local.y, -local.x * s + local.z * c)
			if low > -INF:
				if spot.y < low:
					spot.y = low
			_way[i] = lerp_angle(_way[i], yaw, 1.0 - exp(-18.0 * dt))
		elif not free:
			if u >= 2.0:  # venía por el aire: apoya donde está
				_land(i, _spot[i] + v * minf(dt, 0.02), at, ground)
				u = -1.0
				_phase = 0.02 if i == 0 else _phase
			var ph := fposmod(_phase + 0.5 * i, 1.0)
			if u < 0.0:
				# ---- apoyado
				planted[i] = true
				var off := Vector2(plant[i].x - at.x - (hip.x * c + hip.z * s), plant[i].z - at.z - (-hip.x * s + hip.z * c)).length()
				var other: float = _up[1 - i]
				if slide:
					plant[i] += Vector3(v.x, 0, v.z) * dt * smoothstep(0.3, 0.8, skid)
					var brace := _home(i, at, c, s, 0.15, (0.40 if (i == 0) == (_phase < 0.5) else 0.14) + TOE)
					var pull := 1.0 - exp(-24.0 * dt)
					plant[i] = Vector3(lerpf(plant[i].x, brace.x, pull), plant[i].y, lerpf(plant[i].z, brace.z, pull))
					if ground.is_valid():
						plant[i].y = _low(ground, plant[i].x, plant[i].z, at.y)
					toe = -0.30 * skid
				elif moving:
					var lead: Variant = (plant[i] - at).dot(way)
					toe = smoothstep(0.35, 1.0, ph / duty) * lerpf(0.55, 1.05, runs) - 0.32 * smoothstep(0.30, 0.0, ph / duty) * (1.0 - 0.6 * runs)
					if (ph > duty and ph < duty + 0.6 * (1.0 - duty)) or (off > LEG and lead < 0.0 and (other < 0.0 or runs > 0.5)):
						_lift_(i, (1.0 - duty) * cycle)
						u = 0.0
				else:
					var home := _home(i, at, c, s, 0.125 + 0.02 * _calm, TOE)
					var far := Vector2(plant[i].x - home.x, plant[i].z - home.z).length()
					if other < 0.0 and (far > 0.10 or absf(angle_difference(_way[i], yaw)) > 0.5) and (far >= Vector2(plant[1 - i].x, plant[1 - i].z).distance_to(Vector2(_home(1 - i, at, c, s, 0.125, TOE).x, _home(1 - i, at, c, s, 0.125, TOE).z)) - 0.02 or i == 1):
						_lift_(i, 0.19)
						u = 0.0
				if u < 0.0:
					spot = plant[i]
			if u >= 0.0 and u < 2.0:
				# ---- en el aire, camino al próximo apoyo
				planted[i] = false
				_long[i] = lerpf(_long[i], (1.0 - duty) * cycle if moving else 0.19, 1.0 - exp(-10.0 * dt))
				u += dt / maxf(_long[i], 0.05)
				var left := maxf(0.0, 1.0 - u) * float(_long[i])
				var to := _home(i, at, c, s, lerpf(0.125, 0.075, runs) if moving else 0.125, TOE)
				if moving:
					to += Vector3(v.x, 0, v.z) * left + way * stride * lerpf(0.50, 0.40, runs)
				if ground.is_valid():
					to.y = _low(ground, to.x, to.z, at.y)
				else:
					to.y = at.y
				if u >= 1.0:
					_land(i, to, at, ground)
					stepped = i
					u = -1.0
					spot = plant[i]
					planted[i] = true
				else:
					var k := smoothstep(0.0, 1.0, u)
					k = lerpf(k, u, 0.35)
					spot = (_from[i] as Vector3).lerp(to, k)
					var kick := lerpf(0.055, 0.27, runs) if moving else 0.075
					spot.y += kick * sin(PI * pow(u, lerpf(0.9, 0.72, runs)))
					toe = lerpf(lerpf(0.55, 1.30, runs), -0.32, smoothstep(0.25, 0.95, u)) if moving else 0.35 * sin(PI * u)
					_way[i] = lerp_angle(_way[i], yaw, 1.0 - exp(-20.0 * dt))
			_up[i] = u
		# ---- corrige de a poco lo que falte para llegar: nunca salta
		if not _new:
			var jump: Vector3 = (_spot[i] + v * dt) - (spot + _err[i])
			if jump.length() > 0.006 + 16.0 * dt and jump.length() < 1.6:
				_err[i] += jump * (1.0 - (0.006 + 16.0 * dt) / jump.length())
		_err[i] = (_err[i] as Vector3) * exp(-(34.0 if planted[i] else 15.0) * dt)
		spot += _err[i]
		if h.ground and planted[i] and spot.y < plant[i].y:
			spot.y = plant[i].y
		_spot[i] = spot
		if u < 2.0 or not free:
			_toe[i] = lerpf(_toe[i], toe, 1.0 - exp(-34.0 * dt))
		elif low > -INF:
			_toe[i] = lerpf(_toe[i], 0.0, smoothstep(0.3, 0.0, spot.y - low) * (1.0 - exp(-30.0 * dt)))
		if planted[i]:
			_way[i] = lerp_angle(_way[i], _aim[i], 1.0 - exp(-24.0 * dt))
		_slope[i] += ((float(_tilt[i]) if planted[i] else 0.0) - _slope[i]) * (1.0 - exp(-22.0 * dt))
		_draw_leg(i, hip, at, spot, _toe[i], c, s, b0)

## Piso para un pie. En un borde, el pie queda a la altura del cuerpo: no cuelga al vacío.
static func _low(ground: Callable, x: float, z: float, y: float) -> float:
	var g: float = ground.call(x, z, y)
	return y if g < y - 0.5 else minf(g, y + 0.5)

func _lift_(i: int, time: float) -> void:
	_from[i] = _spot[i]
	_up[i] = 0.0
	_long[i] = maxf(time, 0.05)

func _land(i: int, p: Vector3, at: Vector3, ground: Callable) -> void:
	_up[i] = -1.0
	_aim[i] = _way[i] + clampf(angle_difference(_way[i], yaw), -0.6, 0.6)
	if ground.is_valid():
		p.y = _low(ground, p.x, p.z, at.y)
		var f := Vector3(sin(_way[i]), 0, cos(_way[i])) * 0.16
		var back := _low(ground, p.x - f.x, p.z - f.z, at.y)
		_tilt[i] = clampf(atan2(back - p.y, 0.16), -0.7, 0.7) if absf(back - p.y) < 0.3 else 0.0
	else:
		p.y = at.y
	plant[i] = p

## Bota inclinada `toe` radianes: deja en `_off` lo que va de la punta al tobillo. Gira sobre la
## punta al levantar el talón y sobre el talón al apoyar.
func _heel(toe: float, turn: float, slope: float) -> void:
	var pivot := lerpf(TOE, 0.24, clampf(toe * 3.0, 0.0, 1.0)) if toe > 0.0 else lerpf(TOE, -0.07, clampf(-toe * 5.0, 0.0, 1.0))
	_bf = Basis.from_euler(Vector3(toe + slope, turn, 0))
	_off = Basis.from_euler(Vector3(slope, turn, 0)).z * (pivot - TOE) - _bf * Vector3(0, -ANKLE, pivot)

## Muslo, pantorrilla y bota desde la cadera hasta la punta del pie `spot` (en el mundo).
func _draw_leg(i: int, hip: Vector3, at: Vector3, spot: Vector3, toe: float, c: float, s: float, b0: Basis) -> void:
	var d := spot - at
	var p := Vector3(d.x * c - d.z * s, d.y, d.x * s + d.z * c)  # punta, en el espacio del personaje
	var turn := angle_difference(yaw, _way[i])
	var slope: float = _slope[i]
	var bone := LEG0 + i * 3
	var an := Vector3.ZERO
	turn = clampf(turn, -1.0, 1.0)
	for k in 3:  # si la pierna no llega, levanta el talón
		_heel(toe, turn, slope)
		an = p + _off
		var short := hip.distance_to(an) - LEG
		if short <= 0.0 or toe > 1.3 or _up[i] >= 2.0:
			break
		toe = minf(1.3, toe + short * 4.5)
	var bf := _bf
	var to := an - hip
	var far := maxf(to.length(), 0.06)
	var l0 := _len[2]
	var l1 := _len[3]
	var over := maxf(1.0, far / ((l0 + l1) * 0.992))
	l0 *= over
	l1 *= over
	var axis := to / far
	var a := clampf((far * far + l0 * l0 - l1 * l1) / (2.0 * far), -l0, l0)
	var pole := b0.z + Vector3(0.16 if i == 1 else -0.16, 0.12, 0) + bf.z * 0.5
	pole -= axis * pole.dot(axis)
	# la rodilla gira de a poco: con el muslo apuntando adelante podría darse vuelta de golpe
	var was: Vector3 = _knee[i]
	was -= axis * was.dot(axis)
	pole = (was.normalized() + pole * (1.0 - exp(-20.0 * _dt)) * 1.6).normalized()
	_knee[i] = pole
	var kn := hip + axis * a + pole * sqrt(maxf(0.0, l0 * l0 - a * a))
	if not _new:
		kn = _bend[i] + (kn - (_bend[i] as Vector3)).limit_length(0.006 + 17.0 * _dt)
	_bend[i] = kn
	var th := kn - hip
	var sh := an - kn
	var bt := _along(th, pole)
	bt.y *= th.length() / _len[2]
	_put(bone, bt * _leg_inv[i], hip)
	var bs := _along(sh, pole)
	bs.y *= sh.length() / _len[3]
	_put(bone + 1, bs * _shin_inv[i], kn)
	_put(bone + 2, bf, an)

# ---------------------------------------------------------------- montado

## Montado: `seat` = [alto de la cadera, apertura de piernas, pies (x, y, z), manos (x, y, z)] en
## el espacio del personaje; `sway` = velocidad de costado y vertical, `beat` = fase de la montura.
func ride(h: AdventureBase.Hero, seat: Dictionary, sway: Vector2, beat: float, dt: float, now: float) -> void:
	dt = minf(dt, 0.1)
	_dt = dt
	stepped = -1
	slide = false
	skid = 0.0
	lift = 0.0
	joy = maxf(0.0, joy - dt)
	cast = maxf(0.0, cast - dt * 3.2)
	if h.hits != _hits:
		_ouch = 1.0 if not _new else 0.0
		_hits = h.hits
	_ouch = maxf(0.0, _ouch - dt * 2.0)
	var t := now + _luck * 7.3
	_hurt += (smoothstep(0.0, 0.5, _ouch) - _hurt) * (1.0 - exp(-32.0 * dt))
	var hurt := _hurt
	var jolt := sin(beat - 0.7)
	var drop: float = clampf(_spring(_drop, 0.0, 260.0, 19.0, dt), -0.24, 0.10)
	var up: float = seat.get("bounce", 0.05)
	var lean: Vector2 = _spring(_lean, Vector2(seat.get("lean", 0.25) - clampf(sway.y * 0.028, -0.3, 0.3), clampf(sway.x * 0.034, -0.45, 0.45)), 90.0, 13.0, dt)
	var late: Vector2 = _spring(_late, lean, 60.0, 9.5, dt)
	var pelvis := Vector3(-lean.y * 0.05, float(seat.hip) + up * jolt + drop, float(seat.get("back", 0.0)))
	var e0 := Vector3(lean.x * 0.5 + 0.8 * up * jolt, seat.get("twist", 0.0) * 0.4, -lean.y * 0.4)
	var e2 := Vector3(late.x * 1.2 - 1.6 * up * sin(beat - 1.5) - 0.3 * hurt, seat.get("twist", 0.0) * -0.5 - late.y * 0.3, -late.y * 0.9)
	staff *= exp(-10.0 * dt)
	_lap = lerpf(_lap, 1.0 if seat.hip < 0.4 else 0.0, 1.0 - exp(-10.0 * dt)) if not _new else float(seat.hip < 0.4)
	_whip += (cast - _whip) * (1.0 - exp(-(38.0 if cast > _whip else 60.0) * dt))
	e2.y += 0.35 * _whip * _whip
	var look: Vector2 = _spring(_look, Vector2(clampf(-sway.x * 0.045, -0.6, 0.6) + 0.12 * sin(t * 0.8), -late.x * 0.35 + clampf(sway.y * 0.02, -0.25, 0.25)) + (seat.get("gaze", Vector2.ZERO) as Vector2), 90.0, 15.0, dt)
	_pose(pelvis, e0, e2, look, dt, 0.0)
	_phase = 0.0
	_soft(Vector3(-sway.x * 0.6, sway.y * 0.6, seat.get("wind", 6.0)), Vector3.ZERO, 0.0, 6.0, 0.0, now, dt)
	var grip: Vector3 = seat.hands
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var to := Vector3(side * grip.x, grip.y - joint[ARM0].y + 0.02 * sin(t * 2.3 + i), grip.z)
		var w := 1.0
		if i == 1:
			w = 1.0 - smoothstep(0.0, 0.4, cast)  # suelta una mano para tirar magia
			w = minf(w, 1.0 - float(seat.get("wave", 0.0)))
		if i == 0 and seat.has("free"):  # la otra mano hace equilibrio
			to = Vector3(-0.42, 0.10 + 0.10 * sin(t * 2.7) + sway.x * 0.012, -0.10 + 0.05 * sin(t * 1.9))
		to = to.lerp(Vector3(side * 0.40, 0.30, 0.0), hurt)
		_gripw[i] += (w - _gripw[i]) * (1.0 - exp(-14.0 * dt))
		_grip[i] = chest.basis.inverse() * to if _new else (_grip[i] as Vector3).lerp(chest.basis.inverse() * to, 1.0 - exp(-22.0 * dt))
		_arm[i] = (_arm[i] as Vector3).lerp(Vector3(1.45, 0.12, 0.15 + 0.8 * (1.0 - cast)), 1.0 - exp(-24.0 * dt))
		_draw_arm(i, side)
	var b0 := Basis(pal[0], pal[1], pal[2])
	var feet: Vector3 = seat.feet
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var hip := joint[HIPS] + b0 * (_rest[LEG0 + i * 3] - _rest[HIPS])
		var p := Vector3(side * feet.x, feet.y + 0.02 * sin(beat + i * 0.4), feet.z + (0.14 * side if seat.has("free") else 0.0)) + Vector3(0, 0, TOE)
		_way[i] = yaw + side * float(seat.get("out", 0.25))
		planted[i] = false
		_up[i] = 2.0
		_toe[i] = lerpf(_toe[i], seat.get("toe", 0.15), 1.0 - exp(-12.0 * dt))
		_draw_leg(i, hip, Vector3.ZERO, Vector3(p.x * cos(yaw) + p.z * sin(yaw), p.y, -p.x * sin(yaw) + p.z * cos(yaw)), _toe[i], cos(yaw), sin(yaw), b0)
	var blink := 1.0 - smoothstep(0.02, 0.085, absf(fmod(t, 2.9 + 0.31 * _kind) - 0.1))
	face += (Vector4(clampf(look.x, -1, 1), 0.0, maxf(blink, hurt), 0.5 - 1.2 * hurt - 0.8 * smoothstep(0.0, 0.3, cast)) - face) * Vector4(minf(1, 22.0 * dt), minf(1, 22.0 * dt), minf(1, 60.0 * dt), minf(1, 9.0 * dt))
	mouth += (Vector2(0.8 - 1.5 * hurt, 0.35 + 0.35 * sin(t * 1.3) * sin(t * 0.7) + 0.4 * hurt) - mouth) * minf(1.0, 12.0 * dt)
	_new = false
	_was_p = Vector3.INF
	_loose = false
