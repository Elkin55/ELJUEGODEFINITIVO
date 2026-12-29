extends Node
class_name TutorialFiltro

## El tutorial de la zona 01 (filtro perimetral).
##
## Ensena la regla con paquetes de verdad y no con una pantalla de texto:
## el paquete llega, se para en la mesa y ESPERA. Mientras, una tarjeta
## explica que es, que hay que mirar en la ficha y POR QUE va a esa
## salida. La leccion se cierra pulsando la flecha, que es lo mismo que se
## hara despues jugando.
##
## Tres partes:
##   1. presentacion: que hace un firewall y donde se lee la ficha;
##   2. cuatro lecciones, una por salida y en el orden de la regla;
##   3. prueba sin ayudas, con los dos casos que mas confunden. Al fallar
##      se explica el motivo y se repite: aqui no se pierde nada.
##
## Se guarda en user:// que ya se completo, para no repetirlo cada vez que
## se abre el juego. En el nivel 1 se puede volver a pedir con la T.

signal tarjeta_cambiada(datos: Dictionary)
## Casillas de la ficha que hay que mirar: 0 que es, 1 origen, 2 puerto.
signal campos_cambiados(campos: Array)
signal fallado(paquete: PaqueteFiltro)

enum Fase { PRESENTACION, LECCION, AVISO_PRUEBA, PRUEBA, FINAL, FUERA }

const ARCHIVO := "user://filtro.cfg"

const PRESENTACION := {
	"paso": "TUTORIAL", "titulo": "Tú eres el firewall",
	"texto": [
		"Por la cinta llegan archivos que quieren entrar a la red.",
		"Lee la ficha de arriba: qué es, de dónde viene y a qué puerto va.",
		"Después mándalo a su salida con las flechas del teclado.",
	],
	"pie": "ENTER  EMPEZAR",
}

## El caso es el del enum PaqueteFiltro.Caso que genera el paquete.
const LECCIONES := [
	{
		"caso": 6, "campos": [0], "titulo": "Los programas se queman",
		"texto": [
			"Un programa puede dar órdenes al equipo. Así entran los virus.",
			"Aunque venga de dentro, no te fíes: siempre al INCINERADOR.",
			"Son programas: .exe  .bat  .scr  .dll",
		],
	},
	{
		"caso": 5, "campos": [1, 2], "titulo": "Alguien de fuera quiere mandar",
		"texto": [
			"Los puertos de ADMIN sirven para controlar un equipo a distancia.",
			"Si alguien DE FUERA llama a uno, puede ser un intruso.",
			"Las dos cosas juntas, DE FUERA + ADMIN: a CUARENTENA.",
		],
	},
	{
		"caso": 3, "campos": [0], "titulo": "Las llaves se protegen",
		"texto": [
			"Una llave o un certificado abre puertas y demuestra quién eres.",
			"Si alguien los copia, puede hacerse pasar por ti.",
			"No son peligrosos, son valiosos: a CIFRADO.",
		],
	},
	{
		"caso": 0, "campos": [0, 1, 2], "titulo": "Lo demás puede pasar",
		"texto": [
			"No es un programa, no es una llave y nadie de fuera pide ADMIN.",
			"Es trabajo normal: documentos, imágenes, páginas web y datos.",
			"Si no salta ninguna alerta: a la RED INTERNA.",
		],
	},
]

const AVISO_PRUEBA := {
	"paso": "PRUEBA FINAL", "titulo": "Ahora tú, sin ayudas",
	"texto": [
		"Cuatro archivos más. Hazte siempre las preguntas en este orden:",
		"¿Es un programa?  ¿De fuera y a ADMIN?  ¿Es una llave?",
		"Si todo es NO, a la red. Si fallas, te explico por qué.",
	],
	"pie": "ENTER  EMPEZAR LA PRUEBA",
}

## Admin desde dentro (pasa) y ejecutable que ademas pide admin (se
## quema) son los dos que mas se fallan: mejor fallarlos aqui.
const CASOS_PRUEBA := [4, 2, 5, 7]

const FINAL := {
	"paso": "TUTORIAL COMPLETO", "titulo": "Listo para tu turno",
	"texto": [
		"Desde ahora la cinta no espera y cada error daña el firewall.",
		"La regla está siempre abajo a la derecha, por si dudas.",
		"Si un archivo se escapa duele menos que mandarlo mal.",
	],
	"pie": "ENTER  EMPEZAR EL TURNO",
}

## Lo pone la tecla T: el proximo arranque lleva tutorial aunque ya conste
## como hecho.
static var repetir := false

@export var gestor: GestorFiltro

var fase := Fase.FUERA
var paso := 0
var _abierta := false   ## la tarjeta de la leccion ya esta en pantalla


static func pendiente() -> bool:
	if repetir:
		return true
	var datos := ConfigFile.new()
	if datos.load(ARCHIVO) != OK:
		return true
	return not bool(datos.get_value("tutorial", "hecho", false))


func activo() -> bool:
	return fase != Fase.FUERA


func empezar() -> void:
	repetir = false
	fase = Fase.PRESENTACION
	paso = 0
	tarjeta_cambiada.emit(PRESENTACION)
	campos_cambiados.emit([0, 1, 2])


func total() -> int:
	return LECCIONES.size() if fase == Fase.LECCION else CASOS_PRUEBA.size()


func _process(_delta: float) -> void:
	if fase != Fase.LECCION and fase != Fase.PRUEBA:
		return
	if not gestor.hay_paquetes():
		gestor.traer(LECCIONES[paso]["caso"] if fase == Fase.LECCION else CASOS_PRUEBA[paso])
		return
	var p := gestor.en_puesto()
	if fase == Fase.LECCION and not _abierta and p != null and p.en_mesa():
		_abrir_leccion(p)


func _abrir_leccion(p: PaqueteFiltro) -> void:
	_abierta = true
	var datos: Dictionary = LECCIONES[paso].duplicate()
	var destino := p.destino_correcto()
	datos["paso"] = "LECCIÓN %d DE %d" % [paso + 1, LECCIONES.size()]
	datos["destino"] = destino
	datos["pie"] = "PULSA LA FLECHA"
	tarjeta_cambiada.emit(datos)
	campos_cambiados.emit(datos["campos"])
	gestor.guiar(destino)


func admite(p: PaqueteFiltro) -> bool:
	## Una flecha solo cuenta con el paquete parado en la mesa. Si no, se
	## podria acertar la leccion antes de haberla leido.
	return p.en_mesa() and (fase == Fase.PRUEBA or _abierta)


func juzgado(p: PaqueteFiltro, correcto: bool) -> void:
	if not correcto:
		fallado.emit(p)
		# En la prueba, la ayuda aparece despues del primer fallo.
		gestor.guiar(p.destino_correcto())
		return
	_abierta = false
	gestor.guiar(-1)
	tarjeta_cambiada.emit({})
	campos_cambiados.emit([])
	paso += 1
	if paso < total():
		return
	paso = 0
	if fase == Fase.LECCION:
		fase = Fase.AVISO_PRUEBA
		tarjeta_cambiada.emit(AVISO_PRUEBA)
	else:
		fase = Fase.FINAL
		tarjeta_cambiada.emit(FINAL)


func continuar() -> void:
	match fase:
		Fase.PRESENTACION:
			fase = Fase.LECCION
			tarjeta_cambiada.emit({})
			campos_cambiados.emit([])
		Fase.AVISO_PRUEBA:
			fase = Fase.PRUEBA
			tarjeta_cambiada.emit({})
		Fase.FINAL:
			terminar()


func terminar() -> void:
	## Al completarlo o al saltarlo: en los dos casos no vuelve a salir solo.
	if not activo():
		return
	fase = Fase.FUERA
	var datos := ConfigFile.new()
	datos.load(ARCHIVO)
	datos.set_value("tutorial", "hecho", true)
	datos.save(ARCHIVO)
	tarjeta_cambiada.emit({})
	campos_cambiados.emit([])
	gestor.guiar(-1)
	gestor.empezar_turno()


func _unhandled_input(evento: InputEvent) -> void:
	# Por evento y no por Input.is_action_just_pressed: el ENTER que cierra
	# el menu de pausa pasaria tambien la tarjeta.
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if activo():
				continuar()
		KEY_TAB:
			terminar()
		KEY_T:
			if not activo() and gestor.nivel == 1 and not gestor.finalizado:
				repetir = true
				get_tree().reload_current_scene()
