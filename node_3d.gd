extends Node3D


@onready var Personaje = $Personaje33
@onready var Malla_sandia = $Personaje33/node_0
@onready var punto_agarre = $Personaje/Armature/Skeleton3D/ManoDerecha
@onready var anim_sandia = $Personaje33/AnimationPlayer

var comida_entregada = false
func _ready():
	anim.personaje.play("no correr")
	
	anim_sandia.play(comer_sandia)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
