extends SceneTree
## Musgo y diente de león escaneados (Poly Haven, CC0), agrandados a mundo de bichos.
## godot --headless --path . -s tools/grove/meshes.gd -- CARPETA_DE_ORIGINALES
const WHAT := {"moss_01": ["moss", 62.0], "dandelion_01": ["dandelion", 42.0]}

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in WHAT:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file("%s/%s/%s.gltf" % [dir, f, f], st) != OK:
			push_error(f)
			continue
		var i := 0
		for m: MeshInstance3D in doc.generate_scene(st).find_children("*", "MeshInstance3D", true, false):
			if f == "dandelion_01" and "_a_" in m.name:
				continue
			var a := m.mesh.surface_get_arrays(0)
			var box := m.mesh.get_aabb()
			var c := box.get_center()
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for j in v.size():
				v[j] = (v[j] - Vector3(c.x, box.position.y, c.z)) * WHAT[f][1]
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_TEX_UV2] = null
			a[Mesh.ARRAY_COLOR] = null
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			im.generate_lods(60.0, 25.0, [])
			var out := "res://games/aventura/grove_mesh/%s_%d.res" % [WHAT[f][0], i]
			ResourceSaver.save(im.get_mesh(), out, ResourceSaver.FLAG_COMPRESS)
			print(out, " ", m.name, " ", a[Mesh.ARRAY_INDEX].size() / 3, " ", (box.size * WHAT[f][1]).snappedf(0.1), " niveles ", im.get_surface_lod_count(0))
			i += 1
	quit()
