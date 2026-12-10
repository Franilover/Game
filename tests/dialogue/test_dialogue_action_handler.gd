extends Node

const HandlerScript = preload("res://scripts/gameplay/dialogue/dialogue_action_handler.gd")


class FakeSource:
	extends RefCounted
	var followed_player: Object = null

	func get_personaje_game_id() -> String:
		return "npc_bruna"

	func get_nombre() -> String:
		return "Bruna"

	func iniciar_seguimiento_jugador(jugador: Object) -> bool:
		followed_player = jugador
		return true


class FakeRelationships:
	extends RefCounted
	var evento: String = ""
	var personaje: String = ""
	var contexto: Dictionary = {}

	func registrar_evento_social(
		personaje_id: String, nombre_evento: String, evento_id: String, datos: Dictionary
	) -> Dictionary:
		personaje = personaje_id
		evento = nombre_evento
		contexto = datos.duplicate(true)
		return {"registrado": true}


class FakeMissions:
	extends RefCounted
	var aceptada: String = ""
	var rechazada: String = ""

	func aceptar_mision(clave: String, personaje_id: String) -> bool:
		aceptada = clave
		return clave == "entregar_herramientas" and personaje_id == "npc_bruna"

	func rechazar_mision(clave: String, personaje_id: String) -> bool:
		rechazada = clave
		return clave == "entregar_herramientas" and personaje_id == "npc_bruna"

	func buscar_mision_por_clave(clave: String) -> Dictionary:
		return {"nombre": "Herramientas para Bruna"}


func _ready() -> void:
	var errores: Array[String] = []
	var handler := HandlerScript.new()
	var responsable_guardia := HandlerScript.obtener_institucion_responsable("eab4b01e-a4e6-41eb-961f-7e55f57f040c")
	var responsable_comercio := HandlerScript.obtener_institucion_responsable("dac6a98b-abee-4397-9ce6-9753c60edf3e")
	var responsable_expediciones := HandlerScript.obtener_institucion_responsable("7eb50782-9b20-486e-b3b7-2e093abcf7b0")
	var responsable_herbolario := HandlerScript.obtener_institucion_responsable("d3e1db53-4ad5-484d-b4c9-cf64a5210393")
	var responsable_investigacion := HandlerScript.obtener_institucion_responsable("decb6ebd-e7d3-45f7-b7ae-5a1f4421cacd")
	var responsable_archivo := HandlerScript.obtener_institucion_responsable("734f80a6-fde9-4641-8b84-e16fdb81f3a7")
	var responsable_artesania := HandlerScript.obtener_institucion_responsable("c84d2653-4244-40f5-a094-d19d14c308a0")
	var responsable_cuidado := HandlerScript.obtener_institucion_responsable("010f41fd-6c8f-4a1c-bf62-83a8c7939c25")
	var responsable_desconocido := HandlerScript.obtener_institucion_responsable("npc_sin_responsabilidad")
	if responsable_guardia != "6a77034f-3fbc-40fe-9269-3e3ee01a737c":
		errores.append("Darven debe revisar las postulaciones de la Guardia.")
	if responsable_comercio != "a1e9965a-8b05-4991-8b9a-76f5303d1fbd":
		errores.append("Saira debe revisar las postulaciones de Comercio.")
	if responsable_expediciones != "d33dd0ca-350b-411e-90fe-2714287debbb":
		errores.append("Liam debe revisar las postulaciones del Centro de Expediciones.")
	if responsable_herbolario != "c48f7ebb-240f-4132-b727-adbc4b965e4c":
		errores.append("Abel debe revisar las postulaciones del Herbolario.")
	if responsable_investigacion != "0d3654c2-ba67-49a6-b3d4-828901c9ac27":
		errores.append("Nima debe revisar las postulaciones de la Casa de Estudio.")
	if responsable_archivo != "f3e72818-08ae-469e-9074-bfe4e70c1b39":
		errores.append("Narel debe revisar las postulaciones del Archivo Real.")
	if responsable_artesania != "caccd62e-15cc-42c8-95cf-684005355e01":
		errores.append("Bruna debe revisar las postulaciones del Taller de Oficios.")
	if responsable_cuidado != "61cb3dad-d7eb-407f-9c74-b2f1d12f5318":
		errores.append("Mara debe revisar las postulaciones de la Casa de Cuidado.")
	if not responsable_desconocido.is_empty():
		errores.append("Un personaje sin institución responsable no debe poder resolver postulaciones.")
	var fuente := FakeSource.new()
	var relaciones := FakeRelationships.new()
	var misiones := FakeMissions.new()
	var jugador := Node.new()

	var social := handler.ejecutar(
		{
			"tipo": "evento_social",
			"evento": "apoyar",
			"evento_id": "bruna_forja",
			"contexto": {"lugar": "forja"}
		},
		fuente,
		jugador,
		relaciones,
		misiones,
		Callable(self, "_mensaje_social")
	)
	if not bool(social.get("exito", false)) or not bool(social.get("cerrar", false)):
		errores.append("El evento social válido debe registrarse y cerrar el diálogo.")
	if relaciones.personaje != "npc_bruna" or relaciones.evento != "apoyar":
		errores.append("El evento social debe recibir el personaje y evento correctos.")
	if str(social.get("notificacion", "")) != "Bruna: reacción de prueba.":
		errores.append("La notificación social debe delegarse al callback.")

	var mision := handler.ejecutar(
		{"tipo": "aceptar_mision", "mision_clave": "entregar_herramientas"},
		fuente,
		jugador,
		relaciones,
		misiones
	)
	if (
		not bool(mision.get("exito", false))
		or str(mision.get("notificacion", "")) != "Misión aceptada: Herramientas para Bruna"
	):
		errores.append("La aceptación debe devolver el nombre de la misión para notificar.")

	var rechazo := handler.ejecutar(
		{"tipo": "rechazar_mision", "mision_clave": "entregar_herramientas"},
		fuente,
		jugador,
		relaciones,
		misiones
	)
	if (
		not bool(rechazo.get("exito", false))
		or misiones.rechazada != "entregar_herramientas"
		or str(rechazo.get("notificacion", "")) != "Has rechazado el encargo: Herramientas para Bruna"
	):
		errores.append("El rechazo explícito debe registrarse y notificar el encargo correcto.")

	var seguimiento := handler.ejecutar(
		{"tipo": "seguir_jugador"},
		fuente,
		jugador,
		relaciones,
		misiones
	)
	if not bool(seguimiento.get("exito", false)) or fuente.followed_player != jugador:
		errores.append("El seguimiento debe recibir al jugador actual.")

	var desconocida := handler.ejecutar(
		{"tipo": "accion_desconocida"},
		fuente,
		jugador,
		relaciones,
		misiones
	)
	if bool(desconocida.get("exito", true)) or not bool(desconocida.get("cerrar", false)):
		errores.append("Una acción desconocida debe fallar de forma segura y permitir cerrar.")

	jugador.free()
	if not errores.is_empty():
		for error in errores:
			push_error("DialogueActionHandler: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueActionHandler: PASS")
	get_tree().quit(0)


func _mensaje_social(evento: String, nombre: String) -> String:
	return nombre + ": reacción de prueba."
