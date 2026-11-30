extends Control

## Panel de ajustes. Se construye por codigo para no tener que montar
## treinta nodos a mano, y guarda en cuanto sueltas la barra.

const FILAS := [
	{"clave": "sensibilidad", "texto": "SENSIBILIDAD RATON", "min": 0.02, "max": 1.0, "paso": 0.01},
	{"clave": "suavizado", "texto": "SUAVIZADO", "min": 0.0, "max": 0.8, "paso": 0.05},
	{"clave": "fov", "texto": "CAMPO DE VISION", "min": 60.0, "max": 110.0, "paso": 1.0},
	{"clave": "balanceo_camara", "texto": "BALANCEO CAMARA", "min": 0.0, "max": 2.0, "paso": 0.1},
	{"clave": "sacudida", "texto": "SACUDIDA", "min": 0.0, "max": 2.0, "paso": 0.1},
	{"clave": "volumen", "texto": "VOLUMEN", "min": 0.0, "max": 1.0, "paso": 0.05},
]

signal cerrado

var opciones: Node
var lista: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	opciones = get_node_or_null("/root/Opciones")
	lista = $Marco/Lista
	_construir()


func _construir() -> void:
	if opciones == null:
		return
	for datos in FILAS:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 16)
		lista.add_child(fila)

		var etiqueta := Label.new()
		etiqueta.text = datos["texto"]
		etiqueta.custom_minimum_size = Vector2(290, 0)
		etiqueta.add_theme_font_size_override("font_size", 19)
		etiqueta.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9))
		fila.add_child(etiqueta)

		var barra := HSlider.new()
		barra.min_value = datos["min"]
		barra.max_value = datos["max"]
		barra.step = datos["paso"]
		barra.value = opciones.get(datos["clave"])
		barra.custom_minimum_size = Vector2(300, 26)
		fila.add_child(barra)

		var numero := Label.new()
		numero.custom_minimum_size = Vector2(70, 0)
		numero.add_theme_font_size_override("font_size", 19)
		numero.add_theme_color_override("font_color", Color(0, 1, 0.9))
		numero.text = _formato(datos["clave"], barra.value)
		fila.add_child(numero)

		barra.value_changed.connect(
			func(v: float):
				opciones.set(datos["clave"], v)
				numero.text = _formato(datos["clave"], v)
				opciones.guardar())

	# invertir el eje Y es una casilla, no una barra
	var fila_y := HBoxContainer.new()
	fila_y.add_theme_constant_override("separation", 16)
	lista.add_child(fila_y)
	var etq := Label.new()
	etq.text = "INVERTIR EJE Y"
	etq.custom_minimum_size = Vector2(290, 0)
	etq.add_theme_font_size_override("font_size", 19)
	etq.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9))
	fila_y.add_child(etq)
	var casilla := CheckBox.new()
	casilla.button_pressed = opciones.invertir_y
	casilla.toggled.connect(func(v: bool):
		opciones.invertir_y = v
		opciones.guardar())
	fila_y.add_child(casilla)


func _formato(clave: String, v: float) -> String:
	if clave == "fov":
		return "%d" % roundi(v)
	return "%.2f" % v


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		cerrar()


func abrir() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func cerrar() -> void:
	visible = false
	cerrado.emit()
