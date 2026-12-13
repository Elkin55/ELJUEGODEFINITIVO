class_name Estilo

## Paleta y tipografia del juego, en un solo sitio.
##
## La interfaz esta dibujada a mano (menu, HUD, pantallas de fin), asi
## que un Theme de Godot no sirve: los Theme configuran nodos, y aqui
## casi no hay nodos. Esto es el equivalente para codigo.
##
## Regla de color: el blanco hueso es para leer, el gris apagado para lo
## secundario, y el cian y el magenta SOLO marcan estado. En cuanto el
## color decora, deja de informar y la pantalla se vuelve ruido.

const HUESO := Color(0.91, 0.94, 0.97)
const APAGADO := Color(0.42, 0.47, 0.55)
const TENUE := Color(0.22, 0.26, 0.33)
const NEGRO := Color(0.03, 0.04, 0.06)

const CIAN := Color(0.0, 0.94, 0.82)
const MAGENTA := Color(1.0, 0.18, 0.53)
const AMBAR := Color(1.0, 0.70, 0.13)
const ROJO := Color(1.0, 0.22, 0.34)

## Cuanto se tumban las piezas. Un solo angulo en todo el juego: si cada
## trozo lleva el suyo, deja de parecer un sistema.
const SESGO := 26.0


static func fuerte() -> FontVariation:
	return _variacion(0.75, 6)


static func media() -> FontVariation:
	return _variacion(0.35, 3)


static func fina() -> FontVariation:
	return _variacion(0.0, 7)


static func _variacion(engorde: float, espaciado: int) -> FontVariation:
	## El proyecto no tiene ficheros de fuente, asi que la unica forma de
	## salir de la de serie es deformarla: engordar el trazo y abrir el
	## espaciado. Con eso ya cambia el caracter del texto.
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = engorde
	f.spacing_glyph = espaciado
	return f


static func texto(lienzo: CanvasItem, arriba_izq: Vector2, cadena: String,
		tam: int, color: Color, fuente: Font) -> void:
	## draw_string coloca la linea base, no la esquina. Se corrige aqui
	## para poder pensar toda la pantalla en esquinas.
	lienzo.draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)),
		cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


static func derecha(lienzo: CanvasItem, arriba_izq: Vector2, ancho: float,
		cadena: String, tam: int, color: Color, fuente: Font) -> void:
	## Alinear por ancho y no midiendo: con spacing_glyph la medida se
	## queda corta y el texto se sale por el borde.
	lienzo.draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)),
		cadena, HORIZONTAL_ALIGNMENT_RIGHT, ancho, tam, color)


static func velo(lienzo: CanvasItem, ancho: float, borde: float, fin: float,
		alfa: float) -> void:
	## Oscurece en degradado desde un borde de la pantalla hacia dentro.
	## Hace falta porque los dos escenarios tienen zonas muy claras
	## (suelo blanco en la sala, paredes grises en la arena) y encima de
	## eso las versalitas grises del HUD no se leen. Oscurecer solo las
	## franjas donde hay datos arregla la lectura sin tapar el juego ni
	## meter una caja detras de cada bloque.
	##
	## Por tiras y no con draw_polygon de cuatro colores: ese no
	## interpola el alfa y deja un escalon. Y la curva es un smoothstep
	## porque una rampa recta se corta de golpe al llegar a cero y se ve
	## la raya donde termina.
	const TIRAS := 40
	var alto := (fin - borde) / float(TIRAS)
	for i in range(TIRAS):
		var t := (float(i) + 0.5) / float(TIRAS)
		var y0: float = borde + i * alto
		lienzo.draw_rect(Rect2(0.0, minf(y0, y0 + alto), ancho, absf(alto) + 1.0),
			Color(NEGRO.r, NEGRO.g, NEGRO.b, alfa * (1.0 - smoothstep(0.0, 1.0, t))))


static func centrado(lienzo: CanvasItem, arriba_izq: Vector2, ancho: float,
		cadena: String, tam: int, color: Color, fuente: Font) -> void:
	## Centrar por ancho, por el mismo motivo que derecha(): medir la
	## cadena a mano se queda corto con spacing_glyph y el texto acaba
	## descuadrado justo en los titulos grandes.
	lienzo.draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)),
		cadena, HORIZONTAL_ALIGNMENT_CENTER, ancho, tam, color)


static func tajada(lienzo: CanvasItem, caja: Rect2, parte: float,
		color: Color, sesgo := SESGO) -> void:
	## El paralelogramo tumbado que se repite en todo el juego: vida,
	## cargas de dash y bandas del menu son la misma forma a distinta
	## escala.
	var x := caja.position.x
	var y := caja.position.y
	var w := caja.size.x * parte
	var h := caja.size.y
	lienzo.draw_colored_polygon(PackedVector2Array([
		Vector2(x + sesgo, y), Vector2(x + sesgo + w, y),
		Vector2(x + w, y + h), Vector2(x, y + h)]), color)
