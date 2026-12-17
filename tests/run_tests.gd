## Runner de tests sin dependencias.
## Uso: godot --headless --path . -s res://tests/run_tests.gd
extends SceneTree

const TEST_DIR := "res://tests/unit/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var passed := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	for file in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TEST_DIR + file)
		if script == null or not script.can_instantiate():
			failed += 1
			print("  FAIL %s :: no se pudo cargar (error de parseo)" % file)
			continue
		var seen := {}
		for m in script.get_script_method_list():
			var method: String = m.name
			if not method.begins_with("test_") or seen.has(method):
				continue
			seen[method] = true
			var t: TestCase = script.new()
			root.add_child(t)
			await t.call(method)
			if t._errors.is_empty():
				passed += 1
				print("  ok   %s :: %s" % [file, method])
			else:
				failed += 1
				print("  FAIL %s :: %s" % [file, method])
				for e in t._errors:
					print("         " + e)
			t.queue_free()
			await process_frame
	print("\n%d ok, %d fallaron" % [passed, failed])
	quit(1 if failed > 0 else 0)
