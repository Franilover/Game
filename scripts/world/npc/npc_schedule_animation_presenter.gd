extends RefCounted
class_name NPCScheduleAnimationPresenter

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")

var _obtener_muebles_por_tokens: Callable = Callable()
var _es_ubicacion_hogar: Callable = Callable()
var _obtener_npcs_torres: Callable = Callable()
var _obtener_jugador_mirada: Callable = Callable()


func configurar(
	obtener_muebles_por_tokens: Callable,
	es_ubicacion_hogar: Callable,
	obtener_npcs_torres: Callable,
	obtener_jugador_mirada: Callable
) -> void:
	_obtener_muebles_por_tokens = obtener_muebles_por_tokens
	_es_ubicacion_hogar = es_ubicacion_hogar
	_obtener_npcs_torres = obtener_npcs_torres
	_obtener_jugador_mirada = obtener_jugador_mirada


static func resolver_actividad_animacion_interior(
	actividad_actual: String,
	actividad_reservada: String,
	puesto_en_uso: bool
) -> String:
	if puesto_en_uso and not actividad_reservada.strip_edges().is_empty():
		return actividad_reservada.strip_edges().to_lower()
	return actividad_actual.strip_edges().to_lower()


static func actividad_usa_puesto_de_trabajo(actividad: String) -> bool:
	var texto := actividad.strip_edges().to_lower()
	for token in ["leer", "nota", "estudi", "investig", "hornear", "cocinar", "preparar", "forj", "herramient", "trabaj", "limpiar", "ordenar", "revisar", "organizar", "cuidar", "reparar", "comerci", "comprar", "atender"]:
		if texto.contains(token):
			return true
	return false


static func buscar_mueble_reservado(npc: Creature, muebles: Array[Sprite2D]) -> Sprite2D:
	if not is_instance_valid(npc):
		return null
	var posicion_reservada: Variant = null
	if npc.has_meta("rutina_puesto_interior_mueble_posicion"):
		posicion_reservada = npc.get_meta("rutina_puesto_interior_mueble_posicion")
	if posicion_reservada is Vector2:
		for mueble in muebles:
			if is_instance_valid(mueble) and mueble.position.distance_to(posicion_reservada as Vector2) <= 1.0:
				return mueble
	return muebles[0] if not muebles.is_empty() else null


func _muebles_en_contenedor(contenedor: Node, tokens: Array) -> Array[Sprite2D]:
	var encontrados: Array[Sprite2D] = []
	if not _obtener_muebles_por_tokens.is_valid():
		return encontrados
	var resultado: Variant = _obtener_muebles_por_tokens.call(contenedor, tokens)
	if not resultado is Array:
		return encontrados
	for elemento in resultado as Array:
		if elemento is Sprite2D:
			encontrados.append(elemento as Sprite2D)
	return encontrados


func _es_hogar(edificio_id: String) -> bool:
	return _es_ubicacion_hogar.is_valid() and bool(_es_ubicacion_hogar.call(edificio_id))


func actualizar_animacion_actividad_interior(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	if (
		npc.get_meta("rutina_en_transito", false) == true
		or npc.get_meta("animacion_panaderia_activa", false) == true
		or npc.get_meta("cinematica_npc_activa", false) == true
		or npc.get_meta("_conversacion_ambiental_activa", false) == true
		or npc.get_meta("dialogo_rutina_pausada", false) == true
	):
		detener_animacion_actividad_interior(npc)
		return
	var actividad := str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))).to_lower()
	actividad = resolver_actividad_animacion_interior(
		actividad,
		str(npc.get_meta("rutina_paseo_interior_actividad", "")),
		bool(npc.get_meta("rutina_puesto_interior_en_uso", false))
	)
	var postura_actual := str(npc.get_meta("postura_npc", ""))
	var clave_animacion := actividad + "|" + postura_actual
	if npc.get_meta("animacion_actividad_interior_activa", false) == true:
		if str(npc.get_meta("animacion_actividad_interior_clave", "")) == clave_animacion:
			return
		detener_animacion_actividad_interior(npc)
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_actividad_interior_activa", true)
	npc.set_meta("animacion_actividad_interior_clave", clave_animacion)
	npc.set_meta("animacion_actividad_interior_posicion", sprite.position)
	npc.set_meta("animacion_actividad_interior_rotacion", sprite.rotation)
	npc.set_meta("animacion_actividad_interior_escala", sprite.scale)
	var tween := npc.create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	var postura := str(npc.get_meta("postura_npc", ""))
	if postura == "dormir" or postura == "sentado":
		var padre := npc.get_parent()
		var tokens := ["cama", "litera"] if postura == "dormir" else ["silla", "asiento"]
		var muebles_objetivo := _muebles_en_contenedor(padre, tokens)
		var mueble_objetivo: Sprite2D = null
		var posicion_mueble_reservado: Variant = npc.get_meta("rutina_puesto_interior_mueble_posicion", null)
		for mueble_candidato in muebles_objetivo:
			if not is_instance_valid(mueble_candidato):
				continue
			if posicion_mueble_reservado is Vector2 and mueble_candidato.position.distance_to(posicion_mueble_reservado as Vector2) <= 1.0:
				mueble_objetivo = mueble_candidato
				break
		if not is_instance_valid(mueble_objetivo) and not muebles_objetivo.is_empty():
			mueble_objetivo = muebles_objetivo[0]
		var destino_sprite := sprite.position
		if is_instance_valid(mueble_objetivo):
			destino_sprite = mueble_objetivo.position - npc.position
			destino_sprite.y -= 5.0 if postura == "sentado" else 0.0
		var origen_sprite := sprite.position
		tween.tween_property(sprite, "position", origen_sprite + Vector2(0.0, -10.0), 0.16)
		tween.tween_property(sprite, "position", destino_sprite, 0.18)
		tween.tween_callback(Callable(self, "_iniciar_idle_postura_npc").bind(npc, sprite, postura, destino_sprite))
	elif actividad_usa_puesto_de_trabajo(actividad):
		var edificio_actual := str(npc.get_meta("rutina_edificio_id", ""))
		var preferencias_trabajo: Array[String] = (
			NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar(actividad)
			if _es_hogar(edificio_actual)
			else NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad(actividad)
		)
		var muebles_trabajo := _muebles_en_contenedor(npc.get_parent(), preferencias_trabajo)
		var mueble_trabajo: Sprite2D = buscar_mueble_reservado(npc, muebles_trabajo)
		var destino_trabajo := sprite.position
		if is_instance_valid(mueble_trabajo):
			destino_trabajo = mueble_trabajo.position - npc.position + Vector2(0.0, -5.0)
		var origen_trabajo := sprite.position
		tween.tween_property(sprite, "position", origen_trabajo + Vector2(0.0, -8.0), 0.16)
		tween.tween_property(sprite, "position", destino_trabajo, 0.18)
		tween.tween_callback(Callable(self, "_iniciar_idle_actividad_puesto").bind(npc, sprite, actividad, destino_trabajo))
	elif actividad.contains("vigilar") or actividad.contains("observar") or actividad.contains("recorrer"):
		tween.tween_property(sprite, "rotation", -0.025, 0.8)
		tween.tween_interval(0.55)
		tween.tween_property(sprite, "rotation", 0.025, 0.8)
		tween.tween_property(sprite, "rotation", 0.0, 0.45)
		tween.tween_interval(0.7)
	elif actividad.contains("forj") or actividad.contains("herramient") or actividad.contains("hornear") or actividad.contains("atender") or actividad.contains("trabaj") or actividad.contains("limpiar") or actividad.contains("ordenar") or actividad.contains("revisar") or actividad.contains("preparar") or actividad.contains("organizar") or actividad.contains("cuidar") or actividad.contains("reparar") or actividad.contains("comerci") or actividad.contains("comprar"):
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.0, 0.28)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.32)
		tween.tween_interval(0.4)
	else:
		tween.tween_property(sprite, "position:y", sprite.position.y - 0.7, 0.8)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.8)
		tween.tween_interval(0.7)
	npc.set_meta("animacion_actividad_interior_tween", tween)


func _iniciar_idle_actividad_puesto(
	npc: Creature,
	sprite: Sprite2D,
	actividad: String,
	destino: Vector2
) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(sprite):
		return
	var tween := npc.create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	var clave := actividad.strip_edges().to_lower()
	if clave.contains("leer") or clave.contains("nota") or clave.contains("estudi") or clave.contains("investig") or clave.contains("registro"):
		tween.tween_property(sprite, "rotation", 0.018, 0.85)
		tween.tween_interval(0.9)
		tween.tween_property(sprite, "rotation", -0.012, 0.7)
		tween.tween_property(sprite, "rotation", 0.0, 0.35)
		tween.tween_interval(1.1)
	elif clave.contains("herramient") or clave.contains("equipo") or clave.contains("forj") or clave.contains("repar"):
		tween.tween_property(sprite, "position:y", destino.y - 1.2, 0.22)
		tween.tween_property(sprite, "rotation", -0.012, 0.18)
		tween.tween_property(sprite, "position:y", destino.y, 0.24)
		tween.tween_property(sprite, "rotation", 0.0, 0.18)
		tween.tween_interval(0.85)
	elif clave.contains("ordenar") or clave.contains("limpiar") or clave.contains("organizar"):
		var lado := -1.0 if absi(hash(npc.get_nombre_visual() + clave)) % 2 == 0 else 1.0
		tween.tween_property(sprite, "position:x", destino.x + lado * 1.5, 0.3)
		tween.tween_property(sprite, "position:y", destino.y - 0.8, 0.22)
		tween.tween_property(sprite, "position", destino, 0.3)
		tween.tween_interval(0.75)
	elif clave.contains("preparar") or clave.contains("cocinar") or clave.contains("hornear") or clave.contains("comer"):
		tween.tween_property(sprite, "position:y", destino.y - 1.0, 0.28)
		tween.tween_property(sprite, "position:y", destino.y, 0.32)
		tween.tween_interval(0.9)
	else:
		tween.tween_property(sprite, "position:y", destino.y - 0.7, 0.42)
		tween.tween_property(sprite, "position:y", destino.y, 0.48)
		tween.tween_interval(1.0)
	npc.set_meta("animacion_actividad_interior_tween", tween)


func _iniciar_idle_postura_npc(npc: Creature, sprite: Sprite2D, postura: String, destino: Vector2) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(sprite):
		return
	var tween := npc.create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	if postura == "dormir":
		tween.tween_property(sprite, "scale:y", sprite.scale.y * 1.025, 1.1)
		tween.tween_property(sprite, "scale:y", sprite.scale.y / 1.025, 1.1)
	else:
		tween.tween_property(sprite, "position:y", destino.y - 0.8, 0.65)
		tween.tween_property(sprite, "position:y", destino.y, 0.65)
	npc.set_meta("animacion_actividad_interior_tween", tween)


func detener_animacion_actividad_interior(npc: Creature) -> void:
	if not is_instance_valid(npc) or npc.get_meta("animacion_actividad_interior_activa", false) != true:
		return
	var tween_variant: Variant = npc.get_meta("animacion_actividad_interior_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_actividad_interior_posicion", sprite.position)
		var escala: Variant = npc.get_meta("animacion_actividad_interior_escala", sprite.scale)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.scale = escala if escala is Vector2 else sprite.scale
		sprite.rotation = float(npc.get_meta("animacion_actividad_interior_rotacion", sprite.rotation))
	npc.remove_meta("postura_npc")
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")
	for clave in ["animacion_actividad_interior_activa", "animacion_actividad_interior_clave", "animacion_actividad_interior_posicion", "animacion_actividad_interior_rotacion", "animacion_actividad_interior_escala", "animacion_actividad_interior_tween"]:
		npc.remove_meta(clave)



func actualizar_animacion_ocio_exterior(npc: Creature) -> void:
	if (
		not is_instance_valid(npc)
		or npc.get_meta("dialogo_rutina_pausada", false)
		or npc.get_meta("animacion_ocio_exterior_activa", false) == true
	):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_ocio_exterior_activa", true)
	npc.set_meta("animacion_ocio_exterior_posicion", sprite.position)
	npc.set_meta("animacion_ocio_exterior_rotacion", sprite.rotation)
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var posicion_base := sprite.position
	var rotacion_base := sprite.rotation
	# El NPC es dueño de su tween: al liberar la criatura también se libera su
	# animación, aunque el planificador ya no alcance a ejecutar el cierre.
	var tween := npc.create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	match nombre:
		"mara":
			tween.tween_property(sprite, "rotation", rotacion_base + 0.025, 1.1)
			tween.tween_interval(1.0)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.55)
			tween.tween_interval(1.4)
		"nima", "narel":
			tween.tween_property(sprite, "rotation", rotacion_base - 0.025, 0.75)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.5)
			tween.tween_interval(1.1)
		"bruna":
			tween.tween_property(sprite, "position:x", posicion_base.x + 0.45, 0.8)
			tween.tween_property(sprite, "rotation", rotacion_base - 0.018, 0.45)
			tween.tween_property(sprite, "position:x", posicion_base.x, 0.8)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.45)
			tween.tween_interval(0.9)
		"darven":
			tween.tween_property(sprite, "rotation", rotacion_base + 0.018, 0.65)
			tween.tween_interval(0.45)
			tween.tween_property(sprite, "rotation", rotacion_base - 0.018, 0.65)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.45)
			tween.tween_interval(1.0)
		"saira":
			tween.tween_property(sprite, "position:x", posicion_base.x - 0.45, 0.9)
			tween.tween_property(sprite, "position:x", posicion_base.x, 0.9)
			tween.tween_interval(1.0)
		"ivo":
			tween.tween_property(sprite, "position:y", posicion_base.y - 0.35, 1.6)
			tween.tween_property(sprite, "position:y", posicion_base.y, 1.6)
			tween.tween_interval(1.4)
		"elian":
			tween.tween_property(sprite, "position:y", posicion_base.y - 0.5, 1.1)
			tween.tween_property(sprite, "position:y", posicion_base.y, 1.1)
			tween.tween_interval(1.0)
		_:
			tween.tween_property(sprite, "position:y", posicion_base.y - 0.45, 1.0)
			tween.tween_property(sprite, "position:y", posicion_base.y, 1.0)
			tween.tween_interval(0.8)
	npc.set_meta("animacion_ocio_exterior_tween", tween)


func detener_animacion_ocio_exterior(npc: Creature) -> void:
	if not is_instance_valid(npc) or npc.get_meta("animacion_ocio_exterior_activa", false) != true:
		return
	var tween_variant: Variant = npc.get_meta("animacion_ocio_exterior_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_ocio_exterior_posicion", sprite.position)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.rotation = float(npc.get_meta("animacion_ocio_exterior_rotacion", sprite.rotation))
	for clave in ["animacion_ocio_exterior_activa", "animacion_ocio_exterior_posicion", "animacion_ocio_exterior_rotacion", "animacion_ocio_exterior_tween"]:
		npc.remove_meta(clave)


## Mirada ambiental: el presentador concentra la orientación visual de ocio.
func actualizar_mirada_ocio_exterior(npc: Creature) -> void:
	if not is_instance_valid(npc) or not npc.visible or npc.velocity.length() > 4.0:
		return
	var ahora_ms := Time.get_ticks_msec()
	if npc.has_meta("mirada_ocio_hasta_ms"):
		var objetivo_activo := npc.get_meta("mirada_ocio_objetivo", null) as Node2D
		if ahora_ms < int(npc.get_meta("mirada_ocio_hasta_ms", 0)) and is_instance_valid(objetivo_activo):
			if objetivo_activo.get_parent() == npc.get_parent():
				npc.mirar_hacia(objetivo_activo.global_position)
				return
			limpiar_mirada_ocio_exterior(npc, true)
		else:
			limpiar_mirada_ocio_exterior(npc, true)
	if ahora_ms < int(npc.get_meta("mirada_ocio_siguiente_ms", 0)):
		return
	var candidatos: Array[Dictionary] = []
	var npcs_variant: Variant = _obtener_npcs_torres.call() if _obtener_npcs_torres.is_valid() else []
	if npcs_variant is Array:
		for otro_variant in npcs_variant as Array:
			if not otro_variant is Creature or otro_variant == npc or not is_instance_valid(otro_variant):
				continue
			var otro := otro_variant as Creature
			if (
				otro.get_parent() != npc.get_parent()
				or not otro.is_alive
				or not otro.visible
				or otro.velocity.length() < 5.0
				or otro.get_meta("rutina_en_edificio", false) == true
				or otro.get_meta("cinematica_npc_activa", false) == true
				or otro.get_meta("_conversacion_ambiental_activa", false) == true
			):
				continue
			candidatos.append({
				"id": str(otro.get_instance_id()),
				"nodo": otro,
				"posicion": otro.global_position,
				"moviendo": true
			})
	var jugador_variant: Variant = _obtener_jugador_mirada.call() if _obtener_jugador_mirada.is_valid() else null
	var jugador := jugador_variant as Node2D
	if is_instance_valid(jugador) and jugador.get_parent() == npc.get_parent():
		candidatos.append({
			"id": "player",
			"nodo": jugador,
			"posicion": jugador.global_position,
			"moviendo": true
		})
	var objetivo := NPC_SCHEDULE_RULES.seleccionar_objetivo_mirada(
		npc.global_position, candidatos, 116.0, 28.0
	)
	if objetivo.is_empty():
		return
	var nodo_objetivo := objetivo.get("nodo", null) as Node2D
	if not is_instance_valid(nodo_objetivo):
		return
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	var contador := int(npc.get_meta("mirada_ocio_contador", 0)) + 1
	npc.set_meta("mirada_ocio_contador", contador)
	var desfase := posmod(hash(identidad + "|mirada|" + str(contador)), 1201)
	var duracion := 1500 + posmod(hash(identidad + "|duracion|" + str(contador)), 1101)
	npc.set_meta("mirada_ocio_direccion_base", npc.obtener_direccion_visual())
	npc.set_meta("mirada_ocio_objetivo", nodo_objetivo)
	npc.set_meta("mirada_ocio_hasta_ms", ahora_ms + duracion)
	npc.set_meta("mirada_ocio_siguiente_ms", ahora_ms + 4200 + desfase)
	npc.mirar_hacia(nodo_objetivo.global_position)


func limpiar_mirada_ocio_exterior(npc: Creature, restaurar_direccion: bool) -> void:
	if not is_instance_valid(npc):
		return
	if restaurar_direccion:
		var direccion: Variant = npc.get_meta("mirada_ocio_direccion_base", Vector2.DOWN)
		if direccion is Vector2 and (direccion as Vector2).length_squared() > 0.01:
			npc.mirar_hacia(npc.global_position + (direccion as Vector2) * 100.0)
	for clave in ["mirada_ocio_objetivo", "mirada_ocio_hasta_ms", "mirada_ocio_direccion_base"]:
		npc.remove_meta(clave)

