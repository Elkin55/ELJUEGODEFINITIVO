extends Node3D

@onready var barra: Sprite3D = $Barra
@onready var cantidad: Label3D = $Cantidad

func configurar(bot: Node) -> void:
	bot.connect("vida_cambiada", actualizar)
	actualizar(int(bot.get("vida")), int(bot.get("vida_maxima")))

func actualizar(actual: int, maxima: int) -> void:
	visible = actual > 0
	var proporcion := clampf(float(actual) / maxi(1, maxima), 0.0, 1.0)
	var color := Color("#48e8a0") if proporcion > 0.5 else (Color("#ffd166") if proporcion > 0.25 else Color("#ff5868"))
	var imagen := Image.create(256, 24, false, Image.FORMAT_RGBA8)
	imagen.fill(Color("#111c2b"))
	imagen.fill_rect(Rect2i(2, 2, 252, 20), Color("#304052"))
	imagen.fill_rect(Rect2i(4, 4, 248, 16), Color("#131e2a"))
	var ancho := roundi(248.0 * proporcion)
	if ancho > 0:
		imagen.fill_rect(Rect2i(4, 4, ancho, 16), color)
	if barra.texture == null:
		barra.texture = ImageTexture.create_from_image(imagen)
	else:
		(barra.texture as ImageTexture).update(imagen)
	cantidad.text = "%d / %d" % [actual, maxima]
	cantidad.modulate = color
