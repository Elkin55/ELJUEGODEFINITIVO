extends Control

## La pantalla de pausa, dibujada con el mismo lenguaje que el menu.
##
## Va aqui porque es el marco del panel de ajustes: con el menu y el HUD
## ya rehechos, dejar la pausa con su recuadro cian y sus botones
## redondeados hacia que el panel nuevo pareciera pegado de otro juego.
##
## Es el menu de inicio en pequeno: mismas marcas de corte, mismas
## bandas cortadas en diagonal y el mismo titulo partido en canales. La
## elegida sale hacia fuera y se rellena; el resto son contornos.

const MARGEN := 54.0
const ANCHO_BANDA := 620.0
const ALTO_BANDA := 72.0
const HUECO_BANDA := 14.0
const SESGO := 20.0
const SALIDA := 26.0

var opciones: Array[Dictionary] = []
var seleccion := 0
var avance: Array[float] = []
var fuerte: FontVariation
var media: FontVariation
var fina: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuerte = Estilo.fuerte()
	media = Estilo.media()
	fina = Estilo.fina()


func poner(lista: Array[Dictionary]) -> void:
	opciones = lista
	avance.clear()
	for i in range(opciones.size()):
		avance.append(1.0 if i == seleccion else 0.0)
	queue_redraw()


func elegir(i: int) -> void:
	seleccion = clampi(i, 0, maxi(0, opciones.size() - 1))
	queue_redraw()


func _process(p: float) -> void:
	var cambio := false
	for i in range(avance.size()):
		var meta := 1.0 if i == seleccion else 0.0
		var nuevo: float = lerpf(avance[i], meta, 1.0 - exp(-18.0 * p))
		if absf(nuevo - avance[i]) > 0.0005:
			cambio = true
		avance[i] = nuevo
	if cambio:
		queue_redraw()


func banda_en(punto: Vector2) -> int:
	for i in range(opciones.size()):
		var c := _caja(i)
		if Rect2(c.position.x - SALIDA, c.position.y,
				c.size.x + SALIDA, c.size.y).has_point(punto):
			return i
	return -1


func _caja(i: int) -> Rect2:
	var y := size.y * 0.42 + i * (ALTO_BANDA + HUECO_BANDA)
	return Rect2(Vector2(MARGEN, y), Vector2(ANCHO_BANDA, ALTO_BANDA))


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Estilo.NEGRO * Color(1, 1, 1, 0.86))
	_marco()
	_titulo()
	for i in range(opciones.size()):
		_banda(i)
	Estilo.derecha(self, Vector2(MARGEN, size.y - MARGEN - 26), size.x - MARGEN * 2 - 30,
		"W  S  ELEGIR        ENTER  ACEPTAR        ESC  REANUDAR", 15,
		Estilo.HUESO * Color(1, 1, 1, 0.62), fina)


func _marco() -> void:
	var der := size.x - MARGEN
	var aba := size.y - MARGEN
	draw_line(Vector2(MARGEN, 86), Vector2(der, 86), Estilo.TENUE, 1.0)
	draw_line(Vector2(MARGEN, aba - 32), Vector2(der, aba - 32), Estilo.TENUE, 1.0)
	var brazo := 44.0
	for e in [[Vector2(MARGEN, MARGEN), 1, 1], [Vector2(der, MARGEN), -1, 1],
			[Vector2(MARGEN, aba), 1, -1], [Vector2(der, aba), -1, -1]]:
		var o: Vector2 = e[0]
		draw_line(o, o + Vector2(e[1] * brazo, 0), Estilo.APAGADO, 2.0)
		draw_line(o, o + Vector2(0, e[2] * brazo), Estilo.APAGADO, 2.0)
	Estilo.texto(self, Vector2(MARGEN + 4, 62), "SISTEMA EN ESPERA", 14,
		Estilo.APAGADO, fina)
	Estilo.derecha(self, Vector2(MARGEN, 62), der - MARGEN - 30,
		"PARTIDA CONGELADA", 14, Estilo.APAGADO, fina)


func _titulo() -> void:
	var y := size.y * 0.2
	Estilo.texto(self, Vector2(MARGEN - 4, y), "PAUSA", 92,
		Estilo.CIAN * Color(1, 1, 1, 0.5), fuerte)
	Estilo.texto(self, Vector2(MARGEN + 4, y), "PAUSA", 92,
		Estilo.MAGENTA * Color(1, 1, 1, 0.5), fuerte)
	Estilo.texto(self, Vector2(MARGEN, y), "PAUSA", 92, Estilo.HUESO, fuerte)
	draw_rect(Rect2(MARGEN, y + 112, 260, 3), Estilo.MAGENTA)


func _banda(i: int) -> void:
	var datos := opciones[i]
	var caja := _caja(i)
	var a: float = avance[i] if i < avance.size() else 0.0
	var acento: Color = datos.get("color", Estilo.CIAN)
	var x := caja.position.x - SALIDA * a
	var y := caja.position.y
	var w := caja.size.x + SALIDA * a
	var h := caja.size.y

	var cuerpo := PackedVector2Array([
		Vector2(x + SESGO, y), Vector2(x + w, y),
		Vector2(x + w - SESGO, y + h), Vector2(x, y + h)])
	draw_colored_polygon(cuerpo, Estilo.NEGRO * Color(1, 1, 1, 0.82))
	if a > 0.01:
		draw_colored_polygon(cuerpo, acento * Color(1, 1, 1, a * 0.92))
	var borde: Color = acento if a > 0.5 else acento * Color(1, 1, 1, 0.55)
	for n in range(4):
		draw_line(cuerpo[n], cuerpo[(n + 1) % 4], borde, 2.0)
	if a > 0.02:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + SESGO, y), Vector2(x + SESGO + 7, y),
			Vector2(x + 7, y + h), Vector2(x, y + h)]), Estilo.HUESO)

	var tinta: Color = Estilo.NEGRO if a > 0.55 else Estilo.HUESO
	var suave: Color = Estilo.NEGRO * Color(1, 1, 1, 0.65) if a > 0.55 else Estilo.APAGADO
	Estilo.texto(self, Vector2(x + 30, y + 14), "%02d" % (i + 1), 26, suave, fuerte)
	Estilo.texto(self, Vector2(x + 86, y + 12), String(datos.get("texto", "")), 26,
		tinta, fuerte)
	Estilo.texto(self, Vector2(x + 88, y + 46), String(datos.get("nota", "")), 13,
		suave, fina)
