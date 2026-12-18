## Runner de tests sin dependencias.
## Uso: godot --headless --path . -s res://tests/run_tests.gd
extends SceneTree

const TEST_DIR := "res://tests/unit/"
const WATCHDOG_SECONDS := 180.0

## Captura errores de runtime (script errors, push_error). Los warnings no cuentan.
class ErrorCatcher extends Logger:
	var count := 0
	var messages: Array[String] = []

	func reset() -> void:
		count = 0
		messages.clear()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		count += 1
		messages.append("%s (%s:%d en %s)" % [rationale if not rationale.is_empty() else code, file, line, function])

var _catcher := ErrorCatcher.new()

func _initialize() -> void:
	OS.add_logger(_catcher)
	# ignore_time_scale: un test que acelera Engine.time_scale no adelanta el watchdog.
	create_timer(WATCHDOG_SECONDS, true, false, true).timeout.connect(func() -> void:
		print("TIMEOUT: los tests tardaron más de %d s" % int(WATCHDOG_SECONDS))
		quit(1))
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
		var found := 0
		for m in script.get_script_method_list():
			var method: String = m.name
			if not method.begins_with("test_") or seen.has(method):
				continue
			seen[method] = true
			found += 1
			var inst = script.new()
			if not (inst is TestCase):
				failed += 1
				print("  FAIL %s :: no extiende TestCase" % file)
				if inst is Node:
					inst.free()
				elif inst is Object and not (inst is RefCounted):
					inst.free()
				break
			var t: TestCase = inst
			root.add_child(t)
			_catcher.reset()
			# Un test puede acelerar el motor; se restaura siempre, termine como termine.
			var engine := [Engine.time_scale, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame]
			await t.call(method)
			Engine.time_scale = engine[0]
			Engine.physics_ticks_per_second = engine[1]
			Engine.max_physics_steps_per_frame = engine[2]
			var errors: Array[String] = t._errors.duplicate()
			# Se libera ANTES de informar: los errores al liberar sus nodos (p. ej. en
			# _exit_tree) son de este test y no deben perderse con el reset del siguiente.
			t.queue_free()
			await process_frame
			for msg in _catcher.messages:
				errors.append("error de ejecución: " + msg)
			if errors.is_empty():
				passed += 1
				print("  ok   %s :: %s" % [file, method])
			else:
				failed += 1
				print("  FAIL %s :: %s" % [file, method])
				for e in errors:
					print("         " + e)
		if found == 0:
			failed += 1
			print("  FAIL %s :: sin tests" % file)
	print("\n%d ok, %d fallaron" % [passed, failed])
	quit(1 if failed > 0 else 0)
