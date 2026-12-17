extends Node
class_name NPCMindService

## Núcleo de estado interno y aprendizaje incremental de los habitantes.
## No genera texto ni controla directamente navegación o animaciones.
## La identidad inicial llega como datos; los valores ausentes son neutrales.

signal estado_mental_cambiado(personaje_id: String, estado: Dictionary)
signal aprendizaje_actualizado(personaje_id: String, actividad: String, preferencia: float)
signal decision_evaluada(personaje_id: String, actividad: String, puntuacion: float)

const VERSION_ESTADO: int = 1
const CLAVE_GUARDADO: String = "npc_mentes"
const MAX_OBJETIVOS: int = 5
const MAX_HISTORIAL_ACTIVIDADES: int = 4
const MAX_HORAS_POR_ACTUALIZACION: float = 48.0
const NECESIDADES_INICIALES := {
	"descanso": 20.0,
	"socializacion": 25.0,
	"diversion": 20.0,
	"seguridad": 10.0,
	"curiosidad": 20.0,
	"autonomia": 15.0
}
const TASAS_NECESIDAD_POR_HORA := {
	"descanso": 1.15,
	"socializacion": 0.65,
	"diversion": 0.45,
	"seguridad": 0.12,
	"curiosidad": 0.35,
	"autonomia": 0.25
}
const RASGOS_NEUTRALES := {
	"sociabilidad": 0.5,
	"curiosidad": 0.5,
	"prudencia": 0.5,
	"independencia": 0.5,
	"disciplina": 0.5,
	"generosidad": 0.5,
	"agresividad": 0.5
}

var _game_state: Node = null
var _mentes: Dictionary = {}
var _guardado_mentes_pendiente: bool = false


func _ready() -> void:
	var estado := get_node_or_null("/root/GameState")
	if estado != null:
		configurar(estado)


func configurar(game_state: Node) -> void:
	_game_state = game_state
	_mentes = _leer_mentes_guardadas()


func esta_configurado() -> bool:
	return _game_state != null and is_instance_valid(_game_state)


func registrar_personaje(personaje_id: String, perfil_inicial: Dictionary = {}) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty():
		return {}
	if not _mentes.has(id):
		_mentes[id] = _crear_estado_inicial(perfil_inicial)
		_guardar_mentes()
	else:
		# Un perfil recibido posteriormente puede completar rasgos aún neutros,
		# pero nunca sobrescribe necesidades, aprendizaje ni objetivos guardados.
		_aplicar_perfil_autoritativo(id, perfil_inicial)
	return obtener_estado(id)


func existe_personaje(personaje_id: String) -> bool:
	return _mentes.has(personaje_id.strip_edges().to_lower())


func obtener_estado(personaje_id: String) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty():
		return {}
	if not _mentes.has(id):
		return registrar_personaje(id)
	var estado_variant: Variant = _mentes.get(id, {})
	if not estado_variant is Dictionary:
		return registrar_personaje(id)
	return (estado_variant as Dictionary).duplicate(true)


func obtener_necesidades(personaje_id: String) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty():
		return {}
	if not _mentes.has(id) or not _mentes.get(id) is Dictionary:
		registrar_personaje(id)
	var estado: Dictionary = _mentes.get(id, {})
	var necesidades_variant: Variant = estado.get("necesidades", {})
	if necesidades_variant is Dictionary:
		return (necesidades_variant as Dictionary).duplicate(true)
	return {}


## Persiste la última decisión autónoma del intervalo actual junto con sus anclajes.
## Evita que cargar una partida vuelva a elegir y contabilizar otra actividad.
func guardar_decision_rutina(personaje_id: String, clave_decision: String, decision: Dictionary) -> bool:
	var id := personaje_id.strip_edges().to_lower()
	var clave := clave_decision.strip_edges()
	if id.is_empty() or clave.is_empty() or decision.is_empty():
		return false
	var estado := _obtener_estado_mutable(id)
	var guardada := {"clave": clave, "estado": decision.duplicate(true)}
	if estado.get("rutina_autonoma", {}) == guardada:
		return true
	estado["rutina_autonoma"] = guardada
	_mentes[id] = estado
	_guardar_mentes()
	return true


## Sólo devuelve una decisión si pertenece exactamente al intervalo solicitado.
func obtener_decision_rutina(personaje_id: String, clave_decision: String) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	var clave := clave_decision.strip_edges()
	if id.is_empty() or clave.is_empty():
		return {}
	var estado := obtener_estado(id)
	var guardada_variant: Variant = estado.get("rutina_autonoma", {})
	if not guardada_variant is Dictionary:
		return {}
	var guardada := guardada_variant as Dictionary
	if str(guardada.get("clave", "")) != clave:
		return {}
	var decision_variant: Variant = guardada.get("estado", {})
	return (decision_variant as Dictionary).duplicate(true) if decision_variant is Dictionary else {}


func obtener_rasgos(personaje_id: String) -> Dictionary:
	var estado := obtener_estado(personaje_id)
	var rasgos_variant: Variant = estado.get("rasgos", {})
	if rasgos_variant is Dictionary:
		return (rasgos_variant as Dictionary).duplicate(true)
	return {}


func obtener_preferencia_actividad(personaje_id: String, actividad: String) -> float:
	var estado := obtener_estado(personaje_id)
	var aprendizaje: Dictionary = estado.get("aprendizaje", {})
	var registro_variant: Variant = aprendizaje.get(actividad.strip_edges().to_lower(), {})
	if not registro_variant is Dictionary:
		return 0.0
	return float((registro_variant as Dictionary).get("preferencia", 0.0))


## Avanza necesidades por horas de mundo. No simula fotogramas ni movimiento.
func avanzar_tiempo(personaje_id: String, horas: float) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty() or horas <= 0.0:
		return obtener_estado(id)
	var estado := _obtener_estado_mutable(id)
	var delta_horas := clampf(horas, 0.0, MAX_HORAS_POR_ACTUALIZACION)
	var necesidades: Dictionary = estado.get("necesidades", {}).duplicate(true)
	for clave in TASAS_NECESIDAD_POR_HORA:
		var actual := float(necesidades.get(clave, 0.0))
		var tasa := float(TASAS_NECESIDAD_POR_HORA[clave])
		necesidades[clave] = clampf(actual + tasa * delta_horas, 0.0, 100.0)
	estado["necesidades"] = necesidades
	_mentes[id] = estado
	_guardar_mentes()
	_emitir_cambio(id)
	return obtener_estado(id)


## Procesa un tramo de tiempo y sus efectos en una sola escritura de guardado.
## satisfacciones contiene puntos de alivio por hora para cada necesidad.
func procesar_intervalo(
	personaje_id: String,
	horas: float,
	satisfacciones_por_hora: Dictionary = {}
) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty() or horas <= 0.0:
		return obtener_estado(id)
	_procesar_intervalo_interno(id, horas, satisfacciones_por_hora)
	return obtener_estado(id)


## Variante para simulaciones por lotes que no necesitan recibir una copia
## completa del estado mental. Conserva el mismo cálculo y las mismas señales.
func procesar_intervalo_sin_snapshot(
	personaje_id: String,
	horas: float,
	satisfacciones_por_hora: Dictionary = {}
) -> void:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty() or horas <= 0.0:
		return
	_procesar_intervalo_interno(id, horas, satisfacciones_por_hora)


func _procesar_intervalo_interno(
	id: String,
	horas: float,
	satisfacciones_por_hora: Dictionary
) -> void:
	var delta_horas := clampf(horas, 0.0, MAX_HORAS_POR_ACTUALIZACION)
	if not _mentes.has(id) or not _mentes.get(id) is Dictionary:
		_mentes[id] = _crear_estado_inicial()
	# El estado completo contiene memoria, aprendizaje, objetivos e historial.
	# El avance temporal sólo modifica dos diccionarios pequeños; no hace falta
	# duplicar recursivamente el resto de la mente en cada tick de la agenda.
	var estado: Dictionary = _mentes[id]
	var necesidades_variant: Variant = estado.get("necesidades", {})
	var necesidades: Dictionary = (
		(necesidades_variant as Dictionary).duplicate()
		if necesidades_variant is Dictionary
		else NECESIDADES_INICIALES.duplicate()
	)
	for clave in TASAS_NECESIDAD_POR_HORA:
		var presion := float(necesidades.get(clave, 0.0))
		var aumento := float(TASAS_NECESIDAD_POR_HORA[clave]) * delta_horas
		var alivio := maxf(0.0, float(satisfacciones_por_hora.get(clave, 0.0))) * delta_horas
		necesidades[clave] = clampf(presion + aumento - alivio, 0.0, 100.0)
	estado["necesidades"] = necesidades

	var presion_total := 0.0
	for valor in necesidades.values():
		presion_total += float(valor)
	var presion_media := presion_total / maxf(1.0, float(necesidades.size()))
	var emocion_variant: Variant = estado.get("estado_emocional", {})
	var emocion: Dictionary = (
		(emocion_variant as Dictionary).duplicate()
		if emocion_variant is Dictionary
		else {}
	)
	emocion["animo"] = clampf((50.0 - presion_media) / 50.0, -1.0, 1.0)
	emocion["estres"] = clampf(
		(float(necesidades.get("descanso", 0.0)) * 0.45
		+ float(necesidades.get("seguridad", 0.0)) * 0.35
		+ float(necesidades.get("socializacion", 0.0)) * 0.2) / 100.0,
		0.0,
		1.0
	)
	emocion["energia"] = clampf(100.0 - float(necesidades.get("descanso", 0.0)), 0.0, 100.0)
	estado["estado_emocional"] = emocion
	_mentes[id] = estado
	_guardar_mentes()
	_emitir_cambio(id)

## Aumenta o reduce la presión de una necesidad concreta.
func modificar_necesidad(personaje_id: String, necesidad: String, cantidad: float) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	var clave := necesidad.strip_edges().to_lower()
	if id.is_empty() or not NECESIDADES_INICIALES.has(clave):
		return obtener_estado(id)
	var estado := _obtener_estado_mutable(id)
	var necesidades: Dictionary = estado.get("necesidades", {}).duplicate(true)
	necesidades[clave] = clampf(float(necesidades.get(clave, 0.0)) + cantidad, 0.0, 100.0)
	estado["necesidades"] = necesidades
	_mentes[id] = estado
	_guardar_mentes()
	_emitir_cambio(id)
	return obtener_estado(id)


## Satisface necesidades: cada valor indica cuánto reduce su presión (0-100).
func aplicar_satisfaccion(personaje_id: String, satisfacciones: Dictionary) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty():
		return {}
	var estado := _obtener_estado_mutable(id)
	var necesidades: Dictionary = estado.get("necesidades", {}).duplicate(true)
	for clave_variant in satisfacciones:
		var clave := str(clave_variant).strip_edges().to_lower()
		if not NECESIDADES_INICIALES.has(clave):
			continue
		var alivio := maxf(0.0, float(satisfacciones.get(clave_variant, 0.0)))
		necesidades[clave] = clampf(float(necesidades.get(clave, 0.0)) - alivio, 0.0, 100.0)
	estado["necesidades"] = necesidades
	_mentes[id] = estado
	_guardar_mentes()
	_emitir_cambio(id)
	return obtener_estado(id)


## Puntúa una actividad propuesta por otro sistema.
## Formato: {id, necesidades, afinidad_rasgos, prioridad, coste, riesgo, bloqueada}.
func evaluar_actividad(personaje_id: String, actividad: Dictionary) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	var clave := str(actividad.get("id", "")).strip_edges().to_lower()
	if id.is_empty() or clave.is_empty():
		return {}
	if bool(actividad.get("bloqueada", false)):
		return {"actividad": clave, "puntuacion": -INF, "disponible": false, "componentes": {}}

	var estado := obtener_estado(id)
	var necesidades: Dictionary = estado.get("necesidades", {})
	var rasgos: Dictionary = estado.get("rasgos", {})
	var componentes := {
		"necesidades": 0.0,
		"personalidad": 0.0,
		"aprendizaje": 0.0,
		"objetivos": 0.0,
		"estado_emocional": 0.0,
		"memoria_lugar": 0.0,
		"habito": 0.0,
		"variedad": 0.0,
		"prioridad": 0.0,
		"coste": 0.0,
		"riesgo": 0.0
	}

	var necesidades_actividad: Variant = actividad.get("necesidades", {})
	if necesidades_actividad is Dictionary:
		var presion_ponderada := 0.0
		var peso_necesidades := 0.0
		for necesidad_variant in necesidades_actividad:
			var necesidad := str(necesidad_variant).strip_edges().to_lower()
			if not NECESIDADES_INICIALES.has(necesidad):
				continue
			var peso := clampf(float(necesidades_actividad[necesidad_variant]), 0.0, 1.0)
			if peso <= 0.0:
				continue
			var presion := clampf(float(necesidades.get(necesidad, 0.0)), 0.0, 100.0)
			presion_ponderada += presion * peso
			peso_necesidades += peso
		if peso_necesidades > 0.0:
			var presion_media := presion_ponderada / peso_necesidades
			# La presión crece de forma gradual, pero las necesidades críticas
			# reciben un refuerzo claro para competir con objetivos y personalidad.
			var urgencia := clampf((presion_media - 75.0) / 25.0, 0.0, 1.0)
			componentes["necesidades"] = presion_media * 0.35 + pow(urgencia, 2.0) * 12.0

	var afinidades_variant: Variant = actividad.get("afinidad_rasgos", {})
	if afinidades_variant is Dictionary:
		var afinidad_total := 0.0
		var afinidades_validas := 0
		for rasgo_variant in afinidades_variant:
			var rasgo := str(rasgo_variant).strip_edges().to_lower()
			if not RASGOS_NEUTRALES.has(rasgo):
				continue
			var objetivo := clampf(float(afinidades_variant[rasgo_variant]), 0.0, 1.0)
			var valor_actual := clampf(float(rasgos.get(rasgo, 0.5)), 0.0, 1.0)
			afinidad_total += 1.0 - absf(valor_actual - objetivo)
			afinidades_validas += 1
		# La cantidad de rasgos declarados no debe inflar artificialmente una
		# actividad: se compara la afinidad media, no la suma de sus etiquetas.
		if afinidades_validas > 0:
			componentes["personalidad"] = afinidad_total / float(afinidades_validas) * 8.0

	componentes["aprendizaje"] = obtener_preferencia_actividad(id, clave) * 12.0
	componentes["objetivos"] = _calcular_afinidad_objetivos(estado, actividad, clave)
	componentes["estado_emocional"] = _calcular_afinidad_emocional(estado, actividad)
	var ubicacion := str(actividad.get("ubicacion_clave", "")).strip_edges().to_lower()
	componentes["memoria_lugar"] = obtener_preferencia_lugar(id, ubicacion) * 8.0
	var contexto_habito := str(actividad.get("contexto_habito", "general")).strip_edges().to_lower()
	componentes["habito"] = obtener_fuerza_habito(id, clave, contexto_habito) * 6.0
	componentes["variedad"] = _calcular_penalizacion_repeticion(estado, clave)
	componentes["prioridad"] = clampf(float(actividad.get("prioridad", 0.0)), 0.0, 100.0) * 0.1
	componentes["coste"] = -clampf(float(actividad.get("coste", 0.0)), 0.0, 100.0) * 0.15
	var prudencia := clampf(float(rasgos.get("prudencia", 0.5)), 0.0, 1.0)
	var agresividad := clampf(float(rasgos.get("agresividad", 0.5)), 0.0, 1.0)
	var aversion_riesgo := clampf(0.5 + prudencia * 0.75 - agresividad * 0.25, 0.35, 1.5)
	componentes["riesgo"] = (
		-clampf(float(actividad.get("riesgo", 0.0)), 0.0, 100.0)
		* 0.2
		* aversion_riesgo
	)

	var puntuacion := 0.0
	for valor in componentes.values():
		puntuacion += float(valor)
	return {
		"actividad": clave,
		"puntuacion": puntuacion,
		"disponible": true,
		"componentes": componentes
	}


## Penaliza suavemente actividades recientes para evitar rutinas repetitivas.
## La penalización se desvanece con cada decisión y nunca bloquea una actividad.
func _calcular_penalizacion_repeticion(estado: Dictionary, actividad: String) -> float:
	var historial_variant: Variant = estado.get("historial_actividades", [])
	if not historial_variant is Array:
		return 0.0
	var pesos := [7.0, 4.0, 2.0, 0.75]
	var penalizacion := 0.0
	var historial: Array = historial_variant
	for indice in range(mini(historial.size(), MAX_HISTORIAL_ACTIVIDADES)):
		if str(historial[indice]).strip_edges().to_lower() == actividad:
			penalizacion -= float(pesos[indice])
	return penalizacion


## Los hábitos se consolidan con práctica en días distintos y un contexto estable.
## Su fuerza baja cuando dejan de practicarse; nunca bloquean otras decisiones.
func obtener_fuerza_habito(personaje_id: String, actividad: String, contexto: String = "general") -> float:
	var id := personaje_id.strip_edges().to_lower()
	var clave := actividad.strip_edges().to_lower()
	var clave_contexto := contexto.strip_edges().to_lower()
	if id.is_empty() or clave.is_empty() or clave_contexto.is_empty():
		return 0.0
	var estado := obtener_estado(id)
	var habitos_variant: Variant = estado.get("habitos", {})
	if not habitos_variant is Dictionary:
		return 0.0
	var registro_variant: Variant = (habitos_variant as Dictionary).get(clave + "|" + clave_contexto, {})
	if not registro_variant is Dictionary:
		return 0.0
	var registro := registro_variant as Dictionary
	var dias_practicados := maxi(0, int(registro.get("dias_practicados", 0)))
	var dias_sin_practicar := maxi(0, int(registro.get("dias_sin_practicar", 0)))
	var resultado_medio := clampf(float(registro.get("resultado_medio", 0.0)), -1.0, 1.0)
	var consolidacion := minf(float(dias_practicados) / 8.0, 1.0)
	var refuerzo := clampf(0.5 + resultado_medio * 0.5, 0.0, 1.0)
	var vigencia := maxf(0.0, 1.0 - float(dias_sin_practicar) / 14.0)
	return clampf(consolidacion * refuerzo * vigencia, 0.0, 1.0)


## El planificador entrega un ordinal de día absoluto. Las fechas antiguas
## con formato compuesto siguen siendo compatibles y avanzan un día por cambio.
static func calcular_dias_transcurridos_habito(
	ultimo_dia: String,
	dia_actual: String
) -> int:
	if dia_actual.strip_edges().is_empty() or ultimo_dia == dia_actual:
		return 0
	if ultimo_dia.is_valid_int() and dia_actual.is_valid_int():
		return maxi(int(dia_actual) - int(ultimo_dia), 0)
	return 1


## Envejece los hábitos al cambiar el día del mundo, aunque el NPC no haya
## registrado otra experiencia autónoma durante ese intervalo.
func actualizar_dia_habitos(personaje_id: String, dia_mundo: String) -> void:
	var id := personaje_id.strip_edges().to_lower()
	var dia_actual := dia_mundo.strip_edges()
	if id.is_empty() or dia_actual.is_empty():
		return
	var estado_existente: Variant = _mentes.get(id, null)
	if not estado_existente is Dictionary:
		return
	var estado_existente_dict := estado_existente as Dictionary
	var habitos_existentes: Variant = estado_existente_dict.get("habitos", {})
	if not habitos_existentes is Dictionary or (habitos_existentes as Dictionary).is_empty():
		# No hay historial que envejecer. Evita duplicar y guardar la mente
		# de cada habitante sólo para actualizar una fecha que aún no necesita.
		return
	var ultimo_dia_existente := str(
		estado_existente_dict.get("ultimo_dia_habitos", "")
	)
	if ultimo_dia_existente == dia_actual:
		return
	var estado := _obtener_estado_mutable(id)
	var ultimo_dia := str(estado.get("ultimo_dia_habitos", ""))
	var dias_transcurridos := calcular_dias_transcurridos_habito(
		ultimo_dia, dia_actual
	)
	if dias_transcurridos <= 0:
		var calendario_retrocedio := (
			ultimo_dia.is_valid_int()
			and dia_actual.is_valid_int()
			and int(dia_actual) < int(ultimo_dia)
		)
		if ultimo_dia.is_empty() or calendario_retrocedio:
			# Reancla el calendario sin penalizar hábitos por el tiempo que
			# desapareció al retroceder el reloj o al migrar un estado antiguo.
			estado["ultimo_dia_habitos"] = dia_actual
			_mentes[id] = estado
			_guardar_mentes()
			_emitir_cambio(id)
		return
	var habitos_variant: Variant = estado.get("habitos", {})
	var habitos: Dictionary = (
		habitos_variant.duplicate(true)
		if habitos_variant is Dictionary
		else {}
	)
	for clave_habito in habitos:
		if not habitos[clave_habito] is Dictionary:
			continue
		var registro: Dictionary = habitos[clave_habito]
		registro["dias_sin_practicar"] = mini(
			365,
			int(registro.get("dias_sin_practicar", 0)) + dias_transcurridos
		)
		habitos[clave_habito] = registro
	estado["habitos"] = habitos
	estado["ultimo_dia_habitos"] = dia_actual
	_mentes[id] = estado
	_guardar_mentes()
	_emitir_cambio(id)


func _actualizar_habito(
	estado: Dictionary,
	actividad: String,
	contexto: String,
	resultado: float,
	dia_mundo: String
) -> void:
	if dia_mundo.strip_edges().is_empty():
		return
	var habitos_variant: Variant = estado.get("habitos", {})
	var habitos: Dictionary = habitos_variant.duplicate(true) if habitos_variant is Dictionary else {}
	var ultimo_dia_global := str(estado.get("ultimo_dia_habitos", ""))
	var dias_transcurridos := calcular_dias_transcurridos_habito(
		ultimo_dia_global, dia_mundo
	)
	if dias_transcurridos > 0:
		for clave_habito in habitos:
			if not habitos[clave_habito] is Dictionary:
				continue
			var registro_dia: Dictionary = habitos[clave_habito]
			registro_dia["dias_sin_practicar"] = mini(
				365,
				int(registro_dia.get("dias_sin_practicar", 0)) + dias_transcurridos
			)
			habitos[clave_habito] = registro_dia
		estado["ultimo_dia_habitos"] = dia_mundo
	elif ultimo_dia_global.is_empty():
		estado["ultimo_dia_habitos"] = dia_mundo
	var clave := actividad + "|" + contexto
	var registro_variant: Variant = habitos.get(clave, {})
	var registro: Dictionary = registro_variant.duplicate(true) if registro_variant is Dictionary else {}
	if str(registro.get("ultimo_dia", "")) != dia_mundo:
		var muestras := maxi(0, int(registro.get("muestras", 0))) + 1
		var dias_practicados := maxi(0, int(registro.get("dias_practicados", 0))) + 1
		var anterior := float(registro.get("resultado_medio", 0.0))
		var nuevo := clampf(resultado, -1.0, 1.0)
		registro["muestras"] = muestras
		registro["dias_practicados"] = dias_practicados
		registro["resultado_medio"] = anterior + (nuevo - anterior) / float(muestras)
		registro["ultimo_resultado"] = nuevo
		registro["ultimo_dia"] = dia_mundo
		registro["dias_sin_practicar"] = 0
	habitos[clave] = registro
	# Limita el tamaño del perfil para que no crezca indefinidamente.
	while habitos.size() > 32:
		var clave_mas_debil := ""
		var fuerza_mas_debil := INF
		for clave_candidata in habitos:
			var dato: Variant = habitos[clave_candidata]
			if not dato is Dictionary:
				clave_mas_debil = str(clave_candidata)
				break
			var fuerza := float(dato.get("dias_practicados", 0)) - float(dato.get("dias_sin_practicar", 0)) * 0.25
			if fuerza < fuerza_mas_debil:
				fuerza_mas_debil = fuerza
				clave_mas_debil = str(clave_candidata)
		if clave_mas_debil.is_empty():
			break
		habitos.erase(clave_mas_debil)
	estado["habitos"] = habitos


## La experiencia acumulada en un lugar influye gradualmente en futuras decisiones.
## Una muestra aislada tiene poco peso; la preferencia se estabiliza con repetición.
func obtener_preferencia_lugar(personaje_id: String, ubicacion: String) -> float:
	var id := personaje_id.strip_edges().to_lower()
	var clave := ubicacion.strip_edges().to_lower()
	if id.is_empty() or clave.is_empty():
		return 0.0
	var estado := obtener_estado(id)
	var memoria_variant: Variant = estado.get("memoria_lugares", {})
	if not memoria_variant is Dictionary:
		return 0.0
	var registro_variant: Variant = (memoria_variant as Dictionary).get(clave, {})
	if not registro_variant is Dictionary:
		return 0.0
	var registro := registro_variant as Dictionary
	var muestras := maxi(0, int(registro.get("muestras", 0)))
	var confianza := float(muestras) / (float(muestras) + 2.0)
	return clampf(float(registro.get("resultado_medio", 0.0)) * confianza, -1.0, 1.0)


func registrar_resultado_lugar(personaje_id: String, ubicacion: String, resultado: float) -> float:
	var id := personaje_id.strip_edges().to_lower()
	var clave := ubicacion.strip_edges().to_lower()
	if id.is_empty() or clave.is_empty():
		return 0.0
	var estado := _obtener_estado_mutable(id)
	var memoria_variant: Variant = estado.get("memoria_lugares", {})
	var memoria: Dictionary = memoria_variant.duplicate(true) if memoria_variant is Dictionary else {}
	var registro_variant: Variant = memoria.get(clave, {})
	var registro: Dictionary = registro_variant.duplicate(true) if registro_variant is Dictionary else {}
	var muestras := maxi(0, int(registro.get("muestras", 0))) + 1
	var anterior := float(registro.get("resultado_medio", 0.0))
	var nuevo := clampf(resultado, -1.0, 1.0)
	# Las experiencias recientes pesan más que una media histórica rígida:
	# el NPC puede cambiar de opinión cuando el lugar deja de ser agradable.
	var media := nuevo if muestras == 1 else lerpf(anterior, nuevo, 0.6)
	registro["muestras"] = muestras
	registro["resultado_medio"] = media
	registro["ultimo_resultado"] = nuevo
	memoria[clave] = registro
	estado["memoria_lugares"] = memoria
	_mentes[id] = estado
	_guardar_mentes()
	_emitir_cambio(id)
	return obtener_preferencia_lugar(id, clave)


## Los objetivos activos influyen en la elección sólo si describen una actividad
## concreta o comparten etiquetas con ella. La prioridad evita que un objetivo
## secundario domine necesidades urgentes.

func _calcular_afinidad_objetivos(estado: Dictionary, actividad: Dictionary, clave_actividad: String) -> float:
	var objetivos_variant: Variant = estado.get("objetivos", [])
	if not objetivos_variant is Array:
		return 0.0
	var etiquetas_actividad: Array = []
	var etiquetas_variant: Variant = actividad.get("etiquetas", [])
	if etiquetas_variant is Array:
		etiquetas_actividad = etiquetas_variant
	var mejor_puntuacion := 0.0
	for objetivo_variant in objetivos_variant:
		if not objetivo_variant is Dictionary:
			continue
		var objetivo := objetivo_variant as Dictionary
		if str(objetivo.get("estado", "activo")) != "activo":
			continue
		var coincide := false
		var actividad_objetivo := str(objetivo.get("actividad", objetivo.get("actividad_clave", objetivo.get("id", "")))).strip_edges().to_lower()
		if not actividad_objetivo.is_empty() and actividad_objetivo == clave_actividad:
			coincide = true
		var actividades_objetivo: Variant = objetivo.get("actividades", [])
		if actividades_objetivo is Array:
			for actividad_objetivo_variant in actividades_objetivo:
				if str(actividad_objetivo_variant).strip_edges().to_lower() == clave_actividad:
					coincide = true
					break
		var etiquetas_objetivo: Variant = objetivo.get("etiquetas", [])
		if etiquetas_objetivo is Array:
			for etiqueta_variant in etiquetas_objetivo:
				var etiqueta_objetivo := str(etiqueta_variant).strip_edges().to_lower()
				if etiqueta_objetivo.is_empty():
					continue
				for etiqueta_actividad_variant in etiquetas_actividad:
					if str(etiqueta_actividad_variant).strip_edges().to_lower() == etiqueta_objetivo:
						coincide = true
						break
				if coincide:
					break
		if coincide:
			var prioridad := clampf(float(objetivo.get("prioridad", 0.5)), 0.0, 1.0)
			mejor_puntuacion = maxf(mejor_puntuacion, prioridad * 12.0)
	return mejor_puntuacion


## El ánimo, el estrés y la energía modulan actividades que declaran
## una afinidad emocional. Los valores objetivo usan escala 0-1.
func _calcular_afinidad_emocional(estado: Dictionary, actividad: Dictionary) -> float:
	var afinidades_variant: Variant = actividad.get("afinidad_emocional", {})
	if not afinidades_variant is Dictionary:
		return 0.0
	var emocion_variant: Variant = estado.get("estado_emocional", {})
	var emocion: Dictionary = {}
	if emocion_variant is Dictionary:
		emocion = emocion_variant
	var valores_actuales := {
		"animo": (clampf(float(emocion.get("animo", 0.0)), -1.0, 1.0) + 1.0) * 0.5,
		"estres": clampf(float(emocion.get("estres", 0.0)), 0.0, 1.0),
		"energia": clampf(float(emocion.get("energia", 75.0)) / 100.0, 0.0, 1.0)
	}
	var puntuacion := 0.0
	var cantidad := 0
	for clave_variant in afinidades_variant:
		var clave := str(clave_variant).strip_edges().to_lower()
		if not valores_actuales.has(clave):
			continue
		var objetivo := clampf(float(afinidades_variant[clave_variant]), 0.0, 1.0)
		puntuacion += (1.0 - absf(float(valores_actuales[clave]) - objetivo)) * 6.0
		cantidad += 1
	return puntuacion / float(cantidad) if cantidad > 0 else 0.0


## Selecciona la actividad con mayor utilidad. No ejecuta la actividad.
func elegir_actividad(personaje_id: String, actividades: Array) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if id.is_empty():
		return {}
	var mejor: Dictionary = {}
	var mejor_puntuacion := -INF
	var mejor_desempate := -1
	# La identidad y el contador de decisiones resuelven empates sin depender
	# del orden del catálogo y permiten alternar opciones realmente equivalentes.
	var estado_previo := obtener_estado(id)
	var numero_decision := int(estado_previo.get("decisiones_tomadas", 0))
	for actividad_variant in actividades:
		if not actividad_variant is Dictionary:
			continue
		var resultado := evaluar_actividad(id, actividad_variant as Dictionary)
		if not bool(resultado.get("disponible", false)):
			continue
		var puntuacion := float(resultado.get("puntuacion", -INF))
		var clave := str(resultado.get("actividad", ""))
		decision_evaluada.emit(id, clave, puntuacion)
		var desempate := posmod(hash(id + "|" + str(numero_decision) + "|" + clave), 2147483647)
		var diferencia_puntuacion := puntuacion - mejor_puntuacion
		var supera_puntuacion := diferencia_puntuacion > 0.0001
		var empate_estable := (
			not mejor.is_empty()
			and absf(diferencia_puntuacion) <= 0.0001
			and desempate > mejor_desempate
		)
		if supera_puntuacion or empate_estable:
			mejor_puntuacion = puntuacion
			mejor_desempate = desempate
			mejor = resultado
	if mejor.is_empty():
		return {}
	var estado := _obtener_estado_mutable(id)
	var actividad_elegida := str(mejor.get("actividad", "")).strip_edges().to_lower()
	var historial_variant: Variant = estado.get("historial_actividades", [])
	var historial: Array = historial_variant.duplicate(true) if historial_variant is Array else []
	historial.push_front(actividad_elegida)
	while historial.size() > MAX_HISTORIAL_ACTIVIDADES:
		historial.pop_back()
	estado["historial_actividades"] = historial
	estado["decisiones_tomadas"] = int(estado.get("decisiones_tomadas", 0)) + 1
	estado["ultima_actividad_elegida"] = actividad_elegida
	_mentes[id] = estado
	_guardar_mentes()
	return mejor.duplicate(true)


## Aprende del resultado de una actividad sin permitir que una sola experiencia
## convierta una preferencia en una regla absoluta.
## resultado: -1.0 (muy malo) a 1.0 (muy bueno).
func registrar_resultado_actividad(
	personaje_id: String,
	actividad: String,
	resultado: float,
	contexto: String = "general",
	dia_mundo: String = ""
) -> float:
	var id := personaje_id.strip_edges().to_lower()
	var clave := actividad.strip_edges().to_lower()
	if id.is_empty() or clave.is_empty():
		return 0.0
	var estado := _obtener_estado_mutable(id)
	var aprendizaje: Dictionary = estado.get("aprendizaje", {}).duplicate(true)
	var registro_variant: Variant = aprendizaje.get(clave, {})
	var registro: Dictionary = registro_variant.duplicate(true) if registro_variant is Dictionary else {}
	var muestras := maxi(0, int(registro.get("muestras", 0))) + 1
	var media_anterior := float(registro.get("resultado_medio", 0.0))
	var nuevo_resultado := clampf(resultado, -1.0, 1.0)
	# Las primeras muestras estabilizan el aprendizaje; después se mantiene
	# una tasa de adaptación de 1/6. La experiencia reciente gana peso sin
	# borrar de golpe lo aprendido en etapas anteriores.
	var ventana_aprendizaje := mini(muestras, 6)
	var media := media_anterior + (nuevo_resultado - media_anterior) / float(ventana_aprendizaje)
	var confianza := float(muestras) / (float(muestras) + 3.0)
	var preferencia := clampf(media * confianza, -1.0, 1.0)
	registro["muestras"] = muestras
	registro["resultado_medio"] = media
	registro["preferencia"] = preferencia
	registro["ultimo_resultado"] = nuevo_resultado
	aprendizaje[clave] = registro
	estado["aprendizaje"] = aprendizaje
	_actualizar_habito(estado, clave, contexto.strip_edges().to_lower(), nuevo_resultado, dia_mundo)
	_mentes[id] = estado
	_guardar_mentes()
	aprendizaje_actualizado.emit(id, clave, preferencia)
	_emitir_cambio(id)
	return preferencia


func establecer_objetivo(personaje_id: String, objetivo: Dictionary) -> bool:
	var id := personaje_id.strip_edges().to_lower()
	var clave := str(objetivo.get("id", "")).strip_edges().to_lower()
	if id.is_empty() or clave.is_empty():
		return false
	var estado := _obtener_estado_mutable(id)
	var objetivos: Array = estado.get("objetivos", []).duplicate(true)
	for i in range(objetivos.size()):
		if not objetivos[i] is Dictionary:
			continue
		if str((objetivos[i] as Dictionary).get("id", "")).to_lower() == clave:
			objetivos[i] = objetivo.duplicate(true)
			estado["objetivos"] = objetivos
			_mentes[id] = estado
			_guardar_mentes()
			_emitir_cambio(id)
			return true
	while objetivos.size() >= MAX_OBJETIVOS:
		var indice_terminal := -1
		for i in range(objetivos.size()):
			if not objetivos[i] is Dictionary:
				indice_terminal = i
				break
			var estado_objetivo := str((objetivos[i] as Dictionary).get("estado", "activo"))
			if estado_objetivo == "completado" or estado_objetivo == "abandonado":
				indice_terminal = i
				break
		if indice_terminal < 0:
			return false
		objetivos.remove_at(indice_terminal)
	var nuevo := objetivo.duplicate(true)
	nuevo["id"] = clave
	nuevo["estado"] = "activo"
	nuevo["prioridad"] = clampf(float(nuevo.get("prioridad", 0.5)), 0.0, 1.0)
	objetivos.append(nuevo)
	estado["objetivos"] = objetivos
	_mentes[id] = estado
	_guardar_mentes()
	_emitir_cambio(id)
	return true


func completar_objetivo(personaje_id: String, objetivo_id: String, completado: bool = true) -> bool:
	var id := personaje_id.strip_edges().to_lower()
	var clave := objetivo_id.strip_edges().to_lower()
	if id.is_empty() or clave.is_empty():
		return false
	var estado := _obtener_estado_mutable(id)
	var objetivos: Array = estado.get("objetivos", []).duplicate(true)
	for i in range(objetivos.size()):
		if not objetivos[i] is Dictionary:
			continue
		var objetivo: Dictionary = (objetivos[i] as Dictionary).duplicate(true)
		if str(objetivo.get("id", "")).to_lower() != clave:
			continue
		objetivo["estado"] = "completado" if completado else "abandonado"
		objetivos[i] = objetivo
		estado["objetivos"] = objetivos
		_mentes[id] = estado
		_guardar_mentes()
		_emitir_cambio(id)
		return true
	return false


func obtener_objetivos_activos(personaje_id: String) -> Array:
	var objetivos: Array = obtener_estado(personaje_id).get("objetivos", [])
	var resultado: Array = []
	for objetivo_variant in objetivos:
		if objetivo_variant is Dictionary and str((objetivo_variant as Dictionary).get("estado", "activo")) == "activo":
			resultado.append((objetivo_variant as Dictionary).duplicate(true))
	resultado.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("prioridad", 0.5)) > float(b.get("prioridad", 0.5))
	)
	return resultado


func _crear_estado_inicial(perfil: Dictionary = {}) -> Dictionary:
	var necesidades := NECESIDADES_INICIALES.duplicate(true)
	var necesidades_perfil: Variant = perfil.get("necesidades", {})
	if necesidades_perfil is Dictionary:
		for clave_variant in necesidades_perfil:
			var clave := str(clave_variant).strip_edges().to_lower()
			if necesidades.has(clave):
				necesidades[clave] = clampf(float(necesidades_perfil[clave_variant]), 0.0, 100.0)
	var rasgos := RASGOS_NEUTRALES.duplicate(true)
	var rasgos_perfil: Variant = perfil.get("rasgos", {})
	if rasgos_perfil is Dictionary:
		for clave_variant in rasgos_perfil:
			var clave := str(clave_variant).strip_edges().to_lower()
			if rasgos.has(clave):
				rasgos[clave] = _normalizar_rasgo(rasgos_perfil[clave_variant])
	return {
		"version": VERSION_ESTADO,
		"necesidades": necesidades,
		"rasgos": rasgos,
		"estado_emocional": {"animo": 0.0, "estres": 10.0, "energia": 75.0},
		"aprendizaje": {},
		"habitos": {},
		"ultimo_dia_habitos": "",
		"memoria_lugares": {},
		"historial_actividades": [],
		"objetivos": [],
		"decisiones_tomadas": 0,
		"ultima_actividad_elegida": "",
		"rutina_autonoma": {}
	}


## Los rasgos base recibidos desde Supabase son autoritativos.
## Se actualizan cuando llega un perfil válido, sin tocar aprendizaje ni memoria.
func _aplicar_perfil_autoritativo(personaje_id: String, perfil: Dictionary) -> void:
	if perfil.is_empty():
		return
	var perfil_rasgos: Variant = perfil.get("rasgos", {})
	if not perfil_rasgos is Dictionary or (perfil_rasgos as Dictionary).is_empty():
		return
	var estado_existente_variant: Variant = _mentes.get(personaje_id, null)
	if estado_existente_variant is Dictionary:
		var rasgos_existentes_variant: Variant = (
			estado_existente_variant as Dictionary
		).get("rasgos", {})
		var rasgos_existentes: Dictionary = (
			rasgos_existentes_variant
			if rasgos_existentes_variant is Dictionary
			else {}
		)
		var perfil_sin_cambios := true
		for clave in RASGOS_NEUTRALES:
			var valor := _normalizar_rasgo(
				perfil_rasgos.get(clave, RASGOS_NEUTRALES[clave])
			)
			var valor_actual := float(
				rasgos_existentes.get(clave, RASGOS_NEUTRALES[clave])
			)
			if not is_equal_approx(valor_actual, valor):
				perfil_sin_cambios = false
				break
		if perfil_sin_cambios:
			return

	# Sólo duplicar el estado completo cuando el perfil realmente cambió.
	# registrar_personaje se consulta durante el tick de cada NPC; evitar esta
	# copia profunda en cada actualización reduce trabajo sin alterar el canon.
	var estado := _obtener_estado_mutable(personaje_id)
	var rasgos: Dictionary = estado.get("rasgos", {}).duplicate(true)
	for clave in RASGOS_NEUTRALES:
		rasgos[clave] = _normalizar_rasgo(
			perfil_rasgos.get(clave, RASGOS_NEUTRALES[clave])
		)
	estado["rasgos"] = rasgos
	_mentes[personaje_id] = estado
	_guardar_mentes()


func _obtener_estado_mutable(personaje_id: String) -> Dictionary:
	var id := personaje_id.strip_edges().to_lower()
	if not _mentes.has(id):
		_mentes[id] = _crear_estado_inicial()
	var estado_variant: Variant = _mentes.get(id, {})
	if not estado_variant is Dictionary:
		_mentes[id] = _crear_estado_inicial()
		estado_variant = _mentes[id]
	var estado: Dictionary = (estado_variant as Dictionary).duplicate(true)
	_normalizar_estado(estado)
	return estado


func _normalizar_rasgo(valor: Variant) -> float:
	var numero := float(valor)
	# RelationshipSystem entrega perfiles sociales en escala 0-100;
	# los perfiles propios de NPCMind pueden usar 0.0-1.0.
	if numero > 1.0:
		numero /= 100.0
	return clampf(numero, 0.0, 1.0)


func _normalizar_estado(estado: Dictionary) -> void:
	var necesidades: Dictionary = estado.get("necesidades", {}).duplicate(true)
	for clave in NECESIDADES_INICIALES:
		necesidades[clave] = clampf(float(necesidades.get(clave, NECESIDADES_INICIALES[clave])), 0.0, 100.0)
	estado["necesidades"] = necesidades
	var rasgos: Dictionary = estado.get("rasgos", {}).duplicate(true)
	for clave in RASGOS_NEUTRALES:
		rasgos[clave] = clampf(float(rasgos.get(clave, RASGOS_NEUTRALES[clave])), 0.0, 1.0)
	estado["rasgos"] = rasgos
	if not estado.get("aprendizaje", {}) is Dictionary:
		estado["aprendizaje"] = {}
	if not estado.get("habitos", {}) is Dictionary:
		estado["habitos"] = {}
	if not estado.get("ultimo_dia_habitos", "") is String:
		estado["ultimo_dia_habitos"] = ""
	if not estado.get("historial_actividades", []) is Array:
		estado["historial_actividades"] = []
	else:
		var historial: Array = estado["historial_actividades"]
		var normalizado: Array = []
		for actividad_variant in historial:
			var actividad := str(actividad_variant).strip_edges().to_lower()
			if not actividad.is_empty():
				normalizado.append(actividad)
				if normalizado.size() >= MAX_HISTORIAL_ACTIVIDADES:
					break
		estado["historial_actividades"] = normalizado
	if not estado.get("objetivos", []) is Array:
		estado["objetivos"] = []
	if not estado.get("rutina_autonoma", {}) is Dictionary:
		estado["rutina_autonoma"] = {}
	estado["version"] = VERSION_ESTADO


func _leer_mentes_guardadas() -> Dictionary:
	if not esta_configurado() or not _game_state.has_method("obtener_mentes_npc"):
		return {}
	var datos: Variant = _game_state.call("obtener_mentes_npc")
	if datos is Dictionary:
		return (datos as Dictionary).duplicate(true)
	return {}


## Agrupa las mutaciones realizadas durante el mismo frame.
## La agenda actualiza varios habitantes en un solo tick; persistir el
## diccionario completo por cada NPC multiplicaba copias profundas y escrituras.
func _guardar_mentes() -> void:
	if _guardado_mentes_pendiente:
		return
	_guardado_mentes_pendiente = true
	call_deferred("_confirmar_guardado_mentes")


## Permite a los sistemas de guardado forzar la persistencia antes de tomar
## una instantánea. Normalmente el guardado diferido se confirma al final del frame.
func forzar_guardado_mentes() -> void:
	if not _guardado_mentes_pendiente:
		return
	_guardado_mentes_pendiente = false
	if not esta_configurado() or not _game_state.has_method("guardar_mentes_npc"):
		return
	var copia := _mentes.duplicate(true)
	# Durante la captura de un snapshot, actualizar GameState no debe volver a
	# solicitar otro guardado: el snapshot que se está construyendo ya incluirá
	# esta copia. Los FakeGameState y versiones antiguas conservan compatibilidad.
	if _game_state.has_method("guardar_mentes_npc_sin_notificar"):
		_game_state.call("guardar_mentes_npc_sin_notificar", copia)
	else:
		_game_state.call("guardar_mentes_npc", copia)


func _confirmar_guardado_mentes() -> void:
	if not _guardado_mentes_pendiente:
		return
	_guardado_mentes_pendiente = false
	if esta_configurado() and _game_state.has_method("guardar_mentes_npc"):
		_game_state.call("guardar_mentes_npc", _mentes.duplicate(true))


func _emitir_cambio(personaje_id: String) -> void:
	# La señal no necesita construir una copia profunda si ningún sistema escucha.
	if estado_mental_cambiado.get_connections().is_empty():
		return
	estado_mental_cambiado.emit(personaje_id, obtener_estado(personaje_id))
