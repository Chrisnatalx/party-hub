## Capítulo 5 de la aventura: Bosque Gigante. Textos y clases que lo hacen funcionar.
extends RefCounted

static func info() -> Dictionary:
	return {
		"name": "Bosque Gigante", "photo": "res://ui/art/aventura5.jpg", "crystal": Color("8affa0"),
		"sim": func() -> AdventureBase: return GroveSim.new(),
		"world": func() -> AdventureWorld: return GroveWorld.new(),
		"view": func() -> AdventureStage: return GroveView.new(),
		"start": "¡A lo chiquito!", "won": "¡Despertó el bosque!",
		"boss_heal": "Un nudo se volvió a atar",
		"story": [
			"Para encontrar el quinto cristal hubo que achicarse.",
			"Acá abajo el pasto es un bosque y una gota, una casa.",
			"En el fondo duerme una reina, atada con su propia tela…",
		],
		"titles": ["La mudanza de las hormigas", "Hojas que rebotan", "La ruta del rocío", "Alas en espejo", "La hoja en el charco", "Las libélulas tímidas", "¡A ras del pasto!", "La reina tejedora", "¡Despertó el bosque!"],
		"help": [
			"Despierten a las hormigas con magia y lleven las cargas al hormiguero, tirando para el mismo lado",
			"Salten sobre hongos y hojas hasta las campanillas.   A justo al caer = más alto   ·   A en el aire = planear",
			"Empujen las gotas hasta los brotes.   Dos gotas juntas hacen una grande: es la que piden los violetas",
			"Las dos alas son iguales, como en un espejo.   B = cambiar el color de una mancha",
			"La hoja va para donde se paran.   Prendan los nenúfares y no se amontonen en un borde",
			"Júntense y quédense quietos para que se acerquen",
			"Pasen por los aros de rocío.   A = pirueta   ·   B = chispa: rompe las telas",
			"Reboten en su tela, cada vez más alto, y corten los nudos con B",
			"",
		],
		"dots": [true, true, true, true, true, false, false, true, false],
	}
