extends RefCounted
class_name DialogueSession

## Estado independiente de una conversación. No contiene nodos ni controla la UI.
enum Estado {
	CERRADA,
	ACTIVA,
	PAUSADA
}

var _estado: Estado = Estado.CERRADA
var _fuente_ref: WeakRef = null

var personaje_id: String = ""
var contexto: Dictionary = {}
var datos_dialogo: Dictionary = {}
var indice_linea: int = 0
var cantidad_lineas: int = 0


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
	_estado = Estado.ACTIVA
	return true


func esta_abierta() -> bool:
	return _estado == Estado.ACTIVA or _estado == Estado.PAUSADA


func esta_activa() -> bool:
	return _estado == Estado.ACTIVA


func esta_pausada() -> bool:
	return _estado == Estado.PAUSADA


func obtener_estado() -> Estado:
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
	return true
