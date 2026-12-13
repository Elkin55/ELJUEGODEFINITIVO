extends Control

## El panel de ajustes, dibujado a mano con el mismo lenguaje del menu.
##
## Antes era un Panel con borde cian, un VBox y seis HSlider de serie:
## cajas rectas, centradas, fuente por defecto. Al lado del menu nuevo
## cantaba. Aqui se repite la gramatica del puesto de control: marcas de
## corte, reglas de un pixel, versalitas muy espaciadas y la misma
## tajada inclinada que ya llevan la vida y las bandas de zona.
##
## La idea: no son "opciones", es la hoja de calibracion del puesto. De
## ahi que cada ajuste este agrupado por subsistema (raton, camara,
## sonido) y que el panel de la derecha explique en una linea que hace
## el ajuste que tienes marcado y cuanto trae de fabrica. Eso es lo que
## lo vuelve entendible sin tener que adivinar: un HSlider pelado no
## dice nunca para que sirve.
##
## El color va por subsistema y solo en la fila marcada. El resto de
## pistas quedan en gris: si todas llevan color, el color deja de
## senalar donde estas.

const MARGEN := 54.0
const Y_LISTA := 206.0
const ANCHO_LISTA := 950.0
const ALTO_FILA := 42.0
const ALTO_GRUPO := 26.0
const HUECO := 6.0
const SALIDA := 18.0            ## cuanto sale la fila marcada
const ANCHO_ETIQUETA := 290.0
const X_PISTA := 340.0
const ANCHO_PISTA := 430.0
const ALTO_PISTA := 16.0
const ANCHO_VALOR := 128.0      ## deja sitio al canto inclinado de la placa
const HUECO_FICHA := 52.0

## Teclas del panel, escritas al pie de la ficha.
const TECLAS := [
	["W  S", "elegir ajuste"],
	["A  D", "mover el valor"],
	["ENTER", "activar o desactivar"],
	["R", "volver a fabrica"],
	["ESC", "cerrar"],
]

var filas: Array[Dictionary] = []
var seleccion := 0
var parpadeo := 0.0
var fuerte: FontVariation
var media: FontVariation
var fina: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuerte = Estilo.fuerte()
	media = Estilo.media()
	fina = Estilo.fina()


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
		if Rect2(caja.position.x - SALIDA, caja.position.y,
				caja.size.x + SALIDA, caja.size.y).has_point(punto):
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
	_marco()
	_titulo()
	for d in _disposicion():
		if d["tipo"] == "grupo":
			_grupo(d["caja"], filas[int(d["indice"])])
		else:
			_fila(d["caja"], int(d["indice"]))
	_ficha()


func _marco() -> void:
	var der := size.x - MARGEN
	var aba := size.y - MARGEN
	draw_line(Vector2(MARGEN, 86), Vector2(der, 86), Estilo.TENUE, 1.0)
	draw_line(Vector2(MARGEN, aba - 32), Vector2(der, aba - 32), Estilo.TENUE, 1.0)
	var brazo := 44.0
	for esquina in [
			[Vector2(MARGEN, MARGEN), Vector2(1, 0), Vector2(0, 1)],
			[Vector2(der, MARGEN), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(MARGEN, aba), Vector2(1, 0), Vector2(0, -1)],
			[Vector2(der, aba), Vector2(-1, 0), Vector2(0, -1)]]:
		var o: Vector2 = esquina[0]
		draw_line(o, o + esquina[1] * brazo, Estilo.APAGADO, 2.0)
		draw_line(o, o + esquina[2] * brazo, Estilo.APAGADO, 2.0)
	Estilo.texto(self, Vector2(MARGEN + 4, 62), "HOJA DE CALIBRACION", 14,
		Estilo.APAGADO, fina)
	Estilo.derecha(self, Vector2(MARGEN, 62), der - MARGEN - 30,
		"SE GUARDA SOLO", 14, Estilo.APAGADO, fina)


func _titulo() -> void:
	var x := MARGEN
	Estilo.texto(self, Vector2(x + 4, 100), "PUESTO DE CONTROL  //  AJUSTES", 15,
		Estilo.CIAN * Color(1, 1, 1, 0.75), fina)
	# Mismo titulo partido en canales que el menu, a menor escala: esto
	# es una pantalla de dentro, no la portada.
	Estilo.texto(self, Vector2(x - 4, 118), "CALIBRACION", 64,
		Estilo.CIAN * Color(1, 1, 1, 0.5), fuerte)
	Estilo.texto(self, Vector2(x + 4, 118), "CALIBRACION", 64,
		Estilo.MAGENTA * Color(1, 1, 1, 0.5), fuerte)
	Estilo.texto(self, Vector2(x, 118), "CALIBRACION", 64, Estilo.HUESO, fuerte)
	draw_rect(Rect2(x, 190, 300, 3), Estilo.MAGENTA)


func _grupo(caja: Rect2, datos: Dictionary) -> void:
	var color: Color = datos.get("color", Estilo.APAGADO)
	var y := caja.position.y + caja.size.y - 9.0
	Estilo.texto(self, Vector2(caja.position.x + 4, caja.position.y + 4),
		String(datos.get("grupo", "")), 13, color, fina)
	# La regla arranca despues del texto y llega al final de la lista:
	# separa los bloques sin meter una caja mas.
	draw_line(Vector2(caja.position.x + 230, y),
		Vector2(caja.position.x + caja.size.x, y), Estilo.TENUE, 1.0)


func _fila(caja: Rect2, indice: int) -> void:
	var datos := filas[indice]
	var marcada := indice == seleccion
	var color: Color = datos.get("color", Estilo.CIAN)
	var x := caja.position.x - (SALIDA if marcada else 0.0)
	var y := caja.position.y
	var w := caja.size.x + (SALIDA if marcada else 0.0)
	var h := caja.size.y

	if marcada:
		# Fondo casi negro y canto blanco: la fila marcada se lee de
		# lejos sin que el color tenga que gritar.
		Estilo.tajada(self, Rect2(x, y, w, h), 1.0,
			Estilo.NEGRO * Color(1, 1, 1, 0.72), h * 0.4)
		Estilo.tajada(self, Rect2(x, y, 7.0, h), 1.0, Estilo.HUESO, h * 0.4)
		_contorno(Rect2(x, y, w, h), color * Color(1, 1, 1, 0.75), h * 0.4, 1.0)

	# La etiqueta no se mueve con la placa: en una lista de ajustes se
	# compara de arriba abajo, y si el texto baila al cambiar de fila
	# parece un fallo. Solo sale la placa, y el canto blanco senala.
	var tinta: Color = Estilo.HUESO if marcada else Estilo.HUESO * Color(1, 1, 1, 0.72)
	Estilo.texto(self, Vector2(caja.position.x + 30, y + 12),
		String(datos.get("texto", "")), 18, tinta, media)

	var pista := Rect2(caja.position.x + X_PISTA, y + (h - ALTO_PISTA) * 0.5,
		ANCHO_PISTA, ALTO_PISTA)
	if String(datos.get("tipo", "barra")) == "casilla":
		_casilla(pista, bool(datos.get("activa", false)), marcada, color)
	else:
		_pista(pista, float(datos.get("parte", 0.0)), marcada, color)

	Estilo.derecha(self, Vector2(caja.position.x + X_PISTA + ANCHO_PISTA + 20, y + 12),
		ANCHO_VALOR, String(datos.get("valor", "")), 18,
		color if marcada else Estilo.APAGADO, media)


func _pista(caja: Rect2, parte: float, marcada: bool, color: Color) -> void:
	var sesgo := caja.size.y * 0.55
	# Muescas de cuarto por encima: dan referencia sin numeros.
	for n in range(5):
		var mx: float = caja.position.x + sesgo + caja.size.x * n / 4.0
		draw_line(Vector2(mx, caja.position.y - 7), Vector2(mx, caja.position.y - 3),
			Estilo.TENUE, 1.0)
	Estilo.tajada(self, caja, 1.0, Estilo.TENUE * Color(1, 1, 1, 0.55), sesgo)
	if parte > 0.001:
		Estilo.tajada(self, caja, parte,
			color if marcada else color * Color(1, 1, 1, 0.45), sesgo)
	_contorno(caja, color if marcada else Estilo.APAGADO, sesgo, 1.0)
	if marcada:
		# Pulso suave en el canto del relleno: marca donde estas sin
		# mover nada de sitio.
		var px: float = caja.position.x + sesgo + caja.size.x * parte
		var vida: float = 0.45 + 0.35 * sin(parpadeo * 4.0)
		draw_line(Vector2(px, caja.position.y - 4),
			Vector2(px - sesgo, caja.position.y + caja.size.y + 4),
			Estilo.HUESO * Color(1, 1, 1, vida), 2.0)


func _casilla(caja: Rect2, activa: bool, marcada: bool, color: Color) -> void:
	var lado := caja.size.y + 8.0
	var recuadro := Rect2(caja.position.x, caja.position.y - 4.0, lado, lado)
	var sesgo := lado * 0.3
	if activa:
		Estilo.tajada(self, recuadro, 1.0,
			color if marcada else color * Color(1, 1, 1, 0.5), sesgo)
	_contorno(recuadro, color if marcada else Estilo.APAGADO, sesgo, 1.0)
	Estilo.texto(self, Vector2(recuadro.position.x + lado + 18, caja.position.y - 1),
		"ACTIVADO" if activa else "DESACTIVADO", 15,
		Estilo.HUESO if activa else Estilo.APAGADO, fina)


func _contorno(caja: Rect2, color: Color, sesgo: float, grosor: float) -> void:
	## Cuatro lineas en vez de draw_rect: el borde inclinado no existe
	## como propiedad de nada, hay que cerrarlo a mano.
	var x := caja.position.x
	var y := caja.position.y
	var w := caja.size.x
	var h := caja.size.y
	var p := PackedVector2Array([
		Vector2(x + sesgo, y), Vector2(x + sesgo + w, y),
		Vector2(x + w, y + h), Vector2(x, y + h)])
	for n in range(4):
		draw_line(p[n], p[(n + 1) % 4], color, grosor)


func _ficha() -> void:
	if filas.is_empty():
		return
	var datos := filas[seleccion]
	var color: Color = datos.get("color", Estilo.CIAN)
	var x := MARGEN + ANCHO_LISTA + HUECO_FICHA
	var w := size.x - MARGEN - x
	var y := Y_LISTA
	var h := size.y - MARGEN - 56.0 - y

	# Panel de documento: recto y con la esquina superior derecha
	# cortada. Las pistas van inclinadas, el papel no.
	var corte := 26.0
	var borde := PackedVector2Array([
		Vector2(x, y), Vector2(x + w - corte, y), Vector2(x + w, y + corte),
		Vector2(x + w, y + h), Vector2(x, y + h)])
	draw_colored_polygon(borde, Estilo.NEGRO * Color(1, 1, 1, 0.7))
	for n in range(borde.size()):
		draw_line(borde[n], borde[(n + 1) % borde.size()], Estilo.TENUE, 1.0)

	var ix := x + 26.0
	var anchura := w - 52.0
	Estilo.texto(self, Vector2(ix, y + 24), "NOTA TECNICA", 12, Estilo.TENUE, fina)
	draw_rect(Rect2(ix, y + 46, 46, 2), color)
	Estilo.texto(self, Vector2(ix, y + 62), String(datos.get("texto", "")), 22,
		Estilo.HUESO, fuerte)

	var nota := String(datos.get("nota", ""))
	draw_multiline_string(media, Vector2(ix, y + 104 + media.get_ascent(16)), nota,
		HORIZONTAL_ALIGNMENT_LEFT, anchura, 16, -1,
		Estilo.HUESO * Color(1, 1, 1, 0.78))

	# Valor actual grande y, debajo, lo que trae de fabrica: es la
	# referencia que hace falta para saber si te has pasado.
	var yv := y + h - 236.0
	draw_line(Vector2(ix, yv - 16), Vector2(ix + anchura, yv - 16), Estilo.TENUE, 1.0)
	Estilo.texto(self, Vector2(ix, yv + 10), "AHORA", 12, Estilo.TENUE, fina)
	Estilo.derecha(self, Vector2(ix, yv - 4), anchura,
		String(datos.get("valor", "")), 34, color, fuerte)
	Estilo.texto(self, Vector2(ix, yv + 54), "DE FABRICA", 12, Estilo.TENUE, fina)
	Estilo.derecha(self, Vector2(ix, yv + 50), anchura,
		String(datos.get("defecto", "")), 18, Estilo.APAGADO, media)

	# Teclas al pie del mismo panel: no hacen falta dos sitios donde
	# mirar.
	var yt := y + h - 132.0
	draw_line(Vector2(ix, yt - 14), Vector2(ix + anchura, yt - 14), Estilo.TENUE, 1.0)
	for n in range(TECLAS.size()):
		var fila: Array = TECLAS[n]
		var ty := yt + n * 22.0
		Estilo.texto(self, Vector2(ix, ty), String(fila[0]), 14, Estilo.HUESO, media)
		Estilo.texto(self, Vector2(ix + 86, ty), String(fila[1]), 14,
			Estilo.APAGADO, fina)
