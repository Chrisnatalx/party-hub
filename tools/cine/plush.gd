extends SceneTree
## Pasa los peluches de tools/cine/plush.py a mallas con niveles de detalle.
## godot --headless --path . -s tools/cine/plush.gd -- CARPETA
const OUT := "res://games/cine/mesh/"

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			_one(dir, f.get_basename())
	quit()

func _one(dir: String, name: String) -> void:
	var head: Array = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [dir, name]))
	var b := FileAccess.get_file_as_bytes("%s/%s.bin" % [dir, name])
	var at := 0
	var m := ImporterMesh.new()
	for q in head:
		var n := int(q[1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var part := func(from: int, k: int) -> PackedFloat32Array: return b.slice(from, from + n * k * 4).to_float32_array()
		var v3 := func(x: PackedFloat32Array) -> PackedVector3Array:
			var o := PackedVector3Array()
			for i in n: o.append(Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2]))
			return o
		var v2 := func(x: PackedFloat32Array) -> PackedVector2Array:
			var o := PackedVector2Array()
			for i in n: o.append(Vector2(x[i * 2], x[i * 2 + 1]))
			return o
		a[Mesh.ARRAY_VERTEX] = v3.call(part.call(at, 3)); at += n * 12
		a[Mesh.ARRAY_NORMAL] = v3.call(part.call(at, 3)); at += n * 12
		var c: PackedFloat32Array = part.call(at, 4); at += n * 16
		var cs := PackedColorArray()
		for i in n: cs.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
		a[Mesh.ARRAY_COLOR] = cs
		a[Mesh.ARRAY_TEX_UV] = v2.call(part.call(at, 2)); at += n * 8
		a[Mesh.ARRAY_TEX_UV2] = v2.call(part.call(at, 2)); at += n * 8
		a[Mesh.ARRAY_INDEX] = b.slice(at, at + int(q[2]) * 12).to_int32_array(); at += int(q[2]) * 12
		m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, q[0])
	m.generate_lods(60.0, 25.0, [])
	_save(m, name)
	if head[0][0] == "hair":  # el pelo son muchas capas: alcanza con una versión liviana de la piel
		var a := m.get_surface_arrays(0)
		var goal := 2400 if name.begins_with("plush") else 420
		var best := 0
		for l in m.get_surface_lod_count(0):
			if m.get_surface_lod_indices(0, l).size() / 3 >= goal: best = l
		a[Mesh.ARRAY_INDEX] = m.get_surface_lod_indices(0, best)
		_save(_light(a), "pelt_" + name)

## Saca los vértices que ya no usa ningún triángulo.
func _light(a: Array) -> ImporterMesh:
	var map := {}
	var idx := PackedInt32Array()
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		o[k] = a[k].duplicate(); o[k].clear()
	for i in a[Mesh.ARRAY_INDEX]:
		if not map.has(i):
			map[i] = map.size()
			for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]: o[k].append(a[k][i])
		idx.append(map[i])
	o[Mesh.ARRAY_INDEX] = idx
	var m := ImporterMesh.new()
	m.add_surface(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, null, "hair")
	m.generate_lods(60.0, 25.0, [])
	return m

func _save(m: ImporterMesh, name: String) -> void:
	var r := m.get_mesh()
	ResourceSaver.save(r, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var s := name
	for i in m.get_surface_count(): s += "  %s %d (%d niveles)" % [m.get_surface_name(i), m.get_surface_arrays(i)[Mesh.ARRAY_INDEX].size() / 3, m.get_surface_lod_count(i)]
	print(s)
