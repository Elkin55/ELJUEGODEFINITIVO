extends SceneTree

## Prueba del modo Filtro sobre la escena real, con pulsaciones de flecha
## reales. Uso: godot --headless --fixed-fps 60 --path . --script res://tests/probar_filtro.gd
## Comprueba: la regla, las cuatro salidas, el bloqueo por error, el
## tutorial, las manos, el escape, la subida de nivel, la animacion de la caida, la pantalla de resultado y el reintento.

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


func _esperar_mesa(g: Node) -> Node:
	for i in range(1500):
		var p: Node = g.en_puesto()
		if p != null and p.en_mesa():
			await process_frame
			await process_frame
			return p
		await process_frame
	return null


func _correr() -> void:
	await process_frame
	load("res://scripts/filtro/tutorial_filtro.gd").repetir = true
	change_scene_to_file("res://escenas/Nivel_Filtro.tscn")
	await process_frame
	await process_frame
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

	# Todo archivo que pueda salir tiene nombre e icono.
	var con_icono := true
	for carga in ["exe", "scr", "dll", "bat", "cert", "key", "pem", "json", "html",
			"css", "png", "sql", "txt"]:
		var suelto: Node = g.escena_paquete.instantiate()
		suelto.carga = carga
		con_icono = con_icono and suelto._malla_icono() != null
		suelto.free()
	_ver(con_icono, "los 13 tipos de archivo tienen icono")

	# Tutorial completo: bienvenida, pasos con y sin guia, y cierre.
	var tuto: Node = g.tutorial
	var fases: Dictionary = tuto.Fase
	var tarjetas: Array[Dictionary] = []
	tuto.tarjeta_cambiada.connect(func(d: Dictionary) -> void:
		if not d.is_empty(): tarjetas.append(d))
	_ver(tuto.fase == fases.BIENVENIDA, "el tutorial empieza por la bienvenida")
	await _pulsar(KEY_ENTER)
	var explicadas := {}
	var gradual := true
	for i in range(tuto.PASOS.size()):
		var p := await _esperar_mesa(g)
		var bueno: int = p.destino_correcto()
		if tuto.es_leccion():
			explicadas[bueno] = true
			gradual = gradual and tarjetas[-1].get("destino", -1) == bueno
		else:
			# La practica solo pregunta lo ya explicado, y no lo chiva.
			gradual = gradual and explicadas.has(bueno) and not tarjetas[-1].has("destino")
		gradual = gradual and (tuto.ficha_completa() or not (p.es_admin() and not p.es_interno()))
		if i == 2:
			await _pulsar(KEY_UP)
			_ver(not p.resuelto and g.integridad == g.integridad_maxima and g.errores == 0
				and tarjetas[-1].get("destino", -1) == bueno,
				"fallar en el tutorial no cuesta nada y explica la salida")
		if i == 3:
			for cuadro in range(60 * 19):
				await process_frame
			_ver(tarjetas[-1].get("destino", -1) == bueno, "si se duda mucho, llega la ayuda")
		await _pulsar(TECLAS[bueno])
	_ver(explicadas.size() == 4 and gradual, "cada salida se explica antes de preguntarla")
	_ver(tuto.fase == fases.FINAL, "se llega al final acertando todos los pasos")
	var palabras := 0
	for d in tarjetas:
		palabras = maxi(palabras, (d["texto"] + " " + d["detalle"]).split(" ", false).size())
	_ver(palabras <= 16, "ningun mensaje pasa de 16 palabras (maximo %d)" % palabras)
	await _pulsar(KEY_ENTER)
	_ver(not tuto.activo() and g.aciertos == 0 and not tuto.pendiente(),
		"el tutorial termina, no puntua y queda guardado")

	# La yema del dedo llega de verdad a cada boton.
	var manos: Node = current_scene.get_node("Manos")
	for destino in range(4):
		manos.pulsar(destino)
		var cerca := INF
		var lado: String = manos.LADO[destino]
		for i in range(40):
			await process_frame
			var e: Skeleton3D = manos.esqueleto
			var punta := e.global_transform * e.get_bone_global_pose(e.find_bone("f_index.03." + lado))
			cerca = minf(cerca, punta.origin.distance_to(manos.botones[destino].global_position))
		_ver(cerca < 0.09, "la mano toca el boton %d (a %.3f m)" % [destino, cerca])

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
	var caida: Node = current_scene.get_node("Caida")
	_ver(caida.activa and not paused and get_first_node_in_group("resultado_partida") == null
		and caida.servidores.size() == 10, "al caer empieza la animacion, sin resultado todavia")
	var perdidos: int = g.escapados
	paused = true
	var parada: float = caida.reloj
	for i in range(30):
		await process_frame
	_ver(is_equal_approx(caida.reloj, parada), "la pausa congela la animacion")
	paused = false
	for i in range(600):
		if paused:
			break
		await process_frame
	_ver(caida.servidores.is_empty() and caida.reloj >= caida.FIN and g.escapados == perdidos,
		"revientan los diez servidores (%.2f s) y ya no cuentan mas fallos" % caida.reloj)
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
		and nuevo.integridad == nuevo.integridad_maxima and not nuevo.tutorial.activo(),
		"R reinicia el intento limpio y sin repetir el tutorial")
	_ver(current_scene.find_child("Racks", true, false).visible, "la sala vuelve entera")

	# Segunda caida, saltada con ENTER.
	nuevo.integridad = 1
	nuevo._restar_integridad(5)
	caida = current_scene.get_node("Caida")
	await _pulsar(KEY_ENTER)
	_ver(caida.activa and not paused, "una pulsacion inmediata no la salta sin querer")
	for i in range(40):
		await process_frame
	await _pulsar(KEY_ENTER)
	_ver(paused and caida.servidores.is_empty() and caida.reloj < 1.5
		and get_first_node_in_group("resultado_partida") != null, "ENTER la salta y sale el resultado")
	var saltado := nuevo.get_instance_id()
	await _pulsar(KEY_T)
	for i in range(400):
		await process_frame
		nuevo = get_first_node_in_group("gestor_filtro")
		if nuevo != null and nuevo.get_instance_id() != saltado and nuevo.tutorial.activo():
			break
	_ver(nuevo.tutorial.activo() and not paused, "la T del resultado reintenta con tutorial")
	await _pulsar(KEY_TAB)
	_ver(not nuevo.tutorial.activo(), "TAB lo salta")
	await _pulsar(KEY_T)
	for i in range(10):
		await process_frame
	nuevo = get_first_node_in_group("gestor_filtro")
	_ver(nuevo.tutorial.activo(), "la T en el nivel 1 vuelve a abrir el tutorial")

	print("RESULTADO: %d/%d" % [total - fallos, total])
	quit(1 if fallos > 0 else 0)
