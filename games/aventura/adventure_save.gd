## Guardado de la aventura: en qué misión van y qué estrellas juntaron. Es del grupo, no de
## cada persona: otro día puede seguir otra gente. Un archivo roto cuenta como "sin guardar".
class_name AdventureSave
extends RefCounted

var path := "user://aventura.json"

func store(step: int, stars: Array) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar la aventura en %s" % path)
		return
	f.store_string(JSON.stringify({"version": 1, "chapter": 1, "step": step, "stars": stars}))

## {step, stars} o {} si no hay nada para continuar.
func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not (j.data is Dictionary):
		return {}
	var d: Dictionary = j.data
	var step: Variant = d.get("step")
	if not (step is float) or step < 1 or step >= AdventureSim.Step.DONE:
		return {}
	var stars := []
	for q in d.get("stars", []) if d.get("stars") is Array else []:
		if q is float:
			stars.append(int(q))
	return {"step": int(step), "stars": stars}

func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
