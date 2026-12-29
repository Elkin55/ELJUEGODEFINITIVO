extends SceneTree

## Prueba del menu de inicio, sus ajustes y la pausa con teclas reales.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/probar_menu.gd

var fallos := 0
var total := 0


func _initialize() -> void:
	_correr()


func _ver(condicion: bool, texto: String) -> void:
	total += 1
	if not condicion:
		fallos += 1
	print("%s  %s" % ["OK   " if condicion else "FALLO", texto])


func _pulsar(tecla: Key) -> void:
	for pulsada in [true, false]:
		var e := InputEventKey.new()
		e.keycode = tecla
		e.physical_keycode = tecla
		e.pressed = pulsada
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func _raton(punto: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = punto
	e.global_position = punto
	root.push_input(e, true)
	await process_frame


func _esperar(cuadros: int) -> void:
	for i in range(cuadros):
		await process_frame


func _correr() -> void:
	await process_frame
	change_scene_to_file("res://escenas/MenuInicio.tscn")
	await _esperar(6)
	var menu := current_scene
	var ajustes: Control = menu.get_node("Ajustes")
	_ver(menu.elegido == 0 and menu.filtro.visible and not menu.arena.visible,
		"empieza en la zona 01 y la ensena de fondo")

	# El fondo juega solo: el archivo llega y se resuelve.
	var paquete: Node = menu._paquete
	for i in range(900):
		await process_frame
		if not is_instance_valid(paquete):
			break
	_ver(not is_instance_valid(paquete), "el archivo del fondo llega y se va a su salida")

	await _pulsar(KEY_DOWN)
	await _esperar(20)
	_ver(menu.elegido == 1 and menu.arena.visible and not menu.filtro.visible,
		"al marcar la zona 02 el fondo cambia")
	for i in range(4):
		await _pulsar(KEY_DOWN)
	_ver(menu.elegido == menu.SALIR, "la lista no se pasa del final")

	# Raton: marcar pasando por encima.
	await _raton(menu.lienzo._caja(menu.AJUSTES).get_center())
	_ver(menu.elegido == menu.AJUSTES, "el raton marca la opcion que tiene debajo")

	await _pulsar(KEY_ENTER)
	_ver(ajustes.visible and not menu.lienzo.visible, "se abren los ajustes")
	await _pulsar(KEY_DOWN)
	_ver(ajustes.seleccion == 1 and menu.elegido == menu.AJUSTES,
		"con los ajustes abiertos el menu no se mueve")
	await _pulsar(KEY_ESCAPE)
	_ver(not ajustes.visible and menu.lienzo.visible and menu.elegido == menu.AJUSTES,
		"ESC cierra los ajustes y vuelve al menu")

	await _pulsar(KEY_ESCAPE)
	_ver(is_instance_valid(menu) and menu.elegido == menu.SALIR,
		"el primer ESC solo se pone sobre Salir")
	for i in range(3):
		await _pulsar(KEY_UP)
	await _pulsar(KEY_ENTER)
	await _esperar(120)
	_ver(current_scene != null and current_scene.name == "NivelFiltro", "ENTER entra en la zona 01")

	# La pausa devuelve el raton como estaba: esta zona lo usa suelto.
	var pausa: Node = current_scene.get_node("Pausa")
	await _pulsar(KEY_ESCAPE)
	_ver(paused and pausa.caja.visible, "ESC pausa la partida")
	await _pulsar(KEY_ESCAPE)
	_ver(not paused and pausa.raton_antes == Input.MOUSE_MODE_VISIBLE,
		"al reanudar el raton sigue suelto")
	await _pulsar(KEY_ESCAPE)
	await _pulsar(KEY_DOWN)
	await _pulsar(KEY_DOWN)
	await _pulsar(KEY_ENTER)
	await _esperar(120)
	_ver(current_scene.name == "MenuInicio" and not paused, "desde la pausa se vuelve al menu")

	print("RESULTADO: %d/%d" % [total - fallos, total])
	quit(1 if fallos > 0 else 0)
