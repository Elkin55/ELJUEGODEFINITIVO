extends Node3D

# Movimiento sencillo y dependiente de delta para el operador del firewall.
@export var velocidad_movimiento := 38.0

var transportando := false
@onready var animacion: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer


func _ready() -> void:
	_reproducir_primera_disponible(["Idle", "Rbt_Idle"])


func _process(delta: float) -> void:
	# Se combinan las flechas predeterminadas con WASD para que el control sea
	# visible y fácil de explicar sin depender de InputMap adicional.
	var entrada := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A):
		entrada.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		entrada.x += 1.0
	if Input.is_key_pressed(KEY_W):
		entrada.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		entrada.y += 1.0

	if entrada.length() > 1.0:
		entrada = entrada.normalized()

	var direccion := Vector3(entrada.x, 0.0, entrada.y)
	if direccion != Vector3.ZERO:
		# Multiplicar por delta conserva una velocidad consistente a cualquier FPS.
		global_position += direccion * velocidad_movimiento * delta
		look_at(global_position + direccion, Vector3.UP, true)
		if transportando:
			_reproducir_primera_disponible(["CorrerCargando", "Correr", "Rbt_CorrerCargando", "Rbt_Correr"])
		else:
			_reproducir_primera_disponible(["Correr", "Rbt_Correr"])
	else:
		if transportando:
			_reproducir_primera_disponible(["CargarIdle", "Idle", "Rbt_CargarIdle", "Rbt_Idle"])
		else:
			_reproducir_primera_disponible(["Idle", "Rbt_Idle"])


func set_transportando(valor: bool) -> void:
	transportando = valor
	if transportando:
		_reproducir_primera_disponible(["Agarrar", "CargarIdle", "Rbt_Agarrar", "Rbt_CargarIdle"])
	else:
		_reproducir_primera_disponible(["Soltar", "Idle", "Rbt_Soltar", "Rbt_Idle"])


func _reproducir_primera_disponible(opciones: Array[String]) -> void:
	if animacion == null:
		return
	for nombre in opciones:
		if animacion.has_animation(nombre):
			if animacion.current_animation != nombre:
				animacion.play(nombre)
			return
