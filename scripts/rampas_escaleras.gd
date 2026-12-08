extends Node3D
## Deja subibles las dos escaleras de la arena.
##
## Hay dos problemas distintos en `modelos/Zona2_ArenaCombate.glb` y cada
## uno se arregla por su lado:
##
## 1. PELDANOS. Un CharacterBody3D se engancha en la nariz de cada escalon
##    y no sube. La solucion de siempre es tender una rampa de colision
##    invisible por encima: se siguen viendo los escalones, pero se camina
##    por el plano. Son los dos StaticBody3D hijos de esta escena.
##
##    Medido con rayos sobre el propio nivel (no a ojo):
##      pie de la escalera   z = 14.70  y = 0.00
##      borde de la pasarela z = 10.95  y = 4.71
##    o sea 4.71 m de subida en 3.75 m de fondo: 51.77 grados. Por eso
##    `jugador_fps.gd` y `enemigo_fps.gd` suben su `floor_max_angle` a 55:
##    con el limite de 45 por defecto el cuerpo lee la rampa como pared.
##    La rampa acaba 5 cm por encima de la pasarela para que al llegar
##    arriba se baje ese escalon en vez de chocar contra su canto.
##
## 2. CONTRAFUERTE DIAGONAL. `Chaflan_1` y `Chaflan_2` son dos muros de
##    7 m de alto sobre el plano x = z que atraviesan las escaleras por la
##    mitad (sobre z ~ 12). Con ellos puestos no hay rampa que valga: se
##    sube medio tramo y se choca de frente. Aqui se apagan en tiempo de
##    ejecucion. Es un parche: lo correcto es regenerar el escenario en
##    Blender con los chaflanes fuera del hueco de la escalera.
##
## Los otros dos chaflanes (`Chaflan_0` y `Chaflan_3`) no estorban a
## ninguna escalera y se quedan como estan.

## Chaflanes que cortan una escalera. Si se regenera el GLB sin ellos,
## basta con vaciar esta lista.
const CHAFLANES_QUE_ESTORBAN: Array[String] = ["Chaflan_1", "Chaflan_2"]

@export var quitar_chaflanes := true
## El NavMesh guardado en la escena se hornea en el editor, y ahi los
## chaflanes todavia estan puestos: el muro parte la rampa y los bots se
## quedan sin camino a la pasarela. Por eso se vuelve a hornear aqui, ya
## con los chaflanes fuera. Cuando se regenere el GLB sin ellos esto
## sobra y se puede poner en false.
@export var rehornear_navmesh := true


func _ready() -> void:
	if quitar_chaflanes:
		_despejar_escaleras()
	if rehornear_navmesh:
		_rehornear()


func _rehornear() -> void:
	var nivel := get_parent()
	if nivel == null:
		return
	for region in nivel.find_children("*", "NavigationRegion3D", true, false):
		if region.navigation_mesh == null:
			continue
		# En hilo aparte: son ~400 poligonos y no vale la pena congelar
		# el primer cuadro del nivel por esto.
		region.bake_navigation_mesh(true)


func _despejar_escaleras() -> void:
	var nivel := get_parent()
	if nivel == null:
		return
	for nombre in CHAFLANES_QUE_ESTORBAN:
		var pieza := nivel.find_child(nombre, true, false)
		if pieza == null:
			push_warning("RampasEscaleras: no encuentro %s en el nivel" % nombre)
			continue
		if pieza is Node3D:
			(pieza as Node3D).visible = false
		_apagar_colisiones(pieza)


func _apagar_colisiones(n: Node) -> void:
	## El post-import cuelga la colision como hijo de la malla, asi que
	## hay que recorrer la rama entera y no solo el nodo de arriba.
	if n is CollisionObject3D:
		var cuerpo := n as CollisionObject3D
		cuerpo.collision_layer = 0
		cuerpo.collision_mask = 0
		cuerpo.process_mode = Node.PROCESS_MODE_DISABLED
	for h in n.get_children():
		_apagar_colisiones(h)
