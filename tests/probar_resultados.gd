extends SceneTree

var fallos := 0
var comprobaciones := 0

func _initialize() -> void:
	_probar.call_deferred()

func _verificar(condicion: bool, descripcion: String) -> void:
	comprobaciones += 1
	print("COMPROBACION: " + descripcion)
	if not condicion:
		fallos += 1
		printerr("FALLO: " + descripcion)

func _cargar(ruta: String) -> Node:
	paused = false
	if is_instance_valid(current_scene):
		var anterior := current_scene
		current_scene = null
		root.remove_child(anterior)
		anterior.queue_free()
		await process_frame
	var escena: Node = load(ruta).instantiate()
	root.add_child(escena)
	current_scene = escena
	await process_frame
	await process_frame
	return escena

func _probar() -> void:
	var sala := await _cargar("res://escenas/Nivel_Sala.tscn")
	var gestor := sala.get_node("GestorPaquetes")
	var creditos := root.get_node("Creditos")
	creditos.sumar(200)
	_verificar(gestor.creditos_ganados == 200, "contabiliza ingresos positivos")
	creditos.penalizar(20)
	_verificar(gestor.creditos_ganados == 200, "las penalizaciones no borran ingresos")
	var compuerta := sala.get_node("Compuertas/Compuerta_Datos")
	compuerta.paquete_entregado.emit(compuerta, null, true, 25)
	compuerta.paquete_entregado.emit(compuerta, null, true, 25)
	compuerta.paquete_entregado.emit(compuerta, null, false, 25)
	_verificar(gestor.clasificados_ok == 2, "dos clasificaciones correctas")
	_verificar(gestor.entregas_incorrectas == 1, "registra entrega incorrecta")
	_verificar(gestor.racha == 0, "el error reinicia la racha")
	_verificar(gestor.creditos_ganados == 255, "incluye bonus de racha")
	var saldo := int(creditos.total)
	sala.get_node("Jugador").recibir_dano(150)
	_verificar(paused, "la muerte pausa inmediatamente")
	_verificar(gestor.finalizado, "el gestor cierra el intento")
	_verificar(not sala.get_node("Hud").visible, "oculta el HUD")
	var resultado := sala.get_node("PantallaMuerteSala")
	_verificar(resultado.mostrada and resultado.get_node("Caja").visible, "muestra resultado de sala")
	var reloj := float(gestor.tiempo_supervivencia)
	var perdidos := int(gestor.perdidos)
	await create_timer(0.3, true).timeout
	_verificar(gestor.tiempo_supervivencia == reloj and gestor.perdidos == perdidos, "congela tiempo y perdidas")
	var vista := resultado.get_node("Caja")
	_verificar(vista.valores[0].text == "02" and vista.valores[2].text == "01", "resumen de correctos y errores")
	_verificar(vista.valores[4].text == "+255", "resumen separa ingresos del saldo")
	var evento := InputEventKey.new()
	evento.keycode = KEY_ESCAPE
	evento.pressed = true
	sala.get_node("Pausa")._unhandled_input(evento)
	_verificar(paused and not sala.get_node("Pausa/Caja").visible, "la pausa no interfiere con el resultado")
	resultado.get_node("Caja/Contenido/Reintentar").pressed.emit()
	await scene_changed
	await create_timer(0.5, true).timeout
	sala = current_scene
	gestor = sala.get_node("GestorPaquetes")
	_verificar(not paused and sala.get_node("Jugador").vida == 150, "reintento restaura vida y actividad")
	_verificar(gestor.clasificados_ok == 0 and gestor.entregas_incorrectas == 0 and gestor.perdidos == 0 and gestor.nivel_dificultad == 1, "reinicia estadisticas y dificultad")
	_verificar(gestor.creditos_ganados == 0 and creditos.total == saldo, "conserva saldo y reinicia ingresos del intento")
	var arena := await _cargar("res://escenas/Nivel_Arena.tscn")
	arena.get_node("Jugador").recibir_dano(150)
	_verificar(paused and arena.get_node("PantallaMuerte").mostrada, "derrota de arena conectada")
	_verificar(not arena.get_node("Hud").visible and not arena.get_node("HudRichard").visible, "oculta ambos HUD de arena")
	arena.get_node("PantallaMuerte/Caja/Contenido/Salir").pressed.emit()
	await scene_changed
	await create_timer(0.5, true).timeout
	_verificar(current_scene.scene_file_path == "res://escenas/MenuInicio.tscn" and not paused, "volver al menu libera la pausa")
	arena = await _cargar("res://escenas/Nivel_Arena.tscn")
	arena.get_node("Oleadas").combate_terminado.emit()
	_verificar(paused and arena.get_node("PantallaVictoria").mostrada, "victoria conectada al evento final")
	_verificar(arena.get_node("PantallaVictoria/Caja/Contenido/Titulo").text == "FIREWALL\nINTACTO", "vista de victoria")
	arena.get_node("PantallaVictoria/Caja/Contenido/Reintentar").pressed.emit()
	await scene_changed
	await create_timer(0.5, true).timeout
	_verificar(not paused and current_scene.get_node("Jugador").vida == 150, "jugar otra vez reinicia arena")
	print("RESULTADOS: %d comprobaciones, %d fallos" % [comprobaciones, fallos])
	quit(0 if fallos == 0 else 1)
