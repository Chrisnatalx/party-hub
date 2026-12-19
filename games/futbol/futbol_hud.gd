## HUD, cámara, indicadores y entorno (cielo, luces y estadio) del Fútbol, fuera
## de futbol.gd para que no crezca.
## - HUD: marcador y reloj arriba al centro sobre un panel oscuro, y un mensaje
##   grande centrado que se borra solo.
## - Cámara: al costado (+Z), cerca y en altura. El encuadre (camera_frame) es
##   puro y testeable: sigue la pelota en X y un poco en Z, tira un poco hacia el
##   centro de los humanos y se aleja (escala) si los humanos están dispersos.
##   update() lo suaviza para que no tiemble.
## - Indicadores (solo humanos): chevron del color del jugador con un rebote,
##   aro blanco extra en el que tiene la pelota, nombres en 2D que no se pisan
##   (visible_names) y una marca en el borde para el humano fuera de cuadro.
class_name FutbolHud
extends CanvasLayer

# --- Cámara ---
const CAM_HEIGHT := 12.5     # a escala 1 (humanos juntos)
const CAM_BACK := 15.0       # distancia horizontal en +Z desde el foco
const CAM_FOV := 45.0
const CAM_MAX_X := FutbolField.HALF_L - 7.0  # el foco nunca se corre más que esto
const CAM_LOOK_AHEAD := 2.0  # mira un poco más allá del foco (-Z): menos pasto vacío abajo, más tribuna arriba
const CAM_HUMAN_PULL := 0.3  # cuánto tira el centro de los humanos del foco (0 = solo pelota)
const CAM_Z_FOLLOW := 0.55   # fracción de la Z que sigue
const CAM_MIN_Z := -4.0
const CAM_MAX_Z := 9.5
## Lo que se ve alrededor del foco a escala 1 (m): a los costados, hacia el
## fondo (-Z) y hacia la cámara (+Z). Con más, la cámara se aleja.
const FRAME_HALF_X := 12.0
const FRAME_FAR := 12.0
const FRAME_NEAR := 5.0
const CAM_MAX_SCALE := 1.25
const BALL_KEEP := 0.85      # la pelota queda dentro de esta fracción del cuadro
const CAM_SMOOTH := 2.5      # 1/s, foco
const CAM_ZOOM_SMOOTH := 1.0 # 1/s, alejar/acercar (más lento: no "respira")

# --- Indicadores ---
const CHEVRON_Y := 2.3
const CHEVRON_BOB := 0.12
const NAME_Y := 3.1
const NAME_FONT := 34
const EDGE_MARGIN := 46.0       # dónde se dibuja la marca de borde
const OFF_MARGIN := 4.0         # fuera de cuadro: el cuerpo a menos de esto del borde
const RING_OWNER := Color(1, 1, 1)

var camera: Camera3D
var _score_panel := PanelContainer.new()
var _red := Label.new()
var _score := Label.new()
var _blue := Label.new()
var _clock := Label.new()
var _message := Label.new()
var _message_left := 0.0
var _overlay: _Overlay
var _marks: Node3D               # chevrons y aro del poseedor (en el mundo)
var _owner_ring: MeshInstance3D
var _ball: Node3D
var _players: Array = []         # Footballer
var _humans: Array = []          # [{f, chevron, mat, phase}]
var _focus := Vector3.ZERO
var _scale := 1.0
var _snap := true
var _t := 0.0

## parent: el juego (Node3D) donde van la cámara y los indicadores.
func build(parent: Node3D) -> void:
	camera = Camera3D.new()
	camera.fov = CAM_FOV
	camera.far = 300.0
	parent.add_child(camera)
	camera.current = true
	camera.transform = camera_target(Vector3.ZERO, [])
	_marks = Node3D.new()
	_marks.name = "Indicadores"
	parent.add_child(_marks)
	_owner_ring = MeshInstance3D.new()
	_owner_ring.name = "AroPoseedor"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 0.98
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = RING_OWNER
	torus.material = mat
	_owner_ring.mesh = torus
	_owner_ring.scale = Vector3(1, 0.25, 1)
	_owner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_owner_ring.visible = false
	_marks.add_child(_owner_ring)

	_overlay = _Overlay.new()
	_overlay.hud = self
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_score()
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_message.offset_left = 200
	_message.offset_right = -200
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # nombres largos no se salen
	_message.add_theme_font_size_override("font_size", 120)
	_message.add_theme_constant_override("outline_size", 18)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)

## Marcador: [ROJO] 1 – 0 [AZUL] y el reloj debajo, sobre un panel oscuro.
func _build_score() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.1, 0.78)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_score_panel.add_theme_stylebox_override("panel", sb)
	_score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_score_panel)
	_score_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_score_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_score_panel.offset_top = 14
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	_score_panel.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for pair in [[_red, "ROJO", Color("#ff5a5a")], [_score, "0 – 0", Color.WHITE], [_blue, "AZUL", Color("#6f9bff")]]:
		var l: Label = pair[0]
		l.text = pair[1]
		_style_label(l, 52, pair[2])
		row.add_child(l)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_clock, 40, Color("#ffd166"))
	col.add_child(_clock)

static func _style_label(l: Label, size: int, c: Color) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)

## Cielo, luz ambiente, sol con sombras y el estadio alrededor de la cancha.
static func build_world(parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2f6fc4")
	sky_mat.sky_horizon_color = Color("#b9d4ef")
	sky_mat.ground_horizon_color = Color("#9fb3c4")
	sky_mat.ground_bottom_color = Color("#3a4450")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var world_env := WorldEnvironment.new()
	world_env.name = "Entorno"
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	parent.add_child(sun)
	var stadium := FutbolStadium.new()
	stadium.name = "Estadio"
	parent.add_child(stadium)
	stadium.build()

## Los futbolistas y la pelota que siguen la cámara y los indicadores.
## Los nombres pasan al HUD (2D, sin pisarse): se apaga el del muñeco.
func track(ball: Node3D, players: Array) -> void:
	_ball = ball
	_players = players
	var chevron_mesh := _chevron_mesh()
	for f in players:
		if f.ring == "":
			continue
		f.model.set_label("")
		var mi := MeshInstance3D.new()
		mi.name = "Chevron%d" % f.slot
		mi.mesh = chevron_mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(f.ring)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_marks.add_child(mi)
		_humans.append({"f": f, "chevron": mi, "mat": mat, "phase": float(f.slot) * 0.9})

func chevron_count() -> int:
	return _humans.size()

## Chevron (flecha hacia abajo): prisma triangular con borde oscuro, origen en la punta.
static func _chevron_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.55
	var h := 0.7
	var d := 0.18
	var tip := Vector3(0, 0, 0)
	var l := Vector3(-w, h, 0)
	var r := Vector3(w, h, 0)
	var notch := Vector3(0, h * 0.55, 0)
	# Forma de chevron: dos triángulos (izq y der) con muesca arriba.
	var front := [[tip, notch, l], [tip, r, notch]]
	for tri in front:
		for z in [d, -d]:
			var verts: Array = tri if z > 0 else [tri[0], tri[2], tri[1]]
			for v in verts:
				st.add_vertex(v + Vector3(0, 0, z))
	# Laterales (contorno).
	var outline := [tip, l, notch, r]
	for i in outline.size():
		var a: Vector3 = outline[i]
		var b: Vector3 = outline[(i + 1) % outline.size()]
		st.add_vertex(a + Vector3(0, 0, d))
		st.add_vertex(b + Vector3(0, 0, -d))
		st.add_vertex(a + Vector3(0, 0, -d))
		st.add_vertex(a + Vector3(0, 0, d))
		st.add_vertex(b + Vector3(0, 0, d))
		st.add_vertex(b + Vector3(0, 0, -d))
	st.generate_normals()
	return st.commit()

func set_score(red: int, blue: int, clock: String) -> void:
	var t := "%d – %d" % [red, blue]
	if _score.text != t:
		_score.text = t
	if _clock.text != clock:
		_clock.text = clock

## seconds <= 0: queda hasta el próximo mensaje.
func show_message(text: String, seconds := 1.5) -> void:
	_message.text = text
	_message_left = seconds if seconds > 0.0 else INF

func message() -> String:
	return _message.text

# --- Encuadre (puro) ---

## {focus: Vector3 (en el piso), scale: float >= 1}. humans: posiciones (Vector3).
static func camera_frame(ball: Vector3, humans: Array) -> Dictionary:
	var center := Vector2(ball.x, ball.z)
	if not humans.is_empty():
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for h in humans:
			var p := Vector2(h.x, h.z)
			lo = lo.min(p)
			hi = hi.max(p)
		center = (lo + hi) / 2.0
	var fx := lerpf(ball.x, center.x, CAM_HUMAN_PULL)
	var fz := lerpf(ball.z, center.y, CAM_HUMAN_PULL) * CAM_Z_FOLLOW
	# La pelota siempre en cuadro aunque la cámara esté cerca (escala 1).
	fx = clampf(fx, ball.x - FRAME_HALF_X * BALL_KEEP, ball.x + FRAME_HALF_X * BALL_KEEP)
	fz = clampf(fz, ball.z - FRAME_NEAR * BALL_KEEP, ball.z + FRAME_FAR * BALL_KEEP)
	fx = clampf(fx, -CAM_MAX_X, CAM_MAX_X)
	fz = clampf(fz, CAM_MIN_Z, CAM_MAX_Z)
	var s := 1.0
	for p in humans + [ball]:
		s = maxf(s, absf(p.x - fx) / FRAME_HALF_X)
		var dz: float = p.z - fz
		s = maxf(s, dz / FRAME_NEAR if dz > 0.0 else -dz / FRAME_FAR)
	return {"focus": Vector3(fx, 0.0, fz), "scale": minf(s, CAM_MAX_SCALE)}

static func camera_transform(focus: Vector3, scale: float) -> Transform3D:
	var origin := focus + Vector3(0.0, CAM_HEIGHT, CAM_BACK) * scale
	return Transform3D(Basis.IDENTITY, origin).looking_at(focus + Vector3(0.0, 0.0, -CAM_LOOK_AHEAD), Vector3.UP)

static func camera_target(ball: Vector3, humans: Array) -> Transform3D:
	var f := camera_frame(ball, humans)
	return camera_transform(f.focus, f.scale)

## Qué nombres se muestran: de mayor a menor prioridad, uno se muestra si su
## rectángulo (en pantalla) no pisa a ninguno ya mostrado. Empates: el primero.
static func visible_names(screen_rects: Array, priority: Array) -> Array[bool]:
	var order := range(screen_rects.size())
	order.sort_custom(func(a, b): return priority[a] > priority[b] or (priority[a] == priority[b] and a < b))
	var out: Array[bool] = []
	out.resize(screen_rects.size())
	out.fill(false)
	var shown: Array[Rect2] = []
	for i in order:
		var r: Rect2 = screen_rects[i]
		var ok := true
		for s in shown:
			if r.intersects(s):
				ok = false
				break
		if ok:
			shown.append(r)
			out[i] = true
	return out

# --- Por frame ---

## Llamar una vez por frame. ball_x: solo si no se llamó a track() (compatibilidad).
func update(delta: float, ball_x: float) -> void:
	_t += delta
	if _message_left != INF:
		_message_left -= delta
		if _message_left <= 0.0:
			_message.text = ""
			_message_left = INF
	var ball_pos := Vector3(ball_x, 0.0, 0.0)
	if is_instance_valid(_ball):
		ball_pos = _ball.global_position
	var target := camera_frame(ball_pos, _human_positions())
	if _snap:
		_snap = false
		_focus = target.focus
		_scale = target.scale
	else:
		_focus = _focus.lerp(target.focus, 1.0 - exp(-CAM_SMOOTH * delta))
		_scale = lerpf(_scale, target.scale, 1.0 - exp(-CAM_ZOOM_SMOOTH * delta))
	camera.transform = camera_transform(_focus, _scale)
	_update_marks()
	_overlay.queue_redraw()

func _human_positions() -> Array:
	var out := []
	for h in _humans:
		if h.f.human_connected:
			out.append(h.f.global_position)
	return out

func _update_marks() -> void:
	for h in _humans:
		var f: Node3D = h.f
		var mi: MeshInstance3D = h.chevron
		var p: Vector3 = f.global_position
		mi.position = Vector3(p.x, CHEVRON_Y + absf(sin(_t * 3.2 + h.phase)) * CHEVRON_BOB, p.z)
		# Siempre de frente a la cámara (solo gira en Y).
		mi.rotation.y = atan2(camera.global_position.x - p.x, camera.global_position.z - p.z)
		var c: Color = f.model.ring_color()
		if h.mat.albedo_color != c:
			h.mat.albedo_color = c
	var owner = _ball.get("owner_player") if is_instance_valid(_ball) else null
	_owner_ring.visible = is_instance_valid(owner)
	if _owner_ring.visible:
		_owner_ring.position = Vector3(owner.global_position.x, 0.05, owner.global_position.z)

## Nombres y marcas de borde (lo llama _Overlay._draw).
func _draw_overlay(ci: Control) -> void:
	if camera == null or _humans.is_empty():
		return
	var font := ci.get_theme_default_font()
	var view := ci.get_rect().size
	var inner := Rect2(Vector2(EDGE_MARGIN, EDGE_MARGIN), view - Vector2(EDGE_MARGIN, EDGE_MARGIN) * 2.0)
	var visible_area := Rect2(Vector2(OFF_MARGIN, OFF_MARGIN), view - Vector2(OFF_MARGIN, OFF_MARGIN) * 2.0)
	var owner = _ball.get("owner_player") if is_instance_valid(_ball) else null
	var ball_p := _ball.global_position if is_instance_valid(_ball) else Vector3.ZERO
	var rects := []
	var prio := []
	var on_screen := []
	var marks := []                # marcas de borde ya ubicadas (no se pisan)
	var mark_rects := []           # lo que ocupan: ningún nombre se dibuja encima
	for h in _humans:
		var f: Node3D = h.f
		var p: Vector3 = f.global_position
		var body := Vector3(p.x, 1.0, p.z)
		var behind := camera.is_position_behind(body)
		var sp := camera.unproject_position(body)
		var c: Color = f.model.ring_color()
		if behind or not visible_area.has_point(sp):
			mark_rects.append(_draw_edge_mark(ci, font, view, inner, sp, behind, c, f.display_name, marks))
			continue
		# X de la cabeza (en los bordes la perspectiva abre las verticales hacia
		# afuera) y alto del nombre; el rectángulo queda siempre dentro de la pantalla.
		var head := camera.unproject_position(Vector3(p.x, 2.0, p.z))
		var top := camera.unproject_position(Vector3(p.x, NAME_Y, p.z))
		var size := font.get_string_size(f.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT)
		var pos := Vector2(head.x - size.x / 2.0, top.y - size.y)
		pos.x = clampf(pos.x, 6.0, view.x - size.x - 6.0)
		pos.y = clampf(pos.y, 6.0, view.y - size.y - 6.0)
		rects.append(Rect2(pos, size))
		prio.append(1000.0 if f == owner else -Vector2(p.x - ball_p.x, p.z - ball_p.z).length())
		on_screen.append(h)
	# Las marcas de borde entran primero (prioridad máxima) y no se dibujan acá.
	var vis := visible_names(rects + mark_rects, prio + mark_rects.map(func(_r): return INF))
	for i in on_screen.size():
		if not vis[i]:
			continue
		var f: Node3D = on_screen[i].f
		var r: Rect2 = rects[i]
		var base := Vector2(r.position.x, r.position.y + font.get_ascent(NAME_FONT))
		var c: Color = f.model.ring_color().lerp(Color.WHITE, 0.3)
		ci.draw_string_outline(font, base, f.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT, 10, Color(0, 0, 0, 0.9))
		ci.draw_string(font, base, f.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT, c)

## Humano fuera de cuadro: círculo de su color pegado al borde con una flecha
## hacia donde está y su nombre al lado.
## Devuelve el rectángulo que ocupa (círculo y nombre).
func _draw_edge_mark(ci: Control, font: Font, view: Vector2, inner: Rect2, sp: Vector2, behind: bool, c: Color, label: String, marks: Array) -> Rect2:
	var center := view / 2.0
	var dir := sp - center
	if behind:
		dir = -dir  # detrás de la cámara la proyección sale invertida
	if dir.length() < 1.0:
		dir = Vector2.DOWN
	# Intersección del rayo centro→dir con el rectángulo interior.
	var tx := (inner.size.x / 2.0) / maxf(absf(dir.x), 0.001)
	var ty := (inner.size.y / 2.0) / maxf(absf(dir.y), 0.001)
	var p := center + dir * minf(tx, ty)
	var n := dir.normalized()
	var r := 24.0
	# Si pisa a otra marca, se corre a lo largo del borde.
	var along := Vector2.DOWN if absf(n.x) >= absf(n.y) else Vector2.RIGHT
	for _i in 8:
		var hit := false
		for m in marks:
			if p.distance_to(m) < r * 2.0 + 14.0:
				hit = true
				break
		if not hit:
			break
		p += along * (r * 2.0 + 16.0)
		if not inner.has_point(p):
			along = -along
			p += along * (r * 2.0 + 16.0) * 2.0
	marks.append(p)
	var tip := p + n * (r + 16.0)
	var side := Vector2(-n.y, n.x) * 13.0
	ci.draw_colored_polygon(PackedVector2Array([tip, p + n * (r - 2.0) + side, p + n * (r - 2.0) - side]), Color.BLACK)
	ci.draw_colored_polygon(PackedVector2Array([tip - n * 4.0, p + n * r + side * 0.7, p + n * r - side * 0.7]), c)
	ci.draw_circle(p, r + 4.0, Color.BLACK)
	ci.draw_circle(p, r, c)
	var initial := label.substr(0, 1).to_upper()
	var isz := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	var ib := p + Vector2(-isz.x / 2.0, font.get_ascent(30) / 2.0 - 2.0)
	ci.draw_string_outline(font, ib, initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color.BLACK)
	ci.draw_string(font, ib, initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
	var nsz := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	# El nombre al lado del círculo, del lado de adentro de la pantalla.
	var np: Vector2
	if absf(n.x) >= absf(n.y):
		var x := p.x + r + 10.0 if n.x < 0.0 else p.x - r - 10.0 - nsz.x
		np = Vector2(x, p.y + font.get_ascent(26) / 2.0 - 2.0)
	else:
		var y := p.y + r + 6.0 + font.get_ascent(26) if n.y < 0.0 else p.y - r - 10.0
		np = Vector2(p.x - nsz.x / 2.0, y)
	np.x = clampf(np.x, 8.0, view.x - nsz.x - 8.0)
	ci.draw_string_outline(font, np, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color.BLACK)
	ci.draw_string(font, np, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, c.lerp(Color.WHITE, 0.3))
	var circle := Rect2(p - Vector2(r + 18.0, r + 18.0), Vector2(r + 18.0, r + 18.0) * 2.0)
	return circle.merge(Rect2(np - Vector2(0.0, font.get_ascent(26)), nsz))

## Capa 2D que dibuja nombres y marcas de borde (debajo del marcador y el mensaje).
class _Overlay extends Control:
	var hud: FutbolHud

	func _draw() -> void:
		hud._draw_overlay(self)
