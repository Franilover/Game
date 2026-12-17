extends RefCounted
class_name NPCConversationCatalog

# Contenido conversacional separado de la lógica de ejecución de NPC.
# Mantener aquí los datos permite revisar y ampliar historias sin inflar el sistema.

const ACONTECIMIENTOS_DIARIOS: Array[Dictionary] = [
	{"clave":"elian_saira_paquete","npc_a":"elian","npc_b":"saira","lineas":[{"npc":"saira","texto":"Dejé un pequeño paquete junto al horno. No era urgente, así que no quise interrumpirte."},{"npc":"elian","texto":"Lo vi al llegar. Gracias por traerlo hasta aquí; hoy tenía las manos ocupadas desde temprano."},{"npc":"saira","texto":"No todo lo que transporto tiene que convertirse en un encargo."},{"npc":"elian","texto":"Entonces la próxima vez te guardaré algo para el camino."}]},
	{"clave":"bruna_darven_cartel","npc_a":"bruna","npc_b":"darven","lineas":[{"npc":"darven","texto":"El cartel de la plaza volvió a torcerse. Esta vez lo encontré antes de que cayera."},{"npc":"bruna","texto":"Puedo reforzar el soporte, pero alguien tendrá que dejar de colgar avisos en el borde."},{"npc":"darven","texto":"Hablaré con quienes lo usan. No quiero que termines reparándolo cada dos días."},{"npc":"bruna","texto":"Con que no lo conviertan en un tablón de anuncios improvisado, me basta."}]},
	{"clave":"narel_saira_noticia","npc_a":"narel","npc_b":"saira","conocimientos":[{"clave":"reflejo_arboles","tema":"reflejo_en_el_camino","titulo":"el reflejo entre los árboles","detalle":"Dos viajeros reportaron un reflejo entre los árboles; ninguno se acercó.","verificacion":"testimonio_no_verificado","fuente":"viajeros","destinatario":"saira"}],"transmisiones":[{"clave":"reflejo_arboles","origen":"saira","destino":"narel"}],"lineas":[{"npc":"narel","texto":"Mencionaste una luz extraña cerca del camino. ¿Alguien más la vio?"},{"npc":"saira","texto":"Dos viajeros hablaron de un reflejo entre los árboles, pero ninguno se acercó."},{"npc":"narel","texto":"Entonces lo anotaré como un testimonio sin verificar, no como un fenómeno confirmado."},{"npc":"saira","texto":"Por eso te lo cuento a ti. Sabía que no ibas a convertirlo en una historia enorme."}]},
	{"clave":"elian_bruna_pan","npc_a":"elian","npc_b":"bruna","lineas":[{"npc":"elian","texto":"Aparté una pieza de pan de la última hornada. Quedó más dura de lo que esperaba."},{"npc":"bruna","texto":"No está tan mal. Servirá para probar si el filo de mi herramienta nueva aguanta."},{"npc":"elian","texto":"Preferiría que no usaras mi pan como material de prueba."},{"npc":"bruna","texto":"Entonces la próxima vez hazlo un poco más blando. Problema resuelto."}]},
	{"clave":"darven_narel_turno","npc_a":"darven","npc_b":"narel","lineas":[{"npc":"darven","texto":"Hoy la plaza estuvo más tranquila durante el cambio de turno."},{"npc":"narel","texto":"¿Lo atribuyes a la hora o a que hubo menos viajeros?"},{"npc":"darven","texto":"A ambas cosas, probablemente. No tengo suficientes días comparables."},{"npc":"narel","texto":"Puedo llevar un registro sencillo. Así no dependeremos sólo de la impresión."}]},
	{"clave":"elian_darven_merienda","npc_a":"elian","npc_b":"darven","lineas":[{"npc":"elian","texto":"Te dejé una merienda en el mostrador. Ayer terminaste el turno bastante tarde."},{"npc":"darven","texto":"La encontré. No hacía falta que te tomaras esa molestia."},{"npc":"elian","texto":"No es molestia preparar una porción más."},{"npc":"darven","texto":"Entonces procuraré pasar antes de que se enfríe la próxima vez."}]},
	{"clave":"narel_bruna_medidas","npc_a":"narel","npc_b":"bruna","lineas":[{"npc":"narel","texto":"He ordenado las notas de las últimas reparaciones. Hay una medida que se repite."},{"npc":"bruna","texto":"Si es la del soporte pequeño, ya la conozco. Hice tres iguales esta semana."},{"npc":"narel","texto":"Precisamente. Parece que esa pieza está resolviendo más de un problema."},{"npc":"bruna","texto":"Entonces dejaré un par preparados. No cuesta nada adelantarse."}]}
]

const CONVERSACIONES_REUNION_CASTILLO: Array[Dictionary] = [
	{
		"tipo_contenido":"opcional",
		"clave":"noche_darven_saira_rumores",
		"npc_a":"darven","npc_b":"saira","cinematica":true,
		"conocimientos":[{"clave":"luces_cantera","tema":"luces_cerca_de_la_cantera","titulo":"las luces cerca de la cantera","detalle":"Viajeros reportaron luces cerca de la vieja cantera; los relatos no coinciden en la hora.","verificacion":"rumor_no_verificado","fuente":"viajeros","destinatario":"saira"}],
		"transmisiones":[{"clave":"luces_cantera","origen":"saira","destino":"darven"}],
		"lineas":[
			{"npc":"saira","texto":"En el camino escuché que alguien vio luces cerca de la vieja cantera. Cada viajero lo cuenta de una forma distinta."},
			{"npc":"darven","texto":"¿Alguno dio una hora o un lugar preciso? No quiero enviar a nadie a buscar un relato que cambia cada vez."},
			{"npc":"saira","texto":"Dos coincidieron en el tramo, pero no en la hora. Puedo preguntarles de nuevo cuando regresen."},
			{"npc":"darven","texto":"Hazlo. Prefiero esperar una noche más antes que convertir un rumor en una alarma."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_bruna_narel_bomba",
		"npc_a":"bruna","npc_b":"narel","cinematica":false,
		"rutina_compartida":{"clave":"bruna_narel_revision","intervalo_dias":7,"lineas":[{"npc":"bruna","texto":"¿Trajiste las medidas que tomaste? Podemos revisar la unión antes de que empiece el trabajo."},{"npc":"narel","texto":"Sí. Las dejé ordenadas por pieza para que podamos comparar sin mezclar observaciones."},{"npc":"bruna","texto":"Bien. Revisamos primero la unión y después vemos si el resto necesita atención."}],"lineas_repetidas":[{"npc":"narel","texto":"He actualizado las medidas desde la última revisión."},{"npc":"bruna","texto":"Entonces comparemos los cambios. Así sabremos si hace falta intervenir otra vez."}]},
		"lineas":[
			{"npc":"narel","texto":"He estado pensando en la bomba del pozo. El desgaste parece concentrarse en una sola unión."},
			{"npc":"bruna","texto":"Eso no significa que el resto esté bien. Si sólo cambias esa pieza, quizá vuelva a fallar por otra parte."},
			{"npc":"narel","texto":"Por eso quería comparar las medidas antes de proponer una reparación."},
			{"npc":"bruna","texto":"Mañana la desmontamos juntos. Tú tomas las medidas y yo reviso las piezas. Así tendremos algo concreto."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_mara_darven_puerta",
		"npc_a":"mara","npc_b":"darven","cinematica":true,
		"lineas":[
			{"npc":"darven","texto":"Hoy preguntaron por una persona que llegó hace poco a Torres. No di ningún nombre."},
			{"npc":"mara","texto":"¿Querían saber quién era?"},
			{"npc":"darven","texto":"Sí. Les dije que no iba a dar nombres. Si tienen un motivo, pueden hablar con esa persona directamente."},
			{"npc":"mara","texto":"Gracias. Prefiero que no compartas información personal sin permiso."},
			{"npc":"darven","texto":"Lo entiendo. Si vuelven a preguntar, les diré que hablen contigo directamente."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_nima_narel_oris",
		"npc_a":"nima","npc_b":"narel","cinematica":false,
		"lineas":[
			{"npc":"nima","texto":"Hoy vi una variación en el fenómeno que estoy estudiando. No se repitió cuando intenté observarlo de nuevo."},
			{"npc":"narel","texto":"¿Anotaste las condiciones? Hora, distancia y cualquier cambio del entorno."},
			{"npc":"nima","texto":"Sí. También anoté que estaba cansada y que había gente hablando cerca. No quiero descartar esas variables."},
			{"npc":"narel","texto":"Buena decisión. Y recuerda que puedes dejar las notas para mañana. No tienes que resolverlo todo esta noche."},
			{"npc":"nima","texto":"Lo sé. De hecho, mañana había quedado con unos amigos. No pienso cancelar otra vez."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_ivo_elian_mesa",
		"npc_a":"ivo","npc_b":"elian","cinematica":true,
		"lineas":[
			{"npc":"elian","texto":"Te guardé un sitio. Hoy casi no coincidimos durante la tarde."},
			{"npc":"ivo","texto":"Me cansé antes de llegar al mercado y preferí volver a casa."},
			{"npc":"elian","texto":"Hiciste bien. Hay comida de sobra; puedes sentarte un rato si te apetece."},
			{"npc":"ivo","texto":"Gracias. A veces me cuesta decidir si salir cuando no sé cómo voy a estar."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_mara_nima_confianza",
		"npc_a":"mara","npc_b":"nima","cinematica":false,
		"rutina_compartida":{"clave":"mara_nima_paseo","intervalo_dias":7,"lineas":[{"npc":"nima","texto":"Me alegra que hayas podido venir. Podemos dar una vuelta por la plaza sin apurarnos."},{"npc":"mara","texto":"Sí. Me gusta que podamos pasar un rato juntas sin que todo gire alrededor de preguntas."},{"npc":"nima","texto":"Entonces podemos repetirlo cuando ambas tengamos tiempo."}],"lineas_repetidas":[{"npc":"mara","texto":"Hoy también tenía ganas de salir un rato."},{"npc":"nima","texto":"Me alegra que hayamos coincidido. No hace falta tener un plan complicado."}]},
		"lineas":[
			{"npc":"nima","texto":"Esta tarde iba a preguntarte algo, pero parecías ocupada. ¿Prefieres que no insista?"},
			{"npc":"mara","texto":"Puedes preguntar. Yo decidiré qué quiero responder."},
			{"npc":"nima","texto":"Me parece justo. En realidad sólo quería saber si te gustaría venir con nosotros a la plaza mañana."},
			{"npc":"mara","texto":"Eso sí puedo responderlo. Me gustaría. Gracias por invitarme sin pedir explicaciones."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_saira_ivo_viajes",
		"npc_a":"saira","npc_b":"ivo","cinematica":false,
		"rutina_compartida":{"clave":"saira_ivo_paseo","intervalo_dias":7,"lineas":[{"npc":"saira","texto":"Hoy podemos hacer ese paseo corto del que hablamos. Elegimos el camino y volvemos cuando quieras."},{"npc":"ivo","texto":"Me parece bien. Si necesito descansar, paramos un momento; no quiero que tengas que cambiar tus planes."},{"npc":"saira","texto":"No hay prisa. Podemos disfrutar el paseo a nuestro ritmo."}],"lineas_repetidas":[{"npc":"ivo","texto":"Me vino bien salir un rato. ¿Te apetece repetir el paseo?"},{"npc":"saira","texto":"Claro. No necesitamos ir lejos para aprovechar la tarde."}]},
		"lineas":[
			{"npc":"ivo","texto":"Siempre vuelves con alguna historia de tus viajes. ¿Nunca te cansas de estar en movimiento?"},
			{"npc":"saira","texto":"Claro que sí. Por eso aprendí a detenerme en lugares donde la gente me hace sentir bienvenida."},
			{"npc":"ivo","texto":"Yo suelo detenerme porque el cuerpo me obliga. A veces me gustaría elegirlo yo."},
			{"npc":"saira","texto":"Entonces mañana podemos elegir un paseo corto. El destino puede esperar; lo importante es que lo disfrutemos."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_abel_darven_guardia",
		"npc_a":"abel","npc_b":"darven","cinematica":false,
		"lineas":[
			{"npc":"abel","texto":"¿Crees que deberíamos ampliar las rondas nocturnas? Últimamente hay más movimiento en los caminos."},
			{"npc":"darven","texto":"Más rondas también significan menos descanso. Primero revisaría qué tramos necesitan atención de verdad."},
			{"npc":"abel","texto":"No quiero esperar a que ocurra algo para reaccionar."},
			{"npc":"darven","texto":"Y yo no quiero agotar a la guardia por una impresión. Mañana revisamos los registros y decidimos con datos."}
		]
	}
]

const CONVERSACIONES: Array[Dictionary] = [
	{
		"tipo_contenido":"historia",
		"clave": "elian_saira_hornada",
		"tono_relacion": "cercana",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira y Elian acuerdan coordinar los avisos de entrega."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"La entrega llega a tiempo y ambos comparten el resultado."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Su coordinación continúa incluso cuando no hay problemas con la ruta."}],
		"npc_a": "elian",
		"npc_b": "saira",
		"lineas": [
			{"npc":"saira","texto":"Me escribió el conductor. Dice que la rueda aguantó bien el resto del trayecto."},
			{"npc":"elian","texto":"Me alegra. La próxima vez espero tener los ingredientes antes de encender el horno."},
			{"npc":"saira","texto":"Puedo avisarte cuando el cargamento salga. Así no tendrás que calcularlo a ciegas."},
			{"npc":"elian","texto":"Eso me ayudaría bastante. Y si pasas temprano, te guardaré pan recién hecho."}
		],
		"lineas_alternativas": [
			{"npc":"elian","texto":"La gente pregunta si la harina volverá a llegar con retraso."},
			{"npc":"saira","texto":"Les dije que el aviso de ruta ya está circulando. No puedo prometer que no haya demoras, pero sí avisar a tiempo."},
			{"npc":"elian","texto":"Eso es suficiente para organizar los pedidos. Prefiero ajustar el trabajo antes que hacer esperar a todos."},
			{"npc":"saira","texto":"Entonces la próxima entrega te encontrará preparado."}
		],
		"lineas_siguientes": [{"npc":"saira","texto":"El conductor volvió a pasar por Torres. Esta vez llegó con tiempo de sobra."},{"npc":"elian","texto":"Y yo pude preparar la hornada sin cambiar la receta a mitad del trabajo."},{"npc":"saira","texto":"Parece que los avisos y la revisión del camino sirvieron para algo."},{"npc":"elian","texto":"Sí. Cuando vuelva a llegar harina, apartaré una parte para quienes ayudaron."}],
		"lineas_tercera_etapa": [{"npc":"saira","texto":"Ahora puedo avisarte de las entregas con más precisión. Ya sé cuánto margen necesitas."},{"npc":"elian","texto":"Y yo puedo organizar los pedidos sin cambiar todo a última hora. Nos entendimos bien."},{"npc":"saira","texto":"La próxima vez que pase por Torres, no vendré sólo por trabajo."},{"npc":"elian","texto":"Entonces dejaré algo preparado para compartir. No hace falta que traigas noticias cada vez."}],

	},
	{
		"tipo_contenido":"historia",
		"clave": "bruna_darven_camino",
		"tono_relacion": "tensa",
		"efectos_etapa": [{"confianza":0.0,"tension":1.0,"colaboracion":0.5,"resumen":"Bruna insiste en reparar el tramo y Darven registra el problema."},{"confianza":0.5,"tension":-1.5,"colaboracion":1.0,"resumen":"La revisión conjunta reduce sus diferencias."},{"confianza":0.5,"tension":-1.0,"colaboracion":0.5,"resumen":"Ambos reconocen el valor del trabajo del otro."}],
		"npc_a": "bruna",
		"npc_b": "darven",
		"lineas": [
			{"npc":"darven","texto":"He revisado el tramo que señalaste. La parte más irregular sigue necesitando mantenimiento."},
			{"npc":"bruna","texto":"Entonces no basta con llevar una rueda de repuesto. Hay que corregir el paso."},
			{"npc":"darven","texto":"Ya lo incluí en la revisión de la ruta. No quiero que otra carreta tenga que detenerse allí."},
			{"npc":"bruna","texto":"Bien. Cuando sepas cuándo van a repararlo, avísame. Puedo preparar las piezas necesarias."}
		],
		"lineas_alternativas": [
			{"npc":"darven","texto":"El equipo de mantenimiento podrá revisar el tramo mañana por la mañana."},
			{"npc":"bruna","texto":"Dejaré las piezas preparadas hoy. No quiero que pierdan tiempo esperando material."},
			{"npc":"darven","texto":"Me encargaré de que el acceso quede libre mientras trabajan."},
			{"npc":"bruna","texto":"Bien. Así cada cual hace su parte y terminamos antes."}
		],
		"lineas_siguientes": [{"npc":"bruna","texto":"El tramo ya está más firme. Revisé las piedras después del mantenimiento."},{"npc":"darven","texto":"El equipo terminó ayer. También dejaron libre el paso para las carretas."},{"npc":"bruna","texto":"Bien. Haré una última comprobación del eje de prueba antes de darlo por resuelto."},{"npc":"darven","texto":"Avísame si encuentras algo. Esta vez podremos corregirlo antes de que cause otro retraso."}],
		"lineas_tercera_etapa": [{"npc":"darven","texto":"El registro del camino queda actualizado. Si vuelve a deteriorarse, sabremos dónde empezar."},{"npc":"bruna","texto":"Y yo conservaré las medidas de las piezas. No tendremos que improvisar otra vez."},{"npc":"darven","texto":"Admito que tu insistencia ayudó a que revisáramos el tramo completo."},{"npc":"bruna","texto":"Y yo admito que mantener el paso vigilado mientras trabajaban fue útil. No estuvo mal coordinado."}],
"lineas_tercera_tension": [{"npc":"darven","texto":"El registro sigue incompleto. No puedo dar por resuelto el tramo sólo porque ahora parezca firme."},{"npc":"bruna","texto":"Y yo no voy a repetir una inspección cada vez que alguien dude de las piezas."},{"npc":"darven","texto":"No cuestiono tu trabajo. Necesito que el informe y la reparación coincidan."},{"npc":"bruna","texto":"Entonces revisemos ambos juntos. Pero esta vez no decidas antes de mirar."}]
	},
	{
		"tipo_contenido":"historia",
		"clave": "bruna_narel_evidencia",
		"tono_relacion": "cercana",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Bruna y Narel acuerdan contrastar mediciones y observaciones."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Separan las causas del daño con mejores evidencias."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Conservan un registro compartido para futuras revisiones."}],
		"npc_a": "bruna",
		"npc_b": "narel",
		"lineas": [
			{"npc":"narel","texto":"Tus observaciones sobre el eje coinciden con las marcas que registré en el camino."},
			{"npc":"bruna","texto":"No necesitabas una teoría complicada. La carga estaba mal distribuida y el terreno terminó de hacer el resto."},
			{"npc":"narel","texto":"Lo sé. Por eso separé las marcas observadas de la explicación que propuse."},
			{"npc":"bruna","texto":"Eso está bien. Si cambian las condiciones, revisamos la conclusión. No antes."}
		],
		"lineas_alternativas": [
			{"npc":"bruna","texto":"¿Terminaste de ordenar las notas de la carreta?"},
			{"npc":"narel","texto":"Sí. Añadí una sección para separar las observaciones nuevas de las anteriores."},
			{"npc":"bruna","texto":"Eso evitará que alguien confunda una medición vieja con el estado actual."},
			{"npc":"narel","texto":"Exactamente. Una anotación útil también debe indicar cuándo dejó de ser válida."}
		],
		"lineas_siguientes": [{"npc":"narel","texto":"Comparé las marcas nuevas con las primeras. La diferencia respalda la explicación del terreno."},{"npc":"bruna","texto":"¿Y la carga? ¿También la revisaste?"},{"npc":"narel","texto":"Sí. La distribución contribuyó, aunque por sí sola no explica todo el daño."},{"npc":"bruna","texto":"Entonces deja ambas causas en el informe. Así nadie simplifica el problema."}],
		"lineas_tercera_etapa": [{"npc":"bruna","texto":"Guardé una copia de las medidas que tomaste. Pueden servir para la próxima revisión."},{"npc":"narel","texto":"Las ordené por fecha y condición del terreno. Así podremos compararlas sin mezclar resultados."},{"npc":"bruna","texto":"Bien. La próxima vez que algo se rompa, tendremos un punto de partida."},{"npc":"narel","texto":"Y una razón para comprobar primero las piezas antes de formular una explicación."}]
	},
	{
		"tipo_contenido":"historia",
		"clave": "darven_saira_avisos",
		"tono_relacion": "prudente",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira y Darven establecen un canal para transmitir avisos fiables."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Los comerciantes reciben información más clara."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"La cooperación permite distribuir mejor las tareas de vigilancia."}],
		"npc_a": "darven",
		"npc_b": "saira",
		"lineas": [
			{"npc":"saira","texto":"Ya avisé a los comerciantes que suelen usar ese tramo. Algunos cambiarán la hora de salida."},
			{"npc":"darven","texto":"Agradezco que transmitieras el aviso sin exagerarlo. No hacía falta provocar alarma."},
			{"npc":"saira","texto":"Una ruta complicada ya es suficiente problema. No necesito inventar otro para que me escuchen."},
			{"npc":"darven","texto":"Si recibes noticias nuevas, tráelas al registro. Las contrastaremos antes de actuar."}
		],
		"lineas_alternativas": [
			{"npc":"saira","texto":"Un comerciante me preguntó si ya puede volver a usar el camino habitual."},
			{"npc":"darven","texto":"Puede pasar con precaución. La reparación completa todavía no está terminada."},
			{"npc":"saira","texto":"Le transmitiré eso. Es mejor una respuesta clara que un sí apresurado."},
			{"npc":"darven","texto":"Gracias. Así evitamos que alguien confunda una revisión con una reparación terminada."}
		],
		"lineas_siguientes": [{"npc":"saira","texto":"Los comerciantes ya están usando el aviso actualizado. Dos cambiaron sus horarios."},{"npc":"darven","texto":"La revisión terminó, pero mantendremos el registro por si vuelve a deteriorarse."},{"npc":"saira","texto":"Les diré que pueden retomar la ruta con cuidado y que avisen si notan algo."},{"npc":"darven","texto":"Eso basta. La información útil llega antes que los rumores."}],
		"lineas_tercera_etapa": [{"npc":"saira","texto":"Ya no tengo que repetir el mismo aviso a cada comerciante. La información está llegando por la ruta."},{"npc":"darven","texto":"Eso libera tiempo para vigilar otros tramos. Mantendré el registro abierto."},{"npc":"saira","texto":"Cuando encuentre una noticia útil, sabré dónde llevarla y qué detalles necesitas."},{"npc":"darven","texto":"Y yo sabré distinguir cuándo hace falta actuar y cuándo basta con informar. Es un buen acuerdo."}]
	},
	{
		"tipo_contenido":"historia",
		"clave": "elian_narel_hornada",
		"tono_relacion": "cordial",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Elian y Narel comparten observaciones sobre la hornada."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Narel aporta notas y Elian explica el proceso práctico."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Acuerdan preparar juntos una nueva hornada."}],
		"npc_a": "elian",
		"npc_b": "narel",
		"lineas": [
			{"npc":"narel","texto":"La hornada que compartiste tenía una textura distinta. ¿Cambiaste la proporción de harina?" },
			{"npc":"elian","texto":"Un poco. Tuve que ajustar la receta con la cantidad que llegó."},
			{"npc":"narel","texto":"Anoté la proporción que mencionaste. Podría servir para comparar futuras tandas."},
			{"npc":"elian","texto":"Puedes anotarla, claro. Pero tendrás que probar el pan para saber si la comparación merece la pena."}
		],
		"lineas_alternativas": [
			{"npc":"elian","texto":"¿Sigues comparando las proporciones de aquella hornada?"},
			{"npc":"narel","texto":"Sólo las anoté para recordar cómo cambió la textura. No pretendo convertir el pan en un experimento."},
			{"npc":"elian","texto":"Menos mal. La próxima vez puedes ayudarme a amasar y sacar tus propias conclusiones."},
			{"npc":"narel","texto":"Acepto. Será una observación más directa que leer una descripción."}
		],
		"lineas_siguientes": [{"npc":"elian","texto":"Narel, guardé una hogaza de la receta ajustada. Quería que la probaras con calma."},{"npc":"narel","texto":"La textura es más uniforme. Esta vez no traje una libreta para anotarlo."},{"npc":"elian","texto":"Mejor. Puedes venir a comer sin convertir cada visita en una investigación."},{"npc":"narel","texto":"Lo intentaré. Aunque admito que la comparación sería interesante."}],
		"lineas_tercera_etapa": [{"npc":"elian","texto":"La receta quedó anotada junto a las observaciones de aquella hornada."},{"npc":"narel","texto":"Y añadí una nota: la textura también depende del tiempo de reposo. No todo estaba en la harina."},{"npc":"elian","texto":"Eso explica por qué la segunda tanda salió distinta. La próxima vez lo tendremos en cuenta."},{"npc":"narel","texto":"Me gustaría ayudar a prepararla. Así podremos comprobarlo sin depender sólo de las notas."}]
	}

]

const CONVERSACIONES_HABITANTES: Array[Dictionary] = [
	{
		"tipo_contenido":"historia",
		"clave":"mara_ivo_apoyo",
		"npc_a":"mara","npc_b":"ivo","tono_relacion":"prudente",
		"solo_ambiental_local":true,
		"efectos_etapa":[{"confianza":0.0,"tension":0.0,"colaboracion":0.5,"resumen":"Mara acompaña a Ivo sin tratarlo como alguien incapaz."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Ivo acepta que sus amigos lo acompañen cuando lo necesita."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Mara e Ivo encuentran una forma cómoda de compartir sus paseos."}],
		"lineas":[{"npc":"mara","texto":"Ivo, ¿te cansaste otra vez? Si quieres, nos quedamos un rato."},{"npc":"ivo","texto":"Un poco. Pensé que llegaba hasta la plaza, pero me confié."},{"npc":"mara","texto":"No pasa nada. Yo también quería sentarme un rato."},{"npc":"ivo","texto":"Entonces no te estoy arruinando el paseo. Igual me gusta que me invites."}],
		"lineas_siguientes":[{"npc":"ivo","texto":"Hoy sí quiero ir a la panadería, pero no sé si me alcance para volver caminando."},{"npc":"mara","texto":"Vamos juntos. Si te cansas, paramos y vemos qué hacemos."},{"npc":"ivo","texto":"Ya, trato. Pero esta vez el pan lo elijo yo."},{"npc":"mara","texto":"Mientras no elijas el más duro, acepto. Y no tienes que devolverme cada favor."}],
		"lineas_tercera_etapa":[{"npc":"mara","texto":"Te veo con más ánimo hoy."},{"npc":"ivo","texto":"Dormí bien. No es que ya pueda correr hasta el castillo, pero la plaza no me queda tan lejos."},{"npc":"mara","texto":"Entonces vamos hasta allá. Y si después quieres volver, volvemos."},{"npc":"ivo","texto":"Hecho. Me gusta que podamos hacer planes sin convertirlos en un gran asunto."}]
	},
	{
		"tipo_contenido":"historia",
		"clave":"nima_ivo_investigacion",
		"npc_a":"nima","npc_b":"ivo","tono_relacion":"cercana",
		"solo_ambiental_local":true,
		"requiere_progreso":{"clave":"mara_ivo_apoyo","etapa":3},
		"efectos_etapa":[{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Nima comienza a registrar cuándo aparece el cansancio de Ivo."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Nima contrasta sus notas con observaciones de Ivo y sus amigos."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Nima decide consultar a otros conocedores antes de sacar conclusiones."}],
		"lineas":[{"npc":"nima","texto":"Ivo, ¿te puedo preguntar algo? Quiero anotar cuándo te cansas, si no te molesta."},{"npc":"ivo","texto":"Sí, claro. A veces ni yo sé explicar por qué me canso, pero te cuento lo que recuerde."},{"npc":"nima","texto":"Gracias. Anotaré lo que me cuentes; si alguna pregunta te incomoda, la dejamos."},{"npc":"ivo","texto":"Me parece bien. Así puedo ayudarte sin darle tantas vueltas."}],
		"lineas_siguientes":[{"npc":"nima","texto":"Estuve revisando las notas. No encontré una sola cosa que explique todos los días."},{"npc":"ivo","texto":"Tiene sentido. Hay días en que estoy mejor y otros en que cruzar la plaza ya me cuesta."},{"npc":"nima","texto":"Eso quería entender. Voy a consultar a alguien con más experiencia antes de sacar conclusiones."},{"npc":"ivo","texto":"Vale. Por hoy dejemos el cuaderno. ¿Te apetece que nos sentemos un rato?"}],
		"lineas_tercera_etapa":[{"npc":"nima","texto":"Hablé con alguien que conoce mejor el tema. Me dio algunas ideas, aunque todavía no hay una respuesta clara."},{"npc":"ivo","texto":"No esperaba que lo resolvieras tan rápido. Gracias por tomarte el tiempo."},{"npc":"nima","texto":"Me interesa entender qué te pasa, pero también quiero que podamos hablar de cualquier otra cosa."},{"npc":"ivo","texto":"Entonces cuéntame qué has hecho estos días. Hoy no hace falta tomar notas."}]
	},
	{
		"tipo_contenido":"historia",
		"clave":"saira_ivo_contacto",
		"npc_a":"saira","npc_b":"ivo","tono_relacion":"cordial",
		"solo_ambiental_local":true,
		"requiere_progreso":{"clave":"nima_ivo_investigacion","etapa":3},
		"efectos_etapa":[{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira ofrece consultar a un vendedor itinerante sobre un tratamiento para Ivo."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira consigue información sobre el vendedor y su próxima visita."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira comparte el contacto y acuerda ayudar a conseguir el remedio adecuado."}],
		"lineas":[{"npc":"saira","texto":"Me contaron que sigues cansándote más de la cuenta. Conozco a alguien que quizá pueda orientarnos."},{"npc":"ivo","texto":"¿Quién te lo comentó?"},{"npc":"saira","texto":"Un viajero con el que hablé en el camino. Me preguntó si conocía a alguien que pudiera orientarte; no le conté nada más."},{"npc":"ivo","texto":"Ah, vale. Si conoce a alguien que pueda ayudarme, me gustaría saberlo."}],
		"lineas_siguientes":[{"npc":"saira","texto":"Hablé con el vendedor. Va a revisar qué trae la próxima vez que pase por Torres."},{"npc":"ivo","texto":"¿Crees que tendrá algo que pueda servirme?"},{"npc":"saira","texto":"No te voy a prometer que tenga una solución. Primero veamos qué trae y después averiguamos si te sirve."},{"npc":"ivo","texto":"Me parece bien. Gracias por preguntar, Saira."}],
		"lineas_tercera_etapa":[{"npc":"saira","texto":"Ya sé cómo encontrar al vendedor. Cuando vuelva, te aviso para que hables con él directamente."},{"npc":"ivo","texto":"Gracias por haberte movido para averiguar todo esto."},{"npc":"saira","texto":"Me lo agradeces cuando sepamos si sirvió de algo. Vamos paso a paso."},{"npc":"ivo","texto":"Ya. Y cuando pueda, te devuelvo la mano con el comercio."}]
	}
]
