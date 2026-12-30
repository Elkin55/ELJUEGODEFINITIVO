extends Control

## HUD de la zona 01.
##
## Lo que no ayuda a decidir no esta: solo quedan la ficha del archivo, su
## tiempo, la regla y lo que se esta jugando el operador (integridad,
## nivel y precision). Cada bloque tiene su panel solido porque la sala es
## clara, y nunca se mueve de sitio, para que la mirada sepa donde ir.
##
## El color queda reservado a las cuatro salidas y al estado. Ninguna
## salida se senala solo con color: siempre lleva su flecha o su nombre.
##
##   arriba centro      ficha del archivo y su tiempo
##   bajo la ficha      la voz del tutorial, o el ultimo veredicto
##   arriba izquierda   creditos
##   arriba derecha     nivel y precision
##   abajo izquierda    integridad del firewall
##   abajo derecha      la regla, en orden

const MARGEN := 28.0
const ANCHO_FICHA := 900.0
const Y_FICHA := 20.0
const ALTO_FICHA := 104.0
const Y_BANDA := 132.0          ## debajo de la ficha: tutorial y avisos
## Hacia donde apunta la flecha de cada salida, en el orden de Destino.
const FLECHAS := [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]

var creditos := 0
var nivel := 1
var precision := 1.0
var integridad := 100
var integridad_maxima := 100
var mostrada := 1.0
var rastro := 1.0

var actual: Dictionary = {}
var bloqueo := 0.0
var bloqueo_total := 0.25
var aviso := ""
var detalle := ""
var guia := -1
var practica := false
var pasos := 0
var paso := 0
var aprendidas: Array[int] = []   ## salidas que ya ensena la regla
var ficha_completa := true
var resaltar: Array = []        ## casillas de la ficha que hay que mirar
var tarjeta: Dictionary = {}
var edad_tarjeta := 0.0
var color_aviso := Color.WHITE
var caido := false
var pulso := 0.0

var fuerte: FontVariation
var media: FontVariation
var fina: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuerte = Estilo.titular()
	media = Estilo.etiqueta()
	fina = Estilo.cuerpo()


func _process(p: float) -> void:
	pulso += p
	edad_tarjeta += p
	if rastro > mostrada:
		rastro = maxf(mostrada, rastro - p * 0.55)
	if bloqueo > 0.0:
		bloqueo = maxf(0.0, bloqueo - p)
	queue_redraw()


func poner_integridad(valor: int, maxima: int) -> void:
	integridad_maxima = maxi(1, maxima)
	integridad = clampi(valor, 0, integridad_maxima)
	var f := float(integridad) / float(integridad_maxima)
	if f > mostrada:
		rastro = f
	mostrada = f


func bloquear(segundos: float) -> void:
	bloqueo_total = maxf(0.01, segundos)
	bloqueo = segundos


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	if caido:
		_caido()
		return
	Estilo.velo(self, size.x, 0.0, 220.0, 0.35)
	_nivel()
	if not practica:
		# En el tutorial no se gana ni se pierde: serian ruido.
		_creditos()
		_integridad()
	_ficha()
	_regla()
	_aviso()
	_tarjeta()


func _creditos() -> void:
	var numero := str(creditos)
	var ancho := Estilo.ancho(numero, 34, fuerte) + Estilo.ancho("créditos", 19, fina) + 48.0
	Estilo.panel(self, Rect2(MARGEN, Y_FICHA, ancho, 52))
	Estilo.texto(self, Vector2(MARGEN + 18, Y_FICHA + 5), numero, 34, Estilo.TEXTO, fuerte)
	Estilo.texto(self, Vector2(MARGEN + ancho - 18 - Estilo.ancho("créditos", 19, fina),
		Y_FICHA + 16), "créditos", 19, Estilo.TEXTO_2, fina)


func _nivel() -> void:
	var ancho := 236.0
	var x := size.x - MARGEN - ancho
	if practica:
		Estilo.panel(self, Rect2(x, Y_FICHA, ancho, 104))
		Estilo.texto(self, Vector2(x + 18, Y_FICHA + 8), "Tutorial", 28, Estilo.TEXTO, fuerte)
		var trozo := (ancho - 36.0 - 4.0 * (pasos - 1)) / maxf(1.0, pasos)
		for i in range(pasos):
			Estilo.panel(self, Rect2(x + 18 + i * (trozo + 4), Y_FICHA + 48, trozo, 7),
				Estilo.TEXTO if i <= paso else Estilo.LINEA, Color.TRANSPARENT, 0, 3)
		Estilo.ayuda(self, Vector2(x + 18, Y_FICHA + 65), [[["TAB"], "Saltar"]])
		return
	Estilo.panel(self, Rect2(x, Y_FICHA, ancho, 128 if nivel == 1 else 86))
	Estilo.texto(self, Vector2(x + 18, Y_FICHA + 6), "Nivel %d" % nivel, 34,
		Estilo.TEXTO, fuerte)
	var color := Estilo.TEXTO
	if precision < 0.75:
		color = Estilo.ROJO.lightened(0.3)
	elif precision < 0.92:
		color = Estilo.AMBAR
	Estilo.texto(self, Vector2(x + 18, Y_FICHA + 50), "Precisión", 19, Estilo.TEXTO_2, fina)
	Estilo.derecha(self, Vector2(x, Y_FICHA + 48), ancho - 18,
		"%d %%" % roundi(precision * 100.0), 21, color, media)
	if nivel == 1:
		Estilo.ayuda(self, Vector2(x + 18, Y_FICHA + 86), [[["T"], "Ver tutorial"]])


func _integridad() -> void:
	var caja := Rect2(MARGEN, size.y - MARGEN - 92, 380, 92)
	Estilo.panel(self, caja)
	var color := Estilo.TEXTO
	if mostrada <= 0.28:
		color = Estilo.ROJO.lerp(Color.WHITE, 0.2 + 0.2 * sin(pulso * 6.0))
	elif mostrada <= 0.55:
		color = Estilo.AMBAR
	Estilo.texto(self, caja.position + Vector2(20, 19), "Integridad del firewall", 20,
		Estilo.TEXTO_2, fina)
	Estilo.derecha(self, caja.position + Vector2(0, 6), caja.size.x - 20, str(integridad),
		38, color, fuerte)
	var barra := Rect2(caja.position + Vector2(20, 62), Vector2(caja.size.x - 40, 12))
	_barra(barra, rastro, Estilo.ROJO, true)
	_barra(barra, mostrada, color, false)


func _barra(caja: Rect2, parte: float, color: Color, con_fondo: bool) -> void:
	if con_fondo:
		draw_rect(caja, Estilo.LINEA)
	draw_rect(Rect2(caja.position, Vector2(caja.size.x * clampf(parte, 0.0, 1.0),
		caja.size.y)), color)


func _ficha() -> void:
	## Tres casillas, una por pregunta de la regla. Cada una responde en
	## palabras y deja el dato tecnico debajo, en pequeno: quien no sepa
	## que es el puerto 3389 lee SER ADMIN y ya puede decidir.
	var x := (size.x - ANCHO_FICHA) * 0.5
	var y := Y_FICHA
	var caja := Rect2(x, y, ANCHO_FICHA, ALTO_FICHA)
	if actual.is_empty():
		Estilo.panel(self, caja, Estilo.PANEL * Color(1, 1, 1, 0.8))
		draw_string(fina, Vector2(x, y + 60), "Llega un archivo…",
			HORIZONTAL_ALIGNMENT_CENTER, ANCHO_FICHA, 22, Estilo.TEXTO_2)
		return
	Estilo.panel(self, caja, Estilo.PANEL * Color(1, 1, 1, 0.96),
		Estilo.ROJO if bloqueo > 0.0 else Color.TRANSPARENT, 3)
	var campos := [
		["¿Qué es?", String(actual["tipo"]), "archivo .%s" % actual["carga"]],
		["¿De dónde viene?", "DE DENTRO" if actual["interno"] else "DE FUERA",
			String(actual["origen"])],
		["¿Qué pide?", "SER ADMIN" if actual["admin"] else "LO NORMAL",
			"puerto %d" % int(actual["puerto"])],
	]
	if not ficha_completa:
		# Lo que aun no se ha explicado no se ensena: solo distraeria.
		campos.resize(1)
	var ancho := ANCHO_FICHA / 3.0
	for i in range(campos.size()):
		var cx := x + i * ancho
		if i in resaltar:
			# Un marco que late en la casilla que decide esta leccion.
			Estilo.panel(self, Rect2(cx + 6, y + 6, ancho - 12, ALTO_FICHA - 18),
				Estilo.PANEL_ALTO, Estilo.TEXTO.darkened(snappedf(0.2 + 0.2 * sin(pulso * 5.0), 0.05)))
		elif i > 0 and not (i - 1) in resaltar:
			draw_line(Vector2(cx, y + 18), Vector2(cx, y + ALTO_FICHA - 24), Estilo.LINEA, 1.0)
		Estilo.texto(self, Vector2(cx + 24, y + 9), campos[i][0], 18, Estilo.TEXTO_2, fina)
		Estilo.texto(self, Vector2(cx + 24, y + 26), campos[i][1], 38, Estilo.TEXTO, fuerte)
		Estilo.texto(self, Vector2(cx + 24, y + 69), campos[i][2], 17, Estilo.TEXTO_2, fina)

	# El tiempo que queda, dentro del borde: se vacia hasta que se escapa.
	if practica:
		return
	var queda := 1.0 - float(actual["avance"])
	var tinte := Estilo.TEXTO if queda > 0.45 else Estilo.AMBAR
	_barra(Rect2(x + 8, y + ALTO_FICHA - 9, ANCHO_FICHA - 16, 5), queda,
		Estilo.ROJO if queda < 0.2 else tinte, true)


func _regla() -> void:
	# La regla como preguntas, en el mismo orden de prioridad en que la
	# aplica el codigo: la primera que sea SI decide. En el tutorial solo
	# salen las ya explicadas.
	var lineas := [
		["¿Es un programa?", PaqueteFiltro.Destino.INCINERADOR],
		["¿De fuera y pide ADMIN?", PaqueteFiltro.Destino.CUARENTENA],
		["¿Llave o certificado?", PaqueteFiltro.Destino.CIFRADO],
		["Todo lo demás", PaqueteFiltro.Destino.RED],
	]
	if practica:
		lineas = lineas.filter(func(l: Array) -> bool: return l[1] in aprendidas)
	if lineas.is_empty():
		return
	var ancho := 340.0
	var fila := 40.0
	var alto := 58.0 + lineas.size() * fila
	var x := size.x - MARGEN - ancho
	var y := size.y - MARGEN - alto
	Estilo.panel(self, Rect2(x, y, ancho, alto))
	Estilo.texto(self, Vector2(x + 20, y + 10), "La regla, en orden", 24, Estilo.TEXTO, fuerte)
	for i in range(lineas.size()):
		var destino := int(lineas[i][1])
		var color: Color = PaqueteFiltro.COLOR_DESTINO[destino]
		var fy := y + 48.0 + i * fila
		if guia == destino:
			Estilo.panel(self, Rect2(x + 8, fy, ancho - 16, fila - 2), Estilo.PANEL_ALTO, color)
		Estilo.texto(self, Vector2(x + 20, fy + 6), "%d" % (i + 1), 21, Estilo.TEXTO_2, media)
		Estilo.texto(self, Vector2(x + 44, fy + 6), lineas[i][0], 21, Estilo.TEXTO, fina)
		Estilo.flecha(self, Vector2(x + ancho - 34, fy + 19), FLECHAS[destino], 12.0, color)


func _aviso() -> void:
	if aviso == "" or not tarjeta.is_empty():
		return
	# Con fondo siempre: detras esta el rotulo de la red interna.
	var ancho := maxf(Estilo.ancho(aviso, 32, fuerte), Estilo.ancho(detalle, 21, fina)) + 64.0
	var caja := Rect2((size.x - ancho) * 0.5, Y_BANDA, ancho, 78 if detalle != "" else 48)
	Estilo.panel(self, caja, Estilo.PANEL * Color(1, 1, 1, 0.96), color_aviso)
	Estilo.centrado(self, caja.position + Vector2(0, 5), ancho, aviso, 32,
		color_aviso.lightened(0.25), fuerte)
	if detalle != "":
		Estilo.centrado(self, caja.position + Vector2(0, 42), ancho, detalle, 21,
			Estilo.TEXTO, fina)


func _tarjeta() -> void:
	## La voz del tutorial: una banda pegada a la ficha, que es de lo que
	## habla. A la izquierda que pasa y por que; a la derecha, la tecla.
	## Aqui no tapa ni el paquete, ni las salidas, ni los botones.
	if tarjeta.is_empty():
		return
	var entra := smoothstep(0.0, 0.15, edad_tarjeta)
	var destino := int(tarjeta.get("destino", -1))
	var color: Color = PaqueteFiltro.COLOR_DESTINO[destino] if destino >= 0 else Estilo.TEXTO
	var tecla := String(tarjeta.get("tecla", ""))
	var x := (size.x - ANCHO_FICHA) * 0.5
	var caja := Rect2(x, Y_BANDA + (1.0 - entra) * 10.0, ANCHO_FICHA, 80.0)
	var y := caja.position.y
	Estilo.panel(self, caja, Estilo.PANEL * Color(1, 1, 1, 0.96), color, 3)
	var titulo: Color = Estilo.ROJO.lightened(0.35) if tarjeta.get("fallo", false) else Estilo.TEXTO
	Estilo.texto(self, Vector2(x + 24, y + 5), String(tarjeta["texto"]), 34, titulo, fuerte)
	Estilo.texto(self, Vector2(x + 24, y + 44), String(tarjeta["detalle"]), 21, Estilo.TEXTO, fina)
	if destino < 0 and tecla == "":
		return
	# La tecla se hunde a ritmo, como pidiendo que la pulsen.
	var hundida := 4.0 if fmod(pulso, 1.1) > 0.8 else 0.0
	var nombre := String(PaqueteFiltro.NOMBRE_DESTINO[destino]) if destino >= 0 else ""
	var ancho := 54.0 if destino >= 0 else 130.0
	var ocupa := ancho + (Estilo.ancho(nombre, 32, fuerte) + 16.0 if nombre != "" else 0.0)
	var cara := Rect2(caja.end.x - 24 - ocupa, y + 11 + hundida, ancho, 52)
	Estilo.panel(self, Rect2(cara.position.x, y + 19, ancho, 50), color.darkened(0.55))
	Estilo.panel(self, cara, color)
	if destino >= 0:
		Estilo.flecha(self, cara.get_center(), FLECHAS[destino], 17.0, Estilo.NEGRO)
		Estilo.texto(self, Vector2(cara.end.x + 16, y + 20), nombre, 32,
			color.lightened(0.2), fuerte)
	else:
		Estilo.centrado(self, cara.position + Vector2(0, 9), ancho, tecla, 28, Estilo.NEGRO, fuerte)


func _caido() -> void:
	## Mientras revienta la sala solo queda lo que explica por que: la
	## integridad a cero y, si fue por un error, cual era la salida buena.
	var caja := Rect2((size.x - 520.0) * 0.5, Y_FICHA, 520.0, ALTO_FICHA)
	Estilo.panel(self, caja, Estilo.PANEL * Color(1, 1, 1, 0.96), Estilo.ROJO, 3)
	Estilo.centrado(self, caja.position + Vector2(0, 14), caja.size.x, "FIREWALL CAÍDO", 62,
		Estilo.ROJO.lightened(0.25), fuerte)
	_integridad()
	_aviso()
	Estilo.ayuda(self, Vector2(size.x - MARGEN - 130, size.y - MARGEN - 30),
		[[["ENTER"], "Saltar"]])
