extends RefCounted
class_name NpcShopCatalog
## Resuelve qué habitantes pueden atender una tienda según su rutina actual.
## Se mantiene separado de la interfaz para que Creature no tenga que invocar
## métodos estáticos sobre un recurso GDScript cargado dinámicamente.

const TIENDAS: Dictionary = {
	"taberna": {
		"nombre": "Taberna",
		"productos": ["guiso de hongos", "pastel de manzana", "infusión de pétalos", "cerveza", "vino"],
		"actividades": ["atender"]
	},
	"clinica": {
		"nombre": "Clínica",
		"productos": ["ungüento cicatrizante", "tónico vigorizante", "ampolla de eterium"],
		"actividades": ["atender"]
	},
	"panaderia": {
		"nombre": "Panadería",
		"productos": ["pan"],
		"actividades": ["atender"]
	},
	"forja": {
		"nombre": "Forja",
		"productos": ["espada de madera", "espada de piedra", "hacha de hierro", "azada de hierro", "pala de hierro", "pico de hierro"],
		"actividades": ["forjar", "revisar_herramientas"]
	},
	"casa_comercio": {
		"nombre": "Casa de comercio",
		"productos": ["cartas aoris", "plumas aoris", "arco aoris", "espada aoris", "casco aoris", "pechera aoris"],
		"actividades": ["comerciar"]
	}
}


static func clave_negocio_para_ubicacion(ubicacion: String, vendedor_id: String = "") -> String:
	var clave := ubicacion.strip_edges().to_lower()
	match clave:
		"casa_comercio":
			return "saira"
		"panaderia":
			return "panaderia"
		"forja":
			return "forja"
		_:
			var vendedor := vendedor_id.strip_edges().to_lower()
			return vendedor if not vendedor.is_empty() else clave


static func tienda_para_npc(npc: Node) -> Dictionary:
	if not is_instance_valid(npc):
		return {}
	# Estas metadata no existen en todos los estados del NPC.
	if not npc.has_meta("rutina_en_edificio") or not bool(npc.get_meta("rutina_en_edificio")):
		return {}
	if not npc.has_meta("rutina_ubicacion"):
		return {}

	var ubicacion := str(npc.get_meta("rutina_ubicacion")).strip_edges().to_lower()
	var tienda_variant: Variant = TIENDAS.get(ubicacion, {})
	if not tienda_variant is Dictionary:
		return {}
	var resultado := (tienda_variant as Dictionary).duplicate(true)

	var datos_variant: Variant = npc.get("datos")
	var actividad := str((datos_variant as Dictionary).get("actividad_actual", "")) if datos_variant is Dictionary else ""
	var actividades: Array = resultado.get("actividades", [])
	if not actividades.has(actividad):
		return {}

	resultado["ubicacion"] = ubicacion
	resultado["vendedor"] = str(npc.call("get_nombre_visual")) if npc.has_method("get_nombre_visual") else "Comerciante"
	return resultado
