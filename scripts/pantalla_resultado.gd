extends CanvasLayer

var sala := false
var victoria := false
var mostrada := false
var transicion := false
var tiempo_jugado := 0.0
var jugador: Node
var gestor: Node
var oleadas: Node
@onready var caja: Control = $Caja

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	caja.hide()
	caja.reintentar.connect(_reintentar)
	caja.salir.connect(_salir)
	await get_tree().process_frame
	jugador = get_tree().get_first_node_in_group("jugador")
	if sala:
		gestor = get_tree().get_first_node_in_group("gestor_paquetes")
	oleadas = get_tree().current_scene.find_child("Oleadas", true, false)
	if victoria:
		if oleadas != null:
			for senal in ["arena_superada", "combate_terminado"]:
				if oleadas.has_signal(senal):
					oleadas.connect(senal, mostrar)
	elif jugador != null:
		jugador.murio.connect(mostrar)

func _process(delta: float) -> void:
	if not mostrada and not get_tree().paused:
		tiempo_jugado += delta

func mostrar() -> void:
	if mostrada or get_tree().get_first_node_in_group("resultado_partida") != null:
		return
	mostrada = true
	add_to_group("resultado_partida")
	var filas := _filas()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for nodo in get_tree().get_nodes_in_group("hud"):
		if nodo is CanvasLayer:
			nodo.hide()
	var zona := "Zona 01, sala de servidores" if sala else "Zona 02, combate"
	var texto := "La clasificación se ha detenido. Revisa el balance antes de volver a conectar." if sala else ("El perímetro está asegurado. Todas las amenazas han sido neutralizadas." if victoria else "El firewall ha sido vulnerado. Reorganiza la defensa y vuelve a intentarlo.")
	caja.configurar(victoria, zona, filas, texto, Creditos.total)
	caja.show()
	caja.modulate.a = 0.0
	var entrada := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrada.tween_property(caja, "modulate:a", 1.0, 0.25)
	caja.enfocar()

func _filas() -> Array:
	if sala and gestor != null:
		gestor.finalizar_intento()
		return [
			["Paquetes correctos", "%02d" % gestor.clasificados_ok],
			["Paquetes perdidos", "%02d" % gestor.perdidos],
			["Entregas incorrectas", "%02d" % gestor.entregas_incorrectas],
			["Nivel alcanzado", "%02d" % gestor.nivel_dificultad],
			["Créditos ganados", "+%d" % gestor.creditos_ganados],
			["Tiempo de supervivencia", _tiempo(gestor.tiempo_supervivencia)]
		]
	var oleada := 0
	var abatidos := 0
	if oleadas != null:
		oleada = int(oleadas.get("oleada_actual"))
		var bajas: Variant = oleadas.get("bajas")
		abatidos = bajas.size() if bajas is Dictionary else int(oleadas.get("abatidos"))
	return [
		["Oleadas superadas" if victoria else "Oleada alcanzada", "%02d" % oleada],
		["Intrusos abatidos", "%02d" % abatidos],
		["Créditos de la sesión", "%04d" % Creditos.total],
		["Tiempo de combate", _tiempo(tiempo_jugado)]
	]

func _tiempo(segundos: float) -> String:
	var total := maxi(0, int(segundos))
	return "%02d:%02d" % [int(total / 60.0), total % 60]

func _reintentar() -> void:
	if transicion:
		return
	transicion = true
	get_tree().current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await Fundido.recargar(self)

func _salir() -> void:
	if transicion:
		return
	transicion = true
	get_tree().current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await Fundido.cambiar(self, "res://escenas/MenuInicio.tscn")

func _input(evento: InputEvent) -> void:
	if not mostrada or transicion or not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_UP, KEY_W:
			caja.mover_foco(false)
		KEY_DOWN, KEY_S:
			caja.mover_foco(true)
		KEY_R:
			_reintentar()
		KEY_ESCAPE:
			_salir()
		_:
			return
	get_viewport().set_input_as_handled()
