## Lo que se puede tocar, vivo: avisa de lejos, se despereza cuando alguien se acerca, se hunde y
## vibra al tocarlo y festeja al resolverse. Todo con resortes: nada salta de golpe.
##
##   var live := Touchy.new(self)
##   live.add(nodo, {"r": 1.4, "color": c, "pair": false})
##   en draw():  live.before()  …mover los nodos como siempre…  live.after(dt, sim.heroes)
##   live.show(nodo, falta)     mientras falte tocarlo, el aro del piso lo señala
##   live.touch(nodo)           respuesta al contacto
##   live.done(nodo)            festejo; live.party(lugar, color) prende los cristales del lugar
class_name Touchy
extends RefCounted

const GOLD := Color("ffd27a")
const VIOLET := Color("b070ff")
const NEAR := 5.5

class Thing extends RefCounted:
	var node: Node3D
	var base := Transform3D.IDENTITY
	var worn := false  # la pose del resorte está puesta sobre la del dibujo
	var r := 1.3
	var color := GOLD
	var pair := false
	var soft := 1.0  # cuánto se deforma: 1 = blando, 0,3 = piedra
	var ground := Callable()  # dónde va el aro
	var ring: Decal
	var wanted := false
	var glow := 0.0  # del aro
	var near := 0.0
	var side := Vector2.ZERO
	var bob := [0.0, 0.0]
	var lean := [Vector2.ZERO, Vector2.ZERO]
	var hit := 0.0  # destello del toque
	var charge := 0.0
	var full := 0.0  # hasta dónde tiene que cargarse
	var joy := -1.0
	var phase := 0.0
	var leave := false  # al lograrlo se infla, sube y se va
	var dying := false

const BYE := 0.55
var stage: Node3D
var things := {}
var clock := 0.0
var _wave := -1.0
var _wave_at := Vector3.ZERO
var _wave_tone := Color.WHITE

func _init(p_stage: Node3D) -> void:
	stage = p_stage

func add(n: Node3D, look := {}) -> void:
	var t := Thing.new()
	t.node = n
	t.r = look.get("r", 1.3)
	t.pair = look.get("pair", false)
	t.color = VIOLET if t.pair else look.get("color", GOLD)
	t.soft = look.get("soft", 1.0)
	t.leave = look.get("leave", false)
	t.ground = look.get("ground", Callable())
	t.phase = things.size() * 1.7
	if look.get("ring", true):
		t.ring = CrystalKit.halo(stage, n.position, t.r / 0.80, t.color, t.pair)
		t.ring.visible = false
	things[n] = t

func drop(n: Node3D) -> void:
	if things.has(n):
		if things[n].ring != null:
			things[n].ring.queue_free()
		things.erase(n)

func clear() -> void:
	for n in things.keys():
		drop(n)

func show(n: Node3D, wanted: bool) -> void:
	if not things.has(n):
		return
	var t: Thing = things[n]
	t.wanted = wanted
	if wanted and t.joy > 1.0:  # volvió a hacer falta (una fruta que se cayó, un cristal que se cierra)
		t.joy = -1.0
		t.full = 0.0

## Pasa el aro a violeta partido (de a dos) o a uno normal.
func pair(n: Node3D, both: bool, c := GOLD) -> void:
	if things.has(n) and things[n].ring != null and (things[n].pair != both or things[n].color != (VIOLET if both else c)):
		things[n].pair = both
		things[n].color = VIOLET if both else c
		things[n].ring.texture_albedo = CrystalKit._halo(both)
		things[n].ring.texture_emission = CrystalKit._halo(both)
		things[n].ring.modulate = things[n].color

## `push`: hacia dónde lo empujaron (en el mundo).
func touch(n: Node3D, power := 1.0, push := Vector3.ZERO) -> void:
	if not things.has(n):
		return
	var t: Thing = things[n]
	t.bob[1] -= 5.0 * power
	t.lean[1] += Vector2(push.z, -push.x) * 3.0 * power
	t.hit = maxf(t.hit, power)

## Cuánto está encendido (0..1): en los cristales la luz sube de la raíz a la punta.
func fill(n: Node3D, amount: float) -> void:
	if things.has(n):
		things[n].full = amount

func done(n: Node3D) -> void:
	if not things.has(n):
		return
	var t: Thing = things[n]
	if t.joy < 0.0:
		t.joy = 0.0
		t.bob[1] += 7.0
		t.hit = 1.5
		t.full = 1.0

## Mientras se está yendo hay que seguir dibujándolo.
func leaving(n: Node3D) -> bool:
	return things.has(n) and things[n].leave and things[n].joy >= 0.0 and things[n].joy < BYE

## Lo saca de la escena, pero si estaba festejando lo deja terminar.
func retire(n: Node3D) -> void:
	if leaving(n):
		things[n].dying = true
	else:
		drop(n)
		n.queue_free()

func party(at: Vector3, tone: Color) -> void:
	_wave = 0.0
	_wave_at = at
	_wave_tone = tone

func close_by(at: Vector3, r: float) -> Node3D:
	var best: Node3D = null
	for n: Node3D in things:
		if n.position.distance_to(at) < r and (best == null or n.position.distance_to(at) < best.position.distance_to(at)):
			best = n
	return best

## Antes de que la vista mueva las cosas: les saca la pose del cuadro anterior.
func before() -> void:
	for n: Node3D in things.keys():
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			var t: Thing = things[n]
			if t.ring != null:
				t.ring.queue_free()
			things.erase(n)
			continue
		var t: Thing = things[n]
		if t.worn:
			n.transform = t.base
			t.worn = false

func after(dt: float, heroes: Array) -> void:
	clock += dt
	if _wave >= 0.0:
		_wave += dt * (14.0 + _wave * 0.8)
		if _wave > 90.0:
			_wave = -1.0
		CrystalKit.ripple(_wave_at, _wave, _wave_tone)
	for n: Node3D in things:
		_live(things[n], dt, heroes)

func _live(t: Thing, dt: float, heroes: Array) -> void:
	var n := t.node
	if t.joy >= 0.0:
		t.joy += dt
		if t.dying and t.joy >= BYE:
			n.queue_free()
			return
	if not n.visible and t.glow <= 0.001 and t.joy < 0.0:
		if t.ring != null:
			t.ring.visible = false
		return
	var at := n.position
	var best := 99.0
	var to := Vector2.ZERO
	for h in heroes:
		var d := Vector2(h.p.x - at.x, h.p.z - at.z)
		if d.length() < best and h.bubble <= 0.0:
			best = d.length()
			to = d
	var open := 1.0 if t.wanted and t.joy < 0.0 else 0.0
	t.near = lerpf(t.near, open * smoothstep(NEAR + t.r, t.r + 0.6, best), 1.0 - exp(-7.0 * dt))
	t.side = t.side.lerp(to.limit_length(1.0), 1.0 - exp(-6.0 * dt))
	t.hit = maxf(0.0, t.hit - dt * (1.2 + t.hit * 2.6))
	t.charge = lerpf(t.charge, t.full, 1.0 - exp(-3.2 * dt))
	# se despereza hacia quien llega y respira más rápido cuanto más cerca está
	var breath := t.near * 0.05 * (0.5 + 0.5 * sin(clock * 5.0 + t.phase))
	var bob: float = clampf(AdventureStage.spring(t.bob, t.near * 0.07 + breath, 210.0, 9.0, dt), -0.42, 0.42) * t.soft
	var lean: Vector2 = AdventureStage.spring(t.lean, Vector2(t.side.y, -t.side.x) * 0.10 * t.near, 130.0, 8.0, dt) as Vector2
	lean = lean.limit_length(0.35) * t.soft
	var shiver := t.hit * 0.05 * sin(clock * 46.0 + t.phase)
	t.base = n.transform
	t.worn = true
	if absf(bob) + lean.length() + absf(shiver) > 0.0004:
		var b := Basis(Vector3.RIGHT, lean.x + shiver) * Basis(Vector3.BACK, lean.y + shiver * 0.7)
		n.transform = Transform3D(b * t.base.basis * Basis.from_scale(Vector3(1.0 - bob * 0.45, 1.0 + bob, 1.0 - bob * 0.45)), t.base.origin)
	if t.leave and t.joy >= 0.0:
		var k := clampf(t.joy / BYE, 0.0, 1.0)
		var big := maxf(0.001, (1.0 + 0.55 * sin(k * PI * 0.6)) * (1.0 - k * k * k))
		n.transform = Transform3D(n.transform.basis * Basis(Vector3.UP, k * k * 7.0) * Basis.from_scale(Vector3.ONE * big), n.transform.origin + Vector3(0, 1.3 * k, 0))
	for q: Node in ([n] if n is GeometryInstance3D else n.get_children()):
		if q is GeometryInstance3D:
			CrystalKit.react(q, t.near, t.charge, t.hit, t.phase)
	if t.ring == null:
		return
	# el aro: titila despacio de lejos, se cierra y se afirma de cerca; al resolverse se abre y se va
	var bye := clampf(t.joy / 0.7, 0.0, 1.0) if t.joy >= 0.0 else 0.0
	t.glow = lerpf(t.glow, open * (0.85 + 0.35 * sin(clock * 2.4 + t.phase) + 1.6 * t.near), 1.0 - exp(-6.0 * dt)) if t.joy < 0.0 else maxf(0.0, 3.5 * (1.0 - bye))
	t.ring.visible = t.glow > 0.02
	if not t.ring.visible:
		return
	t.ring.emission_energy = t.glow + t.hit * 2.0
	var wide := (t.r / 0.80) * (1.14 - 0.14 * t.near + 0.03 * sin(clock * 2.4 + t.phase) + 0.9 * bye)
	t.ring.size = Vector3(wide * 2.0, t.ring.size.y, wide * 2.0)
	t.ring.position = t.ground.call(at) if t.ground.is_valid() else at
	t.ring.rotation.y = clock * (0.35 + 0.5 * t.near)
