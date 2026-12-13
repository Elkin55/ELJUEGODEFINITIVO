extends PanelContainer

var acento: Color = Estilo.CIAN:
	set(valor):
		if acento == valor:
			return
		acento = valor
		queue_redraw()

func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var corte := 20.0
	var puntos := PackedVector2Array([
		Vector2(corte, 0), Vector2(size.x, 0),
		Vector2(size.x, size.y - corte), Vector2(size.x - corte, size.y),
		Vector2(0, size.y), Vector2(0, corte)
	])
	draw_colored_polygon(puntos, Color(0.03, 0.04, 0.06, 0.96))
	for i in range(puntos.size()):
		draw_line(puntos[i], puntos[(i + 1) % puntos.size()], Estilo.TENUE, 1.0)
	draw_line(Vector2(corte, 0), Vector2(minf(size.x - 24, 130), 0), acento, 2.0)
	draw_line(Vector2(0, corte), Vector2(0, minf(size.y - 20, 70)), acento, 2.0)
