extends Node

var fallos := 0
var pruebas := 0
var nivel: Node

func _ready() -> void:
	call_deferred("_probar")

func comprobar(condicion: bool, mensaje: String) -> void:
	pruebas += 1
	if not condicion:
		fallos += 1
	print(("OK: " if condicion else "FALLO: ") + mensaje)

func cargar(ruta: String) -> void:
	if is_instance_valid(nivel):
		get_tree().current_scene = self
		nivel.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	nivel = load(ruta).instantiate()
	if nivel.has_node("Oleadas"):
		nivel.get_node("Oleadas").inicio_automatico = false
	get_tree().root.add_child(nivel)
	get_tree().current_scene = nivel
	await get_tree().process_frame
	await get_tree().process_frame

func depositar(jugador: Node, compuerta: Node, tipo: int) -> bool:
	var paquete: Node = load("res://escenas/Paquete.tscn").instantiate()
	nivel.add_child(paquete)
	paquete.configurar(tipo, 0.0, 100.0)
	paquete.recoger(jugador)
	jugador.paquete_cargado = paquete
	jugador.interaccion_restante = 0.0
	return compuerta.intentar_entregar_desde(jugador)

func _probar() -> void:
	await cargar("res://escenas/Nivel_Sala.tscn")
	var jugador: Node = get_tree().get_first_node_in_group("jugador")
	var audio: Node = get_tree().get_first_node_in_group("sonido_juego")
	var gestor: Node = nivel.get_node("GestorPaquetes")
	var cinta: Node = nivel.get_node("PeligrosSala/CintaElectrica")
	gestor.set_process(false)
	jugador.set_physics_process(false)
	jugador.position = Vector3(0, 0.02, 1.35)
	jugador.invulnerable = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	var vida_inicial: int = jugador.vida
	for i in range(1200):
		cinta._physics_process(1.0 / 60.0)
	comprobar(not cinta.activo and jugador.vida == vida_inicial, "cinta sin errores no electrocuta durante veinte segundos")
	var total := 0
	var compuertas := get_tree().get_nodes_in_group("compuertas")
	for compuerta in compuertas:
		comprobar(depositar(jugador, compuerta, compuerta.tipo_aceptado), "entrega correcta en " + compuerta.name)
		total += 1
		comprobar(audio.reproducciones.get("depositar_paquete", 0) == total, "una reproduccion por deposito")
		cinta._physics_process(0.01)
		comprobar(not cinta.activo, "clasificar correctamente mantiene la cinta apagada")
	comprobar(is_equal_approx(audio.clips["depositar_paquete"].get_length(), 0.505), "deposito contiene solo el beep recortado")
	await get_tree().create_timer(0.65).timeout
	comprobar(not audio.voz_deposito.playing, "el beep termina sin repetir la grabacion")
	jugador.interaccion_restante = 0.0
	jugador.impacto_restante = 0.0
	jugador._atacar(0, 1, 0.34)
	comprobar(audio.reproducciones.get("golpe", 0) == 1 and audio.reproducciones.get("cuchillo", 0) == 0, "un punetazo en sala reproduce solo el puno")
	await get_tree().create_timer(0.5).timeout
	comprobar(audio.reproducciones.get("golpe", 0) == 1, "el golpe de sala no se repite solo")
	comprobar(depositar(jugador, compuertas[0], (int(compuertas[0].tipo_aceptado) + 1) % 4), "entrega incorrecta aceptada para penalizacion")
	cinta._physics_process(0.01)
	comprobar(cinta.activo and jugador.vida < vida_inicial, "una entrega incorrecta activa la descarga y su dano")
	cinta._physics_process(4.1)
	comprobar(not cinta.activo, "la descarga termina tras la penalizacion")
	var perdido: Node = load("res://escenas/Paquete.tscn").instantiate()
	nivel.add_child(perdido)
	gestor._on_paquete_perdido(perdido)
	cinta._physics_process(0.01)
	comprobar(cinta.activo, "perder un paquete tambien activa la descarga")
	await cargar("res://escenas/Nivel_Arena.tscn")
	jugador = get_tree().get_first_node_in_group("jugador")
	jugador.invulnerable = 10000.0
	audio = get_tree().get_first_node_in_group("sonido_juego")
	var arsenal: Node = jugador.get_node("Cabeza/Camara/Arsenal")
	arsenal.set_process(false)
	arsenal.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	arsenal.actual = 3
	arsenal._disparo_hitscan(arsenal.armas[3], 1, 1, 0.0)
	var escopeta_grave := false
	for voz in audio.voces:
		if voz.playing and voz.stream == audio.clips["disparo"] and is_equal_approx(voz.pitch_scale, 0.65):
			escopeta_grave = true
	comprobar(escopeta_grave, "la escopeta conserva el disparo original con tono mas grave")
	for indice in [0, 1]:
		arsenal.actual = indice
		arsenal.espera = 0.0
		Input.action_press("atacar")
		arsenal._disparar()
		await get_tree().physics_frame
		await get_tree().process_frame
		arsenal.espera = 0.0
		arsenal._disparar()
		Input.action_release("atacar")
		await get_tree().process_frame
		var evento := "golpe" if indice == 0 else "cuchillo"
		comprobar(audio.reproducciones.get(evento, 0) == 1, "un clic sostenido solo ejecuta un %s en combate (reproducciones=%d, raton=%d)" % [evento, audio.reproducciones.get(evento, 0), Input.mouse_mode])
		comprobar(audio.clips[evento].get_length() < 0.25, evento + " contiene una sola accion")
	await get_tree().create_timer(0.4).timeout
	var golpe_sonando := false
	for voz in audio.voces:
		if voz.playing and voz.stream in [audio.clips["golpe"], audio.clips["cuchillo"]]:
			golpe_sonando = true
	comprobar(not golpe_sonando, "los golpes terminan sin reproducir acciones adicionales")
	get_tree().current_scene = self
	nivel.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("AUDIO Y CINTA: %d pruebas, %d fallos" % [pruebas, fallos])
	get_tree().quit(1 if fallos else 0)
