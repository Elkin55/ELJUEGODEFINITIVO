extends CanvasLayer

## HUD de alto contraste: barra de vida, contador de combo y cargas de dash.
## Estetica dura, sin esquinas redondeadas, rojo sobre negro.

@onready var barra: ColorRect = $Vida/Relleno
@onready var texto_vida: Label = $Vida/Texto
@onready var texto_combo: Label = $Combo
@onready var caja_dash: HBoxContainer = $Dash
@onready var aviso: Label = $Aviso

var jugador: Node
var combo_visible := 0.0
var puntos := 0


func _ready() -> void:
	await get_tree().process_frame
	var lista := get_tree().get_nodes_in_group("jugador")
	if lista.is_empty():
		return
	jugador = lista[0]
	jugador.vida_cambiada.connect(_on_vida)
	jugador.combo_cambiado.connect(_on_combo)
	jugador.murio.connect(_on_muerte)
	_on_vida(jugador.vida, jugador.vida_maxima)
	_crear_marcas_dash()


func _process(paso: float) -> void:
	if jugador == null:
		return
	_pintar_dash()
	if combo_visible > 0.0:
		combo_visible -= paso
		if combo_visible <= 0.0:
			texto_combo.text = ""


func _on_vida(actual: int, maxima: int) -> void:
	var razon := float(actual) / float(maxima)
	barra.size.x = 420.0 * razon
	barra.color = Color(0.9, 0.12, 0.12) if razon > 0.3 else Color(1.0, 0.45, 0.0)
	texto_vida.text = "%d" % actual


func _on_combo(golpes: int) -> void:
	if golpes <= 0:
		texto_combo.text = ""
		return
	texto_combo.text = "x%d" % golpes
	combo_visible = 1.4


func _on_muerte() -> void:
	aviso.text = "SISTEMA CAIDO\nR PARA REINICIAR"
	aviso.visible = true
	set_process_input(true)


func _input(evento: InputEvent) -> void:
	if not aviso.visible:
		return
	if evento is InputEventKey and evento.pressed and evento.keycode == KEY_R:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_tree().reload_current_scene()


func _crear_marcas_dash() -> void:
	for i in range(int(jugador.dash_cargas_max)):
		var m := ColorRect.new()
		m.custom_minimum_size = Vector2(46, 10)
		m.color = Color(0.1, 0.85, 1.0)
		caja_dash.add_child(m)


func _pintar_dash() -> void:
	var cargas: float = jugador.dash_cargas
	for i in range(caja_dash.get_child_count()):
		var m: ColorRect = caja_dash.get_child(i)
		if cargas >= float(i + 1):
			m.color = Color(0.1, 0.85, 1.0)
		elif cargas > float(i):
			m.color = Color(0.1, 0.4, 0.5)
		else:
			m.color = Color(0.12, 0.12, 0.14)
