extends Button

var nota := ""

func _ready() -> void:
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
	Estilo.opcion(self, Rect2(Vector2.ZERO, size), text, nota, 1.0 if has_focus() else 0.0)
