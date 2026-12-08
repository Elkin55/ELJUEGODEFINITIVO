extends Resource
class_name DatosArma

## Ficha de un arma. Las cifras estan calibradas para enemigos de 70-120 de
## vida, buscando un DPS parecido entre armas (120-130) para que ninguna
## sea la obvia: lo que cambia es el ritmo y la distancia.

enum Tipo { CUERPO, PROYECTIL, HITSCAN }

@export var nombre := "Arma"
## Tipo de defensa educativa. Vacío para las armas convencionales.
@export var defensa: StringName = &""
@export var tipo: Tipo = Tipo.HITSCAN

@export_group("Disparo principal")
@export var dano := 25
@export var cadencia := 0.25          ## segundos entre disparos
@export var balas := 1                ## perdigones por disparo
@export var dispersion := 0.0         ## grados de cono
@export var alcance := 90.0
@export var empuje := 3.0

@export_group("Disparo secundario")
@export var tiene_secundario := false
@export var dano_sec := 14
@export var cadencia_sec := 0.55
@export var balas_sec := 5
@export var dispersion_sec := 9.0

@export_group("Extras")
@export var multiplicador_critico := 2.0
@export var caida_por_metro := 0.0    ## resta de dano por metro (escopeta)
@export var automatica := false
@export var puede_parry := false
@export var puede_lanzar := false
@export var dano_lanzado := 70
@export var critico_lanzado := 2.5
@export var color := Color(1, 1, 1)
