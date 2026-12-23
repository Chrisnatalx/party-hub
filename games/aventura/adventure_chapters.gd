## Los capítulos de la aventura: textos de cada misión y qué clases los hacen funcionar.
## Agregar un capítulo es agregar un renglón acá, con sus reglas, su paisaje y su vista.
class_name AdventureChapters
extends RefCounted

## total de cristales que hay que recuperar en toda la aventura
const CRYSTALS := 6

## Capítulos en archivo propio: cada uno tiene `static func info() -> Dictionary`, como los de abajo.
const OWN := ["res://games/aventura/aurora_chapter.gd", "res://games/aventura/grove_chapter.gd", "res://games/aventura/cloud_chapter.gd"]

static var _list: Array = []

static func all() -> Array:
	if _list.is_empty():
		_list = [_valley(), _reef(), _dunes()]
		for path in OWN:
			if ResourceLoader.exists(path):
				_list.append(load(path).info())
	return _list

static func _valley() -> Dictionary:
	return {
		"name": "El Valle Dormido", "photo": "res://ui/art/aventura.jpg", "crystal": Color("7dffd8"),
		"sim": func() -> AdventureBase: return AdventureSim.new(),
		"world": func() -> AdventureWorld: return AdventureWorld.new(),
		"view": func() -> AdventureStage: return AdventureView.new(),
		"start": "¡A devolver la magia!", "won": "¡Volvió la magia al valle!",
		"boss_heal": "El guardián recompuso su cristal",
		"story": [
			"Hace mucho, seis cristales llenaban el mundo de magia.",
			"Una noche se apagaron, y todo quedó dormido y gris.",
			"Pero alguien todavía recuerda los colores…",
		],
		"titles": ["Despertar el prado", "Los faroles del bosque", "La canción del árbol", "Perlas de luna", "La gran tortuga", "El nido de los dragones", "¡A volar!", "El guardián de piedra", "¡Volvió la magia!"],
		"help": [
			"Junten las luciérnagas: cada una devuelve un poco de color",
			"Tomen fuego de la fogata y préndanlos.   B = magia para las sombras   ·   Violetas: de a dos",
			"Miren qué flores suenan y salten sobre ellas en el mismo orden",
			"Naden en la laguna y búsquenlas en el fondo.   B = bucear   ·   A = subir",
			"Suban todos al caparazón: los lleva a la otra orilla",
			"Cada dragón pide su fruta con un acertijo.   Los hongos rojos hacen saltar altísimo",
			"Pasen por los aros dorados.   A = pirueta   ·   B = fuego",
			"Cuando clave el puño, ¡magia al cristal!   Salten las ondas",
			"",
		],
		"dots": [true, true, true, true, false, true, false, true, false],  # misiones con puntitos de avance
	}

static func _reef() -> Dictionary:
	return {
		"name": "Arrecife de Luna", "photo": "res://ui/art/aventura2.jpg", "crystal": Color("6fb8ff"),
		"sim": func() -> AdventureBase: return ReefSim.new(),
		"world": func() -> AdventureWorld: return ReefWorld.new(),
		"view": func() -> AdventureStage: return ReefView.new(),
		"start": "¡Al agua!", "won": "¡Volvió la luz al mar!",
		"boss_heal": "El pulpo recuperó fuerzas",
		"story": [
			"El segundo cristal duerme en el fondo del mar.",
			"Una burbuja de luna les deja respirar bajo el agua.",
			"Allá abajo, alguien se quedó cuidando la oscuridad…",
		],
		"titles": ["Despertar el arrecife", "Pececitos perdidos", "Las ruedas de la ciudad", "Almejas dormilonas", "La medusa farol", "La manta gigante", "¡A toda corriente!", "El pulpo de coral", "¡Volvió la luz al mar!"],
		"help": [
			"Toquen los corales dormidos.   Mantener A = subir   ·   soltarla = bajar",
			"Llévenlos a la gran anémona, hasta 3 por persona.   B = magia para las anguilas",
			"Naden alrededor de cada rueda, para donde apuntan las flechas",
			"Resuelvan el acertijo y ábranlas con magia (B).   Las gigantes, de a dos",
			"Crucen la fosa junto a la medusa: afuera de su luz, algo los mira",
			"Acérquense todos: los lleva por el gran cañón",
			"Pasen por los aros de perlas.   A = pirueta   ·   B = burbujas",
			"Revienten los brotes y después, ¡magia al corazón!   Esquiven por arriba o por abajo",
			"",
		],
		"dots": [true, true, true, true, false, false, false, true, false],
	}

static func _dunes() -> Dictionary:
	return {
		"name": "Dunas de Cristal", "photo": "res://ui/art/aventura3.jpg", "crystal": Color("ffc45a"),
		"sim": func() -> AdventureBase: return DunesSim.new(),
		"world": func() -> AdventureWorld: return DunesWorld.new(),
		"view": func() -> AdventureStage: return DunesView.new(),
		"start": "¡A las dunas!", "won": "¡Volvió el sol al desierto!",
		"boss_heal": "El escorpión se está recuperando",
		"story": [
			"El tercer cristal duerme bajo un desierto de vidrio.",
			"Acá el sol quedó detenido justo antes de irse.",
			"Un templo de espejos guarda la última luz del día…",
		],
		"titles": ["El reloj de sol", "Barriletes al viento", "El templo de los espejos", "Las losas del sol", "La gran tormenta", "Las tablas", "¡La gran bajada!", "El escorpión de vidrio", "¡Volvió el sol al desierto!"],
		"help": [
			"Desentierren las piezas donde brilla la arena y llévenlas al reloj.   Cuidado: algunas pican",
			"Párense sobre los chorros de arena.   En el aire, mantener A = planear",
			"Giren los espejos para llevar la luz hasta la flor de cristal.   Los violetas, de a dos",
			"Tienen que quedar todas prendidas a la vez",
			"Avancen cuando afloja el viento y cúbranse detrás de los obeliscos",
			"Acérquense todos a las tablas",
			"Pasen por los aros y las rampas.   A = saltar   ·   B = magia",
			"Escóndanse detrás de un espejo: su propio rayo le rompe el vidrio",
			"",
		],
		"dots": [true, true, true, true, false, false, false, true, false],
	}
