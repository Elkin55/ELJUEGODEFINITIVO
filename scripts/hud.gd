extends CanvasLayer

## HUD de la sala de servidores. Todo lo visual lo pinta
## hud_sala_lienzo.gd; aqui solo se recogen los datos.
##
## Ademas de vida, creditos y nivel, este HUD calcula dos cosas que
## antes no se decian en ninguna parte:
##
##   * la cola de la cinta: que paquetes van llegando y cuanto les falta
##     para caerse por el final
##   * la carga: que llevas en la mano, a que compuerta va, en que
##     direccion queda y a cuantos metros
##
## Ambas salen de datos que ya existian (el grupo "paquetes", el grupo
## "compuertas" y el paquete_cargado del jugador). No hacia falta tocar
## la logica del modo, solo mirarla.

const EN_COLA := 5

@onready var lienzo: Control = $Lienzo

var jugador: Node
var gestor: Node
var combo_restante := 0.0
var aviso_restante := 0.0
var muerto := false

var _inicio_cinta := -5.4
var _fin_cinta := 5.65
var _compuertas: Dictionary = {}


func _ready() -> void:
	# El menu de pausa oculta por este grupo todo lo que dibuje encima
	# del juego: si no, el HUD se transparenta bajo el velo y choca con
	# los textos de la pausa.
	add_to_group("hud")
	await get_tree().process_frame

	var lista := get_tree().get_nodes_in_group("jugador")
	if not lista.is_empty():
		jugador = lista[0]
		jugador.vida_cambiada.connect(_on_vida)
		jugador.combo_cambiado.connect(_on_combo)
		jugador.murio.connect(_on_muerte)
		_on_vida(jugador.vida, jugador.vida_maxima)
		lienzo.preparar_dash(int(jugador.dash_cargas_max))

	var gestores := get_tree().get_nodes_in_group("gestor_paquetes")
	if not gestores.is_empty():
		gestor = gestores[0]
		gestor.creditos_cambiados.connect(_on_creditos)
		gestor.dificultad_cambiada.connect(_on_dificultad)
		gestor.estado_paquete.connect(_on_estado_paquete)
		var inicio: Vector3 = gestor.get("inicio_cinta")
		_inicio_cinta = inicio.x
		_fin_cinta = float(gestor.get("fin_cinta_x"))
		_on_creditos(int(gestor.get("creditos")), 0, int(gestor.get("racha")))
		_on_dificultad(int(gestor.get("nivel_dificultad")),
			float(gestor.get("velocidad_actual")))


func _process(paso: float) -> void:
	if aviso_restante > 0.0:
		aviso_restante -= paso
		if aviso_restante <= 0.0:
			lienzo.poner_aviso("", Color.WHITE)
	if combo_restante > 0.0:
		combo_restante -= paso
		if combo_restante <= 0.0:
			lienzo.poner_combo(0)
	if jugador == null or not is_instance_valid(jugador):
		return
	lienzo.poner_dash(float(jugador.dash_cargas))
	lienzo.poner_cola(_leer_cola())
	lienzo.poner_carga(_leer_carga())


# ------------------------------------------------------------------ datos
func _leer_cola() -> Array[Dictionary]:
	## Paquetes que siguen sobre la cinta, del mas adelantado al mas
	## nuevo: el primero de la lista es el que se va a perder antes.
	var salida: Array[Dictionary] = []
	for nodo in get_tree().get_nodes_in_group("paquetes"):
		var p := nodo as PaqueteDatos
		if p == null or p.estado != PaqueteDatos.Estado.EN_CINTA:
			continue
		salida.append({
			"nombre": p.obtener_nombre_tipo(),
			"color": p.obtener_color_tipo(),
			"avance": clampf(inverse_lerp(_inicio_cinta, _fin_cinta,
				p.global_position.x), 0.0, 1.0),
		})
	salida.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["avance"]) > float(b["avance"]))
	if salida.size() > EN_COLA:
		salida.resize(EN_COLA)
	return salida


func _leer_carga() -> Dictionary:
	var nodo: Object = jugador.get("paquete_cargado")
	if not is_instance_valid(nodo):
		return {}
	var p := nodo as PaqueteDatos
	if p == null:
		return {}
	var datos := {"nombre": p.obtener_nombre_tipo(), "color": p.obtener_color_tipo()}
	var compuerta := _compuerta_de(p.tipo)
	if compuerta == null:
		return datos
	var desde: Vector3 = jugador.global_position
	var hasta := compuerta.global_position
	var hacia := Vector2(hasta.x - desde.x, hasta.z - desde.z)
	datos["destino"] = String(compuerta.get("nombre_compuerta"))
	datos["distancia"] = hacia.length()
	datos["rumbo"] = _rumbo(hacia)
	return datos


func _compuerta_de(tipo: int) -> Node3D:
	## Se cachea porque las compuertas no se mueven ni cambian de tipo, y
	## esto se consulta en cada cuadro.
	if _compuertas.has(tipo) and is_instance_valid(_compuertas[tipo]):
		return _compuertas[tipo] as Node3D
	for nodo in get_tree().get_nodes_in_group("compuertas"):
		if int(nodo.get("tipo_aceptado")) == tipo:
			_compuertas[tipo] = nodo
			return nodo as Node3D
	return null


func _rumbo(hacia: Vector2) -> float:
	## Angulo entre hacia donde mira la camara y donde esta la compuerta.
	## El plano XZ del mundo se corresponde uno a uno con la pantalla
	## vista desde arriba (x a la derecha, z hacia abajo), asi que el
	## angulo sirve tal cual para girar la flecha.
	var camara := get_viewport().get_camera_3d()
	var frente := Vector3.FORWARD
	if camara != null:
		frente = -camara.global_transform.basis.z
	var plano := Vector2(frente.x, frente.z)
	if plano.length_squared() < 0.0001 or hacia.length_squared() < 0.0001:
		return 0.0
	return plano.angle_to(hacia)


# ------------------------------------------------------------------ avisos
func _on_creditos(total: int, _delta: int, racha: int) -> void:
	lienzo.poner_creditos(total, racha)


func _on_dificultad(nivel: int, velocidad_cinta: float) -> void:
	lienzo.poner_nivel(nivel, velocidad_cinta)


func _on_estado_paquete(mensaje: String, color: Color) -> void:
	lienzo.poner_aviso(mensaje, color)
	aviso_restante = 2.6


func _on_vida(actual: int, maxima: int) -> void:
	lienzo.poner_vida(actual, maxima)


func _on_combo(golpes: int) -> void:
	lienzo.poner_combo(maxi(golpes, 0))
	combo_restante = 1.4 if golpes > 0 else 0.0


func _on_muerte() -> void:
	muerto = true
	lienzo.poner_caido(true)
	set_process_input(true)


func _input(evento: InputEvent) -> void:
	if not muerto:
		return
	if evento is InputEventKey and evento.pressed and evento.keycode == KEY_R:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_tree().reload_current_scene()
