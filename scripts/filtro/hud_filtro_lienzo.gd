extends Control

## HUD del modo Filtro, con el mismo lenguaje dibujado que el resto del
## juego (ver estilo.gd): marcas de corte, versalitas muy espaciadas,
## tajadas inclinadas y el color reservado al estado.
##
## La pieza que manda es la ficha de arriba: que es el paquete, de donde
## viene y a que puerto va, con palabras y no solo con siglas. Va arriba y
## no abajo porque abajo estan la consola y las manos del operador, y
## porque asi queda en la misma linea de mirada que la cinta.
##
## Reparto de la pantalla:
##
##   arriba izquierda   creditos
##   arriba centro      ficha del paquete y su tiempo
##   arriba derecha     nivel, velocidad y precision
##   bajo la ficha      la voz del tutorial, o el ultimo veredicto y su motivo
##   abajo izquierda    integridad del firewall
##   abajo derecha      la regla, en orden

const MARGEN := 42.0
const ANCHO_VIDA := 280.0
const ALTO_VIDA := 20.0
const ANCHO_FICHA := 900.0
const Y_BANDA := 130.0          ## debajo de la ficha: tutorial y avisos
## Hacia donde apunta la flecha de cada salida, en el orden de Destino.
const FLECHAS := [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]
const VIDA_POR_TROZO := 10
const TENUE_CLARO := Color(0.64, 0.70, 0.78)

var creditos := 0
var nivel := 1
var velocidad := 2.0
var precision := 1.0
var integridad := 100
var integridad_maxima := 100
var mostrada := 1.0
var rastro := 1.0
var latido := 0.0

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
	fuerte = Estilo.fuerte()
	media = Estilo.media()
	fina = Estilo.fina()


func _process(p: float) -> void:
	pulso += p
	edad_tarjeta += p
	if rastro > mostrada:
		rastro = maxf(mostrada, rastro - p * 0.55)
	if mostrada <= 0.28:
		latido += p * 6.0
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
	Estilo.velo(self, size.x, 0.0, 300.0, 0.52)
	Estilo.velo(self, size.x, size.y, size.y - 320.0, 0.58)
	_encuadre()
	_nivel()
	if not practica:
		# En el tutorial no se gana ni se pierde: serian ruido.
		_creditos()
		_integridad()
	_decision()
	_regla()
	_aviso()
	_tarjeta()
	if caido:
		_caido()


func _encuadre() -> void:
	var der := size.x - MARGEN
	var aba := size.y - MARGEN
	var brazo := 26.0
	for e in [[Vector2(MARGEN, MARGEN), 1, 1], [Vector2(der, MARGEN), -1, 1],
			[Vector2(MARGEN, aba), 1, -1], [Vector2(der, aba), -1, -1]]:
		var o: Vector2 = e[0]
		draw_line(o, o + Vector2(e[1] * brazo, 0), Estilo.APAGADO * Color(1, 1, 1, 0.5), 2.0)
		draw_line(o, o + Vector2(0, e[2] * brazo), Estilo.APAGADO * Color(1, 1, 1, 0.5), 2.0)


func _placa(caja: Rect2) -> void:
	## Fondo oscuro para los datos de las esquinas: la sala es clara y sin
	## el las letras pequenas se pierden contra la pared.
	Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.72), 12.0)


func _creditos() -> void:
	var x := MARGEN + 2
	_placa(Rect2(x - 16, MARGEN - 2, 160, 66))
	Estilo.texto(self, Vector2(x, MARGEN + 6), "CRÉDITOS", 15, TENUE_CLARO, fina)
	Estilo.texto(self, Vector2(x, MARGEN + 22), "%04d" % creditos, 26, Estilo.CIAN, fuerte)


func _nivel() -> void:
	var der := size.x - MARGEN - 2
	if practica:
		_placa(Rect2(der - 240, MARGEN - 2, 246, 92))
		Estilo.derecha(self, Vector2(der - 300, MARGEN + 6), 300, "TUTORIAL", 16,
			Estilo.HUESO, media)
		for i in range(pasos):
			var trozo := Rect2(der - 8 - (pasos - i) * 21.0, MARGEN + 34, 16, 8)
			Estilo.tajada(self, trozo, 1.0, Estilo.CIAN if i <= paso else Estilo.TENUE, 3.0)
		Estilo.derecha(self, Vector2(der - 300, MARGEN + 56), 300, "TAB  SALTAR", 15,
			TENUE_CLARO, media)
		return
	_placa(Rect2(der - 230, MARGEN - 2, 236, 134 if nivel == 1 else 106))
	if nivel == 1:
		Estilo.derecha(self, Vector2(der - 300, MARGEN + 104), 300, "T  VER TUTORIAL", 15,
			Estilo.HUESO, media)
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 6), 300, "NIVEL", 15,
		TENUE_CLARO, fina)
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 22), 300, "%02d" % nivel, 26,
		Estilo.HUESO, fuerte)
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 58), 300,
		"CINTA  %.1f M/S" % velocidad, 15, TENUE_CLARO, fina)
	var color := Estilo.CIAN
	if precision < 0.75:
		color = Estilo.ROJO
	elif precision < 0.92:
		color = Estilo.AMBAR
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 78), 300,
		"PRECISIÓN  %d%%" % roundi(precision * 100.0), 15, color, media)


func _integridad() -> void:
	var x := MARGEN + 2
	var y := size.y - MARGEN - 48.0
	_placa(Rect2(x - 16, y - 36, ANCHO_VIDA + 128, 70))
	Estilo.texto(self, Vector2(x, y - 30), "INTEGRIDAD DEL FIREWALL", 15,
		TENUE_CLARO, fina)
	var color := Estilo.CIAN
	if mostrada <= 0.28:
		color = Estilo.ROJO.lerp(Color(1, 1, 1), 0.18 + 0.18 * sin(latido))
	elif mostrada <= 0.55:
		color = Estilo.AMBAR
	var total: int = maxi(1, ceili(float(integridad_maxima) / float(VIDA_POR_TROZO)))
	var sep := 3.0
	var ancho: float = (ANCHO_VIDA - sep * (total - 1)) / float(total)
	for i in range(total):
		var caja := Rect2(Vector2(x + i * (ancho + sep), y), Vector2(ancho, ALTO_VIDA))
		Estilo.tajada(self, caja.grow(2.0), 1.0, Color(0, 0, 0, 0.9), 8.0)
		Estilo.tajada(self, caja, 1.0, Color(0.09, 0.10, 0.13, 0.85), 8.0)
		var lleno := clampf(mostrada * total - i, 0.0, 1.0)
		var lleno_rastro := clampf(rastro * total - i, 0.0, 1.0)
		if lleno_rastro > lleno:
			Estilo.tajada(self, caja, lleno_rastro, Color(0.85, 0.12, 0.22, 0.85), 8.0)
		if lleno > 0.0:
			Estilo.tajada(self, caja, lleno, color, 8.0)
	Estilo.texto(self, Vector2(x + ANCHO_VIDA + 18, y - 8), "%03d" % integridad, 34,
		color, fuerte)


func _decision() -> void:
	## Tres casillas, una por pregunta de la regla. Cada una responde en
	## palabras y deja el dato tecnico debajo, en pequeno: quien no sepa
	## que es el puerto 3389 lee ADMIN y ya puede decidir.
	var ancho := ANCHO_FICHA
	var alto := 108.0
	var x: float = (size.x - ancho) * 0.5
	var y := 14.0
	var caja := Rect2(Vector2(x, y), Vector2(ancho, alto))
	Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.88), 20.0)
	if actual.is_empty():
		_contorno(caja, Estilo.TENUE, 20.0, 1.0)
		Estilo.centrado(self, Vector2(x, y + 38), ancho, "LLEGA UN ARCHIVO..." if practica else "ESPERANDO PAQUETE",
			18, Estilo.APAGADO, media)
		return

	var acento := Estilo.HUESO if bloqueo <= 0.0 else Estilo.ROJO
	_contorno(caja, acento, 20.0, 2.0)
	var interno := bool(actual["interno"])
	var admin := bool(actual["admin"])
	var campos := [
		[44.0, 290.0, "¿QUÉ ES?", String(actual["tipo"]), "archivo .%s" % actual["carga"]],
		[354.0, 250.0, "¿DE DÓNDE VIENE?", "DE DENTRO" if interno else "DE FUERA",
			String(actual["origen"])],
		[630.0, 246.0, "¿QUÉ PIDE?", "SER ADMIN" if admin else "LO NORMAL",
			"puerto %d" % int(actual["puerto"])],
	]
	if not ficha_completa:
		# Lo que aun no se ha explicado no se ensena: solo distraeria.
		campos.resize(1)
	for campo in campos:
		var cx: float = x + float(campo[0])
		var tope: float = campo[1]
		Estilo.texto(self, Vector2(cx, y + 9), String(campo[2]), 15, TENUE_CLARO, media)
		draw_string(fuerte, Vector2(cx, y + 29 + fuerte.get_ascent(27)),
			String(campo[3]), HORIZONTAL_ALIGNMENT_LEFT, tope, 27, Estilo.HUESO)
		draw_string(media, Vector2(cx, y + 70 + media.get_ascent(16)),
			String(campo[4]), HORIZONTAL_ALIGNMENT_LEFT, tope, 16,
			Estilo.HUESO * Color(1, 1, 1, 0.72))
		if campos.find(campo) in resaltar:
			# Un marco que late en la casilla que decide esta leccion.
			var marco := Rect2(cx - 12, y + 5, tope, alto - 11)
			draw_rect(marco, Estilo.CIAN * Color(1, 1, 1, 0.10))
			draw_rect(marco, Estilo.CIAN * Color(1, 1, 1, 0.65 + 0.35 * sin(pulso * 5.0)),
				false, 2.5)
	for corte in [] if not ficha_completa else [338.0, 614.0]:
		draw_line(Vector2(x + corte, y + 14), Vector2(x + corte - 10, y + 84),
			Estilo.TENUE, 1.0)

	# El tiempo que queda, pegado a la ficha: se vacia hasta que se escapa.
	var pista := Rect2(x, y + alto, ancho, 6.0)
	Estilo.tajada(self, pista, 1.0, Estilo.NEGRO, 2.0)
	if bloqueo > 0.0:
		Estilo.tajada(self, pista, clampf(bloqueo / bloqueo_total, 0.0, 1.0), Estilo.ROJO, 2.0)
	elif not practica:
		var queda := 1.0 - float(actual["avance"])
		var tinte := Estilo.HUESO if queda > 0.45 else Estilo.AMBAR
		Estilo.tajada(self, pista, queda, Estilo.ROJO if queda < 0.2 else tinte, 2.0)


func _flecha(centro: Vector2, direccion: Vector2, tam: float, color: Color) -> void:
	## Dibujada, no escrita. Las flechas como caracter dependen de que la
	## fuente las traiga, y la del HUD no cubre las cuatro.
	var lado := Vector2(-direccion.y, direccion.x)
	draw_colored_polygon(PackedVector2Array([
		centro + direccion * tam,
		centro - direccion * tam * 0.6 + lado * tam * 0.82,
		centro - direccion * tam * 0.6 - lado * tam * 0.82,
	]), color)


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
	var ancho := 330.0
	var paso_fila := 38.0
	var alto := 44.0 + lineas.size() * paso_fila
	var x := size.x - MARGEN - ancho
	var y := size.y - MARGEN - alto + 14.0
	Estilo.tajada(self, Rect2(x - 14, y - 12, ancho + 14, alto + 8), 1.0,
		Estilo.NEGRO * Color(1, 1, 1, 0.86), 12.0)
	Estilo.texto(self, Vector2(x + 8, y - 4), "LA REGLA, EN ORDEN", 15, TENUE_CLARO, media)
	for i in range(lineas.size()):
		var destino := int(lineas[i][1])
		var color: Color = PaqueteFiltro.COLOR_DESTINO[destino]
		var fila := y + 26.0 + i * paso_fila
		if guia == destino:
			Estilo.tajada(self, Rect2(x - 6, fila - 3, ancho - 4, 34), 1.0,
				color * Color(1, 1, 1, 0.26 + 0.14 * sin(pulso * 7.0)), 6.0)
		draw_string(ThemeDB.fallback_font, Vector2(x + 8, fila + 21),
			"%d.  %s" % [i + 1, lineas[i][0]], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.HUESO)
		_flecha(Vector2(x + ancho - 30, fila + 14), FLECHAS[destino], 12.0, color)


func _aviso() -> void:
	if aviso == "" or not tarjeta.is_empty():
		return
	var y := Y_BANDA + 8.0
	# Con fondo siempre: detras esta el rotulo de la red interna.
	var placa := Vector2(680, 74) if detalle != "" else Vector2(460, 42)
	Estilo.tajada(self, Rect2(Vector2((size.x - placa.x) * 0.5, y - 4), placa), 1.0,
		Estilo.NEGRO * Color(1, 1, 1, 0.92), 14.0)
	if detalle != "":
		draw_string(ThemeDB.fallback_font, Vector2(0, y + 56), detalle,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Estilo.HUESO)
	Estilo.centrado(self, Vector2(0, y), size.x, aviso, 24, color_aviso, fuerte)


func _tarjeta() -> void:
	## La voz del tutorial: una banda pegada a la ficha, que es de lo que
	## habla. A la izquierda que pasa y por que; a la derecha, la tecla.
	## Aqui no tapa ni el paquete, ni las salidas, ni los botones.
	if tarjeta.is_empty():
		return
	var entra := smoothstep(0.0, 0.2, edad_tarjeta)
	var destino := int(tarjeta.get("destino", -1))
	var color: Color = PaqueteFiltro.COLOR_DESTINO[destino] if destino >= 0 else Estilo.CIAN
	var tecla := String(tarjeta.get("tecla", ""))
	var x := (size.x - ANCHO_FICHA) * 0.5
	var caja := Rect2(x, Y_BANDA + (1.0 - entra) * 12.0, ANCHO_FICHA, 80.0)
	var y := caja.position.y
	Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.95 * entra), 16.0)
	_contorno(caja, color * Color(1, 1, 1, entra), 16.0, 2.5)
	var tono := Color(1, 1, 1, entra)
	var titulo: Color = Estilo.ROJO.lightened(0.3) if tarjeta.get("fallo", false) else Estilo.HUESO
	var letra := ThemeDB.fallback_font
	var negrita := FontVariation.new()
	negrita.base_font = letra
	negrita.variation_embolden = 0.6
	draw_string(negrita, Vector2(x + 36, y + 33), String(tarjeta["texto"]),
		HORIZONTAL_ALIGNMENT_LEFT, 570, 28, titulo * tono)
	draw_string(letra, Vector2(x + 34, y + 63), String(tarjeta["detalle"]),
		HORIZONTAL_ALIGNMENT_LEFT, 570, 21, Estilo.HUESO * tono)
	if destino < 0 and tecla == "":
		return
	# La tecla se hunde a ritmo, como pidiendo que la pulsen.
	var hundida := 4.0 if fmod(pulso, 1.1) > 0.8 else 0.0
	var ancho_tecla := 56.0 if destino >= 0 else 150.0
	var cara := Rect2(x + 632, y + 11 + hundida, ancho_tecla, 50)
	draw_rect(Rect2(cara.position.x, y + 21, ancho_tecla, 46), color.darkened(0.55) * tono)
	draw_rect(cara, color * tono)
	if destino >= 0:
		_flecha(cara.get_center(), FLECHAS[destino], 17.0, Estilo.NEGRO * tono)
		draw_string(negrita, Vector2(cara.end.x + 16, y + 48),
			String(PaqueteFiltro.NOMBRE_DESTINO[destino]), HORIZONTAL_ALIGNMENT_LEFT,
			190, 24, color * tono)
	else:
		draw_string(negrita, Vector2(cara.position.x, cara.position.y + 35), tecla,
			HORIZONTAL_ALIGNMENT_CENTER, ancho_tecla, 24, Estilo.NEGRO * tono)


func _caido() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Estilo.NEGRO * Color(1, 1, 1, 0.72))
	var y := size.y * 0.42
	Estilo.centrado(self, Vector2(0, y), size.x, "FIREWALL PERFORADO", 68,
		Estilo.ROJO, fuerte)
	Estilo.centrado(self, Vector2(0, y + 96.0), size.x,
		"R  REINICIAR", 20, Estilo.HUESO * Color(1, 1, 1, 0.75), fina)


func _contorno(caja: Rect2, color: Color, sesgo: float, grosor: float) -> void:
	var x := caja.position.x
	var y := caja.position.y
	var w := caja.size.x
	var h := caja.size.y
	var p := PackedVector2Array([
		Vector2(x + sesgo, y), Vector2(x + sesgo + w, y),
		Vector2(x + w, y + h), Vector2(x, y + h)])
	for n in range(4):
		draw_line(p[n], p[(n + 1) % 4], color, grosor)
