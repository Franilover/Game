extends Node2D
class_name OmnisiaStoryBase

signal hito_activado(identificador: String)
signal capitulo_completado(identificador: String)

var _capitulo_id := ""
## Base reutilizable para capítulos lineales de Omnisia.
## Centraliza módulos arquitectónicos, colisiones y utilería reutilizada.

const MODULO_MURO: Texture2D = preload("res://assets/art/kingdom/Omnisia/edificios/Base.png")
const EDIFICIO_ROTO: Texture2D = preload("res://assets/art/kingdom/Omnisia/edificios/Edificio_roto.png")
const CASA_TORRES: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Casa.png")
const PUERTA_TORRES: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Puerta.png")
const ARBOL: Texture2D = preload("res://assets/art/props/Árbol.png")
const PIEDRA_GRANDE: Texture2D = preload("res://assets/art/props/Piedra Grande.png")
const PIEDRA_MEDIANA: Texture2D = preload("res://assets/art/props/Piedra Mediana.png")
const PIEDRA_PEQUENA: Texture2D = preload("res://assets/art/props/Piedra Pequeña.png")
const POSTE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Poste.png")

const MODULO_ANCHO := 32.0
const MODULO_ALTO := 48.0


func configurar_capitulo(
	identificador: String,
	titulo: String,
	objetivo: String,
	hitos: Array[String] = []
) -> void:
	_capitulo_id = identificador.strip_edges()
	if _capitulo_id.is_empty():
		return
	var historia: Dictionary = _obtener_estado_historia()
	var capitulos: Dictionary = historia.get("capitulos", {})
	var capitulo: Dictionary = capitulos.get(_capitulo_id, {})
	if capitulo.is_empty():
		var hitos_iniciales: Dictionary = {}
		for hito in hitos:
			hitos_iniciales[hito] = false
		capitulo = {
			"titulo": titulo,
			"objetivo": objetivo,
			"estado": "iniciado",
			"hitos": hitos_iniciales
		}
	else:
		capitulo["titulo"] = titulo
		capitulo["objetivo"] = objetivo
		var hitos_guardados: Dictionary = capitulo.get("hitos", {})
		for hito in hitos:
			if not hitos_guardados.has(hito):
				hitos_guardados[hito] = false
		capitulo["hitos"] = hitos_guardados
	capitulos[_capitulo_id] = capitulo
	historia["capitulo_actual"] = _capitulo_id
	historia["capitulos"] = capitulos
	GameState.world_state.flags["omnisia_historia_estado"] = historia


func registrar_hito(identificador: String) -> bool:
	if _capitulo_id.is_empty() or identificador.is_empty():
		return false
	var historia: Dictionary = _obtener_estado_historia()
	var capitulos: Dictionary = historia.get("capitulos", {})
	var capitulo: Dictionary = capitulos.get(_capitulo_id, {})
	if capitulo.is_empty() or str(capitulo.get("estado", "")) == "completado":
		return false
	var hitos: Dictionary = capitulo.get("hitos", {})
	if bool(hitos.get(identificador, false)):
		return false
	hitos[identificador] = true
	capitulo["hitos"] = hitos
	capitulos[_capitulo_id] = capitulo
	historia["capitulos"] = capitulos
	GameState.world_state.flags["omnisia_historia_estado"] = historia
	hito_activado.emit(identificador)
	return true


func hito_esta_completado(identificador: String) -> bool:
	var historia: Dictionary = _obtener_estado_historia()
	var capitulos: Dictionary = historia.get("capitulos", {})
	var capitulo: Dictionary = capitulos.get(_capitulo_id, {})
	var hitos: Dictionary = capitulo.get("hitos", {})
	return bool(hitos.get(identificador, false))


func completar_capitulo() -> bool:
	if _capitulo_id.is_empty():
		return false
	var historia: Dictionary = _obtener_estado_historia()
	var capitulos: Dictionary = historia.get("capitulos", {})
	var capitulo: Dictionary = capitulos.get(_capitulo_id, {})
	if capitulo.is_empty() or str(capitulo.get("estado", "")) == "completado":
		return false
	capitulo["estado"] = "completado"
	capitulos[_capitulo_id] = capitulo
	historia["capitulos"] = capitulos
	GameState.world_state.flags["omnisia_historia_estado"] = historia
	capitulo_completado.emit(_capitulo_id)
	return true


func obtener_estado_capitulo() -> Dictionary:
	var historia: Dictionary = _obtener_estado_historia()
	var capitulos: Dictionary = historia.get("capitulos", {})
	var capitulo: Dictionary = capitulos.get(_capitulo_id, {})
	return capitulo.duplicate(true)


func _obtener_estado_historia() -> Dictionary:
	if not is_instance_valid(GameState):
		return {}
	var estado: Variant = GameState.world_state.flags.get("omnisia_historia_estado", {})
	return (estado as Dictionary).duplicate(true) if estado is Dictionary else {}


func crear_hito_area(identificador: String, posicion: Vector2, tamano: Vector2 = Vector2(96, 96)) -> Area2D:
	var marcador := Marker2D.new()
	marcador.name = "Hito_" + identificador
	marcador.position = posicion
	add_child(marcador)
	var area := Area2D.new()
	area.name = "Activador_" + identificador
	area.position = posicion
	area.collision_layer = 0
	area.collision_mask = 1
	var forma := RectangleShape2D.new()
	forma.size = tamano
	var colision := CollisionShape2D.new()
	colision.shape = forma
	area.add_child(colision)
	area.body_entered.connect(_al_entrar_hito.bind(identificador))
	add_child(area)
	return area


func _al_entrar_hito(cuerpo: Node2D, identificador: String) -> void:
	if is_instance_valid(cuerpo) and cuerpo.is_in_group("player"):
		registrar_hito(identificador)


func crear_edificio_abandonado(
	identificador: String,
	posicion: Vector2,
	escala: float = 3.0,
	tinte: Color = Color(0.62, 0.59, 0.55, 1.0)
) -> Node2D:
	var edificio := Node2D.new()
	edificio.name = identificador
	edificio.position = posicion
	add_child(edificio)

	var fachada := Sprite2D.new()
	fachada.name = "FachadaReutilizada"
	fachada.texture = CASA_TORRES
	fachada.scale = Vector2.ONE * escala
	fachada.modulate = tinte
	fachada.z_index = 4
	edificio.add_child(fachada)

	var colision := StaticBody2D.new()
	colision.name = "ColisionEdificio"
	colision.position = Vector2(0.0, 8.0 * escala)
	var forma := RectangleShape2D.new()
	forma.size = Vector2(42.0 * escala, 28.0 * escala)
	var forma_colision := CollisionShape2D.new()
	forma_colision.shape = forma
	colision.add_child(forma_colision)
	edificio.add_child(colision)
	return edificio



func crear_edificio_roto(
	identificador: String,
	posicion: Vector2,
	escala: float = 3.0,
	tinte: Color = Color(0.68, 0.64, 0.58, 1.0)
) -> Node2D:
	var edificio := Node2D.new()
	edificio.name = identificador
	edificio.position = posicion
	add_child(edificio)

	var fachada := Sprite2D.new()
	fachada.name = "FachadaDerruida"
	fachada.texture = EDIFICIO_ROTO
	fachada.scale = Vector2.ONE * escala
	fachada.modulate = tinte
	fachada.z_index = 4
	edificio.add_child(fachada)

	var colision := StaticBody2D.new()
	colision.name = "ColisionEdificio"
	colision.position = Vector2(0.0, 9.0 * escala)
	var forma := RectangleShape2D.new()
	forma.size = Vector2(32.0 * escala, 20.0 * escala)
	var forma_colision := CollisionShape2D.new()
	forma_colision.shape = forma
	colision.add_child(forma_colision)
	edificio.add_child(colision)
	return edificio


func crear_muro_ruina(
	identificador: String,
	posicion: Vector2,
	columnas: int,
	filas: int = 1,
	escala: float = 1.0,
	huecos: Array[int] = []
) -> Node2D:
	var muro := Node2D.new()
	muro.name = identificador
	muro.position = posicion
	add_child(muro)

	for fila in range(maxi(filas, 1)):
		for columna in range(maxi(columnas, 1)):
			var indice := fila * columnas + columna
			if huecos.has(indice):
				continue
			var bloque := Sprite2D.new()
			bloque.name = "Modulo_%02d" % indice
			bloque.texture = MODULO_MURO
			bloque.position = Vector2(
				(columna - (columnas - 1) * 0.5) * MODULO_ANCHO * escala * 1.5,
				(fila - (filas - 1) * 0.5) * MODULO_ALTO * escala * 1.5
			)
			bloque.scale = Vector2.ONE * escala * 1.5
			bloque.modulate = Color(0.78, 0.76, 0.72, 1.0)
			bloque.z_index = 3
			muro.add_child(bloque)

			var cuerpo := StaticBody2D.new()
			cuerpo.name = "Colision_%02d" % indice
			cuerpo.position = bloque.position
			var forma := RectangleShape2D.new()
			forma.size = Vector2(27.0 * escala * 1.5, 39.0 * escala * 1.5)
			var colision := CollisionShape2D.new()
			colision.shape = forma
			cuerpo.add_child(colision)
			muro.add_child(cuerpo)
	return muro


func crear_puerta_caida(identificador: String, posicion: Vector2, escala: float = 1.8) -> Sprite2D:
	var puerta := Sprite2D.new()
	puerta.name = identificador
	puerta.texture = PUERTA_TORRES
	puerta.position = posicion
	puerta.scale = Vector2.ONE * escala
	puerta.rotation = -0.72
	puerta.modulate = Color(0.58, 0.48, 0.39, 1.0)
	puerta.z_index = 5
	add_child(puerta)
	return puerta


func crear_escombro(
	identificador: String,
	textura: Texture2D,
	posicion: Vector2,
	escala: float = 1.0,
	rotacion: float = 0.0
) -> Sprite2D:
	var escombro := Sprite2D.new()
	escombro.name = identificador
	escombro.texture = textura
	escombro.position = posicion
	escombro.scale = Vector2.ONE * escala
	escombro.rotation = rotacion
	escombro.modulate = Color(0.72, 0.70, 0.67, 1.0)
	escombro.z_index = 5
	add_child(escombro)
	return escombro


func crear_arbol_reclamado(identificador: String, posicion: Vector2, escala: float = 2.0) -> Sprite2D:
	var arbol := Sprite2D.new()
	arbol.name = identificador
	arbol.texture = ARBOL
	arbol.position = posicion
	arbol.scale = Vector2.ONE * escala
	arbol.modulate = Color(0.58, 0.63, 0.52, 1.0)
	arbol.z_index = 2
	add_child(arbol)
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "ColisionTronco"
	cuerpo.position = Vector2(0.0, 7.0)
	var forma := RectangleShape2D.new()
	forma.size = Vector2(8.0, 6.0)
	var colision := CollisionShape2D.new()
	colision.shape = forma
	cuerpo.add_child(colision)
	arbol.add_child(cuerpo)
	return arbol


func crear_poste_apagado(identificador: String, posicion: Vector2) -> Sprite2D:
	var poste := Sprite2D.new()
	poste.name = identificador
	poste.texture = POSTE
	poste.position = posicion
	poste.scale = Vector2(3.0, 3.0)
	poste.modulate = Color(0.58, 0.53, 0.43, 1.0)
	poste.z_index = 6
	add_child(poste)
	return poste


func crear_limite_fisico(identificador: String, posicion: Vector2, tamano: Vector2) -> StaticBody2D:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = identificador
	cuerpo.position = posicion
	var forma := RectangleShape2D.new()
	forma.size = tamano
	var colision := CollisionShape2D.new()
	colision.shape = forma
	cuerpo.add_child(colision)
	add_child(cuerpo)
	return cuerpo


func crear_marcador_historia(identificador: String, posicion: Vector2) -> Marker2D:
	var marcador := Marker2D.new()
	marcador.name = identificador
	marcador.position = posicion
	add_child(marcador)
	return marcador
