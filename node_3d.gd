extends Node3D

# Controlador principal de la ronda. Aquí se conectan las señales de las zonas
# interactivas y se coordina al operador con el paquete de datos.
@onready var jugador: Node3D = $Personaje
@onready var personaje_secundario: Node3D = $Personaje33
@onready var escenario: Node3D = $Escenario_FirewallFisico
@onready var paquete = $PaqueteDatos
@onready var zona_cuarentena: Area3D = $ZonaCuarentena
@onready var estado: Label = $Interfaz/Estado


func _ready() -> void:
	# _ready() se ejecuta una vez: las referencias a nodos ya existen y las
	# señales quedan conectadas antes de comenzar la ronda.
	_alinear_elementos_con_escenario()
	paquete.solicitud_recoger.connect(_on_solicitud_recoger)
	paquete.estado_cambiado.connect(_on_estado_paquete_cambiado)
	zona_cuarentena.interaccion_solicitada.connect(_on_interaccion_cuarentena)
	_mostrar_estado("Paquete entrante: llega desde el servidor por la cinta.")


func _alinear_elementos_con_escenario() -> void:
	# El mapa puede moverse en el editor sin desajustar la lógica. El plano
	# superior del piso está en el origen local del escenario importado.
	var nivel_piso := escenario.to_global(Vector3.ZERO).y
	jugador.global_position.y = nivel_piso - jugador.scale.y * 0.0028665
	personaje_secundario.global_position.y = nivel_piso - personaje_secundario.scale.y * 0.9600063

	# La ruta sigue la cinta física: sale del rack/servidor y avanza por sus rieles.
	var salida_servidor := escenario.to_global(Vector3(0.0, 1.5, -2.4)) + Vector3(0.0, 4.0, 0.0)
	var final_cinta := escenario.to_global(Vector3(0.0, 0.4, 2.8)) + Vector3(0.0, 4.0, 0.0)
	paquete.configurar_ruta(salida_servidor, final_cinta)

	# El hueco negro con borde amarillo es la zona de cuarentena del nivel.
	zona_cuarentena.global_position = escenario.to_global(Vector3(1.8, -0.32, 0.5))


func _input(event: InputEvent) -> void:
	# _input() responde a una pulsación puntual. E intenta recoger el paquete
	# cercano o depositarlo en la estación de cuarentena.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_intentar_interaccion()


func _process(_delta: float) -> void:
	# _process(delta) se mantiene activo durante la ronda. El paquete actualiza
	# su propio desplazamiento y aquí reflejamos el estado para el jugador.
	if paquete.esta_siendo_transportado_por(jugador):
		estado.text = "Transportando paquete malicioso: llévalo a CUARENTENA."


func _intentar_interaccion() -> void:
	if paquete.puede_ser_recogido_por(jugador):
		_recoger_paquete()
		return

	if paquete.esta_siendo_transportado_por(jugador):
		if jugador.global_position.distance_to(zona_cuarentena.global_position) <= 34.0:
			_enviar_a_cuarentena()
		else:
			_mostrar_estado("Acércate al hueco amarillo para desechar el paquete malicioso.")
		return

	_mostrar_estado("No hay un paquete al alcance. Sigue la cinta transportadora.")


func _on_solicitud_recoger() -> void:
	# Esta función es llamada por la señal emitida al hacer clic sobre el paquete.
	if paquete.puede_ser_recogido_por(jugador):
		_recoger_paquete()
	else:
		_mostrar_estado("Estás lejos del paquete. Muévete hasta la cinta para recogerlo.")


func _on_interaccion_cuarentena(_zona: Area3D) -> void:
	# La estación emite una señal propia cuando recibe un clic izquierdo.
	if paquete.esta_siendo_transportado_por(jugador):
		_enviar_a_cuarentena()
	else:
		_mostrar_estado("Primero recoge un paquete de datos de la cinta.")


func _recoger_paquete() -> void:
	paquete.recoger(jugador)
	if jugador.has_method("set_transportando"):
		jugador.set_transportando(true)
	_mostrar_estado("Paquete recogido. Llévalo al bloque rojo de CUARENTENA.")


func _enviar_a_cuarentena() -> void:
	paquete.enviar_a_cuarentena(zona_cuarentena.global_position)
	if jugador.has_method("set_transportando"):
		jugador.set_transportando(false)
	_mostrar_estado("Amenaza neutralizada en cuarentena. El siguiente paquete saldrá del servidor.")


func _on_estado_paquete_cambiado(nuevo_estado: String) -> void:
	if nuevo_estado == "entrante":
		_mostrar_estado("Nuevo paquete entrante: recógelo antes de que abandone la cinta.")


func _mostrar_estado(mensaje: String) -> void:
	estado.text = mensaje
