extends Control

## La pantalla de pausa: el mismo menu de inicio, mas pequeno y sobre la
## partida congelada, que se sigue viendo a la derecha.

const X := 72.0
const ANCHO_BANDA := 520.0
const ALTO_BANDA := 88.0
const HUECO_BANDA := 6.0

var opciones: Array[Dictionary] = []
var seleccion := 0
var avance: Array[float] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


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
		if _caja(i).has_point(punto):
			return i
	return -1


func _caja(i: int) -> Rect2:
	var y := size.y * 0.40 + i * (ALTO_BANDA + HUECO_BANDA)
	return Rect2(Vector2(X, y), Vector2(ANCHO_BANDA, ALTO_BANDA))


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Estilo.NEGRO * Color(1, 1, 1, 0.55))
	draw_rect(Rect2(0, 0, X * 2 + ANCHO_BANDA, size.y), Estilo.PANEL * Color(1, 1, 1, 0.95))
	Estilo.texto(self, Vector2(X + 22, size.y * 0.40 - 140), "Pausa", 100,
		Estilo.TEXTO, Estilo.titular())
	for i in range(opciones.size()):
		Estilo.opcion(self, _caja(i), String(opciones[i]["texto"]),
			String(opciones[i]["nota"]), avance[i])
	Estilo.ayuda(self, Vector2(X + 24, size.y - 80), [
		[["ARR", "ABA"], "Elegir"], [["ENTER"], "Aceptar"], [["ESC"], "Reanudar"]])
