extends Control

## El panel de ajustes, con el mismo estilo que el menu.
##
## Tres grupos de ajustes a la izquierda y, a la derecha, una ficha que
## explica en palabras el ajuste marcado y cuanto trae de fabrica: un
## deslizador suelto no dice nunca para que sirve.
##
## El color va solo en la fila marcada. Si todas las barras lo llevaran,
## dejaria de senalar donde estas.

const MARGEN := 72.0
const Y_LISTA := 168.0
const ANCHO_LISTA := 940.0
const ALTO_FILA := 44.0
const ALTO_GRUPO := 40.0
const HUECO := 4.0
const X_PISTA := 330.0
const ANCHO_PISTA := 440.0
const ALTO_PISTA := 10.0
const ANCHO_VALOR := 110.0
const HUECO_FICHA := 48.0

const TECLAS := [
	[["ARR", "ABA"], "Elegir"], [["IZQ", "DER"], "Cambiar"],
	[["ENTER"], "Activar"], [["R"], "Valor de fábrica"], [["ESC"], "Volver"],
]

var filas: Array[Dictionary] = []
var seleccion := 0
var parpadeo := 0.0
var fuerte: FontVariation
var media: FontVariation
var fina: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuerte = Estilo.titular()
	media = Estilo.etiqueta()
	fina = Estilo.cuerpo()


func _process(p: float) -> void:
	parpadeo += p
	if fmod(parpadeo, 0.5) < p:
		queue_redraw()


func poner(nuevas: Array[Dictionary], marcada: int) -> void:
	filas = nuevas
	seleccion = clampi(marcada, 0, maxi(0, filas.size() - 1))
	queue_redraw()


# ------------------------------------------------------------- geometria
func _disposicion() -> Array[Dictionary]:
	## Una pasada por las filas colocando cajas. El encabezado de grupo
	## se inserta solo cuando cambia el subsistema, asi que anadir un
	## ajuste nuevo a la lista del controlador no obliga a tocar nada.
	var salida: Array[Dictionary] = []
	var y := Y_LISTA
	var grupo := ""
	for i in range(filas.size()):
		var g := String(filas[i].get("grupo", ""))
		if g != grupo:
			grupo = g
			salida.append({"tipo": "grupo", "indice": i,
				"caja": Rect2(MARGEN, y, ANCHO_LISTA, ALTO_GRUPO)})
			y += ALTO_GRUPO + HUECO
		salida.append({"tipo": "fila", "indice": i,
			"caja": Rect2(MARGEN, y, ANCHO_LISTA, ALTO_FILA)})
		y += ALTO_FILA + HUECO
	return salida


func _caja_de(indice: int) -> Rect2:
	for d in _disposicion():
		if d["tipo"] == "fila" and int(d["indice"]) == indice:
			return d["caja"]
	return Rect2()


func fila_en(punto: Vector2) -> int:
	## Se mide con el rectangulo recto y no con el paralelogramo: el
	## borde inclinado dejaria el clic fuera por tres pixeles justo
	## cuando vas a pulsar.
	for d in _disposicion():
		if d["tipo"] != "fila":
			continue
		var caja: Rect2 = d["caja"]
		if Rect2(caja.position.x, caja.position.y,
				caja.size.x, caja.size.y).has_point(punto):
			return int(d["indice"])
	return -1


func parte_en(indice: int, x: float) -> float:
	## Donde cae el raton dentro de la pista, de 0 a 1.
	var caja := _caja_de(indice)
	if caja.size.x <= 0.0:
		return 0.0
	return clampf((x - (caja.position.x + X_PISTA)) / ANCHO_PISTA, 0.0, 1.0)


# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	Estilo.texto(self, Vector2(MARGEN + 22, 52), "Ajustes", 80, Estilo.TEXTO, fuerte)
	for d in _disposicion():
		if d["tipo"] == "grupo":
			var caja: Rect2 = d["caja"]
			Estilo.texto(self, caja.position + Vector2(24, 9),
				String(filas[int(d["indice"])]["grupo"]), 20, Estilo.TEXTO_2, media)
		else:
			_fila(d["caja"], int(d["indice"]))
	_ficha()
	Estilo.ayuda(self, Vector2(MARGEN + 24, size.y - 80), TECLAS)


func _fila(caja: Rect2, indice: int) -> void:
	var datos := filas[indice]
	var marcada := indice == seleccion
	if marcada:
		Estilo.panel(self, caja, Estilo.PANEL_ALTO, Estilo.FUEGO)
	var tinta: Color = Estilo.TEXTO if marcada else Estilo.TEXTO_2
	var y := caja.position.y
	Estilo.texto(self, Vector2(caja.position.x + 24, y + 8), String(datos["texto"]), 23,
		tinta, media)
	var pista := Rect2(caja.position.x + X_PISTA, y + (ALTO_FILA - ALTO_PISTA) * 0.5,
		ANCHO_PISTA, ALTO_PISTA)
	if String(datos["tipo"]) == "casilla":
		_interruptor(pista, bool(datos["activa"]), marcada)
	else:
		_pista(pista, float(datos["parte"]), marcada)
	Estilo.derecha(self, Vector2(pista.end.x + 34, y + 8), ANCHO_VALOR,
		String(datos["valor"]), 23, tinta, media)


func _pista(caja: Rect2, parte: float, marcada: bool) -> void:
	var color: Color = Estilo.FUEGO if marcada else Estilo.TEXTO_2
	Estilo.panel(self, caja, Estilo.LINEA, Color.TRANSPARENT, 0, 5)
	if parte > 0.01:
		Estilo.panel(self, Rect2(caja.position, Vector2(caja.size.x * parte, caja.size.y)),
			color, Color.TRANSPARENT, 0, 5)
	draw_circle(Vector2(caja.position.x + caja.size.x * parte, caja.get_center().y),
		11.0 if marcada else 8.0, Estilo.TEXTO if marcada else color)


func _interruptor(caja: Rect2, activa: bool, marcada: bool) -> void:
	var carril := Rect2(caja.position.x, caja.get_center().y - 13, 52, 26)
	var color := Estilo.LINEA
	if activa:
		color = Estilo.FUEGO if marcada else Estilo.TEXTO_2
	Estilo.panel(self, carril, color, Color.TRANSPARENT, 0, 13)
	draw_circle(Vector2(carril.end.x - 13 if activa else carril.position.x + 13,
		carril.get_center().y), 9.0, Estilo.TEXTO if not activa else Estilo.NEGRO)


func _ficha() -> void:
	if filas.is_empty():
		return
	var datos := filas[seleccion]
	var x := MARGEN + ANCHO_LISTA + HUECO_FICHA
	var caja := Rect2(x, Y_LISTA + ALTO_GRUPO, size.x - MARGEN - x, 420)
	Estilo.panel(self, caja, Estilo.PANEL_ALTO)
	var ix := x + 28.0
	var anchura := caja.size.x - 56.0
	Estilo.texto(self, Vector2(ix, caja.position.y + 22), String(datos["texto"]), 36,
		Estilo.TEXTO, fuerte)
	draw_multiline_string(fina, Vector2(ix, caja.position.y + 100), String(datos["nota"]),
		HORIZONTAL_ALIGNMENT_LEFT, anchura, 20, -1, Estilo.TEXTO_2)
	var y := caja.end.y - 58.0
	draw_line(Vector2(ix, y - 14), Vector2(ix + anchura, y - 14), Estilo.LINEA, 1.0)
	Estilo.texto(self, Vector2(ix, y), "De fábrica", 20, Estilo.TEXTO_2, fina)
	Estilo.derecha(self, Vector2(ix, y), anchura, String(datos["defecto"]), 20,
		Estilo.TEXTO, media)
