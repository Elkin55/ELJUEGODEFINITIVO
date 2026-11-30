extends CanvasLayer

## Menu de pausa. ESC congela el juego y suelta el raton; desde aqui se
## reanuda o se sale al menu principal. Funciona en los dos niveles.

const MENU := "res://escenas/MenuInicio.tscn"

@onready var caja: Control = $Caja
@onready var reanudar: Button = $Caja/Centro/Reanudar
@onready var ajustes: Button = $Caja/Centro/Ajustes
@onready var salir: Button = $Caja/Centro/Salir
@onready var panel: Control = $Opciones

var pausado := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	caja.visible = false
	reanudar.pressed.connect(_reanudar)
	salir.pressed.connect(_salir)
	ajustes.pressed.connect(func(): panel.abrir())
	panel.cerrado.connect(func(): reanudar.grab_focus())


func _unhandled_input(e: InputEvent) -> void:
	if panel.visible:
		return          # el panel de ajustes se cierra solo con ESC
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		if pausado:
			_reanudar()
		else:
			_pausar()


func _pausar() -> void:
	pausado = true
	get_tree().paused = true
	caja.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	reanudar.grab_focus()


func _reanudar() -> void:
	pausado = false
	get_tree().paused = false
	caja.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _salir() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MENU)
