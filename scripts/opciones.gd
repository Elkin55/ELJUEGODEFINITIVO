extends Node

## Ajustes del jugador, guardados en disco para que no haya que tocarlos
## cada vez. Es un autoload: cualquier escena lee Opciones.sensibilidad.

const ARCHIVO := "user://ajustes.cfg"

signal cambiaron

var sensibilidad := 0.22       ## 0.02 a 1.0, escala comoda para una barra
var invertir_y := false
var fov := 76.0
var suavizado := 0.0           ## 0 = crudo (lo que quiere un arena shooter)
var balanceo_camara := 1.0     ## cuanto se inclina la camara al moverse
var sacudida := 1.0            ## golpe de camara al disparar y al recibir
var volumen := 0.8


func _ready() -> void:
	cargar()


func sensibilidad_real() -> float:
	## La barra va de 0 a 1; por dentro son radianes por pixel.
	return sensibilidad * 0.01


func cargar() -> void:
	var c := ConfigFile.new()
	if c.load(ARCHIVO) != OK:
		return
	sensibilidad = c.get_value("raton", "sensibilidad", sensibilidad)
	invertir_y = c.get_value("raton", "invertir_y", invertir_y)
	suavizado = c.get_value("raton", "suavizado", suavizado)
	fov = c.get_value("camara", "fov", fov)
	balanceo_camara = c.get_value("camara", "balanceo", balanceo_camara)
	sacudida = c.get_value("camara", "sacudida", sacudida)
	volumen = c.get_value("sonido", "volumen", volumen)
	cambiaron.emit()


func guardar() -> void:
	var c := ConfigFile.new()
	c.set_value("raton", "sensibilidad", sensibilidad)
	c.set_value("raton", "invertir_y", invertir_y)
	c.set_value("raton", "suavizado", suavizado)
	c.set_value("camara", "fov", fov)
	c.set_value("camara", "balanceo", balanceo_camara)
	c.set_value("camara", "sacudida", sacudida)
	c.set_value("sonido", "volumen", volumen)
	c.save(ARCHIVO)
	cambiaron.emit()
