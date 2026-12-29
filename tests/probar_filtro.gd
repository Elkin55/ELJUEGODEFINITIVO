extends SceneTree

## Prueba del modo Filtro sobre la escena real, con pulsaciones de flecha
## reales. Uso: godot --headless --path . --script res://tests/probar_filtro.gd
## Comprueba: la regla, las cuatro salidas, el bloqueo por error, el
## escape, la subida de nivel, la pantalla de resultado y el reintento.

const TECLAS := [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]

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


func _esperar_paquete(g: Node) -> Node:
	for i in range(1500):
		var p: Node = g.en_puesto()
		if p != null and g.bloqueo <= 0.0:
			return p
		await process_frame
	return null


func _correr() -> void:
	await process_frame
	change_scene_to_file("res://escenas/Nivel_Filtro.tscn")
	await process_frame
	await process_frame
	await process_frame
	var g: Node = get_first_node_in_group("gestor_filtro")
	_ver(g != null, "la escena carga con su gestor")
	if g == null:
		quit(1)
		return

	# La regla, caso por caso (orden del enum Caso -> enum Destino).
	var esperado := [1, 1, 1, 2, 2, 0, 3, 3]
	var bien := true
	for caso in range(esperado.size()):
		for i in range(50):
			var suelto: Node = g.escena_paquete.instantiate()
			suelto.componer(caso, 1.0, 0.0)
			bien = bien and suelto.destino_correcto() == esperado[caso]
			suelto.free()
	_ver(bien, "400 cabeceras sorteadas: la regla coincide con su caso")

	# Las cuatro salidas con la tecla de verdad.
	for destino in range(4):
		var p := await _esperar_paquete(g)
		p.componer([5, 0, 3, 6][destino], g.velocidad_actual, g.limite_z)
		var antes: int = g.aciertos
		await _pulsar(TECLAS[destino])
		_ver(g.aciertos == antes + 1 and p.resuelto, "flecha %d acierta su salida" % destino)

	# Error: resta integridad y bloquea; durante el bloqueo no se juzga.
	var malo := await _esperar_paquete(g)
	malo.componer(0, g.velocidad_actual, g.limite_z)
	var vida: int = g.integridad
	await _pulsar(KEY_DOWN)
	_ver(g.errores == 1 and g.integridad == vida - g.dano_error, "el error resta integridad")
	_ver(g.racha == 0, "el error rompe la racha")
	g.bloqueo = 5.0
	var juzgados: int = g.aciertos + g.errores
	var quieto: Node = null
	for i in range(1500):
		quieto = g.en_puesto()
		if quieto != null:
			break
		await process_frame
	await _pulsar(KEY_UP)
	_ver(quieto != null and g.aciertos + g.errores == juzgados, "bloqueado no admite veredictos")
	g.bloqueo = 0.0

	# Escape: nadie pulsa nada.
	var escapados: int = g.escapados
	for i in range(3000):
		if g.escapados > escapados:
			break
		await process_frame
	_ver(g.escapados > escapados, "un paquete sin juzgar se escapa")
	_ver(g.errores == 1, "el escape no cuenta como error")
	for i in range(3000):
		if g.nivel >= 2:
			break
		await process_frame
	_ver(g.nivel >= 2 and g.velocidad_actual > g.velocidad_inicial, "sube de nivel y acelera")

	# Caida y resultado.
	g.integridad = 1
	for i in range(3000):
		if g.finalizado:
			break
		await process_frame
	await process_frame
	var fin: Node = get_first_node_in_group("resultado_partida")
	_ver(g.finalizado and paused and fin != null and fin.caja.visible, "al caer sale el resultado y pausa")
	var viejo := g.get_instance_id()
	await _pulsar(KEY_R)
	for i in range(400):
		await process_frame
		var otro: Node = get_first_node_in_group("gestor_filtro")
		if otro != null and otro.get_instance_id() != viejo:
			break
	var nuevo: Node = get_first_node_in_group("gestor_filtro")
	_ver(nuevo != null and nuevo.get_instance_id() != viejo and not paused
		and nuevo.integridad == nuevo.integridad_maxima, "R reinicia el intento limpio")

	print("RESULTADO: %d/%d" % [total - fallos, total])
	quit(1 if fallos > 0 else 0)
