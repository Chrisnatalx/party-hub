## Constructor de mallas por código: junta muchas piezas (torneados, tubos, cajas, lofts)
## en UNA superficie, así cada objeto es una sola llamada de dibujo.
## Lo que varía por pieza viaja en los vértices (lo lee shaders/prop.gdshader):
##   COLOR.rgb = color (sRGB) · COLOR.a = cuánto emite (0..1)
##   UV2 = (rugosidad, metalizado) · UV = (fase de titileo, cuánto titila), o UV propia.
class_name MeshKit
extends RefCounted

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()

## Estado "pincel": se aplica a cada vértice que se agrega.
var color := Color.WHITE
var glow := 0.0
var rough := 0.7
var metal := 0.0
var blink := Vector2.ZERO
var xf := Transform3D.IDENTITY

func paint(p_color: Color, p_rough := 0.7, p_metal := 0.0, p_glow := 0.0) -> MeshKit:
	color = p_color
	rough = p_rough
	metal = p_metal
	glow = p_glow
	return self

func vert(p: Vector3, nor: Vector3, p_uv := Vector2.INF) -> int:
	v.append(xf * p)
	n.append((xf.basis * nor).normalized())
	c.append(Color(color.r, color.g, color.b, glow))
	uv.append(blink if p_uv == Vector2.INF else p_uv)
	uv2.append(Vector2(rough, metal))
	return v.size() - 1

## Agrega el triángulo con el sentido que Godot dibuja (horario visto desde afuera),
## deducido de las normales: el que llama no tiene que pensar en el orden.
func tri(a: int, b: int, d: int) -> void:
	var g := (v[b] - v[a]).cross(v[d] - v[a])
	if g.dot(n[a] + n[b] + n[d]) > 0.0:
		idx.append_array([a, d, b])
	else:
		idx.append_array([a, b, d])

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nor: Vector3) -> void:
	var i := vert(a, nor)
	vert(b, nor)
	vert(d, nor)
	vert(e, nor)
	tri(i, i + 1, i + 2)
	tri(i, i + 2, i + 3)

func box(center: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var nor := Vector3.ZERO
			nor[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var w := Vector3.ZERO
			w[(ax + 2) % 3] = h[(ax + 2) % 3]
			var o := center + nor * h[ax]
			quad(o - u - w, o + u - w, o + u + w, o - u + w, nor)

## Tubo que pasa por los mismos puntos pero en curva, con `cuts` tramos entre cada par: para
## colas y tentáculos que después se doblan.
func smooth_tube(path: Array, rad: Array, sides := 10, cuts := 4) -> void:
	var p := []
	var r := []
	for i in path.size() - 1:
		for q in cuts:
			var t := q / float(cuts)
			p.append(path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)], t))
			r.append(maxf(0.0, cubic_interpolate(rad[i], rad[i + 1], rad[maxi(i - 1, 0)], rad[mini(i + 2, rad.size() - 1)], t)))
	p.append(path[-1])
	r.append(rad[-1])
	tube(p, r, sides)

## Grilla de anillos cerrados: rings[i] tiene la misma cantidad de puntos. Normales suaves.
func rings(rs: Array, closed := true) -> void:
	var m: int = rs[0].size()
	var base := v.size()
	var cols := m if closed else m - 1
	for i in rs.size():
		var prev: PackedVector3Array = rs[maxi(i - 1, 0)]
		var next: PackedVector3Array = rs[mini(i + 1, rs.size() - 1)]
		var r: PackedVector3Array = rs[i]
		var mid := Vector3.ZERO
		for p in r:
			mid += p
		mid /= m
		for j in m:
			var a := r[(j + 1) % m] if closed or j < m - 1 else r[j]
			var b := r[(j - 1 + m) % m] if closed or j > 0 else r[j]
			var along := next[j] - prev[j]
			var nor := (a - b).cross(along)
			if nor.length_squared() < 1e-10:  # polo: apunta hacia afuera del cuerpo
				var other: PackedVector3Array = rs[1 if i == 0 else rs.size() - 2]
				var om := Vector3.ZERO
				for p in other:
					om += p
				nor = r[j] - om / m
			elif closed and nor.dot(r[j] - mid) < 0.0:
				nor = -nor
			vert(r[j], nor.normalized())
	for i in rs.size() - 1:
		for j in cols:
			var p := base + i * m + j
			var q := base + i * m + (j + 1) % m
			tri(p, q, p + m)
			tri(q, q + m, p + m)

## Torneado alrededor de Y. profile: (radio, altura) de abajo hacia arriba.
func lathe(profile: Array, segs := 16, squash := Vector2.ONE) -> void:
	var rs := []
	for p in profile:
		var r := PackedVector3Array()
		for j in segs:
			var a := TAU * j / segs
			r.append(Vector3(cos(a) * p.x * squash.x, p.y, sin(a) * p.x * squash.y))
		rs.append(r)
	rings(rs)

## Torneado en cualquier lugar y dirección (orejas, púas, sombreros).
func lathe_at(at: Vector3, up: Vector3, profile: Array, segs := 12) -> void:
	var save := xf
	var y := up.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	xf = xf * Transform3D(Basis(x, y, x.cross(y)), at)
	lathe(profile, segs)
	xf = save

## Tubo cuyos vértices llevan un peso por tramo en UV.y: lo que mueve el shader (patas).
func tube_weighted(path: Array, radius: Array, weights: Array, segs := 6) -> void:
	var from := v.size()
	tube(path, radius, segs)
	for i in v.size() - from:
		uv[from + i] = Vector2(blink.x, weights[i / segs])

## Ala redondeada y plana, de las dos caras; el peso (negativo) crece hacia la punta.
func wing(root: Vector3, reach: Vector3, wide: float) -> void:
	var side := Vector3(0, 0, wide)
	var o := vert(root, Vector3.UP, Vector2(0, -0.05))
	for i in 9:
		var a := lerpf(-PI * 0.5, PI * 0.5, i / 8.0)
		var t := 0.45 + 0.55 * cos(a)
		vert(root + reach * t + side * sin(a), Vector3.UP, Vector2(0, -absf(reach.x) * t))
	for i in 8:
		tri(o, o + 1 + i, o + 2 + i)

func ball(center: Vector3, r: Vector3, segs := 14, stacks := 9) -> void:
	var rs := []
	for i in stacks + 1:
		var t := PI * i / stacks
		var ring := PackedVector3Array()
		for j in segs:
			var a := TAU * j / segs
			ring.append(center + Vector3(cos(a) * sin(t) * r.x, -cos(t) * r.y, sin(a) * sin(t) * r.z))
		rs.append(ring)
	rings(rs)

## Lamparita: bola de pocos triángulos (hay miles), apenas alargada.
func bulb(center: Vector3, r: float) -> void:
	ball(center, Vector3(r, r * 1.25, r), 7, 4)

## Tubo por un camino. stripes: colores que se alternan por tramo (bastón de caramelo).
func tube(path: Array, radius, segs := 8, stripes := [], twist := 0.0) -> void:
	var side := Vector3.ZERO
	var rs := []
	for i in path.size():
		var t: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - t * side.dot(t)).normalized()
		var up := side.cross(t)
		var rad: float = radius[i] if radius is Array else radius
		var r := PackedVector3Array()
		for j in segs:
			var a := TAU * j / segs
			r.append(path[i] + (side * cos(a) + up * sin(a)) * rad)
		rs.append(r)
	if stripes.is_empty():
		rings(rs)
	else:  # en espiral: cada cara elige color por ángulo + avance
		var save := color
		for i in rs.size() - 1:
			for j in segs:
				var k := int(floor(float(j) / segs * stripes.size() + i * twist)) % stripes.size()
				color = stripes[k]
				var ca: Vector3 = path[i]
				var cb: Vector3 = path[i + 1]
				var q := (j + 1) % segs
				var o := vert(rs[i][j], rs[i][j] - ca)
				vert(rs[i][q], rs[i][q] - ca)
				vert(rs[i + 1][q], rs[i + 1][q] - cb)
				vert(rs[i + 1][j], rs[i + 1][j] - cb)
				tri(o, o + 1, o + 2)
				tri(o, o + 2, o + 3)
		color = save

## Carrocería: secciones superelípticas a lo largo de Z. s = [z, semiancho, y_abajo, y_arriba, exponente].
func loft(sections: Array, segs := 24) -> void:
	var rs := []
	for s in sections:
		var r := PackedVector3Array()
		var hy: float = (s[3] - s[2]) * 0.5
		for j in segs:
			var a := TAU * j / segs
			var e: float = 2.0 / s[4]
			var cx := cos(a)
			var sy := sin(a)
			r.append(Vector3(signf(cx) * pow(absf(cx), e) * s[1], s[2] + hy + signf(sy) * pow(absf(sy), e) * hy, s[0]))
		rs.append(r)
	rings(rs)

func commit(mat: Material, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if v.is_empty():
		return mesh
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh
