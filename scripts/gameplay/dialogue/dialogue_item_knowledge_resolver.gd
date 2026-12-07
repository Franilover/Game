extends RefCounted
class_name DialogueItemKnowledgeResolver

## Respuestas de regalos y consultas de objetos. No accede al inventario,
## a la relación ni a la UI: recibe los datos ya validados por el coordinador.

func crear_reaccion_regalo(nombre_item: String, datos_regalo: Dictionary, personaje_nombre: String = "") -> String:
	var reaccion := str(datos_regalo.get("reaccion", "neutral")).strip_edges().to_lower()
	var respuestas_por_personaje := {
		"elian": {
			"encanta": "¡Muchas gracias! {item} me viene perfecto. Me gusta poder guardar un detalle así para disfrutarlo con calma.",
			"gusta": "Gracias por {item}. Es un detalle sencillo, pero de esos que alegran el día.",
			"neutral": "Gracias por pensar en mí. No es algo que suela buscar, pero aprecio el gesto.",
			"no_gusta": "Gracias por el detalle. No es algo que necesite, aunque valoro que te hayas acordado de mí.",
			"detesta": "Prefiero ser sincero: {item} no es algo que me agrade. Aun así, gracias por la intención."
		},
		"bruna": {
			"encanta": "Esto sí que me sirve. Gracias por {item}; voy a encontrarle un buen uso.",
			"gusta": "Gracias por {item}. Es útil y eso ya es bastante más de lo que puedo decir de muchos regalos.",
			"neutral": "Gracias. No es algo que hubiera elegido, pero no voy a despreciar el gesto.",
			"no_gusta": "No es de mi gusto, pero entiendo la intención. Gracias.",
			"detesta": "No voy a fingir que me gusta {item}. Aun así, agradezco que hayas pensado en mí."
		},
		"darven": {
			"encanta": "Gracias. {item} me será de mucha utilidad; aprecio que hayas pensado en algo práctico.",
			"gusta": "Gracias por {item}. Seguro que puedo darle un buen uso.",
			"neutral": "Te agradezco el detalle. No es algo que necesite ahora mismo, pero lo tendré en cuenta.",
			"no_gusta": "Gracias por la intención. No es algo que vaya a utilizar mucho, pero aprecio el gesto.",
			"detesta": "No es un objeto que me agrade, pero no quiero que confundas eso con despreciar tu intención."
		},
		"saira": {
			"encanta": "¡Qué buen hallazgo! {item} tiene justo esa clase de encanto que me gusta encontrar en los caminos.",
			"gusta": "¡Gracias! Me gusta {item}; seguro que terminaré contándote de dónde viene o qué me recuerda.",
			"neutral": "Gracias por el detalle. No es algo que hubiera buscado, pero siempre es interesante recibir algo inesperado.",
			"no_gusta": "No termina de convencerme, pero no voy a rechazarlo sin más. Gracias por acordarte de mí.",
			"detesta": "No es precisamente lo que me gusta encontrar en mis viajes. Aun así, agradezco el gesto."
		},
		"narel": {
			"encanta": "Interesante elección. Gracias por {item}; me gustaría observarlo con más detenimiento.",
			"gusta": "Gracias por {item}. Puede que encuentre algún detalle que merezca la pena estudiar.",
			"neutral": "Gracias. No tengo una opinión formada sobre este objeto, pero aprecio que lo compartas conmigo.",
			"no_gusta": "No es un objeto que me interese especialmente, aunque agradezco la consideración.",
			"detesta": "Debo admitir que {item} no me agrada. Eso no quita que valore tu intención."
		}
	}
	var personaje := personaje_nombre.strip_edges().to_lower()
	var respuestas: Dictionary = respuestas_por_personaje.get(personaje, {})
	var respuesta := str(respuestas.get(reaccion, "")).replace("{item}", nombre_item)
	if not respuesta.is_empty():
		return respuesta
	if reaccion == "encanta":
		return "¡Muchas gracias! " + nombre_item + " es uno de mis objetos favoritos. Me alegra que pensaras en mí."
	if reaccion == "gusta":
		return "Gracias por " + nombre_item + ". Es un detalle que aprecio."
	if reaccion == "no_gusta":
		return "Gracias por el gesto, aunque " + nombre_item + " no es algo que suela apreciar."
	if reaccion == "detesta":
		return "No debiste traerme " + nombre_item + ". No es algo que me agrade."
	return "Gracias por el regalo. Recordaré que pensaste en mí."


func crear_respuesta_pregunta_item(objeto: Dictionary, personaje_id: String, nombre_personaje: String, respuesta_previa: String = "") -> String:
	var nombre_item := str(objeto.get("nombre", "ese objeto")).strip_edges()
	if not respuesta_previa.strip_edges().is_empty():
		return "Ya habíamos hablado de " + nombre_item + ". " + respuesta_previa.strip_edges()

	var claves := _obtener_claves_conocimiento_item(objeto)
	var es_arma := _contiene_clave_conocimiento(claves, ["arma", "armas", "combate", "espada", "arco", "hacha", "lanza", "herramienta", "herramientas", "armadura", "equipo"])
	var es_material := _contiene_clave_conocimiento(claves, ["material", "materiales", "mineral", "minerales", "metal", "metales", "recurso", "recursos", "planta", "plantas", "alimento", "bebida", "sustancia", "ingrediente", "componente"])
	var es_oris := _contiene_clave_conocimiento(claves, ["oris", "eterium", "ium", "fenomeno", "fenomenos", "poder", "poderes", "don", "emision", "recepcion"])
	var es_documento := _contiene_clave_conocimiento(claves, ["documento", "libro", "registro", "carta", "nota", "manuscrito", "archivo"])
	var es_artefacto := _contiene_clave_conocimiento(claves, ["artefacto", "reliquia", "antiguo", "ruina"])

	var nombre_npc := nombre_personaje.strip_edges().to_lower()
	if nombre_npc.is_empty():
		nombre_npc = personaje_id.strip_edges().to_lower()
	var respuesta := "No tengo experiencia suficiente con " + nombre_item + " para decirte algo fiable. Quizá otra persona pueda reconocerlo."

	match nombre_npc:
		"saira":
			if es_material or _contiene_clave_conocimiento(claves, ["comercio", "mercancia", "producto", "consumible", "alimentos_bebidas"]):
				respuesta = "He visto mercancías de este tipo en los puestos y durante los viajes de los comerciantes. Puedo orientarte sobre su procedencia y dónde suele encontrarse, aunque no sabría explicar todas sus propiedades."
			elif es_arma:
				respuesta = "He visto herramientas y armas parecidas entre las mercancías que llegan al reino. Para revisar cómo está fabricada, Bruna seguramente podrá ayudarte mejor."
			else:
				respuesta = "No lo reconozco a primera vista. Si averiguo algo entre los comerciantes que pasan por aquí, te lo comentaré."
		"nima":
			if es_oris:
				respuesta = "Hay algo en ese objeto que merece observarse desde el estudio de los fenómenos Oris. Por ahora sólo puedo plantear una hipótesis; habría que probar cómo responde antes de sacar conclusiones."
			elif es_arma:
				respuesta = "Puedo examinar su estructura y buscar indicios de alguna aplicación de Oris, aunque no asumiría que la tiene. Si encontramos una reacción, podríamos estudiarla en el laboratorio."
			else:
				respuesta = "No parece relacionado con lo que estoy estudiando ahora. Aun así, podríamos observarlo y comprobar si presenta algún comportamiento fuera de lo común."
		"narel":
			if es_documento or es_artefacto or es_oris:
				respuesta = "Podría compararlo con referencias y observaciones anteriores. No tengo una identificación segura todavía, pero hay detalles que convendría contrastar antes de atribuirle un origen."
			elif es_arma or es_material:
				respuesta = "Puedo ayudarte a ordenar lo que se sabe de sus materiales y procedencia. Para evaluar su fabricación o funcionamiento, convendría consultar también a alguien especializado."
		"bruna":
			if es_arma or es_material:
				respuesta = "Puedo revisar cómo está hecho, qué materiales utiliza y qué señales de desgaste tiene. Si quieres saber si puede repararse o modificarse, tendría que examinarlo con más detalle."
			else:
				respuesta = "No es un objeto que trabaje habitualmente. Si tiene piezas, materiales o mecanismos que pueda revisar, quizá pueda orientarte."
		"darven":
			if es_arma:
				respuesta = "He visto equipo de este tipo durante mis rondas. Puedo comentarte su uso práctico y qué conviene revisar para mantenerlo en buen estado, aunque no conozco necesariamente su origen."
			else:
				respuesta = "No reconozco ese objeto por mi trabajo. Si lo encontraste fuera del reino, recuerda dónde estaba; la procedencia puede ser importante."
		"ivo":
			if _contiene_clave_conocimiento(claves, ["alimento", "bebida", "alimentos_bebidas"]):
				respuesta = "He probado cosas parecidas. Puedo contarte cómo me sentaron, aunque no soy precisamente un experto en sus ingredientes."
		"mara":
			respuesta = "No conozco bien ese objeto. Si me cuentas dónde lo encontraste, quizá pueda ayudarte a pensar quién tendría experiencia con algo así."

	return respuesta


func _obtener_claves_conocimiento_item(objeto: Dictionary) -> Array[String]:
	var claves: Array[String] = []
	for campo in ["nombre", "categoria_clave", "categoria_nombre", "tipo", "subcategoria", "familia", "origen", "grupo", "clase", "tipo_objeto"]:
		var valor := str(objeto.get(campo, "")).strip_edges()
		if not valor.is_empty():
			claves.append(_normalizar_clave_conocimiento(valor))

	var categoria: Variant = objeto.get("categoria", {})
	if categoria is Dictionary:
		var datos_categoria := categoria as Dictionary
		for campo in ["clave", "nombre", "tipo"]:
			var valor := str(datos_categoria.get(campo, "")).strip_edges()
			if not valor.is_empty():
				claves.append(_normalizar_clave_conocimiento(valor))
	elif categoria is String and not str(categoria).strip_edges().is_empty():
		claves.append(_normalizar_clave_conocimiento(str(categoria)))

	var propiedades: Variant = objeto.get("propiedades_game", {})
	if propiedades is Dictionary:
		var datos_propiedades := propiedades as Dictionary
		for campo in ["tipo", "familia", "origen", "afinidad", "categoria", "efecto", "poder"]:
			var valor := str(datos_propiedades.get(campo, "")).strip_edges()
			if not valor.is_empty():
				claves.append(_normalizar_clave_conocimiento(valor))
		for campo in ["tags", "etiquetas"]:
			var etiquetas: Variant = datos_propiedades.get(campo, [])
			if etiquetas is Array:
				for etiqueta in etiquetas:
					claves.append(_normalizar_clave_conocimiento(str(etiqueta)))
	var tags: Variant = objeto.get("tags", objeto.get("etiquetas", []))
	if tags is Array:
		for tag in tags:
			claves.append(_normalizar_clave_conocimiento(str(tag)))
	return claves


func _normalizar_clave_conocimiento(valor: String) -> String:
	return valor.strip_edges().to_lower().replace("á", "a").replace("é", "e").replace("í", "i").replace("ó", "o").replace("ú", "u").replace("ñ", "n").replace(" ", "_").replace("-", "_")


func _contiene_clave_conocimiento(claves: Array[String], terminos: Array) -> bool:
	for clave in claves:
		for termino in terminos:
			if clave == termino or clave.contains(termino):
				return true
	return false