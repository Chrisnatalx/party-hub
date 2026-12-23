extends SceneTree
# hornea ramas: args salida.png modelo.gltf alfa.png giro escala_alto centro_y modo
const SH := "shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_opaque; uniform sampler2D d : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D a : filter_linear_mipmap_anisotropic; uniform sampler2D nm : hint_normal, filter_linear_mipmap_anisotropic; uniform float cut = 0.0; uniform int mode = 0; void fragment(){ if (cut > 0.5 && texture(a, UV).r < 0.45) discard; NORMAL_MAP = texture(nm, UV).rgb; vec3 n = normalize(FRONT_FACING ? NORMAL : NORMAL); ALBEDO = mode == 0 ? texture(d, UV).rgb : pow(n * 0.5 + 0.5, vec3(2.2)); }"
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var d := GLTFDocument.new(); var st := GLTFState.new(); d.append_from_file(a[1], st)
	var n := d.generate_scene(st)
	var alpha := ImageTexture.create_from_image(Image.load_from_file(a[2]))
	var sh := Shader.new(); sh.code = SH
	var mats := []
	for m in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var o: BaseMaterial3D = m.mesh.surface_get_material(i)
			var q := ShaderMaterial.new(); q.shader = sh
			q.set_shader_parameter("d", o.albedo_texture); q.set_shader_parameter("nm", o.normal_texture)
			var leaf := "lea" in o.resource_name
			q.set_shader_parameter("a", alpha); q.set_shader_parameter("cut", 1.0 if leaf else 0.0)
			m.set_surface_override_material(i, q); mats.append(q)
	var box: AABB = n.find_children("*", "MeshInstance3D", true, false)[0].get_aabb()
	var vp := SubViewport.new(); vp.size = Vector2i(2048, 2048); vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X; vp.own_world_3d = true
	root.add_child(vp); vp.add_child(n); n.rotation.y = deg_to_rad(float(a[3]))
	var cam := Camera3D.new(); vp.add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = float(a[4])
	cam.position = Vector3(float(a[6]), float(a[5]), 20); cam.far = 40; cam.make_current()
	print(box)
	for mode in 2:
		for q in mats: q.set_shader_parameter("mode", mode)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(a[0] + ["_c", "_n"][mode] + ".png")
	quit()
