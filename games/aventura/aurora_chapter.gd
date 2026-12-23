## Capítulo 4, Montaña de la Aurora: textos y clases (ver AdventureChapters).
extends RefCounted

static func info() -> Dictionary:
	return {
		"name": "Montaña de la Aurora", "photo": "res://ui/art/aventura4.jpg", "crystal": Color("b99cff"),
		"sim": func() -> AdventureBase: return AuroraSim.new(),
		"world": func() -> AdventureWorld: return AuroraWorld.new(),
		"view": func() -> AdventureStage: return AuroraView.new(),
		"start": "¡A la montaña!", "won": "¡Volvió la aurora!",
		"boss_heal": "El coloso se volvió a cubrir de hielo",
		"story": [
			"El cuarto cristal duerme donde nunca sale el sol.",
			"Antes, la aurora abrigaba a la montaña y a su manada.",
			"Se apagó una noche, y algo enorme se quedó dormido bajo el hielo…",
		],
		"titles": ["Los braseros de la aldea", "Huellas en la nieve", "La cueva azul", "Las campanas del lago", "El trineo", "La manada", "¡A lomo de lobo!", "El coloso de escarcha", "¡Volvió la aurora!"],
		"help": [
			"Lleven fuego de la hoguera y soplen la brasa con B.   Juntos hace menos frío",
			"Sigan las huellas correctas y escarben con B",
			"B = empujar: el hielo resbala hasta chocar.   Hay que tapar los huecos que brillan",
			"Párense junto a la campana y tóquenla con B cuando llega la luz",
			"Empújenlo hasta la cima.   B = magia para la nieve y las bolas que ruedan",
			"Júntense en el mirador y aúllen con B",
			"Pasen por los aros y las rampas.   A = saltar   ·   B = magia",
			"Derritan su armadura con fuego.   Salten las ondas y salgan del soplo",
			"",
		],
		"dots": [true, true, true, true, false, false, false, true, false],
	}
