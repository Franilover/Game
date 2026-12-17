extends RefCounted
class_name NPCConversationStoryRules

## Selección de las líneas del encuentro de Mara, Ivo y Nima.
## La conversación se elige a partir del vínculo de los tres y del avance real
## de sus historias; la comprobación de presencia continúa en NPCConversationSystem.

static func seleccionar_lineas_encuentro_trio(
	cercania_total: float,
	tension_total: float,
	etapa_apoyo: int,
	etapa_investigacion: int
) -> Array[Dictionary]:
	if tension_total >= 4.0 or cercania_total < 5.0:
		return [
			{"npc":"nima","texto":"He dejado las notas a un lado por un rato. No hace falta que convirtamos cada encuentro en una investigación."},
			{"npc":"ivo","texto":"Eso me tranquiliza. Hoy prefiero que no todo gire alrededor de cómo me encuentro."},
			{"npc":"mara","texto":"Podemos hablar de cualquier otra cosa. Y si alguno quiere marcharse, no tiene que dar explicaciones."},
			{"npc":"nima","texto":"De acuerdo. Quería pasar tiempo con ustedes, no hacerles preguntas."},
			{"npc":"ivo","texto":"Entonces quedémonos un rato. Sin planes demasiado largos."}
		]
	if etapa_apoyo >= 2 and etapa_investigacion >= 2:
		return [
			{"npc":"nima","texto":"Ya ordené las observaciones y sé qué preguntas siguen abiertas. Hoy prefiero dejar el cuaderno en casa."},
			{"npc":"ivo","texto":"Y yo he aprendido que puedo pedir compañía sin sentir que les estoy cambiando los planes."},
			{"npc":"mara","texto":"Eso hace más fácil estar juntos. No tenemos que convertir cada paseo en una obligación."},
			{"npc":"nima","texto":"Me alegra que podamos hablar de otras cosas y seguir siendo honestos cuando algo nos preocupa."},
			{"npc":"ivo","texto":"Entonces hoy no hay notas ni recorridos largos. Sólo nosotros tres."},
			{"npc":"mara","texto":"Me parece un buen plan. Nos quedamos mientras estemos a gusto."}
		]
	return [
		{"npc":"nima","texto":"He dejado las notas en casa. Hoy quería encontrarme con ustedes sin estar pendiente del cuaderno."},
		{"npc":"ivo","texto":"Eso sí que es una novedad. ¿Podemos hablar de algo que no sea mi cansancio?"},
		{"npc":"mara","texto":"Podemos intentarlo. Aunque no prometo que Nima no encuentre algo interesante que observar."},
		{"npc":"nima","texto":"Sólo si ustedes me dan motivos. Por ahora me basta con que hayamos coincidido."},
		{"npc":"ivo","texto":"Me gusta esto. Estamos los tres y nadie tiene que seguir el ritmo de los demás."},
		{"npc":"mara","texto":"Entonces aprovechemos el rato. Podemos quedarnos aquí todo el tiempo que nos apetezca."}
	]
