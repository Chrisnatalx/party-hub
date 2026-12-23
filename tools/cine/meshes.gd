extends SceneTree
## Convierte los modelos escaneados (glTF) en mallas livianas con niveles de detalle.
## godot --headless --path . -s tools/cine/meshes.gd -- CARPETA_DE_ORIGINALES
const WHAT := {  # carpeta: [salida, nodos que contienen este texto]
	"rock_moss_set_01": ["rocks_a", ""], "rock_moss_set_02": ["rocks_b", ""], "dead_tree_trunk": ["log", ""], "dry_branches_medium_01": ["twigs", ""],
	"fern_02": ["fern", ""], "grass_medium_01": ["grass", "tall|mid|large_b"], "grass_medium_02": ["reed", "_c|_d|_e"], "celandine_01": ["celandine", "_a|_b|_e|_d"],
	"periwinkle_plant": ["periwinkle", "_04|_05|_06"], "weed_plant_02": ["weed", "_a|_b|_c"], "nettle_plant": ["nettle", "medium_a|tall_a"]}

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in WHAT:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file("%s/%s/%s.gltf" % [dir, f, f], st) != OK:
			push_error(f)
			continue
		var n := doc.generate_scene(st)
		var i := 0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var ok: bool = WHAT[f][1] == ""
			for q in WHAT[f][1].split("|"):
				ok = ok or q in m.name
			if not ok:
				continue
			var a := m.mesh.surface_get_arrays(0)
			var box := m.mesh.get_aabb()
			var c := box.get_center()
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for j in v.size():
				v[j] -= Vector3(c.x, 0.0 if box.position.y > -0.3 else box.position.y * 0.5, c.z)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_TEX_UV2] = null
			a[Mesh.ARRAY_COLOR] = null
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			im.generate_lods(60.0, 25.0, [])
			var out := "res://games/cine/mesh/%s_%d.res" % [WHAT[f][0], i]
			ResourceSaver.save(im.get_mesh(), out, ResourceSaver.FLAG_COMPRESS)
			print(out, " ", a[Mesh.ARRAY_INDEX].size() / 3, " niveles ", im.get_surface_lod_count(0), " ", box.size.snappedf(0.01), " tan ", a[Mesh.ARRAY_TANGENT] != null)
			i += 1
	quit()
