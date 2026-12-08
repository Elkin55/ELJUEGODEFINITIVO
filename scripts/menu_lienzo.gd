extends Control

## Todo el menu de inicio, dibujado a mano en un solo lienzo.
##
## Por que dibujado y no con nodos: con Panel, VBox y Label de serie
## salen cajas rectas, centradas y con la fuente por defecto, y eso es
## exactamente lo que hace que un menu se vea a plantilla. Aqui hacen
## falta cortes en diagonal, titulos partidos en canales de color,
## reglas finas y micro-etiquetas tecnicas. Nada de eso existe como
## propiedad de un nodo: hay que pintarlo.
##
## La idea: el menu no es un menu, es el puesto de control del firewall.
## No eliges un nivel, eliges a que brecha respondes. De ahi salen el
## registro que se escribe solo abajo a la izquierda, las etiquetas de
## amenaza de cada zona y el marco de instrumento.
##
## De donde viene cada cosa:
##
## ULTRAKILL pone el peso en la tipografia y rompe la simetria: titulo
## enorme pegado al margen izquierdo, nada centrado, blanco hueso sobre
## negro y el color reservado para el estado, no para decorar. Las
## bandas de zona estan cortadas en diagonal y la elegida sale hacia
## fuera de golpe, sin suavizar.
##
## Resident Evil aporta el tono de documento: reglas de un pixel,
## etiquetas en versalitas muy espaciadas, paneles planos y apagados, y
## una sola nota de color caliente. Por eso cada zona lleva ficha con
## modo y nivel de amenaza, como una pantalla de archivo.

const MARGEN := 54.0
const ALTO_BANDA := 118.0
const HUECO_BANDA := 22.0
const ANCHO_BANDA := 820.0
const ANCHO_FICHA := 170.0
const SESGO := 26.0           ## cuanto se tumban las bandas
const SALIDA := 34.0          ## cuanto sale la banda elegida

const HUESO := Color(0.91, 0.94, 0.97)
const APAGADO := Color(0.42, 0.47, 0.55)
const TENUE := Color(0.22, 0.26, 0.33)
const CIAN := Color(0.0, 0.94, 0.82)
const MAGENTA := Color(1.0, 0.18, 0.53)
const AMBAR := Color(1.0, 0.70, 0.13)
const NEGRO := Color(0.03, 0.04, 0.06)

var zonas: Array[Dictionary] = []
var seleccion := 0
var avance: Array[float] = [1.0, 0.0]
var parpadeo := 0.0
var registro: Array[String] = []
var escrito := ""
var fuerte: FontVariation
var media: FontVariation
var fina: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := ThemeDB.fallback_font
	# Sin ficheros de fuente en el proyecto, la unica forma de salir de
	# la tipografia por defecto es deformarla: engordarla y abrir el
	# espaciado. Eso ya cambia por completo el caracter del texto.
	fuerte = FontVariation.new()
	fuerte.base_font = base
	fuerte.variation_embolden = 0.75
	fuerte.spacing_glyph = 6
	media = FontVariation.new()
	media.base_font = base
	media.variation_embolden = 0.35
	media.spacing_glyph = 3
	fina = FontVariation.new()
	fina.base_font = base
	fina.spacing_glyph = 7


func _process(p: float) -> void:
	parpadeo += p
	var cambio := false
	for i in range(avance.size()):
		var meta := 1.0 if i == seleccion else 0.0
		var nuevo: float = lerpf(avance[i], meta, 1.0 - exp(-18.0 * p))
		if absf(nuevo - avance[i]) > 0.0005:
			cambio = true
		avance[i] = nuevo
	if cambio or fmod(parpadeo, 0.5) < p:
		queue_redraw()


func elegir(i: int) -> void:
	seleccion = clampi(i, 0, maxi(0, zonas.size() - 1))
	queue_redraw()


func poner_registro(lineas: Array[String], ultima: String) -> void:
	registro = lineas
	escrito = ultima
	queue_redraw()


func banda_en(punto: Vector2) -> int:
	## Que zona hay bajo el raton. El sesgo se ignora a proposito: usar
	## el rectangulo recto evita que el borde inclinado te deje fuera por
	## tres pixeles justo cuando vas a pulsar.
	for i in range(zonas.size()):
		if _caja_banda(i).has_point(punto):
			return i
	return -1


func _caja_banda(i: int) -> Rect2:
	var x := size.x - MARGEN - ANCHO_BANDA
	var y := size.y * 0.27 + i * (ALTO_BANDA + HUECO_BANDA)
	return Rect2(Vector2(x, y), Vector2(ANCHO_BANDA, ALTO_BANDA))


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	_marco()
	_titulo()
	for i in range(zonas.size()):
		_banda(i)
	_consola()
	_ayuda()


func _marco() -> void:
	var m := MARGEN
	var der := size.x - m
	var aba := size.y - m
	# Reglas de un pixel arriba y abajo: encuadran sin pesar.
	draw_line(Vector2(m, 86), Vector2(der, 86), TENUE, 1.0)
	draw_line(Vector2(m, aba - 32), Vector2(der, aba - 32), TENUE, 1.0)
	# Esquinas en angulo, como las marcas de corte de un plano.
	var brazo := 44.0
	for esquina in [
			[Vector2(m, m), Vector2(1, 0), Vector2(0, 1)],
			[Vector2(der, m), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(m, aba), Vector2(1, 0), Vector2(0, -1)],
			[Vector2(der, aba), Vector2(-1, 0), Vector2(0, -1)]]:
		var o: Vector2 = esquina[0]
		draw_line(o, o + esquina[1] * brazo, APAGADO, 2.0)
		draw_line(o, o + esquina[2] * brazo, APAGADO, 2.0)

	# Las esquinas se las come la vineta del shader, asi que las
	# etiquetas de servicio entran un poco hacia dentro.
	_texto(Vector2(m + 4, 62), "NODO LOCAL  //  PUCE MANABI", 14, APAGADO, fina)
	var etiqueta := "SESION %s   BUILD 0.7" % Time.get_time_string_from_system()
	_derecha(Vector2(m, 62), der - m - 30, etiqueta, 14, APAGADO, fina)


func _titulo() -> void:
	var x := MARGEN
	_texto(Vector2(x + 4, 112), "PUESTO DE CONTROL", 15, CIAN * Color(1, 1, 1, 0.75), fina)

	# El titulo se parte en canales: una copia cian a la izquierda, otra
	# magenta a la derecha y el blanco encima. Es una senal mal alineada,
	# que es justo de lo que va el juego.
	var y := size.y * 0.165
	_texto(Vector2(x - 5, y), "FIREWALL", 104, CIAN * Color(1, 1, 1, 0.55), fuerte)
	_texto(Vector2(x + 5, y), "FIREWALL", 104, MAGENTA * Color(1, 1, 1, 0.55), fuerte)
	_texto(Vector2(x, y), "FIREWALL", 104, HUESO, fuerte)

	# La segunda palabra va solo de contorno: pesa menos y deja respirar.
	var y2 := y + 96.0
	var arriba: float = fuerte.get_ascent(104)
	draw_string_outline(fuerte, Vector2(x, y2 + arriba), "FISICO",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 104, 3, HUESO * Color(1, 1, 1, 0.85))

	draw_rect(Rect2(x, y2 + 118, 430, 3), MAGENTA)
	_texto(Vector2(x + 2, y2 + 132), "PACKET SORTER 3D", 16, APAGADO, fina)


func _banda(i: int) -> void:
	var z := zonas[i]
	var caja := _caja_banda(i)
	var a: float = avance[i]
	var acento: Color = z["color"]
	# La elegida sale hacia la izquierda y se rellena. El resto son
	# contornos huecos: el color marca estado, no adorna.
	var x := caja.position.x - SALIDA * a
	var y := caja.position.y
	var w := caja.size.x + SALIDA * a
	var h := caja.size.y

	var cuerpo := PackedVector2Array([
		Vector2(x + SESGO, y), Vector2(x + w, y),
		Vector2(x + w - SESGO, y + h), Vector2(x, y + h)])

	draw_colored_polygon(cuerpo, NEGRO * Color(1, 1, 1, 0.82))
	if a > 0.01:
		draw_colored_polygon(cuerpo, acento * Color(1, 1, 1, a * 0.92))
	# Contorno: cuatro lineas, para que el borde inclinado quede limpio.
	var borde: Color = acento if a > 0.5 else acento * Color(1, 1, 1, 0.55)
	for n in range(4):
		draw_line(cuerpo[n], cuerpo[(n + 1) % 4], borde, 2.0)
	# Barra de carga en el canto de ataque de la elegida.
	if a > 0.02:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + SESGO, y), Vector2(x + SESGO + 7, y),
			Vector2(x + 7, y + h), Vector2(x, y + h)]), HUESO)

	var tinta: Color = NEGRO if a > 0.55 else HUESO
	var suave: Color = NEGRO * Color(1, 1, 1, 0.65) if a > 0.55 else APAGADO

	_texto(Vector2(x + 34, y + 28), z["num"], 54, tinta, fuerte)
	_texto(Vector2(x + 132, y + 26), z["nombre"], 27, tinta, fuerte)
	_texto(Vector2(x + 134, y + 70), z["texto"], 14, suave, media)

	# Ficha a la derecha, en versalitas pequenas: modo y amenaza.
	var fx := x + w - ANCHO_FICHA
	draw_line(Vector2(fx - 20, y + 20), Vector2(fx - 20, y + h - 20), suave, 1.0)
	_texto(Vector2(fx, y + 26), "MODO", 12, suave, fina)
	_texto(Vector2(fx, y + 44), z["modo"], 16, tinta, media)
	_texto(Vector2(fx, y + 72), "AMENAZA", 12, suave, fina)
	_texto(Vector2(fx, y + 90), z["amenaza"], 16, tinta if a > 0.55 else AMBAR, media)


func _consola() -> void:
	var x := MARGEN + 4
	var y := size.y - MARGEN - 150.0
	_texto(Vector2(x, y), "REGISTRO DEL NODO", 12, TENUE, fina)
	for n in range(registro.size()):
		_texto(Vector2(x, y + 24 + n * 19), registro[n], 14,
			APAGADO * Color(1, 1, 1, 0.5 + 0.5 * float(n + 1) / registro.size()), media)
	var cursor := "_" if fmod(parpadeo, 1.0) < 0.5 else " "
	_texto(Vector2(x, y + 24 + registro.size() * 19), escrito + cursor, 14, CIAN, media)


func _ayuda() -> void:
	var t := "W  S  ELEGIR        ENTER  EJECUTAR        ESC  SALIR"
	_derecha(Vector2(MARGEN, size.y - MARGEN - 26), size.x - MARGEN * 2 - 30,
		t, 15, HUESO * Color(1, 1, 1, 0.62), fina)


func _derecha(arriba_izq: Vector2, ancho: float, texto: String, tam: int,
		color: Color, fuente: Font) -> void:
	## Alinear a la derecha por ancho, no midiendo la cadena. Con
	## spacing_glyph la medida se queda corta y el texto se sale por el
	## borde: dejar que el motor lo alinee evita el problema entero.
	draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)), texto,
		HORIZONTAL_ALIGNMENT_RIGHT, ancho, tam, color)


func _texto(arriba_izq: Vector2, texto: String, tam: int, color: Color,
		fuente: Font) -> void:
	## draw_string coloca la linea base, no la esquina. Se corrige aqui
	## una vez para poder pensar toda la pantalla en esquinas.
	draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)), texto,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)
