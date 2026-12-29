extends Control

## Lo que se pinta en el menu de inicio.
##
## El fondo es el propio juego (lo mueve menu_inicio.gd): al elegir una
## zona se ve esa zona. Por eso aqui no hay marcos ni adornos, solo una
## columna a la izquierda con el nombre y las opciones, y una ficha con
## los controles de la zona marcada.

const X := 72.0
const ANCHO := 540.0
const ALTO_ZONA := 92.0
const ALTO_SIMPLE := 60.0
const HUECO := 6.0
const ANCHO_FICHA := 430.0

var opciones: Array[Dictionary] = []
var seleccion := 0
var avance: Array[float] = []
var _sombra: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Oscurece solo el lado del texto y deja limpio el resto del fondo.
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.97))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.62, Color(1, 1, 1, 0.92))
	_sombra = GradientTexture2D.new()
	_sombra.gradient = g
	_sombra.width = 512
	_sombra.height = 4


func poner(lista: Array[Dictionary]) -> void:
	opciones = lista
	avance.clear()
	for i in range(lista.size()):
		avance.append(1.0 if i == seleccion else 0.0)
	queue_redraw()


func elegir(i: int) -> void:
	seleccion = clampi(i, 0, maxi(0, opciones.size() - 1))
	queue_redraw()


func _process(p: float) -> void:
	for i in range(avance.size()):
		var meta := 1.0 if i == seleccion else 0.0
		if not is_equal_approx(avance[i], meta):
			avance[i] = move_toward(avance[i], meta, p / 0.12)
			queue_redraw()


func banda_en(punto: Vector2) -> int:
	for i in range(opciones.size()):
		if _caja(i).has_point(punto):
			return i
	return -1


func _caja(i: int) -> Rect2:
	var y := size.y * 0.5
	for n in range(i):
		y += _alto(n) + HUECO
	return Rect2(X, y, ANCHO, _alto(i))


func _alto(i: int) -> float:
	return ALTO_ZONA if opciones[i].has("nota") else ALTO_SIMPLE


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	draw_texture_rect(_sombra, Rect2(0, 0, minf(size.x, 960.0), size.y), false, Estilo.PANEL)
	var y := size.y * 0.055
	Estilo.texto(self, Vector2(X + 20, y), "FIREWALL", 160, Estilo.TEXTO, Estilo.titular())
	Estilo.texto(self, Vector2(X + 20, y + 142), "FÍSICO", 160, Estilo.FUEGO, Estilo.titular())
	for i in range(opciones.size()):
		Estilo.opcion(self, _caja(i), String(opciones[i]["texto"]),
			String(opciones[i].get("nota", "")), avance[i], 40 if opciones[i].has("nota") else 32)
	Estilo.ayuda(self, Vector2(X + 24, size.y - 66), [
		[["ARR", "ABA"], "Elegir"], [["ENTER"], "Aceptar"], [["ESC"], "Salir"]])
	_controles()
	Estilo.derecha(self, Vector2(0, size.y - 60), size.x - 40, "PUCE Manabí", 18,
		Estilo.TEXTO, Estilo.cuerpo())


func _controles() -> void:
	## Como se juega la zona marcada, antes de entrar en ella.
	if opciones.is_empty() or not opciones[seleccion].has("controles"):
		return
	var filas: Array = opciones[seleccion]["controles"]
	var alto := 74.0 + filas.size() * 44.0
	var caja := Rect2(size.x - 40 - ANCHO_FICHA, size.y - 92 - alto, ANCHO_FICHA, alto)
	Estilo.panel(self, caja)
	Estilo.texto(self, caja.position + Vector2(24, 14), "Cómo se juega", 30,
		Estilo.TEXTO, Estilo.titular())
	for i in range(filas.size()):
		var y := caja.position.y + 62.0 + i * 44.0
		var x := caja.position.x + 24.0
		for nombre: String in filas[i][0]:
			x += Estilo.tecla(self, Vector2(x, y), nombre, 32) + 5.0
		Estilo.texto(self, Vector2(caja.position.x + 190, y + 3), String(filas[i][1]), 21,
			Estilo.TEXTO, Estilo.cuerpo())
