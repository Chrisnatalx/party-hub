## Base de todos los tests. Cada método que empieza con test_ es un caso.
## Es un Node para que los tests puedan usar el árbol (física, frames).
class_name TestCase
extends Node

var _errors: Array[String] = []

func assert_eq(actual, expected, msg := "") -> void:
	if typeof(actual) != typeof(expected) and not (_is_number(actual) and _is_number(expected)):
		_errors.append("%s esperado %s (%s), obtenido %s (%s)" % [msg, expected, type_string(typeof(expected)), actual, type_string(typeof(actual))])
	elif actual != expected:
		_errors.append("%s esperado %s, obtenido %s" % [msg, expected, actual])

func assert_true(cond: bool, msg := "") -> void:
	if not cond:
		_errors.append("%s se esperaba verdadero" % msg)

func assert_false(cond: bool, msg := "") -> void:
	if cond:
		_errors.append("%s se esperaba falso" % msg)

func _is_number(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
