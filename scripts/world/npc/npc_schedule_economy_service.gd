extends RefCounted
class_name NPCScheduleEconomyService

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const COMMERCE_SERVICE = preload("res://scripts/ui/commerce/commerce_service.gd")
const NPC_SHOP_CATALOG = preload("res://scripts/ui/commerce/npc_shop_catalog.gd")
const MAX_PRODUCCIONES_POR_BLOQUE := 48
const PANES_POR_HABITANTE_DIA := 3
const RESERVA_PANADERIA := 20
const STOCK_MINIMO_CASA_COMERCIO := 2
const STOCK_MAXIMO_CASA_COMERCIO := 5

var _world_atmosphere: WorldAtmosphere = null
var _world_items: GarliaWorldItems = null
var _obtener_fecha_actual: Callable = Callable()
var _es_ubicacion_hogar: Callable = Callable()
var _ultima_reposicion_pan_dia := ""
var _ultima_reposicion_casa_comercio_dia := ""
var _items_repuestos_casa_comercio: Dictionary = {}
var _avisos_items_casa_comercio: Dictionary = {}
var _ultima_importacion_forja_dia := ""
var _ultimo_intento_stock_apertura_forja_ms := -1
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


## La panadería recibe producto terminado diariamente. La fabricación con
## recetas permanece activa en edificios de oficio como la Forja.

func registrar_produccion_actividad_interior(
	npc: Creature,
	edificio_id: String,
	actividad: String,
	minutos: int
) -> int:
	if not is_instance_valid(npc):
		return 0
	var edificio := edificio_id.strip_edges().to_lower()
	# La Panadería funciona como comercio abastecido: no depende de una
	# estación de horno ni de completar una receta para tener existencias.
	if edificio != "forja":
		return 0
	if not is_instance_valid(_world_items):
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio, actividad, minutos, "catalogo_no_disponible"
		))
		return 0
	var recetas: Array[Dictionary] = _world_items.buscar_recetas_para_actividad(edificio, actividad)
	if recetas.is_empty():
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio, actividad, minutos, "receta_no_configurada"
		))
		return 0
	var game_state := _obtener_game_state()
	if not is_instance_valid(game_state) or not game_state.has_method("ejecutar_receta_en_existencias_edificio"):
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio, actividad, minutos, "game_state_no_disponible", recetas[0]
		))
		return 0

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
	npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
		edificio, actividad, minutos, estado, ultima_receta
	))
	return producciones_realizadas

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
	# La Panadería conserva una reserva visible para las compras directas;
	# Saira recibe el excedente para abastecer las compras de los habitantes.
	var reserva_minorista := RESERVA_PANADERIA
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



func registrar_reposicion_diaria_comercios(npcs: Array) -> void:
	var dia := _fecha_actual()
	if dia.is_empty() or not is_instance_valid(_world_items):
		return
	var game_state := _obtener_game_state()
	if not is_instance_valid(game_state) or not game_state.has_method("registrar_importacion_edificio"):
		return

	# Panadería recibe producto terminado de un proveedor. La disponibilidad
	# no depende de una receta, de harina ni de que el jugador cargue el interior.
	if _ultima_reposicion_pan_dia != dia:
		var pan := _world_items.buscar_item_por_nombre("Pan")
		var pan_id := str(pan.get("item_id", "")).strip_edges()
		if not pan_id.is_empty():
			var habitantes := 0
			for npc_variant in npcs:
				if npc_variant is Creature and is_instance_valid(npc_variant) and (npc_variant as Creature).is_alive:
					habitantes += 1
			var stock_panaderia: Dictionary = game_state.call("obtener_existencias_edificio", "panaderia")
			var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
			var faltante := calcular_faltante_pan_diario(
				int(stock_panaderia.get(pan_id, 0)),
				int(stock_saira.get(pan_id, 0)),
				habitantes
			)
			var reposicion_ok := true
			if faltante > 0:
				var reposicion: Dictionary = game_state.call(
					"registrar_importacion_edificio",
					"panaderia",
					pan_id,
					faltante,
					"Torres",
					dia,
					"proveedor:panaderia:pan:" + dia
				)
				reposicion_ok = bool(reposicion.get("ok", false))
				if not reposicion_ok:
					push_warning("NPCScheduleSystem: no se pudo reponer el pan de Panadería: %s" % str(reposicion.get("error", "desconocido")))
			if reposicion_ok:
				_ultima_reposicion_pan_dia = dia

	# Saira importa mercancía terminada para su mostrador. El stock se conserva
	# en existencias_edificios, no en el antiguo mercado_stock por NPC/día.
	_reponer_stock_casa_comercio(game_state, dia)

	# La Forja conserva su fabricación real: los materiales se calculan desde
	# todas las recetas asignadas (incluidas espadas y herramientas de hierro).
	var recetas_forja := _world_items.buscar_recetas_para_actividad("forja", "forjar")
	if _ultima_importacion_forja_dia != dia:
		if recetas_forja.is_empty():
			return
		var requeridos := obtener_requerimientos_insumos_recetas(recetas_forja)
		if requeridos.is_empty():
			push_warning("NPCScheduleEconomyService: las recetas de Forja no declaran insumos base.")
			return
		var importaciones_ok := true
		for item_id_variant in requeridos.keys():
			var item_id := str(item_id_variant).strip_edges()
			var objetivo := int(requeridos.get(item_id, 0))
			if _world_items.buscar_item_por_id(item_id).is_empty():
				push_warning("NPCScheduleEconomyService: la Forja requiere un material ausente del catálogo: " + item_id)
				importaciones_ok = false
				continue
			var referencia := "saira:importacion:forja:recetas_v2:%s:%s" % [item_id, dia]
			if not _asegurar_importacion_saira(game_state, item_id, objetivo, dia, referencia):
				importaciones_ok = false
		if not importaciones_ok:
			return
		_ultima_importacion_forja_dia = dia

	# La tienda abre con el primer lote ya fabricado. Se ejecutan las recetas
	# canónicas y se consumen los materiales importados; nunca se inventa stock.
	_asegurar_stock_apertura_forja(game_state, npcs, dia, recetas_forja)


static func calcular_stock_objetivo_importado(
	item_id: String,
	dia: String,
	minimo: int = STOCK_MINIMO_CASA_COMERCIO,
	maximo: int = STOCK_MAXIMO_CASA_COMERCIO
) -> int:
	if item_id.strip_edges().is_empty() or dia.strip_edges().is_empty():
		return 0
	return COMMERCE_SERVICE.stock_inicial(
		item_id, absi(dia.hash()), minimo, maximo
	)


static func calcular_faltante_stock_importado(
	item_id: String,
	dia: String,
	stock_actual: int,
	minimo: int = STOCK_MINIMO_CASA_COMERCIO,
	maximo: int = STOCK_MAXIMO_CASA_COMERCIO
) -> int:
	var objetivo := calcular_stock_objetivo_importado(item_id, dia, minimo, maximo)
	return maxi(0, objetivo - maxi(0, stock_actual))


func _reponer_stock_casa_comercio(game_state: Node, dia: String) -> void:
	if _ultima_reposicion_casa_comercio_dia != dia:
		_ultima_reposicion_casa_comercio_dia = dia
		_items_repuestos_casa_comercio.clear()
		_avisos_items_casa_comercio.clear()

	var tienda_variant: Variant = NPC_SHOP_CATALOG.TIENDAS.get("casa_comercio", {})
	if not tienda_variant is Dictionary:
		return
	var productos_variant: Variant = (tienda_variant as Dictionary).get("productos", [])
	if not productos_variant is Array:
		return

	for nombre_variant in productos_variant as Array:
		var nombre := str(nombre_variant).strip_edges()
		var item := _world_items.buscar_item_por_nombre(nombre)
		var item_id := str(item.get("item_id", "")).strip_edges()
		if item_id.is_empty():
			var clave_aviso := nombre.to_lower()
			if not _avisos_items_casa_comercio.has(clave_aviso):
				push_warning("NPCScheduleEconomyService: Saira no encuentra en el catálogo el producto '%s'." % nombre)
				_avisos_items_casa_comercio[clave_aviso] = true
			continue
		if _items_repuestos_casa_comercio.has(item_id):
			continue

		var existencias: Dictionary = game_state.call(
			"obtener_existencias_edificio", "casa_comercio"
		)
		var cantidad_actual := maxi(0, int(existencias.get(item_id, 0)))
		var faltante := calcular_faltante_stock_importado(item_id, dia, cantidad_actual)
		if faltante <= 0:
			_items_repuestos_casa_comercio[item_id] = true
			continue

		var referencia := "proveedor:casa_comercio:%s:%s" % [dia, item_id]
		var resultado: Dictionary = game_state.call(
			"registrar_importacion_edificio",
			"casa_comercio",
			item_id,
			faltante,
			"Torres",
			dia,
			referencia
		)
		if bool(resultado.get("ok", false)):
			_items_repuestos_casa_comercio[item_id] = true
		else:
			push_warning("NPCScheduleEconomyService: Saira no pudo reponer %s: %s" % [
				nombre, str(resultado.get("error", "importacion_rechazada"))
			])


static func calcular_faltante_pan_diario(
	stock_panaderia: int,
	stock_saira: int,
	habitantes: int,
	reserva_panaderia: int = RESERVA_PANADERIA
) -> int:
	var reserva := maxi(0, reserva_panaderia)
	var stock_pan := maxi(0, stock_panaderia)
	var stock_minorista := maxi(0, stock_saira)
	var objetivo_total := reserva + maxi(0, habitantes) * PANES_POR_HABITANTE_DIA
	var faltante_total := maxi(0, objetivo_total - stock_pan - stock_minorista)
	var faltante_reserva := maxi(0, reserva - stock_pan)
	return maxi(faltante_total, faltante_reserva)


static func obtener_requerimientos_insumos_recetas(recetas: Array[Dictionary]) -> Dictionary:
	var resultados: Dictionary = {}
	for receta in recetas:
		var resultado_variant: Variant = receta.get("resultado", {})
		if not resultado_variant is Dictionary:
			continue
		var item_resultado := str((resultado_variant as Dictionary).get("item_id", "")).strip_edges()
		if not item_resultado.is_empty():
			resultados[item_resultado] = true

	var requeridos: Dictionary = {}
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
			# Los resultados intermedios (puntas) se fabrican en la misma Forja.
			if item_id.is_empty() or cantidad <= 0 or resultados.has(item_id):
				continue
			requeridos[item_id] = int(requeridos.get(item_id, 0)) + cantidad
	return requeridos


static func obtener_ids_productos_finales_recetas(recetas: Array[Dictionary]) -> Array[String]:
	var resultados: Dictionary = {}
	var consumidos: Dictionary = {}
	for receta in recetas:
		var resultado_variant: Variant = receta.get("resultado", {})
		if resultado_variant is Dictionary:
			var item_resultado := str((resultado_variant as Dictionary).get("item_id", "")).strip_edges()
			if not item_resultado.is_empty():
				resultados[item_resultado] = true
		var ingredientes_variant: Variant = receta.get("ingredientes", [])
		if ingredientes_variant is Array:
			for ingrediente_variant in ingredientes_variant as Array:
				if not ingrediente_variant is Dictionary:
					continue
				var item_consumido := str((ingrediente_variant as Dictionary).get("item_id", "")).strip_edges()
				if not item_consumido.is_empty():
					consumidos[item_consumido] = true

	var finales: Array[String] = []
	for item_variant in resultados.keys():
		var item_id := str(item_variant)
		if not consumidos.has(item_id):
			finales.append(item_id)
	finales.sort()
	return finales


func _asegurar_stock_apertura_forja(
	game_state: Node,
	npcs: Array,
	dia: String,
	recetas: Array[Dictionary]
) -> void:
	var estado_variant: Variant = game_state.get("world_state")
	if not estado_variant is Object:
		return
	var flags_variant: Variant = (estado_variant as Object).get("flags")
	if not flags_variant is Dictionary:
		return
	var flags: Dictionary = flags_variant
	if str(flags.get("forja_stock_apertura_dia", "")) == dia:
		return
	if recetas.is_empty():
		return

	var productos_ids := obtener_ids_productos_finales_recetas(recetas)
	if productos_ids.is_empty():
		return

	var existencias: Dictionary = game_state.call("obtener_existencias_edificio", "forja")
	var todos_disponibles := true
	for item_id in productos_ids:
		if int(existencias.get(item_id, 0)) <= 0:
			todos_disponibles = false
			break
	if todos_disponibles:
		flags["forja_stock_apertura_dia"] = dia
		if game_state.has_method("_al_cambio_guardable"):
			game_state.call("_al_cambio_guardable")
		return

	var ahora_ms := Time.get_ticks_msec()
	if _ultimo_intento_stock_apertura_forja_ms >= 0 and ahora_ms - _ultimo_intento_stock_apertura_forja_ms < 5000:
		return
	_ultimo_intento_stock_apertura_forja_ms = ahora_ms

	var bruna: Creature = null
	for npc_variant in npcs:
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var candidata := npc_variant as Creature
		var nombre := candidata.get_nombre_visual().strip_edges().to_lower()
		var personaje_id := candidata.get_personaje_game_id().strip_edges().to_lower()
		if nombre == "bruna" or personaje_id == "c84d2653-4244-40f5-a094-d19d14c308a0":
			bruna = candidata
			break
	if not is_instance_valid(bruna):
		return

	var minutos := 0
	if is_instance_valid(_world_atmosphere):
		var tiempo := _world_atmosphere.obtener_tiempo()
		minutos = clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	var producciones := registrar_produccion_actividad_interior(bruna, "forja", "forjar", minutos)
	if producciones <= 0:
		return

	flags["forja_stock_apertura_dia"] = dia
	if game_state.has_method("_al_cambio_guardable"):
		game_state.call("_al_cambio_guardable")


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
	var requeridos := obtener_requerimientos_insumos_recetas(recetas)

	var stock_destino: Dictionary = game_state.call("obtener_existencias_edificio", edificio_id)
	var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
	for item_id_variant in requeridos.keys():
		var item_id := str(item_id_variant)
		var objetivo := int(requeridos.get(item_id, 0))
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
