extends RefCounted
class_name NPCScheduleLocationCatalog

## Datos espaciales del reino de Torres: puertas, hogares, anclas y recorridos
## exteriores de sus habitantes. No contiene lógica de simulación.

const ENTRADAS_INTERIORES: Dictionary = {
	"panaderia": {"id": "panaderia", "pos": Vector2(-360.0, -86.0)},
	"posada": {"id": "posada", "pos": Vector2(360.0, -81.0)},
	"forja": {"id": "forja", "pos": Vector2(-500.0, 214.0)},
	"cuartel": {"id": "cuartel", "pos": Vector2(520.0, -390.0)},
	"registro": {"id": "registro", "pos": Vector2(1480.0, 33.0)},
	"casa_comercio": {"id": "casa_comercio", "pos": Vector2(500.0, 218.0)},
	"archivo_real": {"id": "archivo_real", "pos": Vector2(-170.0, -245.0)},
	"sala_consejo": {"id": "sala_consejo", "pos": Vector2(170.0, -240.0)},
	"casa_estudio": {"id": "casa_estudio", "pos": Vector2(-520.0, -393.0)},
	"casa_elian": {"id": "casa_elian", "pos": Vector2(700.0, -324.0)},
	"casa_bruna": {"id": "casa_bruna", "pos": Vector2(-1000.0, -324.0)},
	"casa_darven": {"id": "casa_darven", "pos": Vector2(850.0, -324.0)},
	"casa_saira": {"id": "casa_saira", "pos": Vector2(1000.0, -324.0)},
	"casa_narel": {"id": "casa_narel", "pos": Vector2(-850.0, -324.0)},
	"castillo": {"id": "castillo", "pos": Vector2(0.0, -766.0)},
	"vivienda_oeste_01": {"id": "casa_vacia_01", "pos": Vector2(-700.0, -324.0)},
	"vivienda_oeste_02": {"id": "casa_vacia_02", "pos": Vector2(-1000.0, -74.0)},
	"vivienda_oeste_03": {"id": "casa_vacia_03", "pos": Vector2(-850.0, -74.0)},
	"vivienda_oeste_04": {"id": "casa_vacia_04", "pos": Vector2(-700.0, -74.0)},
	"vivienda_oeste_05": {"id": "casa_vacia_05", "pos": Vector2(-1000.0, 176.0)},
	"vivienda_oeste_06": {"id": "casa_vacia_06", "pos": Vector2(-850.0, 176.0)},
	"vivienda_oeste_07": {"id": "casa_vacia_07", "pos": Vector2(700.0, -74.0)},
	"vivienda_oeste_08": {"id": "casa_vacia_08", "pos": Vector2(850.0, -74.0)},
	"vivienda_oeste_10": {"id": "casa_vacia_10", "pos": Vector2(1000.0, -74.0)},
	"vivienda_oeste_11": {"id": "casa_vacia_11", "pos": Vector2(850.0, 176.0)},
	"casa_granjeros": {"id": "casa_granjeros", "pos": Vector2(950.0, 870.0)}
}


const HOGARES_NPC: Dictionary = {
	"elian": "casa_elian",
	"bruna": "casa_bruna",
	"darven": "casa_darven",
	"saira": "casa_saira",
	"narel": "casa_narel",
	"abel": "castillo",
	"liam": "castillo",
	"mara": "vivienda_oeste_01",
	"ivo": "vivienda_oeste_02",
	"nima": "vivienda_oeste_03"
}


const POSICIONES_PLAZA: Dictionary = {
	"elian": Vector2(-72.0, 24.0),
	"bruna": Vector2(64.0, 32.0),
	"darven": Vector2(-24.0, -64.0),
	"saira": Vector2(76.0, -52.0),
	"narel": Vector2(-88.0, -48.0),
	"abel": Vector2(12.0, 76.0),
	"liam": Vector2(104.0, 20.0),
	"mara": Vector2(-132.0, -28.0),
	"ivo": Vector2(18.0, 132.0),
	"nima": Vector2(132.0, -18.0)
}


const DESPLAZAMIENTOS_PASEO_EXTERIOR_DEFAULT: Array[Vector2] = [
	Vector2(-28.0, -12.0), Vector2(24.0, -18.0),
	Vector2(32.0, 10.0), Vector2(-18.0, 28.0),
	Vector2(4.0, -34.0), Vector2(18.0, 32.0),
	Vector2(-34.0, 12.0)
]


const DESPLAZAMIENTOS_PASEO_EXTERIOR: Dictionary = {
	# Elian suele volver hacia el acceso de la panadería y detenerse a saludar.
	"elian": [Vector2(-24.0, -8.0), Vector2(-12.0, 22.0), Vector2(18.0, 12.0), Vector2(8.0, -24.0)],
	# Bruna hace recorridos cortos; no suele alejarse demasiado de su punto.
	"bruna": [Vector2(-14.0, 8.0), Vector2(12.0, -10.0), Vector2(18.0, 18.0)],
	# Darven mantiene una vuelta más amplia y ordenada por el perímetro.
	"darven": [Vector2(-30.0, -18.0), Vector2(28.0, -16.0), Vector2(30.0, 20.0), Vector2(-26.0, 24.0)],
	# Saira se mueve entre distintos sectores, como si revisara puestos y saludara.
	"saira": [Vector2(26.0, -22.0), Vector2(34.0, 8.0), Vector2(-18.0, 26.0), Vector2(-30.0, -8.0)],
	# Narel se detiene cerca de puntos de observación y cambia de dirección.
	"narel": [Vector2(-22.0, -26.0), Vector2(8.0, -34.0), Vector2(24.0, 6.0)],
	# Mara prefiere bordear la plaza y evitar el centro.
	"mara": [Vector2(-34.0, -12.0), Vector2(-26.0, 22.0), Vector2(12.0, 32.0)],
	# Ivo recorre distancias menores y descansa más entre paseos.
	"ivo": [Vector2(-12.0, 8.0), Vector2(12.0, -8.0), Vector2(18.0, 12.0)],
	# Nima alterna observación y pequeños cambios de posición.
	"nima": [Vector2(0.0, -30.0), Vector2(24.0, -18.0), Vector2(-18.0, -20.0), Vector2(12.0, 24.0)]
}


const POSICIONES: Dictionary = {
	"plaza": Vector2(0.0, 0.0),
	"panaderia": Vector2(-360.0, -86.0),
	"posada": Vector2(360.0, -81.0),
	"forja": Vector2(-500.0, 214.0),
	"cuartel": Vector2(520.0, -390.0),
	"registro": Vector2(1480.0, 33.0),
	"casa_comercio": Vector2(500.0, 218.0),
	"archivo_real": Vector2(-170.0, -245.0),
	"sala_consejo": Vector2(170.0, -240.0),
	"casa_estudio": Vector2(-520.0, -393.0),
	"casa_elian": Vector2(700.0, -324.0),
	"casa_bruna": Vector2(-1000.0, -324.0),
	"casa_darven": Vector2(850.0, -324.0),
	"casa_saira": Vector2(1000.0, -324.0),
	"casa_narel": Vector2(-850.0, -324.0),
	"castillo": Vector2(0.0, -766.0),
	"vivienda_oeste_01": Vector2(-700.0, -324.0),
	"vivienda_oeste_02": Vector2(-1000.0, -74.0),
	"vivienda_oeste_03": Vector2(-850.0, -74.0),
	"vivienda_oeste_04": Vector2(-700.0, -74.0),
	"vivienda_oeste_05": Vector2(-1000.0, 176.0),
	"vivienda_oeste_06": Vector2(-850.0, 176.0),
	"vivienda_oeste_07": Vector2(700.0, -74.0),
	"vivienda_oeste_08": Vector2(850.0, -74.0),
	"vivienda_oeste_10": Vector2(1000.0, -74.0),
	"vivienda_oeste_11": Vector2(850.0, 176.0),
	"casa_granjeros": Vector2(950.0, 870.0)
}
