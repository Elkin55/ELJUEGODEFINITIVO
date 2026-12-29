extends CharacterBody3D
class_name PaqueteFiltro

## Un paquete de red que baja por la cinta hacia la cabina de control y al
## que el operador tiene que mandar a una de las cuatro salidas.
##
## Lo que se VE es el tipo de archivo: cada uno lleva encima su icono
## (engranaje, hoja, llave...) y su nombre en palabras, porque nadie tiene
## por que saber que un .scr es un programa. Lo que NO se ve es la
## respuesta: los iconos son todos blancos y ninguno lleva el color de su
## salida. Reconocer el archivo es gratis; decidir adonde va sigue
## exigiendo mirar tambien de donde viene y a que puerto.
##
## No hereda de PaqueteDatos: aquel lleva recoger, cargar, soltar y caida
## por gravedad, y aqui nada de eso ocurre. Compartir la clase obligaria a
## arrastrar esa maquinaria sin usarla.

signal escapo(paquete: PaqueteFiltro)

## Las cuatro salidas, en el mismo orden que las flechas del teclado.
enum Destino {
	CUARENTENA,    ## flecha izquierda, rampa ambar
	RED,           ## flecha arriba, tubo cian hacia la red interna
	CIFRADO,       ## flecha derecha, rampa magenta
	INCINERADOR,   ## flecha abajo, trampilla roja
}

## Lo que decide a donde va un paquete. Esta en constantes y no escrito
## dentro de la logica para poder ajustar la dificultad sin tocar codigo.
const PUERTOS_ADMIN := [22, 3389, 445]
const PUERTOS_NORMALES := [80, 443, 8080, 53]
const CARGAS_PELIGROSAS := ["exe", "scr", "dll", "bat"]
const CARGAS_CIFRADAS := ["cert", "key", "pem"]
const CARGAS_NORMALES := ["json", "html", "css", "png", "sql", "txt"]

## Que es cada extension, en palabras. El segundo dato es el nodo de
## IconosFiltro.glb que la representa.
const TIPOS := {
	"exe": ["PROGRAMA", "Icono_Programa"],
	"scr": ["PROGRAMA", "Icono_Programa"],
	"dll": ["PROGRAMA", "Icono_Programa"],
	"bat": ["PROGRAMA", "Icono_Programa"],
	"key": ["LLAVE", "Icono_Llave"],
	"pem": ["LLAVE", "Icono_Llave"],
	"cert": ["CERTIFICADO", "Icono_Certificado"],
	"txt": ["DOCUMENTO", "Icono_Documento"],
	"png": ["IMAGEN", "Icono_Imagen"],
	"html": ["PÁGINA WEB", "Icono_Web"],
	"css": ["PÁGINA WEB", "Icono_Web"],
	"sql": ["DATOS", "Icono_Datos"],
	"json": ["DATOS", "Icono_Datos"],
}

## La razon de cada salida, para ensenar la regla al fallar.
const MOTIVOS := [
	"Viene de fuera y pide ser ADMIN: puede ser un intruso.",
	"No salta ninguna alerta: puede pasar.",
	"Las llaves y los certificados se protegen.",
	"Un programa se quema, venga de donde venga.",
]

const ICONOS := preload("res://modelos/IconosFiltro.glb")

## Punto desde el que salen los cuatro caminos (la mesa de desvio).
const DESVIO := Vector3(0.0, 1.23, -2.62)

## Mallas de los iconos por nombre. Se leen del .glb una sola vez.
static var _mallas_icono := {}

## Los casos se generan en proporcion controlada. Al azar saldrian casi
## siempre paquetes obvios y el jugador aprenderia un atajo ("lo de fuera
## se quema") que acierta casi siempre. Los casos trampa lo rompen.
enum Caso {
	LIMPIO_INTERNO,      ## dentro, puerto normal, carga normal   -> RED
	LIMPIO_EXTERNO,      ## FUERA pero legitimo                   -> RED
	ADMIN_INTERNO,       ## puerto de admin DESDE DENTRO          -> RED
	CERT_INTERNO,        ## material criptografico                -> CIFRADO
	CERT_EXTERNO,        ## certificado de fuera, legitimo        -> CIFRADO
	ADMIN_EXTERNO,       ## puerto de admin desde fuera           -> CUARENTENA
	CARGA_EJECUTABLE,    ## ejecutable, venga de donde venga      -> INCINERADOR
	EJECUTABLE_ADMIN,    ## ejecutable Y admin externo            -> INCINERADOR
}

## Colores de cada salida, para tintar el paquete al resolverlo.
const COLOR_DESTINO := [
	Color(1.00, 0.70, 0.13),   ## CUARENTENA
	Color(0.00, 0.94, 0.82),   ## RED
	Color(1.00, 0.18, 0.53),   ## CIFRADO
	Color(1.00, 0.22, 0.34),   ## INCINERADOR
]

const NOMBRE_DESTINO := ["CUARENTENA", "RED INTERNA", "CIFRADO", "INCINERADOR"]

## Tramo de la cinta en el que la etiqueta 3D pasa de invisible a legible.
const Z_ETIQUETA_LEJOS := -8.6
const Z_ETIQUETA_CERCA := -7.4

@export var velocidad_cinta := 1.3
@export var limite_z := -2.62

@onready var malla: MeshInstance3D = $Malla
@onready var icono: MeshInstance3D = $Icono
@onready var etiqueta: Label3D = $Etiqueta
@onready var luz: OmniLight3D = $Luz

var origen := ""
var puerto := 443
var carga := "json"
var tamano := 12
var caso := Caso.LIMPIO_INTERNO
var resuelto := false
## En el tutorial el paquete se para en la mesa y espera a que lo juzguen.
var espera := false
var _material: StandardMaterial3D
var _pulso := 0.0


func _ready() -> void:
	add_to_group("paquetes_filtro")
	_aplicar_estilo()


func componer(nuevo_caso: int, velocidad: float, limite: float) -> void:
	## La llama el gestor nada mas crear el paquete.
	caso = nuevo_caso as Caso
	velocidad_cinta = velocidad
	limite_z = limite
	_sortear_cabecera()
	if is_node_ready():
		_aplicar_estilo()


func _sortear_cabecera() -> void:
	var interno := "10.0.%d.%d" % [randi_range(0, 9), randi_range(2, 250)]
	var externo := "%d.%d.%d.%d" % [randi_range(11, 223), randi_range(0, 255),
		randi_range(0, 255), randi_range(2, 250)]
	tamano = randi_range(2, 980)
	match caso:
		Caso.LIMPIO_INTERNO:
			origen = interno
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_NORMALES.pick_random()
		Caso.LIMPIO_EXTERNO:
			origen = externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_NORMALES.pick_random()
		Caso.ADMIN_INTERNO:
			origen = interno
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_NORMALES.pick_random()
		Caso.CERT_INTERNO:
			origen = interno
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_CIFRADAS.pick_random()
		Caso.CERT_EXTERNO:
			origen = externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_CIFRADAS.pick_random()
		Caso.ADMIN_EXTERNO:
			origen = externo
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_NORMALES.pick_random()
		Caso.CARGA_EJECUTABLE:
			# Mitad desde dentro: que venir de la red local no sea un
			# salvoconducto. Este es el caso que mas se falla.
			origen = interno if randf() < 0.5 else externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_PELIGROSAS.pick_random()
		Caso.EJECUTABLE_ADMIN:
			# Trampa doble: cumple la regla del ejecutable Y la del puerto
			# de admin externo. Manda la del ejecutable, que va primero.
			origen = externo
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_PELIGROSAS.pick_random()


func destino_correcto() -> int:
	## LA REGLA. Se lee solo de la cabecera, nunca del caso que lo genero,
	## para que no puedan contradecirse. El orden importa: un ejecutable en
	## un puerto de admin se quema, no se pone en cuarentena.
	if carga in CARGAS_PELIGROSAS:
		return Destino.INCINERADOR
	if puerto in PUERTOS_ADMIN and not es_interno():
		return Destino.CUARENTENA
	if carga in CARGAS_CIFRADAS:
		return Destino.CIFRADO
	return Destino.RED


func es_amenaza() -> bool:
	return destino_correcto() == Destino.INCINERADOR


func es_interno() -> bool:
	return origen.begins_with("10.")


func es_admin() -> bool:
	return puerto in PUERTOS_ADMIN


func en_mesa() -> bool:
	return global_position.z >= limite_z


func nombre_tipo() -> String:
	return TIPOS[carga][0]


func motivo() -> String:
	return MOTIVOS[destino_correcto()]


func _malla_icono() -> Mesh:
	if _mallas_icono.is_empty():
		var raiz := ICONOS.instantiate()
		for n: MeshInstance3D in raiz.find_children("Icono_*", "MeshInstance3D", true, false):
			_mallas_icono[String(n.name)] = n.mesh
		raiz.free()
	return _mallas_icono.get(TIPOS[carga][1])


func _aplicar_estilo() -> void:
	## La bandeja es gris para todos y el icono blanco: ver la cabecera.
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.42, 0.47, 0.56)
	_material.emission_enabled = true
	_material.emission = Color(0.55, 0.65, 0.80)
	_material.emission_energy_multiplier = 0.15
	_material.roughness = 0.5
	_material.metallic = 0.2
	malla.material_override = _material
	etiqueta.modulate = Color(0.95, 0.97, 1.0)
	luz.light_color = Color(0.8, 0.88, 1.0)
	if TIPOS.has(carga):
		icono.mesh = _malla_icono()
		etiqueta.text = nombre_tipo()


func _physics_process(delta: float) -> void:
	if resuelto:
		return
	# Un vaiven corto: el icono se lee mejor si se le nota el volumen.
	_pulso += delta
	icono.rotation.y = sin(_pulso * 1.8) * 0.28
	# La etiqueta aparece al acercarse. Con todas encendidas a la vez, la
	# perspectiva las amontona al fondo y tapan la del que toca leer.
	if etiqueta != null:
		var cerca := smoothstep(Z_ETIQUETA_LEJOS, Z_ETIQUETA_CERCA, global_position.z)
		etiqueta.modulate.a = cerca
		etiqueta.outline_modulate.a = cerca
	# La cinta corre hacia la cabina, es decir en +Z.
	global_position.z += velocidad_cinta * delta
	if global_position.z >= limite_z:
		global_position.z = limite_z
		if espera:
			return
		resuelto = true
		escapo.emit(self)
		_colar(Color(1.0, 0.70, 0.13))


func resolver(destino: int, correcto: bool) -> void:
	## Lo llama el gestor cuando el operador pulsa una flecha. El paquete
	## viaja SIEMPRE a la salida elegida (es donde lo mando el jugador) y
	## el color dice si esa eleccion era la buena.
	if resuelto:
		return
	resuelto = true
	var color: Color = COLOR_DESTINO[destino] if correcto else Color(1.0, 0.22, 0.34)
	_tintar(color)
	# Primero al centro de la mesa y de ahi a su boca. Sin ese quiebro,
	# un paquete juzgado de lejos atravesaria los racks en diagonal.
	match destino:
		Destino.INCINERADOR:
			_salir([DESVIO + Vector3(0, 0.25, 0.75), Vector3(0, 0.30, -1.30)], 0.7)
		Destino.RED:
			_salir([Vector3(0, 1.6, -2.80), Vector3(0, 5.2, -2.80)], 0.8)
		Destino.CUARENTENA:
			_salir([Vector3(-2.35, 1.23, -2.98), Vector3(-2.80, 1.23, -3.35)], 0.7)
		Destino.CIFRADO:
			_salir([Vector3(2.35, 1.40, -2.98), Vector3(2.80, 1.55, -3.35)], 0.25)


func _salir(ruta: Array, escala_final: float) -> void:
	## Recorre la mesa y la boca de la salida elegida, y se apaga dentro.
	var hasta_mesa := clampf(global_position.distance_to(DESVIO) / 14.0, 0.05, 0.30)
	var t := create_tween()
	t.tween_property(self, "global_position", DESVIO, hasta_mesa)
	t.tween_property(self, "global_position", ruta[0], 0.24) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(self, "global_position", ruta[1], 0.26)
	t.parallel().tween_property(self, "scale", Vector3.ONE * escala_final, 0.26)
	t.parallel().tween_property(luz, "light_energy", 0.0, 0.26)
	t.tween_callback(queue_free)
	_apagar_etiqueta()


func _colar(color: Color) -> void:
	## Se le escapo al operador: salta de la mesa y choca con el cristal.
	_tintar(color)
	var t := create_tween()
	t.tween_property(self, "global_position", Vector3(0.0, 1.75, -0.45), 0.42) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(self, "scale", Vector3(1.3, 1.3, 0.1), 0.08)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.14)
	t.tween_callback(queue_free)
	_apagar_etiqueta()


func _apagar_etiqueta() -> void:
	var t := create_tween().set_parallel()
	t.tween_property(etiqueta, "modulate:a", 0.0, 0.18)
	t.tween_property(etiqueta, "outline_modulate:a", 0.0, 0.18)


func _tintar(color: Color) -> void:
	_material.emission = color
	_material.emission_energy_multiplier = 1.3
	_material.albedo_color = color.darkened(0.4)
	luz.light_color = color
