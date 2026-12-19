extends RefCounted
class_name NPCScheduleEconomyService

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const COMMERCE_SERVICE = preload("res://scripts/ui/commerce/commerce_service.gd")
const MAX_PRODUCCIONES_POR_BLOQUE := 48

var _world_atmosphere: WorldAtmosphere = null
var _world_items: GarliaWorldItems = null
var _obtener_fecha_actual: Callable = Callable()
var _es_ubicacion_hogar: Callable = Callable()
var _ultima_importacion_harina_dia := ""
# La agenda se ejecuta cada medio segundo; salarios y perfiles económicos
# sólo cambian por jornada, no requieren consultar GameState en cada tick.
var _perfiles_economicos_cache: Dictionary = {}
var _nomina_estado_por_personaje: Dictionary = {}
var _reintento_nomina_por_personaje_ms: Dictionary = {}


func configurar(
	atmosfera: WorldAtmosphere,
	world_items: GarliaWorldItems,
	obtener_fecha_actual: Callable,
	es_ubicacion_hogar: Callable
) -> void:
	_world_atmosphere = atmosfera
	_world_items = world_items
	_obtener_fecha_actual = obtener_fecha_actual
	_es_ubicacion_hogar = es_ubicacion_hogar


func _fecha_actual() -> String:
	if not _obtener_fecha_actual.is_valid():
		return ""
	return str(_obtener_fecha_actual.call()).strip_edges()


func _obtener_game_state() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameState")


func registrar_compra_habitante(npc: Creature, edificio_id: String) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_world_atmosphere):
		return
	var actividad := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	if actividad == "cenar" or actividad == "desayunar":
		registrar_consumo_pan_habitante(npc, edificio_id, actividad)
		return
	if not actividad.begins_with("comprar_"):
		return
	var dia := _fecha_actual()
	if dia.is_empty():
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return

	# El comercio de Saira es el punto de compra minorista conectado a una transacción
	# real. El artículo y su precio salen del catálogo compartido, nunca de un ID
	# o precio duplicado en la rutina del NPC.
	if actividad == "comprar_pan" and edificio_id.strip_edges().to_lower() == "casa_comercio":
		var cuenta := GameState.obtener_cuenta_hogar(personaje_id)
		if cuenta.is_empty():
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "cuenta_no_configurada"
			}
			return
		if not is_instance_valid(_world_items):
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "catalogo_no_disponible"
			}
			return
		var pan := _world_items.buscar_item_por_nombre("Pan")
		var item_id := str(pan.get("item_id", "")).strip_edges()
		if item_id.is_empty():
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "pan_no_en_catalogo"
			}
			return
		var inventario: Dictionary = cuenta.get("inventario", {})
		var cantidad_actual := int(inventario.get(item_id, 0))
		var perfil_economico := _obtener_perfil_economico_npc(npc)
		var reserva_objetivo := maxi(0, int(perfil_economico.get("reserva_pan_objetivo", 2)))
		var presupuesto_pan := maxi(0, int(perfil_economico.get("presupuesto_pan_diario", 8)))
		var cantidad_a_comprar := maxi(0, reserva_objetivo - cantidad_actual)
		if cantidad_a_comprar == 0:
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "reserva_diaria_completa", "cantidad": cantidad_actual
			}
			return
		var precio_base := COMMERCE_SERVICE.precio_base_catalogo(pan, 10)
		var precio := COMMERCE_SERVICE.calcular_precio_compra(precio_base)
		if precio > 0:
			cantidad_a_comprar = mini(cantidad_a_comprar, int(floor(float(presupuesto_pan) / float(precio))))
		if cantidad_a_comprar <= 0:
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "presupuesto_diario_insuficiente", "presupuesto": presupuesto_pan
			}
			return
		var transaccion_id := "rutina:%s:%s:comprar_pan" % [personaje_id, dia]
		var resultado: Dictionary = GameState.ejecutar_compra_hogar(
			personaje_id, edificio_id, item_id, cantidad_a_comprar, precio,
			"Torres", dia, transaccion_id, "saira"
		)
		npc.datos["ultima_intencion_compra"] = {
			"dia": dia, "tienda": edificio_id, "actividad": actividad,
			"estado": "completada" if bool(resultado.get("ok", false)) else str(resultado.get("error", "compra_rechazada"))
		}
		if bool(resultado.get("ok", false)):
			var compras_variant: Variant = npc.get_meta("compras_realizadas", {})
			var compras: Dictionary = compras_variant.duplicate(true) if compras_variant is Dictionary else {}
			compras[dia + "|" + actividad] = resultado.get("transaccion", {}).duplicate(true)
			npc.set_meta("compras_realizadas", compras)
			npc.datos["ultima_compra_verificada"] = resultado.get("transaccion", {}).duplicate(true)
			# Saira liquida al panadero la parte mayorista cuando el pan se vende
			# realmente a un hogar; así el ingreso llega a la caja de Panadería.
			var precio_mayorista := COMMERCE_SERVICE.calcular_precio_venta(precio)
			var pago_proveedor := cantidad_a_comprar * precio_mayorista
			if pago_proveedor > 0 and GameState.has_method("transferir_fondos_negocios"):
				var pago: Dictionary = GameState.transferir_fondos_negocios(
					"saira", "panaderia", pago_proveedor, dia,
					"saira:proveedor:panaderia:%s:%s" % [personaje_id, dia]
				)
				if not bool(pago.get("ok", false)):
					push_warning("NPCScheduleSystem: Saira no pudo liquidar al panadero: %s" % str(pago.get("error", "desconocido")))
		return

	# Otras rutinas aún representan una visita/intención: no se registran como
	# compras ni como consumo mientras no tengan artículo canónico y cuenta.
	var articulos := {
		"comprar_comida": "comida preparada",
		"comprar_mercaderia": "artículos de uso diario",
		"comprar_articulos": "artículos variados"
	}
	npc.datos["ultima_intencion_compra"] = {
		"dia": dia,
		"tienda": edificio_id,
		"actividad": actividad,
		"articulo": str(articulos.get(actividad, "provisiones")),
		"estado": "sin_transaccion_configurada"
	}



func registrar_nomina_diaria_npc(npc: Creature) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(SupabaseClient):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	var dia := _fecha_actual()
	if dia.is_empty():
		return

	var estado_variant: Variant = _nomina_estado_por_personaje.get(personaje_id, {})
	var estado: Dictionary = (
		estado_variant
		if estado_variant is Dictionary and str((estado_variant as Dictionary).get("dia", "")) == dia
		else {"dia": dia, "nomina": false, "bono": false, "patrimonio": false}
	)
	if bool(estado.get("nomina", false)) and bool(estado.get("bono", false)) and bool(estado.get("patrimonio", false)):
		return

	var ahora_ms := Time.get_ticks_msec()
	if ahora_ms < int(_reintento_nomina_por_personaje_ms.get(personaje_id, 0)):
		return
	var perfil := _obtener_perfil_economico_npc(npc)
	if perfil.is_empty():
		# Los perfiles llegan de forma asíncrona al iniciar el juego. Reintentar
		# después, en vez de hacer la misma consulta por cada NPC y cada frame.
		_reintento_nomina_por_personaje_ms[personaje_id] = ahora_ms + 10000
		_nomina_estado_por_personaje[personaje_id] = estado
		return

	if bool(perfil.get("patrimonio_familiar", false)):
		if not bool(estado.get("patrimonio", false)):
			if GameState.obtener_cuenta_hogar(personaje_id).is_empty():
				GameState.configurar_cuenta_hogar(personaje_id, 1000000)
			estado["patrimonio"] = not GameState.obtener_cuenta_hogar(personaje_id).is_empty()
	else:
		estado["patrimonio"] = true

	var pagador_tipo := str(perfil.get("pagador_tipo", "")).strip_edges()
	var pagador_clave := str(perfil.get("pagador_clave", "")).strip_edges()
	var modalidad := str(perfil.get("modalidad_ingreso", ""))
	var fallo_ingreso := false

	if not bool(estado.get("nomina", false)):
		var salario := int(perfil.get("salario_diario", 0))
		if modalidad != "salario_fijo" or salario <= 0 or pagador_tipo.is_empty() or pagador_clave.is_empty():
			estado["nomina"] = true
		else:
			var referencia_nomina := "nomina:%s:%s" % [personaje_id, dia]
			var pago: Dictionary = GameState.pagar_salario_diario_hogar(
				personaje_id, pagador_tipo, pagador_clave, salario,
				"Torres", dia, referencia_nomina
			)
			estado["nomina"] = bool(pago.get("ok", false))
			npc.datos["ultima_nomina"] = pago.get("nomina", {}).duplicate(true) if bool(pago.get("ok", false)) else {
				"dia": dia, "estado": str(pago.get("error", "pago_rechazado"))
			}
			fallo_ingreso = not bool(estado["nomina"])

	if not bool(estado.get("bono", false)):
		var bono := int(perfil.get("bono_diario", 0))
		if bono <= 0 or pagador_tipo.is_empty() or pagador_clave.is_empty():
			estado["bono"] = true
		else:
			var referencia_bono := "bono:%s:%s" % [personaje_id, dia]
			var pago_bono: Dictionary = GameState.pagar_bono_diario_hogar(
				personaje_id, pagador_tipo, pagador_clave, bono,
				"Torres", dia, referencia_bono
			)
			estado["bono"] = bool(pago_bono.get("ok", false))
			npc.datos["ultimo_bono_diario"] = pago_bono.get("nomina", {}).duplicate(true) if bool(pago_bono.get("ok", false)) else {
				"dia": dia, "estado": str(pago_bono.get("error", "pago_rechazado"))
			}
			fallo_ingreso = fallo_ingreso or not bool(estado["bono"])

	_nomina_estado_por_personaje[personaje_id] = estado
	if fallo_ingreso or not bool(estado.get("patrimonio", false)):
		# Un fallo real puede recuperarse, pero no se reintenta 30 veces por segundo.
		_reintento_nomina_por_personaje_ms[personaje_id] = ahora_ms + 15000
	else:
		_reintento_nomina_por_personaje_ms.erase(personaje_id)


func _obtener_perfil_economico_npc(npc: Creature) -> Dictionary:
	if not is_instance_valid(npc) or not is_instance_valid(SupabaseClient):
		return {}
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty() or not SupabaseClient.has_method("obtener_perfil_economico_personaje"):
		return {}
	if _perfiles_economicos_cache.has(personaje_id):
		return _perfiles_economicos_cache[personaje_id]
	var perfil: Dictionary = SupabaseClient.call("obtener_perfil_economico_personaje", personaje_id)
	# No almacenar un resultado vacío: el catálogo puede seguir cargándose
	# después de que la escena de Torres ya esté activa.
	if not perfil.is_empty():
		_perfiles_economicos_cache[personaje_id] = perfil
	return perfil


## Cada aldeano mantiene una reserva de dos panes: uno para la cena
## del día y otro para el desayuno siguiente. El consumo se registra al comer.

func registrar_consumo_pan_habitante(npc: Creature, edificio_id: String, actividad: String) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_world_atmosphere):
		return
	if not _es_ubicacion_hogar.is_valid() or not bool(_es_ubicacion_hogar.call(edificio_id)):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return
	var cuenta := GameState.obtener_cuenta_hogar(personaje_id)
	if cuenta.is_empty() or not is_instance_valid(_world_items):
		return
	var pan := _world_items.buscar_item_por_nombre("Pan")
	var item_id := str(pan.get("item_id", "")).strip_edges()
	if item_id.is_empty():
		return
	var dia := _fecha_actual()
	if dia.is_empty():
		return
	var evento_id := "rutina:%s:%s:%s" % [personaje_id, dia, actividad]
	var resultado: Dictionary = GameState.consumir_inventario_hogar(
		personaje_id, item_id, 1, "Torres", dia, evento_id
	)
	npc.datos["ultimo_consumo_pan"] = {
		"dia": dia,
		"actividad": actividad,
		"estado": "completado" if bool(resultado.get("ok", false)) else str(resultado.get("error", "consumo_rechazado"))
	}


## Evita que Ivo programe la compra de pan cuando Elian no trabaja
## en la panadería en ese tramo. No modifica la rutina del panadero.

func registrar_produccion_actividad_interior(
	npc: Creature,
	edificio_id: String,
	actividad: String,
	minutos: int
) -> void:
	if not is_instance_valid(npc):
		return
	var edificio := edificio_id.strip_edges().to_lower()
	if edificio != "panaderia" and edificio != "forja":
		return
	if not is_instance_valid(_world_items):
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio, actividad, minutos, "catalogo_no_disponible"
		))
		return
	var recetas: Array[Dictionary] = _world_items.buscar_recetas_para_actividad(edificio, actividad)
	if recetas.is_empty():
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio, actividad, minutos, "receta_no_configurada"
		))
		return
	var game_state := _obtener_game_state()
	if not is_instance_valid(game_state) or not game_state.has_method("ejecutar_receta_en_existencias_edificio"):
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio, actividad, minutos, "game_state_no_disponible", recetas[0]
		))
		return

	_abastecer_ingredientes_desde_saira(game_state, edificio, recetas, minutos)
	var producciones_realizadas := 0
	var motivo := "insumos_insuficientes"
	var ultima_receta: Dictionary = recetas[0]
	var personaje_id := npc.get_personaje_game_id().strip_edges().to_lower()
	var fecha := _fecha_actual()

	# Una actividad puede completar varias recetas. En Forja se ejecutan primero
	# las piezas que tienen materiales y, en pasadas siguientes, sus ensamblajes.
	for pasada in range(MAX_PRODUCCIONES_POR_BLOQUE):
		var hubo_produccion := false
		for receta in recetas:
			ultima_receta = receta
			var diagnostico_variant: Variant = game_state.call(
				"diagnosticar_receta_en_existencias_edificio", edificio, receta
			) if game_state.has_method("diagnosticar_receta_en_existencias_edificio") else {}
			if diagnostico_variant is Dictionary and not bool((diagnostico_variant as Dictionary).get("valida", false)):
				motivo = str((diagnostico_variant as Dictionary).get("motivo", "insumos_insuficientes"))
				continue
			var completada := bool(game_state.call("ejecutar_receta_en_existencias_edificio", edificio, receta))
			if not completada:
				motivo = "ejecucion_rechazada"
				continue
			hubo_produccion = true
			producciones_realizadas += 1
			if game_state.has_method("registrar_produccion_receta_economica"):
				var receta_id := str(receta.get("id", "receta"))
				var clave_evento := "torres:produccion:%s:%s:%s:%s:%d:%d" % [
					personaje_id, fecha, edificio, receta_id, minutos, producciones_realizadas
				]
				var contabilidad: Dictionary = game_state.call(
					"registrar_produccion_receta_economica", "Torres", fecha, clave_evento, receta
				)
				if not bool(contabilidad.get("ok", false)):
					push_warning("NPCScheduleSystem: producción completada sin registro económico (%s): %s" % [
						clave_evento, str(contabilidad.get("error", "desconocido"))
					])
			if producciones_realizadas >= MAX_PRODUCCIONES_POR_BLOQUE:
				break
		if not hubo_produccion or producciones_realizadas >= MAX_PRODUCCIONES_POR_BLOQUE:
			break

	var estado := "completada" if producciones_realizadas > 0 else motivo
	# El excedente pasa al almacén minorista de Saira. La Panadería conserva
	# siempre una unidad para venta directa, incluso cuando Saira está vacía.
	if producciones_realizadas > 0 and es_actividad_horneado_pan(edificio, actividad, ultima_receta):
		var pan := _world_items.buscar_item_por_nombre("Pan")
		var pan_id := str(pan.get("item_id", "")).strip_edges()
		var stock_panaderia: Dictionary = game_state.call("obtener_existencias_edificio", "panaderia")
		var cantidad_entrega := BuildingStockTransferService.calcular_cantidad_mayorista(
			int(stock_panaderia.get(pan_id, 0)) if not pan_id.is_empty() else 0, 1
		)
		if cantidad_entrega > 0 and game_state.has_method("transferir_existencias_entre_edificios"):
			var referencia_entrega := "torres:elian:saira:pan:%s:%d" % [fecha, minutos]
			var entrega: Dictionary = game_state.call(
				"transferir_existencias_entre_edificios",
				"panaderia", "casa_comercio", pan_id, cantidad_entrega, referencia_entrega
			)
			if not bool(entrega.get("ok", false)):
				push_warning("NPCScheduleSystem: Elian no pudo entregar pan a Saira: %s" % str(entrega.get("error", "desconocido")))
			else:
				npc.set_meta("rutina_ultima_entrega_saira", entrega.get("traslado", {}).duplicate(true))
	npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
		edificio, actividad, minutos, estado, ultima_receta
	))

## Animaciones discretas según la tarea actual. No sustituyen sprites ni
## inventan gestos complejos: dan vida a las tareas mientras el NPC trabaja.

func sincronizar_stock_pan_saira() -> void:
	if not is_instance_valid(_world_items):
		return
	var game_state := _obtener_game_state()
	if not is_instance_valid(game_state) or not game_state.has_method("obtener_existencias_edificio"):
		return
	var pan := _world_items.buscar_item_por_nombre("Pan")
	var pan_id := str(pan.get("item_id", "")).strip_edges()
	if pan_id.is_empty():
		return
	var stock_panaderia: Dictionary = game_state.call("obtener_existencias_edificio", "panaderia")
	var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
	var cantidad_panaderia := int(stock_panaderia.get(pan_id, 0))
	var cantidad_saira := int(stock_saira.get(pan_id, 0))
	# Siempre se conserva una unidad en Panadería para venta directa.
	# El resto puede reponerse en el mostrador de Saira.
	var reserva_minorista := 1
	var cantidad_entrega := BuildingStockTransferService.calcular_cantidad_mayorista(
		cantidad_panaderia, reserva_minorista
	)
	if cantidad_entrega <= 0:
		return
	var dia := _fecha_actual()
	var minutos := int(floor(float(_world_atmosphere.obtener_tiempo().get("hora_del_dia", 0.0)) * 60.0)) if is_instance_valid(_world_atmosphere) else 0
	var referencia := "elian:saira:pan:%s:%d:%d:%d:%d" % [
		dia, minutos, cantidad_panaderia, cantidad_saira, Time.get_ticks_msec()
	]
	var resultado: Dictionary = game_state.call(
		"transferir_existencias_entre_edificios",
		"panaderia", "casa_comercio", pan_id, cantidad_entrega, referencia
	)
	if not bool(resultado.get("ok", false)):
		push_warning("NPCScheduleSystem: no se pudo sincronizar el pan con Saira: %s" % str(resultado.get("error", "desconocido")))



func registrar_importacion_diaria_harina_saira(npcs: Array) -> void:
	var dia := _fecha_actual()
	if dia.is_empty() or dia == _ultima_importacion_harina_dia:
		return
	if not is_instance_valid(_world_items):
		return
	var game_state := _obtener_game_state()
	if not is_instance_valid(game_state) or not game_state.has_method("registrar_importacion_edificio"):
		return
	var habitantes := 0
	for npc_variant in npcs:
		if npc_variant is Creature and is_instance_valid(npc_variant) and (npc_variant as Creature).is_alive:
			habitantes += 1

	var harina := _world_items.buscar_item_por_nombre("Harina")
	var harina_id := str(harina.get("item_id", "")).strip_edges()
	var harina_ok := harina_id.is_empty() or _asegurar_importacion_saira(
		game_state, harina_id, habitantes * 4, dia, "saira:importacion:harina:" + dia
	)
	# Saira también abastece la cadena de herramientas de Bruna: cuatro
	# lingotes y ocho unidades de madera permiten fabricar un juego de útiles.
	var hierro := _world_items.buscar_item_por_nombre("Lingote de Hierro")
	var hierro_id := str(hierro.get("item_id", "")).strip_edges()
	var hierro_ok := hierro_id.is_empty() or _asegurar_importacion_saira(
		game_state, hierro_id, 4, dia, "saira:importacion:forja:hierro:" + dia
	)
	var madera := _world_items.buscar_item_por_nombre("Madera")
	var madera_id := str(madera.get("item_id", "")).strip_edges()
	var madera_ok := madera_id.is_empty() or _asegurar_importacion_saira(
		game_state, madera_id, 8, dia, "saira:importacion:forja:madera:" + dia
	)
	if harina_ok and hierro_ok and madera_ok:
		_ultima_importacion_harina_dia = dia


func _asegurar_importacion_saira(
	game_state: Node,
	item_id: String,
	objetivo: int,
	dia: String,
	referencia: String
) -> bool:
	if item_id.strip_edges().is_empty() or objetivo <= 0:
		return true
	var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
	var faltante := maxi(0, objetivo - int(stock_saira.get(item_id, 0)))
	if faltante <= 0:
		return true
	var resultado: Dictionary = game_state.call(
		"registrar_importacion_edificio", "casa_comercio", item_id, faltante,
		"Torres", dia, referencia
	)
	if not bool(resultado.get("ok", false)):
		push_warning("NPCScheduleSystem: Saira no pudo importar %s: %s" % [
			item_id, str(resultado.get("error", "desconocido"))
		])
		return false
	return true


func _abastecer_ingredientes_desde_saira(
	game_state: Node,
	edificio_id: String,
	recetas: Array[Dictionary],
	minutos: int
) -> void:
	var resultados_receta: Dictionary = {}
	var requeridos: Dictionary = {}
	for receta in recetas:
		var resultado_variant: Variant = receta.get("resultado", {})
		if resultado_variant is Dictionary:
			var resultado_id := str((resultado_variant as Dictionary).get("item_id", "")).strip_edges()
			if not resultado_id.is_empty():
				resultados_receta[resultado_id] = true
	for receta in recetas:
		var ingredientes_variant: Variant = receta.get("ingredientes", [])
		if not ingredientes_variant is Array:
			continue
		for ingrediente_variant in ingredientes_variant as Array:
			if not ingrediente_variant is Dictionary:
				continue
			var ingrediente := ingrediente_variant as Dictionary
			var item_id := str(ingrediente.get("item_id", "")).strip_edges()
			var cantidad := maxi(0, int(ingrediente.get("cantidad", 0)))
			if item_id.is_empty() or cantidad <= 0 or resultados_receta.has(item_id):
				continue
			requeridos[item_id] = int(requeridos.get(item_id, 0)) + cantidad

	var stock_destino: Dictionary = game_state.call("obtener_existencias_edificio", edificio_id)
	var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
	for item_id_variant in requeridos.keys():
		var item_id := str(item_id_variant)
		var objetivo := int(requeridos.get(item_id, 0))
		# La reserva diaria de harina cubre dos panes por habitante; se transfiere
		# la harina disponible para que el bloque pueda hornear en lote.
		if edificio_id == "panaderia":
			objetivo *= MAX_PRODUCCIONES_POR_BLOQUE
		var faltante := maxi(0, objetivo - int(stock_destino.get(item_id, 0)))
		var cantidad := mini(faltante, maxi(0, int(stock_saira.get(item_id, 0))))
		if cantidad <= 0:
			continue
		var referencia := "saira:mayorista:%s:%s:%d:%s" % [
			edificio_id, _fecha_actual(), minutos, item_id
		]
		var traslado: Dictionary = game_state.call(
			"transferir_existencias_entre_edificios",
			"casa_comercio", edificio_id, item_id, cantidad, referencia
		)
		if bool(traslado.get("ok", false)):
			stock_destino[item_id] = int(stock_destino.get(item_id, 0)) + cantidad
			stock_saira[item_id] = int(stock_saira.get(item_id, 0)) - cantidad
		else:
			push_warning("NPCScheduleSystem: no se pudo abastecer %s desde Saira: %s" % [
				item_id, str(traslado.get("error", "desconocido"))
			])



static func es_actividad_horneado_pan(edificio_id: String, actividad: String, receta: Dictionary) -> bool:
	if edificio_id.strip_edges().to_lower() != "panaderia":
		return false
	var actividad_produccion := actividad.strip_edges().to_lower()
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant if propiedades_variant is Dictionary else {}
	var actividad_receta := str(propiedades.get("actividad_clave", "")).strip_edges().to_lower()
	return actividad_produccion in ["hornear", "hornear_pan"] or actividad_receta == "hornear_pan"

