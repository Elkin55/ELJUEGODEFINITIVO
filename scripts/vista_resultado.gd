extends Control

signal reintentar
signal salir

const BOTON = preload("res://scripts/boton_resultado.gd")
var contenido: Control
var titulo: Label
var sombra_cian: Label
var sombra_magenta: Label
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
	fina = Estilo.fina()
	media = Estilo.media()
	fuerte = Estilo.fuerte()
	contenido = Control.new()
	contenido.name = "Contenido"
	contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contenido)
	contexto = _etiqueta("Contexto", Vector2(58, 144), Vector2(740, 35), 14, fina, Estilo.CIAN)
	sombra_cian = _etiqueta("CanalCian", Vector2(50, 193), Vector2(800, 200), 80, fuerte, Color(0, 0.94, 0.82, 0.55))
	sombra_magenta = _etiqueta("CanalMagenta", Vector2(58, 193), Vector2(800, 200), 80, fuerte, Color(1, 0.18, 0.53, 0.55))
	titulo = _etiqueta("Titulo", Vector2(54, 193), Vector2(800, 200), 80, fuerte, Estilo.HUESO)
	descripcion = _etiqueta("Descripcion", Vector2(58, 426), Vector2(740, 75), 19, media, Estilo.APAGADO)
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var panel := Panel.new()
	panel.name = "Resumen"
	panel.position = Vector2(900, 210)
	panel.size = Vector2(644, 530)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.03, 0.04, 0.06, 0.82)
	estilo.border_color = Estilo.TENUE
	estilo.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", estilo)
	contenido.add_child(panel)
	var cabecera := _etiqueta("CabeceraResumen", Vector2(930, 236), Vector2(580, 30), 14, fina, Estilo.APAGADO)
	cabecera.text = "BALANCE DEL INTENTO"
	for i in range(6):
		etiquetas.append(_etiqueta("Dato%d" % i, Vector2(932, 292 + i * 60), Vector2(400, 38), 14, media, Estilo.APAGADO))
		var valor := _etiqueta("Valor%d" % i, Vector2(1304, 284 + i * 60), Vector2(206, 42), 29, media, acento)
		valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		valores.append(valor)
	saldo = _etiqueta("SaldoSesion", Vector2(932, 696), Vector2(580, 30), 12, media, Estilo.APAGADO)
	primario = _boton("Reintentar", Vector2(54, 560), "REINTENTAR", "01", "volver a empezar con la vida completa", acento)
	secundario = _boton("Salir", Vector2(54, 658), "VOLVER AL MENU", "02", "volver al puesto de control", Estilo.MAGENTA)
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

func _boton(nombre: String, posicion: Vector2, texto: String, numero: String, nota: String, color: Color) -> Button:
	var boton := Button.new()
	boton.set_script(BOTON)
	boton.name = nombre
	boton.position = posicion
	boton.size = Vector2(720, 80)
	boton.text = texto
	boton.set("numero", numero)
	boton.set("nota", nota)
	boton.set("acento", color)
	contenido.add_child(boton)
	return boton

func configurar(victoria: bool, zona: String, filas: Array, texto: String, total: int) -> void:
	acento = Estilo.CIAN if victoria else Estilo.MAGENTA
	titulo.text = "FIREWALL\nINTACTO" if victoria else "SISTEMA\nCAIDO"
	sombra_cian.text = titulo.text
	sombra_magenta.text = titulo.text
	contexto.text = zona + "  //  " + ("OPERACION COMPLETADA" if victoria else "CONEXION INTERRUMPIDA")
	contexto.add_theme_color_override("font_color", acento)
	descripcion.text = texto
	saldo.text = "SALDO DE LA SESION   %04d CREDITOS" % total
	primario.text = "JUGAR OTRA VEZ" if victoria else "REINTENTAR"
	primario.set("acento", acento)
	for i in range(6):
		etiquetas[i].visible = i < filas.size()
		valores[i].visible = i < filas.size()
		if i < filas.size():
			etiquetas[i].text = str(filas[i][0])
			valores[i].text = str(filas[i][1])
			valores[i].add_theme_color_override("font_color", acento)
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.06, 0.94))
	if contenido == null:
		return
	draw_set_transform(contenido.position, 0, contenido.scale)
	var esquinas := [Vector2(54, 54), Vector2(1546, 54), Vector2(54, 846), Vector2(1546, 846)]
	for i in range(4):
		var signo_x := 1.0 if i % 2 == 0 else -1.0
		var signo_y := 1.0 if i < 2 else -1.0
		draw_line(esquinas[i], esquinas[i] + Vector2(44 * signo_x, 0), Estilo.APAGADO, 2)
		draw_line(esquinas[i], esquinas[i] + Vector2(0, 44 * signo_y), Estilo.APAGADO, 2)
	draw_line(Vector2(54, 86), Vector2(1546, 86), Estilo.TENUE)
	draw_line(Vector2(54, 814), Vector2(1546, 814), Estilo.TENUE)
	draw_rect(Rect2(54, 404, 300, 3), acento)
	draw_line(Vector2(930, 274), Vector2(1510, 274), acento)
	Estilo.texto(self, Vector2(58, 62), "REGISTRO DE OPERACION", 14, Estilo.APAGADO, fina)
	Estilo.derecha(self, Vector2(54, 62), 1462, "PARTIDA FINALIZADA", 14, Estilo.APAGADO, fina)
	Estilo.derecha(self, Vector2(54, 827), 1462, "W  S  ELEGIR     ENTER  ACEPTAR     R  REINTENTAR     ESC  MENU", 12, Estilo.APAGADO, fina)
