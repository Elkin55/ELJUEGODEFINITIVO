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
var volumen := 0.8             ## general; manda sobre los tres de abajo
var vol_musica := 0.7          ## ambiente y musica
var vol_efectos := 1.0         ## disparos, pasos, golpes
var vol_interfaz := 0.9        ## menus, avisos, pantalla de muerte


func _ready() -> void:
	## Los buses se crean antes de cargar los ajustes: si no, cargar()
	## emitiria cambiaron y nadie tendria donde aplicar los niveles.
	Buses.montar()
	cargar()
	aplicar_audio()


func aplicar_audio() -> void:
	Buses.maestro(volumen)
	Buses.nivel(Buses.MUSICA, vol_musica)
	Buses.nivel(Buses.EFECTOS, vol_efectos)
	Buses.nivel(Buses.INTERFAZ, vol_interfaz)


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
	vol_musica = c.get_value("sonido", "musica", vol_musica)
	vol_efectos = c.get_value("sonido", "efectos", vol_efectos)
	vol_interfaz = c.get_value("sonido", "interfaz", vol_interfaz)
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
	c.set_value("sonido", "musica", vol_musica)
	c.set_value("sonido", "efectos", vol_efectos)
	c.set_value("sonido", "interfaz", vol_interfaz)
	c.save(ARCHIVO)
	aplicar_audio()
	cambiaron.emit()
