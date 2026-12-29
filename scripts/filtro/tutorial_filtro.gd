extends Node
class_name TutorialFiltro

## El tutorial de la zona 01 (filtro perimetral).
##
## Ensena la regla jugando, con cuatro criterios:
##
##   1. Hacer antes que leer: cada leccion es un paquete de verdad que
##      llega, se para en la mesa y ESPERA a que se pulse la flecha.
##   2. Una idea cada vez: primero solo importa QUE ES el archivo. El
##      origen y lo que pide no aparecen hasta la leccion que los usa, y
##      la regla de la esquina va creciendo con lo aprendido.
##   3. Pocas palabras: una frase que dice que es y otra que dice por que.
##   4. La ayuda llega si hace falta: en la practica se decide sin guia.
##      Si se duda un rato se resalta la casilla que decide, y al fallar o
##      seguir dudando se explica ESE paquete. Aqui no se pierde nada.
##
## Se guarda en user:// que ya se completo, para no repetirlo cada vez que
## se abre el juego. Se vuelve a pedir con la T, en el nivel 1 o en la
## pantalla de resultado.

signal tarjeta_cambiada(datos: Dictionary)
## Casillas de la ficha que hay que mirar: 0 que es, 1 origen, 2 que pide.
signal campos_cambiados(campos: Array)

enum Fase { BIENVENIDA, PASOS, FINAL, FUERA }

const ARCHIVO := "user://filtro.cfg"
## Subirla cuando el tutorial cambie tanto que valga la pena verlo otra vez.
const VERSION := 2

const BIENVENIDA := {
	"texto": "Tú eres el firewall",
	"detalle": "Decide a dónde va cada archivo que llega.",
	"tecla": "ENTER",
}
const FINAL := {
	"texto": "¡Listo para tu turno!",
	"detalle": "Ahora la cinta no espera y cada error daña el firewall.",
	"tecla": "ENTER",
}
const PREGUNTA := {
	"texto": "¿A dónde va?",
	"detalle": "Decide tú. La regla está abajo a la derecha.",
}

## Un paquete por paso. `caso` es el de PaqueteFiltro.Caso. Los que llevan
## `leccion` se explican; el resto se deciden sin guia. La primera practica
## llega tras dos lecciones y la ultima mezcla las cuatro salidas con los
## casos que mas confunden: de fuera pero normal, y admin desde dentro.
const PASOS := [
	{"caso": 6, "leccion": true},
	{"caso": 3, "leccion": true},
	{"caso": 4},
	{"caso": 6},
	{"caso": 0, "leccion": true},
	{"caso": 5, "leccion": true},
	{"caso": 1},
	{"caso": 5},
	{"caso": 2},
	{"caso": 7},
]
## Primer paso en el que la ficha ensena de donde viene y que pide.
const PASO_FICHA_COMPLETA := 5

## Segundos de duda en la practica antes de cada ayuda.
const PISTA_CASILLA := 8.0
const PISTA_COMPLETA := 18.0

const ARTICULOS := {
	"PROGRAMA": "Es un PROGRAMA", "LLAVE": "Es una LLAVE",
	"CERTIFICADO": "Es un CERTIFICADO", "DOCUMENTO": "Es un DOCUMENTO",
	"IMAGEN": "Es una IMAGEN", "PÁGINA WEB": "Es una PÁGINA WEB", "DATOS": "Son DATOS",
}

## Lo pone la tecla T: el proximo arranque lleva tutorial aunque ya conste
## como hecho.
static var repetir := false

@export var gestor: GestorFiltro

var fase := Fase.FUERA
var paso := 0
var aprendidas: Array[int] = []   ## salidas ya explicadas, para la regla
var _abierta := false             ## el paquete ya esta en la mesa, a la espera
var _duda := 0.0
var _ayudas := 0


static func pendiente() -> bool:
	if repetir:
		return true
	var datos := ConfigFile.new()
	if datos.load(ARCHIVO) != OK:
		return true
	return int(datos.get_value("tutorial", "version", 0)) < VERSION


func activo() -> bool:
	return fase != Fase.FUERA


func ficha_completa() -> bool:
	return not activo() or paso >= PASO_FICHA_COMPLETA


func es_leccion() -> bool:
	return fase == Fase.PASOS and PASOS[paso].has("leccion")


func empezar() -> void:
	repetir = false
	fase = Fase.BIENVENIDA
	paso = 0
	aprendidas.clear()
	tarjeta_cambiada.emit(BIENVENIDA)


func _process(delta: float) -> void:
	if fase != Fase.PASOS:
		return
	if not gestor.hay_paquetes():
		gestor.traer(PASOS[paso]["caso"])
		return
	var p := gestor.en_puesto()
	if p == null or not p.en_mesa():
		return
	if not _abierta:
		_presentar(p)
	elif not es_leccion():
		_acompanar(p, delta)


func _presentar(p: PaqueteFiltro) -> void:
	_abierta = true
	_duda = 0.0
	_ayudas = 0
	if es_leccion():
		aprendidas.append(p.destino_correcto())
		_explicar(p, false)
	else:
		tarjeta_cambiada.emit(PREGUNTA)


func _acompanar(p: PaqueteFiltro, delta: float) -> void:
	## Ayuda por grados: primero donde mirar y solo despues la respuesta.
	_duda += delta
	if _ayudas == 0 and _duda >= PISTA_CASILLA:
		_ayudas = 1
		campos_cambiados.emit(_campos(p))
	elif _ayudas == 1 and _duda >= PISTA_COMPLETA:
		_explicar(p, false)


func _explicar(p: PaqueteFiltro, fallo: bool) -> void:
	_ayudas = 2
	var frases := _frases(p)
	tarjeta_cambiada.emit({
		"texto": ("No. " if fallo else "") + frases[0], "detalle": frases[1],
		"destino": p.destino_correcto(), "fallo": fallo,
	})
	campos_cambiados.emit(_campos(p))
	gestor.guiar(p.destino_correcto())


func _frases(p: PaqueteFiltro) -> Array[String]:
	## Que es y por que va ahi, hablando del paquete que hay delante.
	var que: String = ARTICULOS[p.nombre_tipo()]
	match p.destino_correcto():
		PaqueteFiltro.Destino.INCINERADOR:
			return [que, "Puede llevar un virus. Quémalo, venga de donde venga."]
		PaqueteFiltro.Destino.CUARENTENA:
			return ["Viene DE FUERA y pide ser ADMIN", "Puede ser un intruso. Enciérralo."]
		PaqueteFiltro.Destino.CIFRADO:
			return [que, "Quien lo copie puede entrar. Protégelo."
				if p.nombre_tipo() == "CERTIFICADO" else "Quien la copie puede entrar. Protégela."]
	if ficha_completa() and p.es_admin():
		return ["Pide ser ADMIN, pero es DE DENTRO", "Es alguien de la casa. Déjalo pasar."]
	if ficha_completa() and not p.es_interno():
		return ["Viene DE FUERA, pero pide lo NORMAL", "No es peligroso. Déjalo pasar."]
	return [que, "Ni programa ni llave: puede pasar."]


func _campos(p: PaqueteFiltro) -> Array:
	match p.destino_correcto():
		PaqueteFiltro.Destino.INCINERADOR, PaqueteFiltro.Destino.CIFRADO:
			return [0]
		PaqueteFiltro.Destino.CUARENTENA:
			return [1, 2]
	return [1, 2] if ficha_completa() else [0]


func admite(p: PaqueteFiltro) -> bool:
	## Una flecha solo cuenta con el paquete parado en la mesa. Si no, se
	## podria acertar la leccion antes de haberla leido.
	return p.en_mesa() and _abierta


func juzgado(p: PaqueteFiltro, correcto: bool) -> void:
	if not correcto:
		_explicar(p, true)
		return
	_recoger()
	paso += 1
	if paso >= PASOS.size():
		paso = PASOS.size() - 1
		fase = Fase.FINAL
		tarjeta_cambiada.emit(FINAL)


func _recoger() -> void:
	_abierta = false
	gestor.guiar(-1)
	tarjeta_cambiada.emit({})
	campos_cambiados.emit([])


func continuar() -> void:
	match fase:
		Fase.BIENVENIDA:
			fase = Fase.PASOS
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
	datos.set_value("tutorial", "version", VERSION)
	datos.save(ARCHIVO)
	_recoger()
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
