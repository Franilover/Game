extends RefCounted
class_name TorresRoomFurnitureBuilder
## Distribuye el mobiliario y las estaciones contextuales de cada tipo de interior.
## ReinoTorres conserva la creación de nodos y sus reglas de interacción.

const TORRES_VIVERO_BUILDER: Script = preload("res://scripts/world/kingdoms/torres_vivero_builder.gd")


static func construir(
	cuarto: Node2D,
	tipo: String,
	reino: Node,
	texturas: Dictionary
) -> void:
	match tipo:
		"castillo":
			_mueble(reino, cuarto, texturas, "MesaDelTrono", "mesa_documentos", Vector2(0, -78), Vector2(1.5, 1.0), 1)
			_mueble(reino, cuarto, texturas, "MesaAudiencias", "mesa", Vector2(0, 28), Vector2(2.0, 1), 1)
			for i in range(4):
				var x := -150.0 + float(i) * 100.0
				_agregar_sprite_mueble(cuarto, "AsientoAudiencia%d" % i, MUEBLE_ASIENTO, Vector2(x, 88), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "ArmarioCastilloOeste", "armario", Vector2(-205, -125), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "ArmarioCastilloEste", "armario", Vector2(205, -125), Vector2(0.9, 0.9), 1)
		"panaderia":
			# Zona de producción a la izquierda y exhibición continua al fondo.
			_mueble(reino, cuarto, texturas, "Horno", "horno", Vector2(-190, -78), Vector2(1.8, 1.8), 1)
			for i in range(4):
				_agregar_sprite_mueble(cuarto, "EstanteriaPan%d" % i, MUEBLE_ESTANTERIA_PAN, Vector2(-35 + i * 66, -122), Vector2(1.35, 1.35), 1)
			_mueble(reino, cuarto, texturas, "Mostrador", "mesa_platos", Vector2(65, -12), Vector2(1.25, 1.05), 1)
			_mueble(reino, cuarto, texturas, "MesaAmasado", "mesa", Vector2(-35, 78), Vector2(1.2, 1), 1)
			_mueble(reino, cuarto, texturas, "SillaPanadero", "silla_derecha", Vector2(55, 105), Vector2.ONE, 1, true)
			_mueble(reino, cuarto, texturas, "AlmacenHarina", "armario", Vector2(-205, 65), Vector2(0.9, 0.9), 1)
		"posada":
			# Vestíbulo compacto a la izquierda, sin invadir el corredor.
			_mueble(reino, cuarto, texturas, "MostradorRecepcion", "mesa", Vector2(-150, -112), Vector2(1.5, 0.9), 1)
			_mueble(reino, cuarto, texturas, "ArmarioPosada", "armario", Vector2(-230, -108), Vector2(0.85, 0.85), 1)
			reino.call("_agregar_estacion_posada", cuarto, Vector2(-150, -78))
			_mueble(reino, cuarto, texturas, "Mesa0", "mesa_platos", Vector2(-224, 18), Vector2(0.85, 0.82), 1)
			_mueble(reino, cuarto, texturas, "SillaMesa0", "silla_frente", Vector2(-224, 52), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "SillaExtra0", "silla_frente", Vector2(-224, 84), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "Mesa1", "mesa_platos", Vector2(-122, 18), Vector2(0.85, 0.82), 1)
			_mueble(reino, cuarto, texturas, "SillaMesa1", "silla_frente", Vector2(-122, 52), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "SillaExtra1", "silla_frente", Vector2(-122, 84), Vector2(0.9, 0.9), 1)
			reino.call("_construir_pasillo_posada", cuarto)
		"vivero":
			var tilemap_tierra: TileMapDual = TORRES_VIVERO_BUILDER.crear_tilemap_tierra(cuarto)
			var capa_humedad: TileMapLayer = TORRES_VIVERO_BUILDER.crear_capa_tierra_mojada(cuarto)
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalOeste", Vector2(-155, -5), Vector2i(3, 2))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalCentro", Vector2(0, -5), Vector2i(3, 2))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalEste", Vector2(155, -5), Vector2i(3, 2))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalSurOeste", Vector2(-155, 92), Vector2i(3, 1))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalSurCentro", Vector2(0, 92), Vector2i(3, 1))
			if is_instance_valid(tilemap_tierra):
				tilemap_tierra.call_deferred("reconstruir_renderer_dual")
			_mueble(reino, cuarto, texturas, "MesaPreparacionCultivo", "mesa", Vector2(115, -125), Vector2(1.1, 0.95), 1)
			reino.call("_agregar_estacion_edificio", cuarto, "vivero", "Revisar vivero", Vector2(115, -98))
			_mueble(reino, cuarto, texturas, "CofreSemillasVivero", "cofre", Vector2(210, 105), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "ArmarioHerramientasVivero", "armario", Vector2(-220, 105), Vector2(0.85, 0.85), 1)
		"herbolario":
			_mueble(reino, cuarto, texturas, "MesaElaboracionHerbolario", "mesa_documentos", Vector2(-105, -78), Vector2(1.35, 1.05), 1)
			reino.call("_agregar_estacion_edificio", cuarto, "herbolario_elaboracion", "Elaborar infusiones y remedios", Vector2(-105, -48))
			_mueble(reino, cuarto, texturas, "MesaSecadoTrituracionHerbolario", "mesa_platos", Vector2(90, -78), Vector2(1.25, 1.05), 1)
			reino.call("_agregar_estacion_edificio", cuarto, "herbolario_procesamiento", "Secar y triturar materiales", Vector2(90, -48))
			_mueble(reino, cuarto, texturas, "ArmarioMuestrasHerbolario", "armario", Vector2(-205, 82), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "EstanteHerbolario", "armario", Vector2(205, 82), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "CofreMuestrasHerbolario", "cofre", Vector2(0, 115), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "SillaInvestigacionHerbolario", "silla_frente", Vector2(-105, -25), Vector2.ONE, 1)
		"taberna":
			# Barra al fondo y cinco mesas en dos zonas para que los grupos
			# puedan reunirse sin bloquear el acceso ni la circulación central.
			_mueble(reino, cuarto, texturas, "BarraTaberna", "mesa_platos", Vector2(0, -135), Vector2(2.0, 1.1), 1)
			_mueble(reino, cuarto, texturas, "EstanteTaberna", "armario", Vector2(-255, -125), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "HogarTaberna", "horno", Vector2(255, -125), Vector2(1.25, 1.25), 1)
			for i in range(5):
				var x := -250.0 + float(i) * 125.0
				var y := 12.0 if i % 2 == 0 else 82.0
				_agregar_sprite_mueble(cuarto, "MesaTaberna%d" % i, MUEBLE_MESA_PLATOS, Vector2(x, y), Vector2(0.95, 0.9), 1)
				_agregar_sprite_mueble(cuarto, "SillaTaberna%dA" % i, MUEBLE_SILLA_FRENTE, Vector2(x - 24, y + 34), Vector2.ONE, 1)
				_agregar_sprite_mueble(cuarto, "SillaTaberna%dB" % i, MUEBLE_SILLA_FRENTE, Vector2(x + 24, y - 34), Vector2.ONE, 1)
			# Menú de sala común desactivado temporalmente.
		"escuela":
			# Aula ampliada: cuatro columnas de pupitres y un corredor central.
			_mueble(reino, cuarto, texturas, "PizarraEscuela", "mesa_documentos", Vector2(0, -145), Vector2(1.8, 0.8), 1)
			_mueble(reino, cuarto, texturas, "MesaDocenteEscuela", "mesa", Vector2(0, -98), Vector2(1.4, 0.9), 1)
			for fila in range(2):
				for columna in range(4):
					var x := -225.0 + float(columna) * 150.0
					var y := -12.0 + float(fila) * 100.0
					_agregar_sprite_mueble(cuarto, "PupitreEscuela_%d_%d" % [fila, columna], MUEBLE_MESA_DOCUMENTOS, Vector2(x, y), Vector2(0.8, 0.7), 1)
					_agregar_sprite_mueble(cuarto, "AsientoEscuela_%d_%d" % [fila, columna], MUEBLE_SILLA_FRENTE, Vector2(x, y + 28), Vector2(0.8, 0.8), 1)
			_mueble(reino, cuarto, texturas, "EstanteEscuelaOeste", "armario", Vector2(-275, 112), Vector2(0.85, 0.85), 1)
			_mueble(reino, cuarto, texturas, "EstanteEscuelaEste", "armario", Vector2(275, 112), Vector2(0.85, 0.85), 1)
			# Consulta de lecciones desactivada temporalmente.
		"habitacion_posada":
			_mueble(reino, cuarto, texturas, "CamaHabitacion", "cama", Vector2(-130, -75), Vector2(1.1, 1.1), 1)
			_mueble(reino, cuarto, texturas, "CofreHabitacion", "cofre", Vector2(155, 78), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "MesaHabitacion", "mesa", Vector2(125, -85), Vector2(1.0, 0.9), 1)
			_mueble(reino, cuarto, texturas, "SillaHabitacion", "silla_frente", Vector2(125, -38), Vector2.ONE, 1)
		"forja":
			_mueble(reino, cuarto, texturas, "Hogar", "horno", Vector2(-175, -82), Vector2(1.8, 1.8), 1)
			reino.call("_agregar_estacion_edificio", cuarto, "horno", "Fundir minerales", Vector2(-175, -25))
			_mueble(reino, cuarto, texturas, "Yunque", "yunque", Vector2(65, -20), Vector2(1.3, 1.3), 1)
			_mueble(reino, cuarto, texturas, "BancoHerramientas", "mesa_documentos", Vector2(105, 92), Vector2(1.2, 1), 1)
			_mueble(reino, cuarto, texturas, "MesaInspeccionEquipo", "mesa_documentos", Vector2(180, -75), Vector2(1.25, 1.0), 1)
			_mueble(reino, cuarto, texturas, "AsientoInspeccionEquipo", "silla_frente", Vector2(180, -20), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "AlmacenForja", "armario", Vector2(-190, 95), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "MaterialesForja", "cofre", Vector2(195, 95), Vector2(0.85, 0.85), 1)
			reino.call("_agregar_estacion_edificio", cuarto, "forja", "Reparar herramientas", Vector2(65, 20))
			# Mesa de análisis desactivada temporalmente; se conserva el mobiliario.
		"archivo":
			_mueble(reino, cuarto, texturas, "EstanteArchivoOeste", "armario", Vector2(-195, -105), Vector2(1.0, 1.0), 1)
			_mueble(reino, cuarto, texturas, "EstanteArchivoCentro", "armario", Vector2(-95, -105), Vector2(1.0, 1.0), 1)
			_mueble(reino, cuarto, texturas, "EstanteArchivoEste", "armario", Vector2(195, -105), Vector2(1.0, 1.0), 1)
			_mueble(reino, cuarto, texturas, "MesaDocumentosPersonajes", "mesa_documentos", Vector2(-105, 38), Vector2(1.35, 1.0), 1)
			_mueble(reino, cuarto, texturas, "AsientoPersonajes", "silla_frente", Vector2(-105, 88), Vector2.ONE, 1)
			# Consulta de documentos de personajes desactivada temporalmente.
			_mueble(reino, cuarto, texturas, "MesaHistoriaTorres", "mesa_documentos", Vector2(105, 38), Vector2(1.35, 1.0), 1)
			_mueble(reino, cuarto, texturas, "AsientoHistoria", "silla_frente", Vector2(105, 88), Vector2.ONE, 1)
			# Consulta de historia de Torres desactivada temporalmente.
		"biblioteca":
			# Estanterías perimetrales, consulta central y dos puestos laterales
			# que aprovechan el ancho extra sin cerrar el corredor de entrada.
			for x in [-280.0, -140.0, 0.0, 140.0, 280.0]:
				_agregar_sprite_mueble(cuarto, "EstanteriaBiblioteca_%d" % int(x), MUEBLE_ARMARIO, Vector2(x, -122), Vector2(0.95, 0.95), 1)
			_mueble(reino, cuarto, texturas, "MesaConsultaBiblioteca", "mesa_documentos", Vector2(0, -28), Vector2(1.45, 1.0), 1)
			_mueble(reino, cuarto, texturas, "MostradorBiblioteca", "mesa", Vector2(0, 105), Vector2(1.5, 1.0), 1)
			_mueble(reino, cuarto, texturas, "MesaLecturaOeste", "mesa_documentos", Vector2(-230, 30), Vector2(0.9, 0.85), 1)
			_mueble(reino, cuarto, texturas, "MesaLecturaEste", "mesa_documentos", Vector2(230, 30), Vector2(0.9, 0.85), 1)
			_mueble(reino, cuarto, texturas, "SillaBibliotecaOeste", "silla_frente", Vector2(-105, 55), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "SillaBibliotecaEste", "silla_frente", Vector2(105, 55), Vector2.ONE, 1)
		"centro_expediciones":
			# La mesa central organiza las rutas; las mesas laterales sirven para
			# revisar mapas y preparar el equipo antes de salir.
			_mueble(reino, cuarto, texturas, "MesaPlanificacionGremio", "mesa_documentos", Vector2(0, -28), Vector2(1.8, 1.25), 1)
			_mueble(reino, cuarto, texturas, "MesaRegistroGarumis", "mesa_documentos", Vector2(0, -145), Vector2(1.25, 1.0), 1)
			_mueble(reino, cuarto, texturas, "AsientoRegistroGarumis", "silla_frente", Vector2(0, -102), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "ArmarioEquipoExpedicionesOeste", "armario", Vector2(-270, -112), Vector2(0.95, 0.95), 1)
			_mueble(reino, cuarto, texturas, "ArmarioEquipoExpedicionesEste", "armario", Vector2(270, -112), Vector2(0.95, 0.95), 1)
			_mueble(reino, cuarto, texturas, "MesaMapasOeste", "mesa_documentos", Vector2(-225, 8), Vector2(0.9, 0.85), 1)
			_mueble(reino, cuarto, texturas, "MesaMapasEste", "mesa_documentos", Vector2(225, 8), Vector2(0.9, 0.85), 1)
			_mueble(reino, cuarto, texturas, "CajaProvisionesExpedicionesOeste", "cofre", Vector2(-185, 112), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "CajaProvisionesExpedicionesEste", "cofre", Vector2(185, 112), Vector2(0.9, 0.9), 1)
			reino.call("_agregar_estacion_edificio", cuarto, "centro_expediciones", "Mesa de expediciones", Vector2(0, 12))
			reino.call("_agregar_estacion_edificio", cuarto, "viaje_reinos", "Viajar entre reinos", Vector2(0, 145))
		"clinica":
			# La recepción queda al fondo; las camas se mantienen como decoración
			# clínica y no heredan la acción de dormir de las camas domésticas.
			_mueble(reino, cuarto, texturas, "MostradorClinica", "mesa_documentos", Vector2(0, -118), Vector2(1.45, 1.0), 1)
			_mueble(reino, cuarto, texturas, "ArmarioMedicinasClinicaOeste", "armario", Vector2(-205, -112), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "ArmarioMedicinasClinicaEste", "armario", Vector2(205, -112), Vector2(0.9, 0.9), 1)
			_decorativo(reino, cuarto, texturas, "CamaAtencionClinicaOeste", "cama", Vector2(-125, 8), Vector2(1.05, 1.05), 1)
			_decorativo(reino, cuarto, texturas, "CamaAtencionClinicaEste", "cama", Vector2(125, 8), Vector2(1.05, 1.05), 1)
			_mueble(reino, cuarto, texturas, "AsientoClinicaOeste", "silla_frente", Vector2(-125, 72), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "AsientoClinicaEste", "silla_frente", Vector2(125, 72), Vector2.ONE, 1)
		"consejo":
			_mueble(reino, cuarto, texturas, "MesaConsejo", "mesa_documentos", Vector2(0, -5), Vector2(2.0, 1.25), 1)
			# Punto de consulta delante de la mesa: el mobiliario por sí solo
			# no recibe interacciones contextuales.
			reino.call("_agregar_estacion_edificio", cuarto, "consejo", "Consultar registro del Consejo", Vector2(0, 48))
			for i in range(8):
				var x := -240.0 + float(i % 4) * 160.0
				var y := -105.0 if i < 4 else 92.0
				_agregar_sprite_mueble(cuarto, "SillaConsejo%d" % i, MUEBLE_SILLA_DERECHA, Vector2(x, y), Vector2.ONE, 1, x > 0.0)
			_mueble(reino, cuarto, texturas, "ArmarioConsejo", "armario", Vector2(275, -125), Vector2(0.85, 0.85), 1)
		"oris":
			_mueble(reino, cuarto, texturas, "ArmarioOrisOeste", "armario", Vector2(-195, -105), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "ArmarioOrisEste", "armario", Vector2(195, -105), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "MesaMuestras", "mesa_platos", Vector2(-105, 5), Vector2(1.0, 1.0), 1)
			_mueble(reino, cuarto, texturas, "MesaEstudio", "mesa_documentos", Vector2(65, 28), Vector2(1.5, 1.1), 1)
			_mueble(reino, cuarto, texturas, "SillaEstudio", "silla_frente", Vector2(65, 82), Vector2.ONE, 1)
		"laboratorio":
			# Una única mesa de análisis: el resto de procedimientos se integrará
			# aquí cuando existan mecánicas reales que los justifiquen.
			_mueble(reino, cuarto, texturas, "MesaAnalisis", "mesa_documentos", Vector2(0, -42), Vector2(1.45, 1.15), 1)
			_mueble(reino, cuarto, texturas, "AsientoAnalisis", "silla_derecha", Vector2(-55, 18), Vector2.ONE, 1)
		"comercio":
			# Casa de Comercio: almacén y sala de venta de Saira. El pasillo
			# central queda despejado desde la entrada hasta el mostrador.
			_mueble(reino, cuarto, texturas, "EstanteriaMercanciaOeste", "armario", Vector2(-238, -112), Vector2(1.05, 1.0), 1)
			_mueble(reino, cuarto, texturas, "EstanteriaMercanciaEste", "armario", Vector2(238, -112), Vector2(1.05, 1.0), 1)
			_mueble(reino, cuarto, texturas, "MesaRecepcionImportaciones", "mesa_documentos", Vector2(-190, 58), Vector2(1.2, 1.0), 1)
			_mueble(reino, cuarto, texturas, "MesaClasificacionMercancia", "mesa", Vector2(190, 58), Vector2(1.15, 1.0), 1)
			reino.call("_agregar_puesto_comercio", cuarto, "Saira", Vector2(0, 34))
		"registro", "almacen":
			_mueble(reino, cuarto, texturas, "Mostrador", "mesa", Vector2(0, -95), Vector2(1.9, 1), 1)
			_mueble(reino, cuarto, texturas, "EstanteComercioOeste", "armario", Vector2(-190, -95), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "EstanteComercioEste", "armario", Vector2(190, -95), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "MesaInventario", "mesa_documentos", Vector2(0, 55), Vector2(1.35, 1), 2)
			_mueble(reino, cuarto, texturas, "SillaInventario", "silla_frente", Vector2(0, 103), Vector2.ONE, 1)
		"cuartel":
			_mueble(reino, cuarto, texturas, "ArmarioCuartelOeste", "armario", Vector2(-205, -118), Vector2(0.85, 0.85), 1)
			_mueble(reino, cuarto, texturas, "ArmarioCuartelEste", "armario", Vector2(205, -118), Vector2(0.85, 0.85), 1)
			_mueble(reino, cuarto, texturas, "MesaLicencias", "mesa_documentos", Vector2(-105, 65), Vector2(1.2, 1), 1)
			reino.call("_agregar_estacion_edificio", cuarto, "cuartel", "Licencias y entrenamiento", Vector2(-105, 65))
			_mueble(reino, cuarto, texturas, "MesaArsenal", "mesa", Vector2(105, 65), Vector2(1.2, 1), 1)
			_mueble(reino, cuarto, texturas, "MesaEntrenamiento", "mesa", Vector2(0, -5), Vector2(1.45, 1.15), 1)
		"taller", "carpinteria":
			_mueble(reino, cuarto, texturas, "BancoTrabajo", "mesa_documentos", Vector2(-25, 5), Vector2(1.6, 1.1), 1)
			_mueble(reino, cuarto, texturas, "Materiales", "cofre", Vector2(180, 72), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "ArmarioHerramientas", "armario", Vector2(-190, -105), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "ArmarioMateriales", "armario", Vector2(190, -105), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "AsientoTrabajo", "asiento", Vector2(-25, 65), Vector2.ONE, 1)
			if tipo == "carpinteria":
				reino.call("_agregar_estacion_edificio", cuarto, "carpinteria", "Encargar muebles", Vector2(-25, 5))
		"granero", "molino", "semillas":
			_mueble(reino, cuarto, texturas, "AlmacenOeste", "armario", Vector2(-190, -100), Vector2(0.95, 0.95), 1)
			_mueble(reino, cuarto, texturas, "AlmacenEste", "armario", Vector2(190, -100), Vector2(0.95, 0.95), 1)
			_mueble(reino, cuarto, texturas, "MesaPesaje", "mesa", Vector2(0, 45), Vector2(1.5, 1), 1)
			_mueble(reino, cuarto, texturas, "SacoAlmacen", "cofre", Vector2(-145, 88), Vector2(0.85, 0.85), 1)
		"corrales":
			_mueble(reino, cuarto, texturas, "AlmacenForraje", "cofre", Vector2(-175, -90), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "MesaPreparacion", "mesa", Vector2(100, 65), Vector2(1.2, 1), 1)
			_mueble(reino, cuarto, texturas, "ArmarioCorrales", "armario", Vector2(195, -105), Vector2(0.85, 0.85), 1)
		"alfareria":
			_mueble(reino, cuarto, texturas, "HornoCeramica", "horno", Vector2(-130, -65), Vector2(1.8, 1.8), 1)
			_mueble(reino, cuarto, texturas, "MesaCeramica", "mesa", Vector2(65, 50), Vector2(1.3, 1), 1)
			_mueble(reino, cuarto, texturas, "AlmacenCeramica", "armario", Vector2(190, -100), Vector2(0.9, 0.9), 1)
		"vivienda":
			_mueble(reino, cuarto, texturas, "Cama", "cama", Vector2(-145, -55), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "Armario", "armario", Vector2(-205, -112), Vector2(0.85, 0.85), 1)
			_mueble(reino, cuarto, texturas, "Mesa", "mesa_platos", Vector2(65, 20), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "Silla", "silla_frente", Vector2(65, 65), Vector2.ONE, 1)
			_mueble(reino, cuarto, texturas, "Fogon", "horno", Vector2(165, -75), Vector2(0.9, 0.9), 1)
			_mueble(reino, cuarto, texturas, "Arcon", "cofre", Vector2(-55, 78), Vector2(0.9, 0.9), 1)


static func _mueble(
	reino: Node,
	cuarto: Node,
	texturas: Dictionary,
	nombre: String,
	clave_textura: String,
	posicion: Vector2,
	escala: Vector2 = Vector2.ONE,
	z: int = 1,
	flip_h: bool = false
) -> void:
	var textura := texturas.get(clave_textura, null) as Texture2D
	reino.call("_agregar_sprite_mueble", cuarto, nombre, textura, posicion, escala, z, flip_h)


static func _decorativo(
	reino: Node,
	cuarto: Node,
	texturas: Dictionary,
	nombre: String,
	clave_textura: String,
	posicion: Vector2,
	escala: Vector2 = Vector2.ONE,
	z: int = 1
) -> void:
	var textura := texturas.get(clave_textura, null) as Texture2D
	reino.call("_agregar_sprite_decorativo", cuarto, nombre, textura, posicion, escala, z)
