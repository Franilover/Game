extends RefCounted
class_name DialogueSession

## Estado independiente de una conversación. No contiene nodos ni controla la UI.
enum Estado {
	CERRADA,
	ACTIVA,
	PAUSADA
}

var _estado: int = Estado.CERRADA
var _fuente_ref: WeakRef = null

var personaje_id: String = ""
var contexto: Dictionary = {}
var datos_dialogo: Dictionary = {}
var indice_linea: int = 0
var cantidad_lineas: int = 0



## Etapas de interacción; la vista concreta sigue perteneciendo a DialogueSystem.
enum Etapa {
	DIALOGO,
	MENU_PRINCIPAL,
	SUBMENU_PREGUNTAR,
	SUBMENU_HABLAR,
	REACCION_NPC,
	ACCION_PENDIENTE
}

var etapa: int = Etapa.DIALOGO
var historial_interacciones: Array[Dictionary] = []
var _siguiente_turno: int = 1
const MAX_INTERACCIONES_REGISTRADAS := 32
const MAX_CARACTERES_RESUMEN_INTERACCION := 280


func establecer_etapa(nueva_etapa: int) -> bool:
	if not esta_activa() or nueva_etapa < Etapa.DIALOGO or nueva_etapa > Etapa.ACCION_PENDIENTE:
		return false
	etapa = nueva_etapa
	return true


func registrar_intercambio(
	categoria: String,
	clave: String,
	texto_jugador: String,
	texto_npc: String,
	despedida: bool = false
) -> bool:
	if not esta_activa():
		return false
	var jugador := texto_jugador.strip_edges()
	var npc := texto_npc.strip_edges()
	if jugador.is_empty() or npc.is_empty():
		return false
	historial_interacciones.append({
		"turno": _siguiente_turno,
		"categoria": categoria.strip_edges(),
		"clave": clave.strip_edges(),
		"jugador": jugador,
		"npc": npc,
		"despedida": despedida
	})
	_siguiente_turno += 1
	while historial_interacciones.size() > MAX_INTERACCIONES_REGISTRADAS:
		historial_interacciones.pop_front()
	etapa = Etapa.REACCION_NPC
	return true


## Resumen acotado para persistir continuidad entre encuentros sin guardar la UI.
func obtener_resumen_interacciones(limite: int = 8) -> Dictionary:
	var cantidad := maxi(0, limite)
	var inicio := maxi(0, historial_interacciones.size() - cantidad)
	var recientes: Array[Dictionary] = []
	for indice in range(inicio, historial_interacciones.size()):
		var intercambio := historial_interacciones[indice].duplicate(true)
		for campo in ["jugador", "npc"]:
			var texto := str(intercambio.get(campo, ""))
			if texto.length() > MAX_CARACTERES_RESUMEN_INTERACCION:
				intercambio[campo] = texto.substr(0, MAX_CARACTERES_RESUMEN_INTERACCION - 3) + "..."
		recientes.append(intercambio)
	return {
		"cantidad_total": maxi(0, _siguiente_turno - 1),
		"interacciones": recientes,
		"etapa_final": etapa
	}


func actualizar_lineas(nuevas_lineas: Array[Dictionary]) -> bool:
	if not esta_activa() or nuevas_lineas.is_empty():
		return false
	datos_dialogo["lineas"] = nuevas_lineas.duplicate(true)
	cantidad_lineas = nuevas_lineas.size()
	indice_linea = mini(indice_linea, cantidad_lineas - 1)
	return true


func iniciar(
	fuente_npc: Object,
	nuevo_personaje_id: String,
	nuevo_contexto: Dictionary,
	nuevos_datos_dialogo: Dictionary,
	nueva_cantidad_lineas: int
) -> bool:
	if esta_abierta() or nueva_cantidad_lineas <= 0:
		return false

	_fuente_ref = weakref(fuente_npc) if fuente_npc != null and is_instance_valid(fuente_npc) else null
	personaje_id = nuevo_personaje_id.strip_edges()
	contexto = nuevo_contexto.duplicate(true)
	datos_dialogo = nuevos_datos_dialogo.duplicate(true)
	indice_linea = 0
	cantidad_lineas = nueva_cantidad_lineas
	etapa = Etapa.DIALOGO
	historial_interacciones.clear()
	_siguiente_turno = 1
	_estado = Estado.ACTIVA
	return true


func esta_abierta() -> bool:
	return _estado == Estado.ACTIVA or _estado == Estado.PAUSADA


func esta_activa() -> bool:
	return _estado == Estado.ACTIVA


func esta_pausada() -> bool:
	return _estado == Estado.PAUSADA


func obtener_estado() -> int:
	return _estado


func obtener_fuente() -> Object:
	if _fuente_ref == null:
		return null
	var referencia: Variant = _fuente_ref.get_ref()
	return referencia as Object if referencia is Object and is_instance_valid(referencia) else null


func actualizar_progreso(nuevo_indice: int, nuevo_total: int = -1) -> bool:
	if not esta_activa():
		return false
	var total := cantidad_lineas if nuevo_total <= 0 else nuevo_total
	if total <= 0 or nuevo_indice < 0 or nuevo_indice >= total:
		return false
	indice_linea = nuevo_indice
	cantidad_lineas = total
	return true


func pausar() -> bool:
	if not esta_activa():
		return false
	_estado = Estado.PAUSADA
	return true


func reanudar() -> bool:
	if not esta_pausada():
		return false
	_estado = Estado.ACTIVA
	return true


func finalizar() -> bool:
	if not esta_abierta():
		return false
	_estado = Estado.CERRADA
	_fuente_ref = null
	personaje_id = ""
	contexto.clear()
	datos_dialogo.clear()
	indice_linea = 0
	cantidad_lineas = 0
	etapa = Etapa.DIALOGO
	historial_interacciones.clear()
	_siguiente_turno = 1
	return true
