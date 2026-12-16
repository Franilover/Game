extends Node

const SessionScript = preload("res://scripts/gameplay/dialogue/dialogue_session.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var session := SessionScript.new() as DialogueSession
	var npc := Node.new()
	var contexto := {"actividad": "trabajar", "datos": {"lugar": "forja"}}
	var dialogo := {"clave": "rutina", "lineas": [{"texto": "Estoy trabajando."}, {"texto": "¿Qué necesitas?"}]}

	if session.esta_abierta():
		errores.append("Una sesión nueva debe comenzar cerrada.")
	if not session.iniciar(npc, "npc_bruna", contexto, dialogo, 2):
		errores.append("La sesión debe aceptar una apertura válida.")
	contexto["datos"]["lugar"] = "plaza"
	dialogo["lineas"][0]["texto"] = "Texto modificado fuera de la sesión."
	if not session.esta_activa() or session.personaje_id != "npc_bruna":
		errores.append("La apertura debe establecer identidad y estado activo.")
	if session.obtener_fuente() != npc:
		errores.append("La sesión debe conservar una referencia débil al NPC.")
	if not session.contexto.has("actividad") or not session.datos_dialogo.has("clave"):
		errores.append("La sesión debe conservar la instantánea del contexto y del diálogo.")
	if str(session.contexto.get("datos", {}).get("lugar", "")) != "forja":
		errores.append("El contexto debe estar aislado de cambios externos.")
	if str(session.datos_dialogo.get("lineas", [])[0].get("texto", "")) != "Estoy trabajando.":
		errores.append("El contenido debe estar aislado de cambios externos.")
	if session.iniciar(npc, "npc_otro", {}, dialogo, 1):
		errores.append("No se debe permitir una segunda apertura sobre una sesión activa.")
	if not session.actualizar_progreso(1):
		errores.append("La sesión activa debe permitir avanzar de línea.")
	if not session.establecer_etapa(SessionScript.Etapa.ACCION_PENDIENTE):
		errores.append("La sesión activa debe registrar una acción pendiente.")
	if session.etapa != SessionScript.Etapa.ACCION_PENDIENTE:
		errores.append("La etapa de acción pendiente debe conservarse en la sesión.")
	if not session.registrar_intercambio("hablar", "bruna_trabajo", "¿Cómo va el trabajo?", "Bien, estoy terminando una herramienta."):
		errores.append("La sesión debe registrar un intercambio válido.")
	if session.historial_interacciones.size() != 1 or session.etapa != SessionScript.Etapa.REACCION_NPC:
		errores.append("El intercambio debe quedar en el historial y cambiar la etapa.")
	var resumen_inicial := session.obtener_resumen_interacciones(1)
	var interacciones_iniciales: Array = resumen_inicial.get("interacciones", [])
	if int(resumen_inicial.get("cantidad_total", 0)) != 1 or interacciones_iniciales.size() != 1:
		errores.append("El resumen debe indicar el total y devolver las interacciones recientes.")
	if not session.registrar_intercambio("preguntar", "forja", "¿Terminaste?", "Casi, solo falta pulirla."):
		errores.append("La sesión debe conservar varios turnos en una misma conversación.")
	var resumen_limitado := session.obtener_resumen_interacciones(1)
	var recientes_limitadas: Array = resumen_limitado.get("interacciones", [])
	if int(resumen_limitado.get("cantidad_total", 0)) != 2 or recientes_limitadas.size() != 1:
		errores.append("El resumen debe limitar el historial sin perder el total de turnos.")
	elif int(recientes_limitadas[0].get("turno", 0)) != 2:
		errores.append("El resumen limitado debe devolver el turno más reciente.")
	var texto_extenso := "A".repeat(320)
	if not session.registrar_intercambio("hablar", "texto_extenso", texto_extenso, texto_extenso):
		errores.append("La sesión debe aceptar un intercambio largo para resumirlo de forma segura.")
	var resumen_extenso := session.obtener_resumen_interacciones(1)
	var intercambios_extensos: Array = resumen_extenso.get("interacciones", [])
	if intercambios_extensos.size() == 1:
		for campo in ["jugador", "npc"]:
			var texto_resumido := str(intercambios_extensos[0].get(campo, ""))
			if texto_resumido.length() != 280 or not texto_resumido.ends_with("..."):
				errores.append("El resumen persistente debe limitar cada texto a 280 caracteres.")
	if session.registrar_intercambio("hablar", "vacío", "", "Respuesta"):
		errores.append("No debe registrar intercambios incompletos.")
	if session.indice_linea != 1:
		errores.append("El índice de línea debe reflejar el progreso.")
	if not session.actualizar_lineas([{"texto": "Respuesta"}]):
		errores.append("La sesión debe actualizar el diálogo que está mostrando.")
	if session.indice_linea != 0:
		errores.append("Al reemplazar el bloque de líneas, el índice debe quedar dentro del nuevo bloque.")
	if not session.pausar() or not session.esta_pausada():
		errores.append("La sesión debe poder pausarse.")
	if session.actualizar_progreso(0):
		errores.append("Una sesión pausada no debe avanzar.")
	if not session.reanudar() or not session.esta_activa():
		errores.append("La sesión debe poder reanudarse.")
	if not session.finalizar() or session.esta_abierta():
		errores.append("La finalización debe cerrar y limpiar la sesión.")
	if session.finalizar():
		errores.append("Cerrar dos veces no debe volver a finalizar una sesión cerrada.")
	if not session.iniciar(npc, "npc_bruna", {}, dialogo, 2):
		errores.append("Una sesión cerrada debe poder reutilizarse en otra conversación.")
	if not session.finalizar():
		errores.append("La sesión reutilizada debe poder finalizarse.")

	npc.free()
	if not errores.is_empty():
		for error in errores:
			push_error("DialogueSession: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueSession: PASS")
	get_tree().quit(0)
