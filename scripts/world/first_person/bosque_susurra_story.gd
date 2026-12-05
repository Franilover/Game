extends Node3D
class_name BosqueSusurraStory

## Primera entrega jugable de la historia. Las pistas usan el interactuable 3D compartido.

const PISTAS := ["Grabadora", "Huellas", "Fotografia"]

var _pistas: Dictionary = {}
var _amenaza: Node3D
var _jugador: Node3D
var _tiempo: float = 0.0
var _aviso_amenaza: bool = false
var _historia_finalizada: bool = false


func _ready() -> void:
	_amenaza = get_node_or_null("Amenaza")
	_jugador = get_node_or_null("Jugador")
	for pista_id in PISTAS:
		var pista := get_node_or_null(pista_id)
		if is_instance_valid(pista) and pista.has_signal("activado"):
			pista.connect("activado", _al_descubrir_pista.bind(pista_id))
	Events.notification_pushed.emit("EL BOSQUE QUE ESCUCHA · La señal se perdió hace veinte minutos. Encuentra de dónde viene.")
	Events.notification_pushed.emit("Busca objetos extraños. V interactúa · F10 abandona la historia.")


func _process(delta: float) -> void:
	if _pistas.is_empty() or _historia_finalizada or not is_instance_valid(_amenaza):
		return
	_tiempo += delta
	_amenaza.visible = true
	var avance := clampf((_tiempo - 2.0) / 45.0, 0.0, 1.0)
	_amenaza.position.z = lerpf(-25.0, -13.0, avance)
	_amenaza.position.x = sin(_tiempo * 0.42) * 1.4
	if is_instance_valid(_jugador) and not _aviso_amenaza and _jugador.global_position.distance_to(_amenaza.global_position) < 9.0:
		_aviso_amenaza = true
		Events.notification_pushed.emit("Has oído pasos detrás de ti. No hay nadie en el sendero.")


func _al_descubrir_pista(_objeto: Node, _jugador_interactor: Node, pista_id: String) -> void:
	if _pistas.has(pista_id):
		return
	_pistas[pista_id] = true
	match pista_id:
		"Grabadora":
			Events.notification_pushed.emit("La grabadora repite una voz que pide ayuda. La voz tiene tu mismo tono.")
		"Huellas":
			Events.notification_pushed.emit("Las huellas rodean el claro. Todas empiezan donde estás parado.")
		"Fotografia":
			Events.notification_pushed.emit("En la fotografía apareces frente a este árbol. La imagen parece recién tomada.")
	if _pistas.size() >= PISTAS.size():
		_historia_finalizada = true
		GameState.world_state.flags["historia_bosque_completada"] = true
		if is_instance_valid(_amenaza) and is_instance_valid(_jugador):
			_amenaza.visible = true
			_amenaza.global_position = _jugador.global_position + _jugador.global_basis.z * 2.2
		Events.notification_pushed.emit("La figura ya no está entre los árboles. Ahora está justo detrás de ti. F10 para volver a Historias.")
