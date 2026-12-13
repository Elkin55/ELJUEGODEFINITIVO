extends Button

var acento := Color(0.0, 0.94, 0.82)
var numero := "01"
var nota := ""
var fuente: Font
var pequena: Font

func _ready() -> void:
	fuente = Estilo.media()
	pequena = Estilo.fina()
	for estado in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	for estado in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(estado, Color.TRANSPARENT)
	mouse_entered.connect(grab_focus)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func _draw() -> void:
	if fuente == null:
		return
	var activo := has_focus()
	var puntos := PackedVector2Array([Vector2(22, 0), Vector2(size.x, 0), Vector2(size.x - 22, size.y), Vector2(0, size.y)])
	draw_colored_polygon(puntos, acento if activo else Color(0.03, 0.04, 0.06, 0.95))
	for i in range(4):
		draw_line(puntos[i], puntos[(i + 1) % 4], acento if activo else acento * Color(1, 1, 1, 0.55), 1.5)
	if activo:
		draw_colored_polygon(PackedVector2Array([Vector2(22, 0), Vector2(29, 0), Vector2(7, size.y), Vector2(0, size.y)]), Estilo.HUESO)
	var tinta := Estilo.NEGRO if activo else Estilo.HUESO
	Estilo.texto(self, Vector2(30, 16), numero, 23, tinta if activo else Estilo.APAGADO, fuente)
	Estilo.texto(self, Vector2(88, 12), text, 26, tinta, fuente)
	Estilo.texto(self, Vector2(88, 50), nota, 11, tinta if activo else Estilo.APAGADO, pequena)
