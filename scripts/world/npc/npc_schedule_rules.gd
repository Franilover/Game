extends RefCounted
class_name NPCScheduleRules

const DESPLAZAMIENTOS_OCIO: Array[Vector2] = [
	Vector2(-20.0, -12.0),
	Vector2(16.0, -16.0),
	Vector2(20.0, 12.0),
	Vector2(-16.0, 16.0),
	Vector2(0.0, -20.0)
]

const POSICIONES_EVENTO: Array[Vector2] = [
	Vector2(-112.0, -72.0), Vector2(-72.0, -104.0),
	Vector2(-24.0, -112.0), Vector2(32.0, -108.0),
	Vector2(88.0, -80.0), Vector2(112.0, -24.0),
	Vector2(96.0, 48.0), Vector2(48.0, 96.0),
	Vector2(-16.0, 112.0), Vector2(-80.0, 88.0),
	Vector2(-120.0, 32.0), Vector2(-48.0, -40.0),
	Vector2(16.0, -48.0), Vector2(64.0, 16.0),
	Vector2(8.0, 56.0), Vector2(-64.0, 8.0)
]

const MINUTO_INICIO_HORARIO_NOCTURNO := 21 * 60
const MINUTO_FIN_HORARIO_NOCTURNO := 6 * 60


## Diagnóstico estable de cada intento de producción; permite distinguir una
## receta aún no asignada de una ejecución rechazada por sus requisitos.
static func crear_diagnostico_produccion(
	edificio_id: String,
	actividad: String,
	minutos: int,
	estado: String,
	receta: Dictionary = {}
) -> Dictionary:
	return {
		"edificio_id": edificio_id.strip_edges().to_lower(),
		"actividad_clave": actividad.strip_edges().to_lower(),
		"receta_id": str(receta.get("id", "")),
		"minuto": posmod(minutos, 1440),
		"estado": estado.strip_edges().to_lower(),
		"completada": estado.strip_edges().to_lower() == "completada"
	}


## Identifica un intervalo libre por su próximo compromiso, no por la hora
## actual. Así el NPC mantiene la misma elección durante todo el hueco y no
## cambia de destino cada vez que avanza el reloj.
static func obtener_tramo_intervalo_libre(
	dia_semana: int,
	minutos: int,
	minutos_hasta_compromiso: int
) -> int:
	if minutos_hasta_compromiso <= 0:
		return -1
	var minuto_ciclo := posmod(dia_semana, 5) * 1440 + posmod(minutos, 1440)
	var siguiente_compromiso := posmod(
		minuto_ciclo + minutos_hasta_compromiso,
		5 * 1440
	)
	return 100 + siguiente_compromiso


## Identifica un intervalo libre por la fecha absoluta de su próximo compromiso.
## La clave no cambia al cruzar medianoche ni al pasar del quinto al primer día.
static func obtener_clave_intervalo_libre(
	dia_absoluto: int,
	minutos: int,
	minutos_hasta_compromiso: int,
	tramo: int
) -> String:
	if minutos_hasta_compromiso <= 0 or tramo < 0:
		return ""
	var minutos_actuales := posmod(minutos, 1440)
	var dias_hasta_compromiso := int(floor(
		float(minutos_actuales + minutos_hasta_compromiso) / 1440.0
	))
	var dia_compromiso_absoluto := dia_absoluto + dias_hasta_compromiso
	return "intervalo:%d|%d" % [dia_compromiso_absoluto, tramo]

## Una actividad sólo se inicia si cabe en el hueco antes del próximo
## compromiso, dejando margen para terminar y prepararse para la transición.
static func actividad_cabe_en_intervalo(
	duracion_actividad: int,
	minutos_disponibles: int,
	margen_transicion: int = 12
) -> bool:
	if duracion_actividad <= 0 or minutos_disponibles <= 0:
		return false
	return duracion_actividad + maxi(margen_transicion, 0) <= minutos_disponibles


## Una actividad autónoma vence cuando completa su bloque previsto.
## Los valores inválidos no provocan cambios espontáneos de tarea.
static func actividad_ocio_terminada(minutos_transcurridos: int, duracion_minutos: int) -> bool:
	return duracion_minutos > 0 and minutos_transcurridos >= duracion_minutos


## Convierte una distancia de desplazamiento en minutos del reloj del mundo.
## El factor de recorrido compensa aceleración, frenado y pequeñas esperas.
static func estimar_minutos_viaje(
	distancia_px: float,
	velocidad_px_segundo: float,
	minutos_por_dia: float,
	multiplicador_tiempo: int = 1,
	factor_recorrido: float = 1.25
) -> int:
	if distancia_px <= 0.0:
		return 0
	if velocidad_px_segundo <= 0.0 or minutos_por_dia <= 0.0 or multiplicador_tiempo <= 0:
		return -1
	var segundos_reales := (
		distancia_px * maxf(factor_recorrido, 1.0)
		/ velocidad_px_segundo
	)
	var minutos_mundo_por_segundo := (
		1440.0 * float(multiplicador_tiempo)
		/ (minutos_por_dia * 60.0)
	)
	return int(ceil(segundos_reales * minutos_mundo_por_segundo))


## Ordena puestos alcanzables por cercanía y conserva un desempate estable.
## El índice inicial rota el desempate, pero nunca hace caminar al NPC más lejos
## cuando existe otro puesto equivalente y más próximo.
static func ordenar_indices_puestos_por_distancia(
	posiciones_globales: Array[Vector2],
	origen_global: Vector2,
	indice_preferido: int
) -> Array[int]:
	var orden: Array[int] = []
	if posiciones_globales.is_empty():
		return orden
	for desplazamiento in range(posiciones_globales.size()):
		var candidato := posmod(indice_preferido + desplazamiento, posiciones_globales.size())
		var distancia := origen_global.distance_squared_to(posiciones_globales[candidato])
		var insertar_en := orden.size()
		for indice_existente in range(orden.size()):
			var existente := orden[indice_existente]
			var distancia_existente := origen_global.distance_squared_to(
				posiciones_globales[existente]
			)
			if distancia < distancia_existente:
				insertar_en = indice_existente
				break
		orden.insert(insertar_en, candidato)
	return orden


## Traduce la intención de una actividad a tipos de mobiliario disponibles.
## No consulta escenas ni estado del mundo; conserva el orden de preferencia.
static func obtener_preferencias_mueble_actividad(actividad: String) -> Array[String]:
	var texto := actividad.strip_edges().to_lower()
	if texto.contains("dorm") or texto.contains("descans"):
		return ["cama", "litera"]
	if texto.contains("sentar"):
		return ["silla", "asiento"]
	if texto.contains("leer") or texto.contains("estudi") or texto.contains("investig") or texto.contains("observar") or texto.contains("nota") or texto.contains("informe"):
		return ["mesa", "consulta", "estudio", "muestra"]
	# Las tareas de herrería deben buscar primero el yunque. Antes compartían
	# la lista de panadería y podían acabar trabajando junto a un horno.
	if texto.contains("forj") or texto.contains("herramient") or texto.contains("repar"):
		return ["yunque", "banco", "mesa"]
	# La elaboración y la atención de pedidos usan los muebles propios de la
	# panadería; comprar pan prioriza el mostrador o la estantería.
	if texto.contains("comprar_pan") or texto.contains("acomodar_pedidos") or texto.contains("servir"):
		return ["mostrador", "estanteria_pan", "mesa"]
	if texto.contains("hornear") or texto.contains("cocinar") or texto.contains("panader"):
		return ["horno", "hogar", "mesa", "mostrador"]
	if texto.contains("preparar") or texto.contains("trabaj"):
		return ["banco", "mesa", "mostrador"]
	if texto.contains("atender_puesto_comercio"):
		return ["puesto"]
	if texto.contains("comer") or texto.contains("atender") or texto.contains("convers") or texto.contains("reunir"):
		return ["mesa", "mostrador"]
	return []


## Preferencias para actividades realizadas específicamente en una vivienda.
## Se separan de los puestos laborales para no convertir la mesa doméstica
## en sustituto del yunque o de las estaciones canónicas de cada oficio.
static func obtener_preferencias_mueble_hogar(actividad: String) -> Array[String]:
	var texto := actividad.strip_edges().to_lower()
	if texto.contains("revisar_herramient") or texto.contains("herramient"):
		# En casa Bruna revisa sus herramientas sobre la mesa; el yunque
		# pertenece a su puesto de trabajo en la forja.
		return ["mesa", "armario"]
	if texto.contains("ordenar") or texto.contains("limpiar"):
		return ["armario", "cofre", "mesa"]
	if texto.contains("cocinar") or texto.contains("preparar_comida"):
		# Las viviendas usan un Fogon; los locales de producción usan Horno.
		return ["fogon", "horno", "mesa_platos", "mesa"]
	if texto.contains("comer"):
		return ["mesa_platos", "mesa", "silla", "asiento"]
	if texto.contains("leer") or texto.contains("estudi") or texto.contains("apuntes") or texto.contains("registro"):
		return ["mesa_documentos", "mesa", "calendario"]
	if texto.contains("equipo") or texto.contains("asuntos_internos"):
		return ["armario", "cofre", "mesa_documentos"]
	if texto.contains("cuidar_plantas") or texto.contains("regar"):
		return ["mesa", "armario"]
	return obtener_preferencias_mueble_actividad(texto)


## Devuelve si la hora pertenece al tramo nocturno que cruza medianoche.
## El inicio (21:00) está incluido y el fin (06:00) está excluido.
static func es_horario_nocturno(minutos: int) -> bool:
	return minutos >= 0 and minutos < 1440 and (
		minutos >= MINUTO_INICIO_HORARIO_NOCTURNO
		or minutos < MINUTO_FIN_HORARIO_NOCTURNO
	)


## Calcula cuánto duró una pausa dentro del reloj diario, incluso al cruzar medianoche.
## Los minutos de entrada se normalizan para tolerar anclajes heredados o fuera de rango.
static func calcular_minutos_pausa(minuto_inicio: int, minuto_fin: int) -> int:
	return posmod(posmod(minuto_fin, 1440) - posmod(minuto_inicio, 1440), 1440)


## Desplaza un anclaje del reloj diario para excluir una pausa de interacción.
## El resultado conserva el formato de minuto del día y admite cruces de medianoche.
static func desplazar_minuto_por_pausa(minuto_referencia: int, minutos_pausa: int) -> int:
	return posmod(minuto_referencia + maxi(minutos_pausa, 0), 1440)


## Convierte una hora HH:MM a minutos desde medianoche.
## Devuelve -1 cuando el formato o sus componentes no son válidos.
static func hora_a_minutos(valor: Variant) -> int:
	var partes := str(valor).strip_edges().split(":")
	if partes.size() < 2:
		return -1
	if not partes[0].is_valid_int() or not partes[1].is_valid_int():
		return -1
	var hora := int(partes[0])
	var minuto := int(partes[1])
	if hora < 0 or hora > 23 or minuto < 0 or minuto > 59:
		return -1
	return hora * 60 + minuto


## Comprueba si el día aparece en la lista recibida desde WorldData.
## Acepta int, float y String numérico porque los datos JSON/RPC pueden
## representar el mismo valor con tipos numéricos distintos.
## Una lista vacía o ausente significa que la rutina aplica todos los días.
static func coincide_dia(dias_variant: Variant, dia: int) -> bool:
	if not dias_variant is Array or (dias_variant as Array).is_empty():
		return true

	for dia_variant in dias_variant as Array:
		if dia_variant is int or dia_variant is float:
			if is_equal_approx(float(dia_variant), float(dia)):
				return true
		elif dia_variant is String:
			var dia_texto := str(dia_variant).strip_edges()
			if dia_texto.is_valid_int() and int(dia_texto) == dia:
				return true
	return false


## Selecciona la rutina activa de una lista sin modificar sus datos de origen.
## El resultado incluye diagnósticos para que la capa de simulación decida cómo mostrarlos.
static func seleccionar_rutina(
	rutinas_variant: Variant,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var mejor: Dictionary = {}
	var prioridad_mejor := -2147483648
	var inicio_mejor := -1
	var diagnostico_rechazos: Array[String] = []
	if not rutinas_variant is Array:
		return {"rutina": mejor, "rechazos": diagnostico_rechazos}

	var rutinas: Array = rutinas_variant
	for indice in range(rutinas.size()):
		var rutina_variant: Variant = rutinas[indice]
		if not rutina_variant is Dictionary:
			diagnostico_rechazos.append("[%d] no_es_diccionario" % indice)
			continue
		var rutina: Dictionary = rutina_variant
		var clave := str(rutina.get("clave", "sin_clave"))
		if not bool(rutina.get("activo", true)):
			diagnostico_rechazos.append(clave + ": inactiva")
			continue

		var inicio_raw: Variant = rutina.get("hora_inicio", "")
		var fin_raw: Variant = rutina.get("hora_fin", "")
		var inicio := hora_a_minutos(inicio_raw)
		var fin := hora_a_minutos(fin_raw)
		if inicio < 0 or fin < 0 or inicio == fin:
			diagnostico_rechazos.append(
				clave + ": hora_invalida inicio=" + str(inicio_raw)
				+ " fin=" + str(fin_raw)
				+ " parseadas=" + str(inicio) + "/" + str(fin)
			)
			continue

		var dia_referencia := dia_semana
		var esta_activa := false
		if fin > inicio:
			esta_activa = minutos >= inicio and minutos < fin
		elif minutos >= inicio:
			esta_activa = true
		elif minutos < fin:
			esta_activa = true
			dia_referencia = posmod(dia_semana - 1, 5)

		var dias_variant: Variant = rutina.get("dias_semana", [])
		var dia_coincide := coincide_dia(dias_variant, dia_referencia)
		if not esta_activa or not dia_coincide:
			var motivo := "fuera_de_hora" if not esta_activa else "dia_no_coincide"
			diagnostico_rechazos.append(
				clave + ": " + motivo
				+ " ahora=" + str(minutos)
				+ " rango=" + str(inicio) + "-" + str(fin)
				+ " dia=" + str(dia_referencia)
				+ " dias=" + str(dias_variant)
			)
			continue

		var prioridad := int(rutina.get("prioridad", 0))
		if mejor.is_empty() or prioridad > prioridad_mejor or (
			prioridad == prioridad_mejor and inicio > inicio_mejor
		):
			mejor = rutina.duplicate(true)
			prioridad_mejor = prioridad
			inicio_mejor = inicio

	return {"rutina": mejor, "rechazos": diagnostico_rechazos}


## Selecciona la actividad cotidiana de un NPC durante su día libre.
## Sólo depende del nombre visible y los minutos del día.
static func seleccionar_rutina_dia_libre(nombre_npc: String, minutos: int) -> Dictionary:
	var nombre := nombre_npc.strip_edges().to_lower()
	var hogares: Dictionary = {
		"elian": "casa_elian",
		"bruna": "casa_bruna",
		"darven": "casa_darven",
		"saira": "casa_saira",
		"narel": "casa_narel",
		"abel": "castillo",
		"liam": "castillo",
		"mara": "vivienda_oeste_01",
		"ivo": "vivienda_oeste_02",
		"nima": "vivienda_oeste_03"
	}
	var hogar := str(hogares.get(nombre, "plaza"))
	var ubicacion := hogar
	var actividad := "descansar"
	var clave := "dia_libre_casa"

	if minutos >= 540 and minutos < 720:
		clave = "dia_libre_manana"
		actividad = "pasear"
		match nombre:
			"darven":
				ubicacion = "cuartel"
				actividad = "recorrer_alrededores"
			"narel":
				ubicacion = "archivo_real"
				actividad = "leer"
			"mara":
				ubicacion = hogar
				actividad = "ordenar_sus_espacios"
			"ivo":
				ubicacion = hogar
				actividad = "descansar"
			"nima":
				ubicacion = "casa_estudio"
				actividad = "revisar_apuntes"
			"abel", "liam":
				ubicacion = "castillo"
				actividad = "atender_asuntos_del_castillo"
			_:
				ubicacion = "plaza"
			_:
				actividad = "descansar"
	elif minutos >= 840 and minutos < 1020:
		clave = "dia_libre_tarde"
		actividad = "pasear"
		match nombre:
			"saira":
				ubicacion = "casa_comercio"
				actividad = "visitar_comerciantes"
			"narel", "nima":
				ubicacion = "casa_estudio"
				actividad = "visitar_estudio"
			"darven":
				ubicacion = "plaza"
				actividad = "descansar"
			"mara":
				ubicacion = "plaza"
				actividad = "pasear_sin_prisa"
			"ivo":
				ubicacion = "plaza"
				actividad = "descansar_y_saludar"
			"elian":
				ubicacion = hogar
				actividad = "descansar_del_trabajo"
			"bruna":
				ubicacion = hogar
				actividad = "revisar_sus_herramientas"
			"abel", "liam":
				ubicacion = "castillo"
				actividad = "organizar_asuntos_internos"
			_:
				ubicacion = "plaza"
	elif minutos >= 1020 and minutos < 1200:
		clave = "dia_libre_encuentro"
		ubicacion = "plaza"
		actividad = "conversar"
	elif minutos >= 1200:
		clave = "dia_libre_regreso"
		ubicacion = hogar
		# Ya regresaron a casa: este último bloque permite ver una tarea breve
		# y reconocible antes del descanso nocturno de las 21:00.
		match nombre:
			"elian":
				actividad = "preparar_comida"
			"bruna":
				actividad = "revisar_sus_herramientas"
			"darven":
				actividad = "revisar_su_equipo"
			"saira":
				actividad = "organizar_sus_registros"
			"narel":
				actividad = "leer"
			"mara":
				actividad = "ordenar_sus_espacios"
			"ivo":
				actividad = "descansar"
			"nima":
				actividad = "revisar_apuntes"
			_:
				actividad = "descansar"

	return {
		"clave": clave,
		"ubicacion_clave": ubicacion,
		"actividad_clave": actividad,
		"activo": true
	}


## Resuelve el evento comunitario para un día del ciclo y una fecha estacional.
## El evento estacional tiene prioridad sobre los eventos del quinto día.
static func obtener_evento_comunitario(
	dia_estacion: int,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	if dia_estacion == 1 and minutos >= 840 and minutos < 1200:
		return {
			"clave": "celebracion_estacional",
			"nombre": "Celebración de temporada",
			"ubicacion": "la Plaza",
			"actividad": "celebrar_el_cambio_de_estacion",
			"aviso": "Hoy los vecinos celebran el comienzo de una nueva estación en la plaza."
		}
	if dia_semana != 4:
		return {}
	if minutos >= 540 and minutos < 1020:
		return {
			"clave": "mercado_vecinal",
			"nombre": "Mercado Vecinal",
			"ubicacion": "la Plaza",
			"actividad": "visitar_el_mercado",
			"aviso": "Hoy hay mercado vecinal en la plaza de Torres."
		}
	if minutos >= 1020 and minutos < 1200:
		return {
			"clave": "comida_comunitaria",
			"nombre": "Comida comunitaria",
			"ubicacion": "la Plaza",
			"actividad": "compartir_comida_con_vecinos",
			"aviso": "Los vecinos se reúnen en la plaza para compartir comida."
		}
	return {}


## Calcula los minutos hasta el siguiente inicio válido del ciclo semanal.
## Devuelve cero cuando no existe un siguiente inicio en el ciclo de cinco días.
static func obtener_minutos_hasta_siguiente_rutina(
	rutinas_variant: Variant,
	dia_semana: int,
	minutos: int
) -> int:
	if not rutinas_variant is Array or (rutinas_variant as Array).is_empty():
		return 0
	var mejor := 5 * 1440
	var rutinas: Array = rutinas_variant
	for desplazamiento_dia in range(6):
		var dia_candidato := posmod(dia_semana + desplazamiento_dia, 5)
		for rutina_variant in rutinas:
			if not rutina_variant is Dictionary:
				continue
			var rutina := rutina_variant as Dictionary
			if not bool(rutina.get("activo", true)):
				continue
			if not coincide_dia(rutina.get("dias_semana", []), dia_candidato):
				continue
			var inicio := hora_a_minutos(rutina.get("hora_inicio", ""))
			var fin := hora_a_minutos(rutina.get("hora_fin", ""))
			if inicio < 0 or fin < 0 or inicio == fin:
				continue
			var candidato := desplazamiento_dia * 1440 + inicio
			if candidato <= minutos:
				continue
			mejor = mini(mejor, candidato - minutos)
	return mejor if mejor < 5 * 1440 else 0


## Traduce el catálogo de necesidades de una actividad a alivio por hora.
## Los pesos describen qué necesidades motivan la elección; las escalas
## mantienen la intensidad de satisfacción del sistema existente.
static func obtener_satisfaccion_necesidades(necesidades: Dictionary) -> Dictionary:
	var escalas := {
		"descanso": 2.0,
		"socializacion": 1.8,
		"diversion": 0.6,
		"seguridad": 0.8,
		"curiosidad": 1.8,
		"autonomia": 1.3
	}
	var satisfacciones: Dictionary = {}
	for clave_variant in necesidades:
		var clave := str(clave_variant).strip_edges().to_lower()
		if not escalas.has(clave):
			continue
		var peso := clampf(float(necesidades[clave_variant]), 0.0, 1.0)
		if peso > 0.0:
			satisfacciones[clave] = float(escalas[clave]) * peso
	return satisfacciones


## Sólo reconsidera ocio cuando una necesidad ya es urgente y la actividad
## actual apenas contribuye a aliviarla. Evita cambios por pequeñas oscilaciones.
## Evalúa el resultado de una actividad usando todas las necesidades que
## pretendía atender, no sólo la de mayor peso.
static func calcular_resultado_experiencia_actividad(
	necesidades_inicio: Dictionary,
	necesidades_finales: Dictionary,
	ponderaciones: Dictionary,
	escala: float = 25.0
) -> float:
	if escala <= 0.0:
		return 0.0
	var suma_ponderada := 0.0
	var peso_total := 0.0
	for clave_variant in ponderaciones:
		var clave := str(clave_variant).strip_edges().to_lower()
		if not ["descanso", "socializacion", "diversion", "seguridad", "curiosidad", "autonomia"].has(clave):
			continue
		if not necesidades_inicio.has(clave) or not necesidades_finales.has(clave):
			continue
		var peso := clampf(float(ponderaciones[clave_variant]), 0.0, 1.0)
		if peso <= 0.0:
			continue
		var mejora := clampf(
			(float(necesidades_inicio[clave]) - float(necesidades_finales[clave])) / escala,
			-1.0,
			1.0
		)
		suma_ponderada += mejora * peso
		peso_total += peso
	return clampf(suma_ponderada / peso_total, -1.0, 1.0) if peso_total > 0.0 else 0.0


## Reutiliza la decisión guardada salvo que haya cambiado el tramo o exista
## una reconsideración explícita por necesidades urgentes.
static func debe_reutilizar_decision_ocio(
	clave_coincide: bool,
	decision_valida: bool,
	reconsideracion_pendiente: bool
) -> bool:
	return clave_coincide and decision_valida and not reconsideracion_pendiente


## Impide cambiar de actividad mientras el NPC está ocupado o una ruta sigue
## ejecutándose, incluso si el indicador de tránsito quedó desincronizado.
static func bloquea_reconsideracion_ocio(
	en_transito: bool,
	ruta_en_ejecucion: bool,
	en_edificio: bool,
	puesto_ocupado: bool,
	dialogo_activo: bool,
	interaccion_social_activa: bool
) -> bool:
	return (
		en_transito
		or ruta_en_ejecucion
		or en_edificio
		or puesto_ocupado
		or dialogo_activo
		or interaccion_social_activa
	)


## Excluye temporalmente el lugar cuya ruta falló en la decisión autónoma
## vigente, pero permite volver a considerarlo en el siguiente intervalo.
static func destino_ocio_es_alternativa(
	ubicacion_candidata: String,
	ubicacion_fallida: String,
	clave_decision_actual: String,
	clave_decision_fallida: String
) -> bool:
	if ubicacion_fallida.strip_edges().is_empty():
		return true
	if clave_decision_actual != clave_decision_fallida:
		return true
	return ubicacion_candidata.strip_edges().to_lower() != ubicacion_fallida.strip_edges().to_lower()


## Sólo se aprende de una actividad cuando el NPC llegó al destino y permaneció
## allí el tiempo mínimo para tener una experiencia atribuible a esa actividad.
static func puede_aprender_experiencia_actividad(
	ubicacion_esperada: String,
	ubicacion_real: String,
	duracion_segundos: float,
	duracion_minima: float = 20.0
) -> bool:
	var esperada := ubicacion_esperada.strip_edges().to_lower()
	var real := ubicacion_real.strip_edges().to_lower()
	return (
		not esperada.is_empty()
		and esperada == real
		and duracion_segundos >= maxf(duracion_minima, 0.0)
	)


static func necesita_reconsiderar_ocio(
	necesidades_actuales: Dictionary,
	necesidades_actividad: Dictionary,
	umbral_urgencia: float = 85.0,
	peso_minimo: float = 0.5
) -> bool:
	for clave_variant in necesidades_actuales:
		var clave := str(clave_variant).strip_edges().to_lower()
		if not ["descanso", "socializacion", "diversion", "seguridad", "curiosidad", "autonomia"].has(clave):
			continue
		if float(necesidades_actuales[clave_variant]) < clampf(umbral_urgencia, 0.0, 100.0):
			continue
		var cobertura := clampf(float(necesidades_actividad.get(clave, 0.0)), 0.0, 1.0)
		if cobertura < clampf(peso_minimo, 0.0, 1.0):
			return true
	return false


## Respaldo semántico para actividades que no proceden del catálogo autónomo.
## Se evita interpretar cualquier tarea que empiece por "revisar" como seguridad:
## la necesidad correcta depende del objeto que el habitante está revisando.
static func obtener_satisfaccion_actividad(actividad: String) -> Dictionary:
	var texto := actividad.strip_edges().to_lower()
	var satisfacciones: Dictionary = {}
	if texto.contains("descans") or texto.contains("dorm") or texto.contains("sentarse"):
		satisfacciones["descanso"] = 2.0
	if (
		texto.contains("convers") or texto.contains("salud") or texto.contains("saludar")
		or texto.contains("compart") or texto.contains("historia") or texto.contains("amigos")
	):
		satisfacciones["socializacion"] = 1.8
		satisfacciones["diversion"] = 0.6
	if (
		texto.contains("notas") or texto.contains("observar") or texto.contains("leer")
		or texto.contains("investig") or texto.contains("informes") or texto.contains("apuntes")
		or texto.contains("documentos") or texto.contains("herramientas") or texto.contains("registros")
	):
		satisfacciones["curiosidad"] = 1.8
	if texto.contains("pasear") or texto.contains("visitar") or texto.contains("recorrer"):
		satisfacciones["autonomia"] = 1.3
		satisfacciones["diversion"] = 1.0
	if texto.contains("vigilar") or texto.contains("patrullar") or texto.contains("guardia"):
		satisfacciones["seguridad"] = 0.8
	return satisfacciones


## Permite asistir a eventos si la rutina está vacía o corresponde a un día libre.
static func puede_participar_en_evento(rutina: Dictionary) -> bool:
	if rutina.is_empty():
		return true
	var clave := str(rutina.get("clave", "")).strip_edges().to_lower()
	return clave.begins_with("dia_libre")


## Selecciona el horario provisional de Abel y Liam cuando aún no hay rutina propia.
static func seleccionar_rutina_respaldo_castillo(minutos: int) -> Dictionary:
	if minutos >= 480 and minutos < 1200:
		return {
			"clave": "salida_diurna_castillo",
			"ubicacion_clave": "plaza",
			"actividad_clave": "recorrer_torres",
			"activo": true
		}
	return {
		"clave": "regreso_nocturno_castillo",
		"ubicacion_clave": "castillo",
		"actividad_clave": "dormir",
		"activo": true
	}


## Obtiene un desplazamiento corto y estable para las actividades de ocio en la plaza.
## El mismo NPC, fecha y tramo siempre producen la misma posición.
static func obtener_desplazamiento_ocio(nombre: String, clave_dia: String, tramo: int) -> Vector2:
	var indice := absi(hash(nombre + "|" + clave_dia + "|" + str(tramo) + "|pos")) % DESPLAZAMIENTOS_OCIO.size()
	return DESPLAZAMIENTOS_OCIO[indice]


## Normaliza la estructura de las opciones de ocio sin consultar el mapa.
## La existencia de ubicaciones y la navegación se validan en NPCScheduleSystem.
static func normalizar_opciones_ocio(opciones: Array) -> Array:
	var normalizadas: Array = []
	for opcion_variant in opciones:
		if not opcion_variant is Dictionary:
			continue
		var opcion: Dictionary = (opcion_variant as Dictionary).duplicate(true)
		var actividad := str(opcion.get("id", "")).strip_edges().to_lower()
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
		if actividad.is_empty():
			continue
		opcion["id"] = actividad
		opcion["ubicacion_clave"] = ubicacion
		normalizadas.append(opcion)
	return normalizadas


## Catálogo estático de actividades de ocio disponibles por habitante.
## Sólo contiene datos: la selección y validación siguen en NPCScheduleSystem.
static func obtener_opciones_ocio_npc(nombre: String) -> Dictionary:
	var opciones_por_personaje: Dictionary = {
		"elian": [
			{"id":"acomodar_pedidos","ubicacion_clave":"panaderia","necesidades":{"autonomia":0.45,"curiosidad":0.25},"afinidad_rasgos":{"curiosidad":0.65},"coste":8.0},
			{"id":"conversar_con_vecinos","necesidades":{"socializacion":0.9,"diversion":0.3},"afinidad_rasgos":{"sociabilidad":0.85},"coste":5.0},
			{"id":"compartir_pan","ubicacion_clave":"panaderia","necesidades":{"socializacion":0.65,"diversion":0.7},"afinidad_rasgos":{"generosidad":0.85,"sociabilidad":0.65},"coste":8.0}
		],
		"bruna": [
			{"id":"revisar_herramientas","ubicacion_clave":"forja","necesidades":{"curiosidad":0.8,"autonomia":0.3},"afinidad_rasgos":{"curiosidad":0.7,"prudencia":0.7},"coste":8.0},
			{"id":"observar_trabajos","necesidades":{"curiosidad":0.55,"socializacion":0.2},"afinidad_rasgos":{"curiosidad":0.65},"coste":5.0},
			{"id":"descansar_un_rato","ubicacion_clave":"casa_bruna","necesidades":{"descanso":0.95,"diversion":0.2},"coste":2.0}
		],
		"darven": [
			{"id":"vigilar_plaza","necesidades":{"seguridad":0.8,"autonomia":0.25},"afinidad_rasgos":{"prudencia":0.8},"coste":5.0},
			{"id":"revisar_avisos","necesidades":{"curiosidad":0.6,"autonomia":0.2},"afinidad_rasgos":{"prudencia":0.65},"coste":4.0},
			{"id":"conversar_con_habitantes","necesidades":{"socializacion":0.8,"diversion":0.2},"afinidad_rasgos":{"sociabilidad":0.75},"coste":5.0}
		],
		"saira": [
			{"id":"saludar_comerciantes","necesidades":{"socializacion":0.8,"autonomia":0.25},"afinidad_rasgos":{"sociabilidad":0.85},"coste":5.0},
			{"id":"compartir_noticias","necesidades":{"socializacion":0.55,"curiosidad":0.6},"afinidad_rasgos":{"curiosidad":0.75,"sociabilidad":0.65},"coste":6.0},
			{"id":"escuchar_historias","necesidades":{"socializacion":0.7,"diversion":0.5},"afinidad_rasgos":{"sociabilidad":0.7},"coste":4.0}
		],
		"narel": [
			{"id":"tomar_notas","ubicacion_clave":"archivo_real","necesidades":{"curiosidad":0.95,"autonomia":0.2},"afinidad_rasgos":{"curiosidad":0.9},"coste":7.0},
			{"id":"observar_entorno","necesidades":{"curiosidad":0.8,"diversion":0.15},"afinidad_rasgos":{"curiosidad":0.8,"prudencia":0.6},"coste":5.0},
			{"id":"leer_apuntes","ubicacion_clave":"archivo_real","necesidades":{"curiosidad":0.75,"descanso":0.1},"afinidad_rasgos":{"curiosidad":0.85},"coste":3.0}
		],
		"mara": [
			{"id":"pasear_sin_prisa","necesidades":{"autonomia":0.75,"diversion":0.45},"afinidad_rasgos":{"independencia":0.8},"coste":4.0},
			{"id":"observar_la_plaza","necesidades":{"curiosidad":0.55,"seguridad":0.15},"afinidad_rasgos":{"prudencia":0.6},"coste":3.0},
			{"id":"visitar_un_puesto","ubicacion_clave":"casa_comercio","necesidades":{"diversion":0.65,"socializacion":0.35},"afinidad_rasgos":{"sociabilidad":0.55},"coste":6.0}
		],
		"ivo": [
			{"id":"descansar_y_saludar","ubicacion_clave":"plaza","necesidades":{"descanso":0.8,"socializacion":0.35},"afinidad_rasgos":{"sociabilidad":0.45},"coste":2.0},
			{"id":"sentarse_un_rato","ubicacion_clave":"vivienda_oeste_02","necesidades":{"descanso":0.95,"autonomia":0.2},"coste":1.0},
			{"id":"pasear_a_su_ritmo","necesidades":{"autonomia":0.65,"diversion":0.35},"afinidad_rasgos":{"independencia":0.75},"coste":3.0}
		],
		"nima": [
			{"id":"tomar_notas","necesidades":{"curiosidad":0.95,"autonomia":0.2},"afinidad_rasgos":{"curiosidad":0.9},"coste":7.0},
			{"id":"observar_fenomenos","ubicacion_clave":"casa_estudio","necesidades":{"curiosidad":0.9,"diversion":0.2},"afinidad_rasgos":{"curiosidad":0.85},"coste":5.0},
			{"id":"conversar_con_vecinos","necesidades":{"socializacion":0.65,"diversion":0.25},"afinidad_rasgos":{"sociabilidad":0.65},"coste":4.0}
		],
		"abel": [
			{"id":"revisar_asuntos","ubicacion_clave":"castillo","necesidades":{"seguridad":0.55,"autonomia":0.4},"afinidad_rasgos":{"prudencia":0.8},"coste":5.0},
			{"id":"leer_informes","ubicacion_clave":"castillo","necesidades":{"curiosidad":0.7,"autonomia":0.25},"afinidad_rasgos":{"curiosidad":0.65},"coste":4.0},
			{"id":"conversar_con_guardias","ubicacion_clave":"castillo","necesidades":{"socializacion":0.65,"seguridad":0.25},"afinidad_rasgos":{"sociabilidad":0.55},"coste":5.0}
		],
		"liam": [
			{"id":"ordenar_documentos","ubicacion_clave":"castillo","necesidades":{"curiosidad":0.45,"autonomia":0.35},"afinidad_rasgos":{"prudencia":0.65},"coste":4.0},
			{"id":"recorrer_el_castillo","ubicacion_clave":"castillo","necesidades":{"seguridad":0.5,"autonomia":0.4},"afinidad_rasgos":{"prudencia":0.7},"coste":5.0},
			{"id":"descansar_un_rato","necesidades":{"descanso":0.85,"diversion":0.15},"coste":2.0}
		]
	}
	return {"opciones": opciones_por_personaje.get(nombre, [])}

## Distribuye a los NPC en puntos fijos alrededor de un evento.
## La fecha se recibe ya resuelta para mantener la lectura del mundo fuera de esta regla.
static func obtener_desplazamiento_evento(
	nombre_npc: String,
	clave_evento: String,
	fecha: String
) -> Vector2:
	var firma := nombre_npc.strip_edges().to_lower() + "|" + clave_evento + "|" + fecha
	var indice := posmod(hash(firma), POSICIONES_EVENTO.size())
	return POSICIONES_EVENTO[indice]

## Decide si un NPC disponible cubre el puesto del mercado en esta franja.
## No consulta nodos ni modifica la rutina: sólo evalúa las entradas recibidas.
static func debe_asignar_turno_comercio(
	nombre_npc: String,
	rutina_actual: Dictionary,
	dia_semana: int,
	minutos: int
) -> bool:
	const VENDEDORES: Array[String] = ["bruna", "elian", "darven", "narel", "nima", "mara", "ivo"]
	const INICIO_TURNO := 9 * 60
	const CAMBIO_TURNO := 14 * 60
	const FIN_TURNO := 18 * 60

	if minutos < INICIO_TURNO or minutos >= FIN_TURNO:
		return false
	if nombre_npc == "saira" or not VENDEDORES.has(nombre_npc):
		return false

	# No apartar a nadie de un oficio, guardia, investigación o compromiso.
	var clave_actual := str(rutina_actual.get("clave", "")).strip_edges().to_lower()
	var actividad_actual := str(rutina_actual.get("actividad_clave", "")).strip_edges().to_lower()
	var actividad_libre := (
		rutina_actual.is_empty()
		or clave_actual.begins_with("dia_libre")
		or actividad_actual.contains("descans")
		or actividad_actual.contains("pase")
		or actividad_actual.contains("convers")
		or actividad_actual.contains("visitar")
		or actividad_actual.contains("saludar")
		or actividad_actual.contains("volver")
	)
	if not actividad_libre:
		return false
	if (
		clave_actual.begins_with("evento_")
		or clave_actual == "mercado_vecinal"
		or clave_actual == "celebracion_estacional"
		or clave_actual.begins_with("invitacion_")
		or clave_actual.begins_with("encuentro_")
	):
		return false

	var franja := 0 if minutos < CAMBIO_TURNO else 1
	var inicio := posmod(dia_semana * 2 + franja * 3, VENDEDORES.size())
	var asignados: Array[String] = [
		VENDEDORES[inicio],
		VENDEDORES[posmod(inicio + 1, VENDEDORES.size())]
	]
	return asignados.has(nombre_npc)

## Evalúa una invitación sin modificar el estado persistente ni el NPC.
## La capa llamadora decide si debe guardar la caducidad o aplicar metadatos.
static func evaluar_invitacion_npc(
	invitacion: Dictionary,
	anio_actual: int,
	dia_actual: int,
	minutos: int
) -> Dictionary:
	var anio_objetivo := int(invitacion.get("anio", -1))
	var dia_objetivo := int(invitacion.get("dia", -1))
	if anio_actual > anio_objetivo or (anio_actual == anio_objetivo and dia_actual > dia_objetivo):
		return {"caducada": true}

	if (
		anio_objetivo != anio_actual
		or dia_objetivo != dia_actual
		or str(invitacion.get("estado", "")) != "aceptada"
	):
		return {}

	var hora_inicio := float(invitacion.get("hora_inicio", 17.0))
	var hora_fin := float(invitacion.get("hora_fin", 19.0))
	var hora_actual := float(minutos) / 60.0
	if hora_actual < hora_inicio or hora_actual >= hora_fin:
		return {}

	return {
		"activa": true,
		"ubicacion_clave": str(invitacion.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
	}


## Evalúa los requisitos narrativos y relacionales del encuentro de Mara, Ivo y Nima.
## Recibe progreso y relaciones ya consultados; no accede a servicios ni modifica datos.
static func cumple_requisitos_encuentro_trio(
	progreso: Dictionary,
	relaciones: Array[Dictionary]
) -> bool:
	var apoyo: Variant = progreso.get("mara_ivo_apoyo", {})
	var investigacion: Variant = progreso.get("nima_ivo_investigacion", {})
	if not apoyo is Dictionary or not investigacion is Dictionary:
		return false
	if (
		int((apoyo as Dictionary).get("etapa", 0)) < 1
		or int((investigacion as Dictionary).get("etapa", 0)) < 1
		or relaciones.size() != 3
	):
		return false

	for relacion in relaciones:
		if int(relacion.get("interacciones", 0)) < 1:
			return false
		var cercania := (
			float(relacion.get("amistad", 0.0))
			+ float(relacion.get("confianza", 0.0))
			+ float(relacion.get("afecto", 0.0))
			+ float(relacion.get("colaboracion", 0.0))
		)
		if cercania < 0.5 or float(relacion.get("tension", 0.0)) >= 4.0:
			return false
	return true

static func seleccionar_objetivo_mirada(
	posicion_actual: Vector2,
	candidatos: Array[Dictionary],
	radio: float = 128.0,
	distancia_minima: float = 24.0
) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_distancia := maxf(radio, distancia_minima)
	for candidato in candidatos:
		var posicion: Variant = candidato.get("posicion", null)
		if not posicion is Vector2 or not bool(candidato.get("moviendo", false)):
			continue
		var distancia := posicion_actual.distance_to(posicion)
		if distancia < maxf(distancia_minima, 0.0) or distancia > mejor_distancia:
			continue
		mejor_distancia = distancia
		mejor = candidato
	return mejor
