## Captura el lobby de la tele a un PNG (necesita display, p. ej. xvfb-run, sin --headless).
## Uso: godot --path . --rendering-driver opengl3 -s res://tools/screenshot.gd -- /ruta/salida.png [segundos]
extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "lobby.png"
	var wait: float = float(args[1]) if args.size() > 1 else 3.0
	root.add_child(load("res://main.gd").new())
	await create_timer(wait).timeout
	var err := root.get_texture().get_image().save_png(out)
	print("captura: ", out, " err=", err)
	quit()
