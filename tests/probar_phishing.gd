extends SceneTree
## Prueba el encuentro en la arena real: física, armas, señales, pausa y salida.
## Requiere ventana (sin --headless): también valida la captura real del ratón.
var fallos := 0
var pruebas := 0
var impactos := 0
var victorias := 0
var muertes := 0


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Ejecuta probar_phishing.gd sin --headless para validar el ratón capturado y el clic derecho.")
		quit(2)
		return
	call_deferred("probar")


func comprobar(condicion: bool, texto: String) -> void:
	pruebas += 1
	print(("OK: " if condicion else "FALLO: ") + texto)
	if not condicion:
		fallos += 1


func esperar(cuadros: int) -> void:
	for i in range(cuadros):
		await physics_frame


func probar() -> void:
	var arena := load("res://escenas/Nivel_Arena.tscn").instantiate() as Node3D
	var director := arena.get_node("Oleadas")
	director.inicio_automatico = false
	root.add_child(arena)
	current_scene = arena
	var jugador := arena.get_node("Jugador")
	jugador.set_physics_process(false)
	jugador.position = Vector3(0, 0.8, 2.0)
	var arsenal := jugador.get_node("Cabeza/Camara/Arsenal")
	var camara := jugador.get_node("Cabeza/Camara") as Camera3D
	await esperar(8)
	comprobar(arsenal.armas.size() == 6 and arsenal.armas[5].defensa == &"antiphishing", "filtro en la ranura 6 del Arsenal real")
	comprobar(arena.get_node("Hud/Lienzo").ranuras == 6, "HUD muestra las seis ranuras")
	director.oleada_actual = 2
	director._siguiente_oleada()
	var jefe := get_first_node_in_group("encuentro_phishing")
	comprobar(jefe != null and director.phishing_activo, "aparece entre la segunda y la tercera oleada")
	comprobar(director.vivos == 0 and director.oleada_actual == 2, "no mezcla enemigos comunes con la lectura")
	var inspector := jefe.get_node("Inspector")
	await esperar(4)
	comprobar(jefe.copias.size() == 4 and inspector.barra.value == 400, "cuatro copias y barra conectada")
	var indice: int = jefe.indice_malicioso
	var copia: Area3D = jefe.copias[indice]
	camara.look_at(copia.global_position)
	await esperar(2)
	comprobar(inspector.buscar_objetivo() == copia, "raycast de inspección alcanza al dron en la arena")
	var pared := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var cubo := BoxShape3D.new()
	cubo.size = Vector3(3, 3, 1)
	forma.shape = cubo
	pared.add_child(forma)
	arena.add_child(pared)
	pared.global_position = camara.global_position.lerp(copia.global_position, 0.5)
	await esperar(3)
	comprobar(inspector.buscar_objetivo() == null, "las paredes impiden leer a través de ellas")
	pared.queue_free()
	await esperar(3)
	Input.action_press("atacar_fuerte")
	await esperar(3)
	for cuadro in range(30):
		await process_frame
		if is_equal_approx(Engine.time_scale, 0.2) and inspector.panel.visible:
			break
	print("[diagnóstico entrada] ratón=", Input.mouse_mode, " foco=", inspector.tiene_foco, " jugador=", inspector.jugador, " acción=", Input.is_action_pressed("atacar_fuerte"))
	comprobar(is_equal_approx(Engine.time_scale, 0.2), "mantener clic derecho ralentiza al 20 %")
	comprobar(inspector.panel.visible and inspector.direccion.text == copia.ficha.url, "inspección muestra el destino real del objetivo")
	paused = true
	await process_frame
	await process_frame
	comprobar(is_equal_approx(Engine.time_scale, 1.0) and not inspector.capa.visible, "pausa restaura tiempo y retira panel")
	paused = false
	Input.action_release("atacar_fuerte")
	await esperar(3)
	Engine.time_scale = 0.8
	Input.action_press("atacar_fuerte")
	await esperar(3)
	for cuadro in range(30):
		await process_frame
		if is_equal_approx(Engine.time_scale, 0.16):
			break
	comprobar(is_equal_approx(Engine.time_scale, 0.16), "respeta una escala de tiempo previa")
	Input.action_release("atacar_fuerte")
	await esperar(3)
	comprobar(is_equal_approx(Engine.time_scale, 0.8), "soltar restaura la escala previa exacta")
	Engine.time_scale = 1.0
	arsenal.golpe_confirmado.connect(func(_critico: bool): impactos += 1)
	arsenal.enemigo_abatido.connect(func(): victorias += 1)
	jefe.murio.connect(func(_jefe: Node3D): muertes += 1)
	arsenal._aplicar({"collider": copia}, 9999, arsenal.armas[2], Vector3.FORWARD)
	comprobar(jefe.vida == 400 and impactos == 0, "pistola convencional no daña ni confirma un acierto falso")
	copia.recibir_dano(9999)
	comprobar(jefe.vida == 400, "cuchillo lanzado/daño genérico no salta la defensa requerida")
	jefe.ultimo_error = -10000
	var legitima: Area3D = jefe.copias[(indice + 1) % 4]
	var vida_antes: int = jugador.vida
	arsenal._aplicar({"collider": legitima}, 0, arsenal.armas[5], Vector3.FORWARD)
	arsenal._aplicar({"collider": legitima}, 0, arsenal.armas[5], Vector3.FORWARD)
	comprobar(jugador.vida == vida_antes - 8 and jefe.vida == 400 and jefe.errores == 1, "bloquear un mensaje legítimo penaliza una sola vez")
	comprobar(inspector.resultado.text.contains("legítimo"), "explica el error al jugador")
	# Un tiro real con el rayo del Arsenal debe resolver al objetivo apuntado.
	arsenal._seleccionar(5)
	var creditos_antes: int = root.get_node("Creditos").total
	for ronda in range(4):
		indice = jefe.indice_malicioso
		copia = jefe.copias[indice]
		camara.look_at(copia.global_position)
		var posiciones: Array[Vector3] = []
		for dron in jefe.copias:
			posiciones.append(dron.position)
		await esperar(2)
		arsenal._disparo_hitscan(arsenal.armas[5], 0, 1, 0)
		arsenal._aplicar({"collider": copia}, 0, arsenal.armas[5], Vector3.FORWARD)
		comprobar(jefe.vida == 300 - ronda * 100, "ronda %d: un tiro correcto resta exactamente 100, incluso con impacto repetido" % (ronda + 1))
		comprobar(inspector.barra.value == jefe.vida, "la señal actualiza la barra de integridad")
		if ronda < 3:
			for cuadro in range(180):
				await physics_frame
				if not jefe.mezclando:
					break
			var todas_movidas := true
			for i in range(4):
				todas_movidas = todas_movidas and jefe.copias[i].position.distance_to(posiciones[i]) > 1.0 and jefe.copias[i].position.y > 3.0
			comprobar(todas_movidas and not jefe.mezclando, "las cuatro copias cambian de puesto flotando")
			comprobar(jefe.indice_malicioso != indice, "cambia el impostor: seguir al mismo dron no sirve")
	comprobar(jefe.muerto and muertes == 1 and victorias == 1 and impactos == 3, "una sola victoria y feedback correcto de los cuatro disparos")
	comprobar(arsenal.actual == arsenal.arma_previa_filtro and arsenal.actual != 5, "al vencer vuelve al arma anterior para continuar el combate")
	comprobar(root.get_node("Creditos").total == creditos_antes + 100, "recompensa del jefe cobrada una sola vez")
	comprobar(not director.phishing_activo and is_equal_approx(Engine.time_scale, 1.0), "victoria desbloquea las oleadas y restaura el tiempo")
	await esperar(400)
	comprobar(director.oleada_actual == 3 and director.generando == false, "se reanuda exactamente la tercera oleada")
	# Aislar muerte/salida de los enemigos recién aparecidos.
	for enemigo in director.get_children():
		if enemigo != jefe:
			enemigo.queue_free()
	jefe.queue_free()
	await esperar(2)
	var otro := load("res://escenas/phishing/JefePhishing.tscn").instantiate() as Node3D
	arena.add_child(otro)
	Input.action_press("atacar_fuerte")
	await esperar(3)
	comprobar(Engine.time_scale < 1.0, "segundo encuentro permite inspeccionar")
	jugador.invulnerable = 0.0
	jugador.recibir_dano(10000)
	comprobar(is_equal_approx(Engine.time_scale, 1.0) and otro.cancelado, "muerte cancela encuentro y restaura el tiempo inmediatamente")
	Input.action_release("atacar_fuerte")
	# El exit_tree también debe restaurar la escala aunque se abandone una inspección.
	var visor := otro.get_node("Inspector")
	visor.actualizar_foco(true)
	comprobar(Engine.time_scale < 1.0, "precondición de cambio de escena en cámara lenta")
	arena.queue_free()
	await process_frame
	await process_frame
	paused = false
	comprobar(is_equal_approx(Engine.time_scale, 1.0), "salir de la escena no deja el menú ralentizado")
	# Abrir y reiniciar la demo usa su propia escena, no el nivel desde cero.
	change_scene_to_file("res://escenas/phishing/DemoPhishing.tscn")
	await process_frame
	await process_frame
	comprobar(current_scene.scene_file_path.ends_with("DemoPhishing.tscn"), "entrada rápida conserva su escena para reintentar")
	await esperar(280)
	comprobar(get_first_node_in_group("encuentro_phishing") != null, "demo inicia el jefe automáticamente sin completar oleadas")
	var demo := current_scene
	var muerte := demo.find_child("PantallaMuerte", true, false)
	comprobar(muerte.oleadas == demo.find_child("Oleadas", true, false), "pantalla de muerte encuentra el director dentro de la demo")
	reload_current_scene()
	await process_frame
	await process_frame
	comprobar(current_scene.scene_file_path.ends_with("DemoPhishing.tscn") and is_equal_approx(Engine.time_scale, 1.0), "reintentar recarga la demo a velocidad normal")
	current_scene.queue_free()
	await process_frame
	print("RESULTADO PHISHING: %d pruebas / %d fallos" % [pruebas, fallos])
	quit(1 if fallos else 0)
