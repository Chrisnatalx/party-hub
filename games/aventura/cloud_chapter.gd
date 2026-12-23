## Capítulo 6, el final: Ciudad de las Nubes.
class_name CloudChapter
extends RefCounted

## Se cargan recién al entrar: nombrar las clases acá sumaba 250 ms al arranque de cualquier capítulo.
const HERE := "res://games/aventura/"

static func info() -> Dictionary:
	return {
		"name": "Ciudad de las Nubes", "photo": "res://ui/art/aventura6.jpg", "crystal": Color("ffd98a"),
		"sim": func() -> AdventureBase: return load(HERE + "cloud_sim.gd").new(),
		"world": func() -> AdventureWorld: return load(HERE + "cloud_world.gd").new(),
		"view": func() -> AdventureStage: return load(HERE + "cloud_view.gd").new(),
		"start": "¡A la ciudad!", "won": "¡El mundo recuerda!",
		"boss_heal": "El Olvido borró un recuerdo",
		"story": [
			"El último cristal está arriba de todo, donde empieza la mañana.",
			"Ahí vive el Olvido: borra las cosas porque nadie se acuerda de él.",
			"No se le gana a los golpes. Hay que devolverle lo que perdió.",
		],
		"titles": ["Las banderas dormidas", "Puentes de luz", "La máquina de los astros", "Cinco recuerdos", "El camino que se borra", "Que bajen los dragones", "Hacia la mañana", "El Olvido", "¡El mundo recuerda!"],
		"help": [
			"Acá arriba se pesa menos: salten de isla en isla.   Mantener A = planear",
			"El puente existe mientras alguien pisa la losa.   B = magia para los borrones",
			"Cada palanca mueve los astros de su color.   Llévenlos a los aros de luz.   B = mover",
			"Un altar pide un recuerdo: busquen cuál es en las islas de alrededor.   Violeta: de a dos",
			"¡No se queden quietos!   B en los braseros frena la tinta",
			"Júntense en el centro de la plaza",
			"Pasen por los aros dorados.   A = pirueta   ·   B = luz",
			"Agarren los recuerdos y devuélvanselos con B.   Lo que se mancha, desaparece",
			"",
		],
		"dots": [true, true, true, true, false, false, false, true, false],
		"ending": ["Los seis cristales volvieron a brillar.", "Y esta vez, nadie se va a olvidar."],
		"tones": func() -> Array: return load(HERE + "cloud_world.gd").tones(),  # los seis cristales, estén o no todos los capítulos
	}
