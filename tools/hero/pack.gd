extends SceneTree
## Pasa los personajes de tools/hero/model.py a mallas con niveles de detalle.
## godot --headless --path . -s tools/hero/pack.gd -- CARPETA
## hero_N.res: todo el personaje en una sola superficie. pelt_N.res: la piel liviana para las capas
## de pelo. CUSTOM0 = huesos, CUSTOM1 = pesos; la pose de reposo va en el dato "rest".
const OUT := "res://games/aventura/hero/mesh/"
const KEYS := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]
const PELT := 1300  # triángulos de cada capa de pelo

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	for i in 8:
		_one(dir, i)
	quit()

func _one(dir: String, kind: int) -> void:
	var name := "hero_%d" % kind
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [dir, name]))
	var b := FileAccess.get_file_as_bytes("%s/%s.bin" % [dir, name])
	var rest := PackedVector3Array()
	for q in info.rest:
		rest.append(Vector3(q[0], q[1], q[2]))
	var at := 0
	var parts := []
	for q in info.parts:
		var n := int(q[1])
		var got := []
		for k in [3, 3, 4, 2, 2, 4, 4]:
			got.append(b.slice(at, at + n * k * 4).to_float32_array())
			at += n * k * 4
		got.append(b.slice(at, at + int(q[2]) * 12).to_int32_array())
		at += int(q[2]) * 12
		parts.append(_arrays(n, got))
	var whole := _join(parts)
	var full := _robed(whole, info)
	_save(full, name, rest)
	var fur := _made(parts[0])
	var best := 0
	for l in fur.get_surface_lod_count(0):
		if fur.get_surface_lod_indices(0, l).size() / 3 >= PELT:
			best = l
	var a: Array = parts[0].duplicate()
	if fur.get_surface_lod_count(0) > 0:
		a[Mesh.ARRAY_INDEX] = fur.get_surface_lod_indices(0, best)
	_save(_made(_light(a)), "pelt_%d" % kind, rest)
	# la sombra no necesita detalle: un nivel intermedio de la malla entera
	a = whole.duplicate()
	a[Mesh.ARRAY_INDEX] = full.get_surface_lod_indices(0, 2)
	_save(_made(_light(a)), "shade_%d" % kind, rest)

func _arrays(n: int, got: Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var nor := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedByteArray()
	var weights := PackedByteArray()
	for i in n:
		v.append(Vector3(got[0][i * 3], got[0][i * 3 + 1], got[0][i * 3 + 2]))
		nor.append(Vector3(got[1][i * 3], got[1][i * 3 + 1], got[1][i * 3 + 2]))
		c.append(Color(got[2][i * 4], got[2][i * 4 + 1], got[2][i * 4 + 2], got[2][i * 4 + 3]))
		uv.append(Vector2(got[3][i * 2], got[3][i * 2 + 1]))
		uv2.append(Vector2(got[4][i * 2], got[4][i * 2 + 1]))
		var left := 255
		for k in 4:
			bones.append(int(got[5][i * 4 + k]))
			var w := int(round(got[6][i * 4 + k] * 255.0)) if k > 0 else 0
			weights.append(w)
			left -= w
		weights[i * 4] = clampi(left, 0, 255)  # suman justo 1: si no, la malla tiembla
	for q in [[Mesh.ARRAY_VERTEX, v], [Mesh.ARRAY_NORMAL, nor], [Mesh.ARRAY_COLOR, c], [Mesh.ARRAY_TEX_UV, uv], [Mesh.ARRAY_TEX_UV2, uv2], [Mesh.ARRAY_CUSTOM0, bones], [Mesh.ARRAY_CUSTOM1, weights], [Mesh.ARRAY_INDEX, got[7]]]:
		a[q[0]] = q[1]
	return a

func _join(parts: Array) -> Array:
	var o: Array = parts[0].duplicate(true)
	for i in range(1, parts.size()):
		var off: int = o[Mesh.ARRAY_VERTEX].size()
		for k in KEYS + [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
			o[k].append_array(parts[i][k])
		for j in parts[i][Mesh.ARRAY_INDEX]:
			o[Mesh.ARRAY_INDEX].append(j + off)
	return o

## Niveles de detalle de todo menos la túnica, y la túnica con su grilla entera, a la mitad o a un
## cuarto: el simplificador automático le come el ruedo y al correr se ve deshilachado.
func _robed(whole: Array, info: Dictionary) -> ImporterMesh:
	var body := whole.duplicate()
	var rest := PackedInt32Array()
	var all: PackedInt32Array = whole[Mesh.ARRAY_INDEX]
	for i in range(0, all.size(), 3):
		if all[i] < info.robe_at[0] or all[i] >= info.robe_at[1]:
			rest.append_array(all.slice(i, i + 3))
	body[Mesh.ARRAY_INDEX] = rest
	var plain := _made(body)
	var lods := {}
	for l in mini(4, plain.get_surface_lod_count(0)):
		var idx := plain.get_surface_lod_indices(0, l)
		if idx.size() < 900:
			break  # el último nivel es un puñado de triángulos sueltos
		idx.append_array(PackedInt32Array(info.robe[1 if l < 2 else 2]))
		lods[plain.get_surface_lod_size(0, l)] = idx
	var a := whole.duplicate()
	rest.append_array(PackedInt32Array(info.robe[0]))
	a[Mesh.ARRAY_INDEX] = rest
	var m := ImporterMesh.new()
	m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	return m

func _made(a: Array) -> ImporterMesh:
	var m := ImporterMesh.new()
	m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	m.generate_lods(60.0, 25.0, [])
	return m

## Saca los vértices que ya no usa ningún triángulo.
func _light(a: Array) -> Array:
	var map := {}
	var idx := PackedInt32Array()
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	for k in KEYS + [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
		o[k] = a[k].duplicate()
		o[k].clear()
	for i in a[Mesh.ARRAY_INDEX]:
		if not map.has(i):
			map[i] = map.size()
			for k in KEYS:
				o[k].append(a[k][i])
			for k in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
				o[k].append_array(a[k].slice(i * 4, i * 4 + 4))
		idx.append(map[i])
	o[Mesh.ARRAY_INDEX] = idx
	return o

func _save(m: ImporterMesh, name: String, rest: PackedVector3Array) -> void:
	var r := m.get_mesh()
	r.set_meta("rest", rest)
	r.custom_aabb = AABB(Vector3(-2.2, -1.2, -2.2), Vector3(4.4, 5.2, 4.4))  # la pose sale de la pose de reposo
	ResourceSaver.save(r, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var s := "%s: %d triángulos" % [name, m.get_surface_arrays(0)[Mesh.ARRAY_INDEX].size() / 3]
	for l in m.get_surface_lod_count(0):
		s += " · %d" % (m.get_surface_lod_indices(0, l).size() / 3)
	print(s)
