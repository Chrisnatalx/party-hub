extends SceneTree
# hornea el abeto escaneado de costado: salida modelo.gltf giro alto cy
const SH := "shader_type spatial; render_mode unshaded, cull_disabled; uniform sampler2D d : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D nm : hint_normal, filter_linear_mipmap_anisotropic; uniform int mode = 0; void fragment(){ NORMAL_MAP = texture(nm, UV).rgb; ALBEDO = mode == 0 ? texture(d, UV).rgb : pow(normalize(NORMAL) * 0.5 + 0.5, vec3(2.2)); }"
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var d := GLTFDocument.new(); var st := GLTFState.new(); d.append_from_file(a[1], st)
	var n := d.generate_scene(st)
	var sh := Shader.new(); sh.code = SH
	var mats := []
	var list := n.find_children("*", "MeshInstance3D", true, false)
	for m in list:
		print(m.name, " ", m.get_aabb(), " ", m.position)
		m.visible = m == list[int(a[5])]; m.position = Vector3.ZERO
		for i in m.mesh.get_surface_count():
			var o: BaseMaterial3D = m.mesh.surface_get_material(i)
			var q := ShaderMaterial.new(); q.shader = sh
			q.set_shader_parameter("d", o.albedo_texture); q.set_shader_parameter("nm", o.normal_texture)
			m.set_surface_override_material(i, q); mats.append(q)
	var vp := SubViewport.new(); vp.size = Vector2i(1024, 1024); vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_8X; vp.own_world_3d = true
	root.add_child(vp); vp.add_child(n); n.rotation.y = deg_to_rad(float(a[2]))
	var cam := Camera3D.new(); vp.add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = float(a[3])
	cam.position = Vector3(0, float(a[4]), 20); cam.far = 40; cam.make_current()
	for mode in 2:
		for q in mats: q.set_shader_parameter("mode", mode)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(a[0] + ["_c", "_n"][mode] + ".png")
	quit()
