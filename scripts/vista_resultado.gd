extends Control

signal reintentar
signal salir

const BOTON = preload("res://scripts/boton_resultado.gd")
var contenido: Control
var titulo: Label
var contexto: Label
var descripcion: Label
var saldo: Label
var primario: Button
var secundario: Button
var etiquetas: Array[Label] = []
var valores: Array[Label] = []
var acento := Color(0.0, 0.94, 0.82)
var fina: Font
var media: Font
var fuerte: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fina = Estilo.cuerpo()
	media = Estilo.etiqueta()
	fuerte = Estilo.titular()
	contenido = Control.new()
	contenido.name = "Contenido"
	contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contenido)
	contexto = _etiqueta("Contexto", Vector2(96, 118), Vector2(740, 35), 22, media, Estilo.TEXTO_2)
	titulo = _etiqueta("Titulo", Vector2(94, 150), Vector2(800, 260), 124, fuerte, Estilo.TEXTO)
	titulo.add_theme_constant_override("line_spacing", -34)
	descripcion = _etiqueta("Descripcion", Vector2(96, 424), Vector2(640, 100), 23, fina, Estilo.TEXTO_2)
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in range(6):
		etiquetas.append(_etiqueta("Dato%d" % i, Vector2(908, 248 + i * 66), Vector2(400, 40), 23, fina, Estilo.TEXTO_2))
		var valor := _etiqueta("Valor%d" % i, Vector2(1262, 238 + i * 66), Vector2(206, 52), 40, fuerte, Estilo.TEXTO)
		valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		valores.append(valor)
	saldo = _etiqueta("SaldoSesion", Vector2(908, 660), Vector2(560, 34), 20, fina, Estilo.TEXTO_2)
	primario = _boton("Reintentar", Vector2(72, 560), "Reintentar", "Empieza de nuevo con la vida completa")
	secundario = _boton("Salir", Vector2(72, 654), "Volver al menú", "Elige otra zona")
	primario.pressed.connect(func(): reintentar.emit())
	secundario.pressed.connect(func(): salir.emit())
	primario.focus_neighbor_bottom = primario.get_path_to(secundario)
	primario.focus_neighbor_top = primario.get_path_to(secundario)
	secundario.focus_neighbor_top = secundario.get_path_to(primario)
	secundario.focus_neighbor_bottom = secundario.get_path_to(primario)
	resized.connect(_distribuir)
	_distribuir()

func _etiqueta(nombre: String, posicion: Vector2, tamano: Vector2, tam: int, fuente: Font, color: Color) -> Label:
	var etiqueta := Label.new()
	etiqueta.name = nombre
	etiqueta.position = posicion
	etiqueta.size = tamano
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiqueta.add_theme_font_override("font", fuente)
	etiqueta.add_theme_font_size_override("font_size", tam)
	etiqueta.add_theme_color_override("font_color", color)
	contenido.add_child(etiqueta)
	return etiqueta

func _boton(nombre: String, posicion: Vector2, texto: String, nota: String) -> Button:
	var boton := Button.new()
	boton.set_script(BOTON)
	boton.name = nombre
	boton.position = posicion
	boton.size = Vector2(560, 88)
	boton.text = texto
	boton.set("nota", nota)
	contenido.add_child(boton)
	return boton

func configurar(victoria: bool, zona: String, filas: Array, texto: String, total: int) -> void:
	acento = Estilo.CIAN if victoria else Estilo.ROJO
	titulo.text = "FIREWALL\nINTACTO" if victoria else "SISTEMA\nCAÍDO"
	titulo.add_theme_color_override("font_color", acento.lightened(0.15))
	contexto.text = zona
	descripcion.text = texto
	saldo.text = "Saldo de la sesión: %d créditos" % total
	primario.text = "Jugar otra vez" if victoria else "Reintentar"
	for i in range(6):
		etiquetas[i].visible = i < filas.size()
		valores[i].visible = i < filas.size()
		if i < filas.size():
			etiquetas[i].text = str(filas[i][0])
			valores[i].text = str(filas[i][1])
	primario.queue_redraw()
	queue_redraw()

func enfocar() -> void:
	primario.grab_focus()

func mover_foco(abajo: bool) -> void:
	if abajo:
		secundario.grab_focus()
	else:
		primario.grab_focus()

func _distribuir() -> void:
	var escala := minf(size.x / 1600.0, size.y / 900.0)
	contenido.scale = Vector2.ONE * escala
	contenido.size = Vector2(1600, 900)
	contenido.position = (size - contenido.size * escala) * 0.5
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Estilo.PANEL * Color(1, 1, 1, 0.95))
	if contenido == null:
		return
	draw_set_transform(contenido.position, 0, contenido.scale)
	Estilo.panel(self, Rect2(872, 212, 632, 500), Estilo.PANEL_ALTO)
	for i in range(1, 6):
		if etiquetas[i].visible:
			draw_line(Vector2(908, 236 + i * 66), Vector2(1468, 236 + i * 66), Estilo.LINEA)
	draw_line(Vector2(908, 642), Vector2(1468, 642), Estilo.LINEA)
	Estilo.ayuda(self, Vector2(96, 820), [[["ARR", "ABA"], "Elegir"], [["ENTER"], "Aceptar"],
		[["R"], "Reintentar"], [["ESC"], "Menú"]])
