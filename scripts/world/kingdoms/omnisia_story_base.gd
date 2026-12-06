extends Node2D
class_name OmnisiaStoryBase
## Base reutilizable para capítulos lineales de Omnisia.
## Centraliza módulos arquitectónicos, colisiones y utilería reutilizada.

const MODULO_MURO: Texture2D = preload("res://assets/art/kingdom/Omnisia/edificios/Base.png")
const CASA_TORRES: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Casa.png")
const PUERTA_TORRES: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Puerta.png")
const ARBOL: Texture2D = preload("res://assets/art/props/Árbol.png")
const PIEDRA_GRANDE: Texture2D = preload("res://assets/art/props/Piedra Grande.png")
const PIEDRA_MEDIANA: Texture2D = preload("res://assets/art/props/Piedra Mediana.png")
const PIEDRA_PEQUENA: Texture2D = preload("res://assets/art/props/Piedra Pequeña.png")
const POSTE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Poste.png")

const MODULO_ANCHO := 32.0
const MODULO_ALTO := 48.0


func crear_edificio_abandonado(
	identificador: String,
	posicion: Vector2,
	escala: float = 2.2,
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
				(columna - (columnas - 1) * 0.5) * MODULO_ANCHO * escala,
				(fila - (filas - 1) * 0.5) * MODULO_ALTO * escala
			)
			bloque.scale = Vector2.ONE * escala
			bloque.modulate = Color(0.78, 0.76, 0.72, 1.0)
			bloque.z_index = 3
			muro.add_child(bloque)

			var cuerpo := StaticBody2D.new()
			cuerpo.name = "Colision_%02d" % indice
			cuerpo.position = bloque.position
			var forma := RectangleShape2D.new()
			forma.size = Vector2(27.0 * escala, 39.0 * escala)
			var colision := CollisionShape2D.new()
			colision.shape = forma
			cuerpo.add_child(colision)
			muro.add_child(cuerpo)
	return muro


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
