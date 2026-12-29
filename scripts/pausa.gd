extends CanvasLayer

## Menu de pausa. ESC congela el juego y suelta el raton; desde aqui se
## reanuda, se abre la hoja de calibracion o se sale al menu principal.
## Funciona en los dos niveles.
##
## Lo visual lo pinta pausa_lienzo.gd. Antes eran tres Button con borde
## rosa; se cambiaron a bandas dibujadas para que la pausa, el menu y el
## panel de ajustes sean la misma interfaz y no tres estilos distintos.

const MENU := "res://escenas/MenuInicio.tscn"

const OPCIONES := [
	{"texto": "Reanudar", "nota": "Vuelve a la partida"},
	{"texto": "Ajustes", "nota": "Ratón, cámara y sonido"},
	{"texto": "Salir al menú", "nota": "Se pierde la partida en curso"},
]

@onready var caja: Control = $Caja
@onready var lienzo: Control = $Caja/Lienzo
@onready var panel: Control = $Opciones

var pausado := false
var elegido := 0
## La zona 01 juega con el cursor suelto: al reanudar se devuelve el modo
## que habia, no siempre el capturado.
var raton_antes := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	caja.visible = false
	var lista: Array[Dictionary] = []
	for o in OPCIONES:
		lista.append(o)
	lienzo.poner(lista)
	panel.cerrado.connect(_volver_de_ajustes)
	# CanvasLayer no recibe eventos de raton: los tiene que pasar el
	# Control de dentro.
	caja.gui_input.connect(_raton)


func _marcar(i: int) -> void:
	if i < 0 or i == elegido:
		return
	elegido = i
	lienzo.elegir(i)
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "seleccion")


func _aceptar() -> void:
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "confirmar")
	match elegido:
		0:
			_reanudar()
		1:
			caja.visible = false
			panel.abrir()
		2:
			_salir()


func _volver_de_ajustes() -> void:
	## Al cerrar los ajustes se vuelve a la pausa, no a la partida: si no,
	## ESC te echaria al juego sin querer nada mas tocar un deslizador.
	if pausado:
		caja.visible = true


func _raton(evento: InputEvent) -> void:
	if panel.visible:
		return
	if evento is InputEventMouseMotion:
		var i: int = lienzo.banda_en(evento.position)
		_marcar(i)
	elif evento is InputEventMouseButton and evento.pressed \
			and evento.button_index == MOUSE_BUTTON_LEFT:
		var i: int = lienzo.banda_en(evento.position)
		if i >= 0:
			_marcar(i)
			_aceptar()


func _unhandled_input(e: InputEvent) -> void:
	if get_tree().get_first_node_in_group("resultado_partida") != null:
		return
	if panel.visible:
		return          # el panel de ajustes se cierra solo con ESC
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		if pausado:
			_reanudar()
		else:
			_pausar()
		return
	if not pausado or not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_UP, KEY_W:
			_marcar(maxi(0, elegido - 1))
		KEY_DOWN, KEY_S:
			_marcar(mini(OPCIONES.size() - 1, elegido + 1))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_aceptar()


func _mostrar_hud(visible_ahora: bool) -> void:
	for nodo in get_tree().get_nodes_in_group("hud"):
		if nodo is CanvasLayer:
			nodo.visible = visible_ahora


func _pausar() -> void:
	pausado = true
	raton_antes = Input.mouse_mode
	get_tree().paused = true
	caja.visible = true
	_mostrar_hud(false)
	elegido = 0
	lienzo.elegir(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _reanudar() -> void:
	pausado = false
	get_tree().paused = false
	caja.visible = false
	_mostrar_hud(true)
	Input.mouse_mode = raton_antes


func _salir() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await Fundido.cambiar(self, MENU)
