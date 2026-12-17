extends RefCounted
class_name DialogueSocialMemoryBuilder

## Construye líneas narrativas a partir de recuerdos sociales persistidos.
## No accede al NPC ni al estado global; recibe identidad y resolución contextual.
static func crear(recuerdo: Dictionary, nombre_personaje: String, resolver_descripcion_actividad: Callable) -> Dictionary:
	if recuerdo.is_empty() or nombre_personaje.strip_edges().is_empty():
		return {}
	var nombre := nombre_personaje.strip_edges()
	var clave_nombre := nombre.to_lower()
	var tipo := str(recuerdo.get("tipo", "")).strip_edges()
	var texto := ""
	if tipo == "regalo":
		var item_nombre := str(recuerdo.get("item_nombre", "")).strip_edges()
		if item_nombre.is_empty():
			return {}
		var reaccion := str(recuerdo.get("reaccion", "neutral")).strip_edges().to_lower()
		match clave_nombre:
			"elian":
				texto = "Por cierto, todavía tengo presente el %s que me regalaste. Me ha alegrado tener ese detalle cerca." % item_nombre if reaccion in ["encanta", "gusta"] else "He estado pensando en el %s que me diste. Gracias por acordarte de mí." % item_nombre
			"bruna":
				texto = "Le encontré utilidad al %s que me trajiste. No suelo decirlo, pero fue un buen regalo." % item_nombre if reaccion in ["encanta", "gusta"] else "Sobre el %s que me diste: gracias por el gesto. Lo tengo presente." % item_nombre
			"darven":
				texto = "El %s que me entregaste me ha resultado útil. Aprecio que hayas pensado en ello." % item_nombre if reaccion in ["encanta", "gusta"] else "Quería agradecerte de nuevo el %s. Fue un gesto considerado." % item_nombre
			"saira":
				texto = "Me acordé del %s que me regalaste. Me hizo ilusión; fue un detalle bonito." % item_nombre if reaccion in ["encanta", "gusta"] else "Me acuerdo del %s que me diste. Gracias por el detalle." % item_nombre
			"narel":
				texto = "He conservado el %s que me diste. Es interesante cómo un objeto puede adquirir significado por su contexto." % item_nombre if reaccion in ["encanta", "gusta"] else "Recuerdo el %s que me entregaste. Gracias por el detalle." % item_nombre
			"ivo":
				texto = "Sigo usando el %s que me regalaste. Gracias, me gustó que te acordaras de mí." % item_nombre
			"nima":
				texto = "Todavía tengo el %s que me regalaste. Me hizo ilusión que pensaras en mí." % item_nombre
			"mara":
				texto = "Quería agradecerte otra vez el %s. Fue un detalle considerado." % item_nombre
			_:
				texto = "Quería agradecerte otra vez el %s." % item_nombre
	elif tipo == "tema_conversacion":
		var titulo_tema := str(recuerdo.get("titulo", "aquella conversación")).strip_edges()
		var frase_jugador := str(recuerdo.get("frase_jugador", "")).strip_edges()
		if frase_jugador.is_empty():
			return {}
		match clave_nombre:
			"elian":
				texto = "Oye, me acordé de lo que hablamos sobre %s. ¿Has pensado algo más desde entonces?" % titulo_tema
			"bruna":
				texto = "Volví a pensar en lo que hablamos de %s. ¿Llegaste a alguna conclusión?" % titulo_tema
			"darven":
				texto = "Quería retomar nuestra charla sobre %s. ¿Has observado algo nuevo?" % titulo_tema
			"saira":
				texto = "Me acordé de nuestra conversación sobre %s. ¿Supiste algo más?" % titulo_tema
			"narel":
				texto = "He seguido dándole vueltas a lo que hablamos sobre %s. ¿Encontraste algo que cambie tu idea?" % titulo_tema
			"ivo":
				texto = "Oye, la otra vez hablamos de %s. ¿Cómo te fue con eso al final?" % titulo_tema
			"nima":
				texto = "Me quedé pensando en lo que comentaste sobre %s. ¿Averiguaste algo más?" % titulo_tema
			"mara":
				texto = "Me acordé de nuestra charla sobre %s. Si todavía quieres hablar de eso, te escucho." % titulo_tema
			_:
				texto = "Me acordé de lo que hablamos sobre %s. ¿Ha cambiado algo desde entonces?" % titulo_tema
	elif tipo == "evento_social":
		var evento := str(recuerdo.get("evento", "")).strip_edges().to_lower()
		var contexto_variant: Variant = recuerdo.get("contexto", {})
		var contexto: Dictionary = contexto_variant if contexto_variant is Dictionary else {}
		var detalle := str(contexto.get("asunto", contexto.get("descripcion", ""))).strip_edges()
		var frase_jugador := str(contexto.get("respuesta_jugador", "")).strip_edges()
		var frase := ""
		match evento:
			"invasion_refugio":
				frase = "Todavía recuerdo la incursión y el momento en que tuvimos que buscar refugio."
			"mision_aceptada":
				frase = "Aún tengo presente que aceptaste ayudarme con ese encargo. Confío en que podamos llevarlo a buen término."
			"mision_rechazada":
				frase = "Recuerdo que decidiste no aceptar mi encargo. No voy a insistirte, pero quería saber si cambiaste de opinión."
			"mision_completada":
				frase = "Terminaste el encargo que te confié. Te agradezco que te ocuparas de ello."
			"mision_avance_importante":
				frase = "Me alegra ver que el trabajo sigue adelante."
			"mision_objetivo_completado":
				frase = "Eso deja una parte importante del encargo resuelta. Gracias por ocuparte de ello."
			"promesa_cumplida":
				frase = "Cumpliste lo que me prometiste. No lo he olvidado."
			"promesa_rota":
				frase = "Sigo recordando que no cumpliste lo que me prometiste. Me cuesta dejarlo atrás."
			"mentir":
				frase = "Todavía tengo presente aquella mentira. Necesitaré tiempo para recuperar la confianza."
			"decir_verdad":
				frase = "He pensado en lo que me dijiste. Aprecio que hayas sido sincero conmigo."
			"traicionar":
				frase = "Lo que ocurrió entre nosotros fue importante. No puedo fingir que la confianza sigue igual."
			"faltar_respeto":
				frase = "No he olvidado cómo me hablaste aquella vez. Espero que podamos tratarnos con más consideración."
			"ayudar":
				frase = "Recuerdo que estuviste ahí para ayudarme. No doy ese gesto por sentado."
			"apoyar":
				frase = "Me acuerdo de que me apoyaste cuando lo necesitaba. Significó bastante."
			"compartir_conocimiento":
				frase = "He seguido pensando en lo que compartiste conmigo. Me resultó útil escucharte."
			"demostrar_habilidad":
				frase = "Recuerdo lo que me demostraste. Has dejado una buena impresión."
			_:
				return {}
		if evento == "compartir_conocimiento" and bool(contexto.get("informe_expedicion", false)):
			var resumen_informe := str(contexto.get("asunto", "")).strip_edges()
			frase = "Me acuerdo del informe que me compartiste. " + resumen_informe + " Gracias por contármelo."
			detalle = ""
		if not detalle.is_empty():
			frase = detalle + ": " + frase
		if not frase_jugador.is_empty() and evento in ["mentir", "decir_verdad", "compartir_conocimiento"]:
			frase += " También recuerdo lo que me dijiste."
		match clave_nombre:
			"elian":
				texto = "Quería hablarte de algo que todavía recuerdo. " + frase
			"bruna":
				texto = frase + " Prefiero ser clara contigo."
			"darven":
				texto = "Hay algo que considero importante dejar claro. " + frase
			"saira":
				texto = "Oye, hay algo de lo que pasó que todavía me ronda. " + frase
			"narel":
				texto = "He estado pensando en lo ocurrido. " + frase
			"ivo":
				texto = "Oye, quería decirte algo sobre lo que pasó. " + frase
			"nima":
				texto = "Hay algo de lo que pasó que sigo teniendo presente. " + frase
			"mara":
				texto = "Quería decirte que recuerdo lo que pasó entre nosotros. " + frase
			_:
				texto = frase
	else:
		return {}
	if texto.is_empty():
		return {}
	if tipo == "tema_conversacion":
		var continuidad_variant: Variant = recuerdo.get("contexto_conversacion", {})
		if continuidad_variant is Dictionary:
			var rutina_variant: Variant = (continuidad_variant as Dictionary).get("rutina", {})
			if rutina_variant is Dictionary:
				var rutina_recuerdo := rutina_variant as Dictionary
				var descripcion: String = str(resolver_descripcion_actividad.call(
					str(rutina_recuerdo.get("actividad", "")),
					str(rutina_recuerdo.get("ubicacion", "")),
					str(rutina_recuerdo.get("puesto", ""))
				))
				if not descripcion.is_empty():
					var detalle_contextual: String = "La última vez estaba " + descripcion
					var destino_recuerdo := str(rutina_recuerdo.get("destino", "")).strip_edges()
					if not destino_recuerdo.is_empty():
						detalle_contextual += " en " + destino_recuerdo
					texto = detalle_contextual + ". " + texto
	return {
		"clave": "recuerdo_social",
		"lineas": [{"hablante": nombre, "texto": texto}]
	}

