## Materiales de efectos del Bosque que también usa la aventura (chispas y marcas).
class_name BosqueShader
extends RefCounted

static func make(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(BosqueModels.DIR + file + ".gdshader")
	return m
