extends Node3D

## Brazos y armas en primera persona (viewmodel).
##
## Arquitectura, que es como lo hacen los shooters de verdad:
##
##   1. El arma cuelga de la MANO DERECHA (la dominante). Se ancla al
##      hueso, no al reves.
##   2. La mano IZQUIERDA se lleva por IK a un punto del arma (el
##      guardamanos). Asi la izquierda sigue al arma cuando este se
##      balancea, en vez de quedarse plantada en el aire.
##   3. Encima de todo eso van los movimientos procedurales: balanceo de
##      raton, bamboleo al andar, patada al disparar, caida al saltar y
##      respiracion al estar quieto.
##
## El orden importa: primero se posa el brazo derecho, luego se calcula
## donde quedo el arma, y solo entonces se resuelve la izquierda. Si se
## hace al reves la mano izquierda va siempre un cuadro por detras.

const HUESO_MANO := "hand."
const BRAZO_SUP := "upper_arm."
const BRAZO_INF := "forearm."
const DEDOS := ["f_index", "f_middle", "f_ring", "f_pinky"]
const PULGAR := "thumb"
const BIBLIOTECA_AGARRES: AnimationLibrary = preload("res://animaciones/agarres_fps.tres")
const NOMBRES_AGARRES := ["Puno", "Cuchillo", "Pistola", "Escopeta", "Ametralladora"]

## Las acciones se editan en arte/poses_armas/agarres_fps.blend. La biblioteca
## guarda rotaciones locales y anclajes, sin duplicar la malla original del rig.
@export var usar_poses_blender := true
var poses_autoradas: Array[Dictionary] = []

## Cuanto cierra cada falange de cada dedo, en grados, y por postura.
##
## No vale una sola tabla para todo el juego: lo que hace la mano cambia
## por completo segun lo que sujeta. Con una tabla unica, la de gatillo,
## el puño salia señalando con el indice, que es exactamente lo que no
## tiene que hacer un puño.
##
## Dentro de cada postura los dedos tampoco cierran igual: cierran en
## abanico, un poco mas cada uno hacia el menique. Esa diferencia de
## pocos grados es la que hace que la mano no parezca un guante.
##
## "cruzado" dice si el pulgar se dobla por encima de los dedos (puño) o
## se tumba a lo largo de lo que sujeta (armas y cuchillo).
const POSES := {
	"puno": {
		"f_index": Vector3(86.0, 96.0, 58.0),
		"f_middle": Vector3(90.0, 98.0, 62.0),
		"f_ring": Vector3(90.0, 97.0, 61.0),
		"f_pinky": Vector3(87.0, 95.0, 59.0),
		"pulgar": Vector3(14.0, 44.0, 32.0),
		"cruzado": true,
	},
	"mango": {
		# El cuchillo se empuña entero: los cuatro dedos envuelven el
		# mango y el pulgar se tumba sobre el lomo, que es como se
		# sujeta de verdad para dar un tajo.
		"f_index": Vector3(72.0, 88.0, 54.0),
		"f_middle": Vector3(78.0, 92.0, 58.0),
		"f_ring": Vector3(80.0, 93.0, 59.0),
		"f_pinky": Vector3(82.0, 94.0, 60.0),
		"pulgar": Vector3(0.0, 18.0, 12.0),
		"cruzado": false,
	},
	"gatillo": {
		# Mano dominante en un arma de fuego: el indice se queda casi
		# recto, apoyado en el gatillo, y los otros tres aprietan.
		"f_index": Vector3(16.0, 34.0, 20.0),
		"f_middle": Vector3(68.0, 82.0, 52.0),
		"f_ring": Vector3(74.0, 86.0, 56.0),
		"f_pinky": Vector3(78.0, 88.0, 58.0),
		"pulgar": Vector3(0.0, 14.0, 10.0),
		"cruzado": false,
	},
	"apoyo": {
		# Mano de apoyo en el guardamanos: agarra menos fuerte que la
		# dominante y los cuatro dedos van parejos, porque no hay
		# gatillo que esquivar.
		"f_index": Vector3(66.0, 80.0, 48.0),
		"f_middle": Vector3(70.0, 84.0, 52.0),
		"f_ring": Vector3(72.0, 86.0, 54.0),
		"f_pinky": Vector3(74.0, 88.0, 56.0),
		"pulgar": Vector3(0.0, 22.0, 14.0),
		"cruzado": false,
	},
}

## Cada arma: geometria, postura del brazo derecho y donde agarra la
## izquierda. Las direcciones van en coordenadas de camara
## (x derecha, y arriba, z hacia atras; -z es "al frente").
const ARMAS := [
	{   # 0 PUNO
		# Guardia de dos puños: el izquierdo va delante y mas alto (mano
		# adelantada) y el derecho se queda atras, listo para salir. Con
		# un solo puño abajo a la derecha no parecia que fueras a pelear.
		"escena": "", "largo": 0.0, "agarre": 0.0, "alza": 0.0,
		"sup": Vector3(0.34, -0.74, -0.58), "inf": Vector3(-0.16, 0.30, -0.94),
		"mano": Vector3(0.0, 0.0, -90.0), "dedos": "puno",
		"dos": false,
		"izq_sup": Vector3(-0.34, -0.70, -0.63),
		"izq_inf": Vector3(0.20, 0.36, -0.91),
		# Postura del brazo estirado al pegar. El puño sale recto al
		# frente y alterna de mano, como se pega de verdad.
		"sup_golpe": Vector3(0.12, -0.24, -0.96),
		"inf_golpe": Vector3(0.03, 0.02, -1.0),
		"alterna": true,
		"patada": 0.045, "sacudida": 2.2,
	},
	{   # 1 CUCHILLO
		"escena": "", "largo": 0.0, "agarre": 0.0, "alza": 0.0,
		"sup": Vector3(0.26, -0.52, -0.81), "inf": Vector3(0.08, -0.16, -0.98),
		"mano": Vector3(0.0, 0.0, -90.0), "dedos": "mango",
		"dos": false, "propio": "cuchillo",
		# El cuchillo no empuja: cruza. El brazo barre de derecha a
		# izquierda delante de la cara.
		"sup_golpe": Vector3(-0.30, -0.34, -0.89),
		"inf_golpe": Vector3(-0.55, 0.05, -0.83),
		"alterna": false,
		"patada": 0.035, "sacudida": 1.8,
	},
	{   # 2 PISTOLA
		"escena": "res://modelos/armas/Gun_Pistol.fbx",
		"largo": 0.20, "agarre": 0.16, "alza": 0.30,
		"sup": Vector3(0.22, -0.52, -0.82), "inf": Vector3(0.05, -0.13, -0.99),
		"mano": Vector3(0.0, 0.0, -90.0), "dedos": "gatillo",
		"dos": false,
		"patada": 0.050, "sacudida": 2.6,
	},
	{   # 3 ESCOPETA (modelo de rifle)
		"escena": "res://modelos/armas/Gun_Rifle.fbx",
		"largo": 0.50, "agarre": 0.40, "alza": 0.26,
		"sup": Vector3(0.24, -0.56, -0.79), "inf": Vector3(0.06, -0.15, -0.99),
		"mano": Vector3(0.0, 0.0, -90.0), "dedos": "gatillo",
		"dos": true, "apoyo": 0.86,
		"patada": 0.095, "sacudida": 5.0,
	},
	{   # 4 AMETRALLADORA (modelo SMG)
		"escena": "res://modelos/armas/poses/SMG_Compacta.glb", "autorado": true,
		"largo": 0.38, "agarre": 0.34, "alza": 0.26,
		"sup": Vector3(0.23, -0.55, -0.80), "inf": Vector3(0.06, -0.14, -0.99),
		"mano": Vector3(0.0, 0.0, -90.0), "dedos": "gatillo",
		"dos": true, "apoyo": 0.84,
		"patada": 0.028, "sacudida": 1.6,
	},
]

@export_group("Colocacion")
@export var modelo: Node3D
@export var sitio_hombro := Vector3(0.13, 0.025, 0.13)
@export var giro_brazos := Vector3(0.0, 180.0, 0.0)   ## el rig mira al +Z
@export var codo_der := Vector3(0.9, -0.8, 0.5)       ## hacia donde abre el codo
@export var codo_izq := Vector3(-0.9, -0.8, 0.4)

@export_group("Dedos")
@export var fuerza_cierre := 1.0      ## escala global sobre la tabla CIERRE
@export var eje_dedos := Vector3(0.0, 0.0, 1.0)
@export var signo_dedos := 1.0
## Ya no hace falta invertir el pulgar: su eje de flexion se mide del
## propio pulgar y viene con el sentido puesto. Se deja por si un rig
## nuevo lo trae al reves.
@export var signo_pulgar := 1.0
@export var palma := 0.62             ## 0 = muneca, 1 = nudillos

@export_group("Movimiento procedural")
## El balanceo de raton es lo que da peso al arma: el arma se queda atras
## cuando giras y vuelve a su sitio con un muelle. El giro horizontal
## pesa mas que el vertical, y el vertical mas que el ladeo.
@export var balanceo_pos := Vector3(0.030, 0.022, 0.0)
@export var balanceo_rot := Vector3(4.5, 7.0, 3.0)   ## grados: pitch, yaw, roll
@export var balanceo_tope := 1.6
@export var muelle_rigidez := 150.0
@export var muelle_freno := 17.0
@export var bamboleo_pos := Vector3(0.016, 0.012, 0.0)
@export var bamboleo_rot := 2.2
@export var ladeo_desplazo := 3.5     ## el arma se ladea al moverse de lado
@export var caida_salto := 0.055      ## el arma baja al estar en el aire
@export var respiracion := 0.004      ## movimiento minimo al estar quieto
@export var ajuste_arma := Vector3.ZERO
@export var ajuste_giro := Vector3.ZERO
@export var ajuste_mano := Vector3.ZERO   ## retoque de muneca, en vivo
## Caida de la empunadura: cuanto baja la muneca respecto al canon.
## Una pistola ronda los 20 grados; un rifle, menos.
@export var caida_empunadura := 22.0
@export var giro_palma := 8.0             ## ladeo fino de la palma
## Donde cae la empunadura dentro del puno, medido en el marco del hueso
## de la mano (y = hacia los nudillos, x/z = a los lados de la palma).
@export var agarre_en_mano := Vector3(0.0, 0.0, 0.0)
@export var ajuste_toma := Vector3.ZERO   ## retoque del punto de la izquierda
## La mano de apoyo no agarra como la dominante: rodea el guardamanos
## por debajo, asi que la muneca va mas tumbada y girada hacia el arma.
@export var rake_apoyo := 8.0
@export var giro_apoyo := 70.0
@export var invertir_canon := false

var esqueleto: Skeleton3D
var ejes_cierre := {}        ## eje de cierre medido, por hueso
var soporte: Node3D          ## nodo que lleva el arma, pegado a la mano
var piezas: Array = []
## Punto del guardamanos de cada arma, en coordenadas del soporte. Se
## mide de la caja del modelo al cargarlo, no se escribe a mano.
var tomas: Array = []
var material: StandardMaterial3D

var arma_actual := 0
var dos_manos := false
var recargando := false
var desfase_mano := Vector3.ZERO
var jugador: CharacterBody3D
var camara: Camera3D

# --- estado del movimiento procedural -------------------------------------
var muelle_pos := Vector3.ZERO       ## desplazamiento actual
var muelle_vel := Vector3.ZERO       ## velocidad del muelle
var muelle_rot := Vector3.ZERO
var muelle_rot_vel := Vector3.ZERO
var objetivo_pos := Vector3.ZERO     ## adonde tira el muelle (patada, recarga)
var objetivo_rot := Vector3.ZERO
var raton := Vector2.ZERO            ## giro de camara acumulado este cuadro
var paso := 0.0
var aliento := 0.0

## Cuanto esta estirado cada brazo al pegar: 0 en guardia, 1 estirado
## del todo. Son dos floats sueltos y no un array porque los mueve un
## Tween, y un Tween necesita una propiedad con nombre.
var golpe_der := 0.0
var golpe_izq := 0.0
var turno_izq := false


func _ready() -> void:
	jugador = owner as CharacterBody3D
	camara = get_parent() as Camera3D
	if modelo == null:
		modelo = get_node_or_null("Modelo")
	if modelo == null:
		push_warning("[brazos] falta el modelo de brazos")
		return
	esqueleto = _buscar_esqueleto(modelo)
	if esqueleto == null:
		push_warning("[brazos] el modelo no trae esqueleto")
		return
	modelo.rotation_degrees = giro_brazos
	_medir_hombro()
	soporte = Node3D.new()
	soporte.name = "Arma"
	add_child(soporte)
	_cargar_armas()
	_cargar_poses_autoradas()


func _cargar_poses_autoradas() -> void:
	poses_autoradas.clear()
	for nombre in NOMBRES_AGARRES:
		var animacion := BIBLIOTECA_AGARRES.get_animation(nombre)
		var pose := {"R": {}, "L": {}}
		for pista in animacion.get_track_count():
			var hueso := String(animacion.track_get_path(pista).get_subname(0))
			var indice := esqueleto.find_bone(hueso)
			if indice < 0:
				push_error("[agarres] El rig no contiene el hueso " + hueso)
				continue
			pose[hueso.right(1)][indice] = animacion.rotation_track_interpolate(pista, 0.0)
		for clave in animacion.get_meta_list():
			pose[clave] = animacion.get_meta(clave)
		poses_autoradas.append(pose)


func _pose_autorada() -> Dictionary:
	if usar_poses_blender and arma_actual < poses_autoradas.size():
		return poses_autoradas[arma_actual]
	return {}


# ===========================================================================
#  CUADRO A CUADRO
# ===========================================================================
func _process(p: float) -> void:
	if esqueleto == null:
		return
	var d: Dictionary = ARMAS[arma_actual] if arma_actual < ARMAS.size() else ARMAS[0]

	_mover_viewmodel(p)
	var pose := _pose_autorada()
	if not pose.is_empty():
		esqueleto.set_bone_pose_position(esqueleto.find_bone("shoulder.L"), pose.hombro_izquierdo)
		# Restaurar ANTES de resolver IK: al salir de la pistola el brazo estaba oculto.
		var escala_izq := Vector3.ONE if dos_manos or arma_actual == 0 else Vector3.ONE * 0.001
		esqueleto.set_bone_pose_scale(esqueleto.find_bone("upper_arm.L"), escala_izq)

	# 1. brazo derecho: pose del arma, estirada si esta pegando
	var sup: Vector3 = d["sup"]
	var inf: Vector3 = d["inf"]
	if golpe_der > 0.001 and d.has("sup_golpe"):
		sup = sup.lerp(d["sup_golpe"], golpe_der)
		inf = inf.lerp(d["inf_golpe"], golpe_der)
	_apuntar(BRAZO_SUP + "R", sup)
	_apuntar(BRAZO_INF + "R", inf)
	_orientar_muneca("R", caida_empunadura + ajuste_mano.x)
	_cerrar_mano("R", String(d.get("dedos", "gatillo")))

	# 2. el arma ya esta colgada de la mano: se actualiza su sitio
	_colocar_arma()

	# 3. y solo ahora la izquierda, que va al arma (nunca antes: si no,
	#    agarra donde el arma estaba el cuadro anterior)
	if dos_manos:
		_agarrar_con_izquierda()
		_cerrar_mano("L", "apoyo")
	elif d.has("izq_sup"):
		# Arma que no ocupa la izquierda pero que la quiere en cuadro:
		# el puño. Pose fija, sin IK, porque no hay nada que agarrar.
		var i_sup: Vector3 = d["izq_sup"]
		var i_inf: Vector3 = d["izq_inf"]
		if golpe_izq > 0.001 and d.has("sup_golpe"):
			# La pose de golpe se escribe una sola vez, para la derecha,
			# y aqui se refleja. Escribir las dos invita a que una se
			# quede sin tocar el dia que se retoque la otra.
			var espejo := Vector3(-1.0, 1.0, 1.0)
			i_sup = i_sup.lerp((d["sup_golpe"] as Vector3) * espejo, golpe_izq)
			i_inf = i_inf.lerp((d["inf_golpe"] as Vector3) * espejo, golpe_izq)
		_apuntar(BRAZO_SUP + "L", i_sup)
		_apuntar(BRAZO_INF + "L", i_inf)
		_orientar_muneca("L", caida_empunadura)
		_cerrar_mano("L", String(d.get("dedos", "puno")))
	else:
		_guardar_izquierda()


func _mover_viewmodel(p: float) -> void:
	## Todo el movimiento del arma sale de aqui. Se acumula en un muelle
	## en vez de saltar de golpe: eso es lo que hace que pese.
	var o := get_node_or_null("/root/Opciones")
	var f_bamboleo := 1.0
	var f_sacudida := 1.0
	if o != null:
		f_bamboleo = o.balanceo_camara
		f_sacudida = o.sacudida

	# --- balanceo por raton: el arma se retrasa respecto a la mirada
	var retardo := Vector3(
		-raton.x * balanceo_pos.x,
		 raton.y * balanceo_pos.y,
		 0.0)
	var retardo_rot := Vector3(
		 raton.y * balanceo_rot.x,
		-raton.x * balanceo_rot.y,
		-raton.x * balanceo_rot.z)
	raton = raton.lerp(Vector2.ZERO, minf(1.0, 12.0 * p))

	# --- bamboleo por paso: ocho tumbado, mas marcado cuanto mas corres
	var v := 0.0
	var eje_lateral := 0.0
	if jugador != null:
		if jugador.has_method("velocidad_plana"):
			v = jugador.velocidad_plana()
		eje_lateral = Input.get_axis("mover_izq", "mover_der")
	var suelo: bool = jugador == null or jugador.is_on_floor()
	var ritmo: float = minf(v / 11.0, 1.35) * f_bamboleo
	if suelo:
		paso += p * (2.0 + v * 1.15)
	var vaiven := Vector3(
		sin(paso) * bamboleo_pos.x,
		absf(cos(paso)) * bamboleo_pos.y,
		0.0) * ritmo

	# --- respiracion: si estas quieto el arma no se congela
	aliento += p * 1.3
	var respira := Vector3(
		sin(aliento * 0.7) * respiracion,
		sin(aliento) * respiracion,
		0.0) * (1.0 - minf(ritmo, 1.0))

	# --- caida: en el aire el arma baja un poco
	var aire := 0.0 if suelo else caida_salto

	# --- ladeo al desplazarse de lado
	var ladeo := -eje_lateral * ladeo_desplazo * f_bamboleo

	# El muelle persigue la suma de todo, mas lo que metan patada/recarga.
	var meta_pos := vaiven + respira + retardo + objetivo_pos + Vector3(0, -aire, 0)
	var meta_rot := retardo_rot + objetivo_rot + Vector3(
		sin(paso * 2.0) * bamboleo_rot * ritmo, 0.0, ladeo)
	meta_pos = meta_pos.limit_length(balanceo_tope * 0.2)

	# Muelle amortiguado para posicion y para giro. Un lerp llega y se
	# para; un muelle se pasa un pelin y vuelve, y eso es lo que se lee
	# como peso del arma.
	var fza := (meta_pos - muelle_pos) * muelle_rigidez - muelle_vel * muelle_freno
	muelle_vel += fza * p
	muelle_pos += muelle_vel * p

	var fza_rot := (meta_rot * f_sacudida - muelle_rot) * muelle_rigidez \
		- muelle_rot_vel * muelle_freno
	muelle_rot_vel += fza_rot * p
	muelle_rot += muelle_rot_vel * p

	# la patada vuelve sola a cero
	objetivo_pos = objetivo_pos.lerp(Vector3.ZERO, minf(1.0, 9.0 * p))
	objetivo_rot = objetivo_rot.lerp(Vector3.ZERO, minf(1.0, 9.0 * p))

	modelo.position = sitio_hombro + muelle_pos - desfase_mano
	modelo.rotation_degrees = giro_brazos + muelle_rot


func avisar_raton(rel: Vector2) -> void:
	## El jugador llama aqui con el movimiento del raton del cuadro.
	raton += rel
	raton = raton.limit_length(60.0)


# ===========================================================================
#  BRAZOS
# ===========================================================================
func _apuntar(hueso: String, hacia_camara: Vector3) -> void:
	## Apunta el hueso en una direccion dada EN COORDENADAS DE CAMARA,
	## con una rotacion LOCAL sobre su reposo. Nada de poses globales:
	## imponerlas pisa la orientacion que el rig necesita para deformar
	## bien la malla, y el brazo sale estirado.
	var i := esqueleto.find_bone(hueso)
	if i < 0 or hacia_camara.length() < 0.0001:
		return
	var mundo: Vector3 = (global_transform.basis * hacia_camara).normalized()
	var padre := esqueleto.get_bone_parent(i)
	var base_padre: Basis = esqueleto.global_transform.basis
	if padre >= 0:
		base_padre = (esqueleto.global_transform * esqueleto.get_bone_global_pose(padre)).basis
	var en_padre: Vector3 = (base_padre.inverse() * mundo).normalized()
	var reposo := esqueleto.get_bone_rest(i)
	var giro := Quaternion(reposo.basis.y.normalized(), en_padre)
	esqueleto.set_bone_pose_rotation(i, giro * reposo.basis.get_rotation_quaternion())


func _orientar_muneca(lado: String, rake: float, roll := 0.0) -> void:
	var pose := _pose_autorada()
	if not pose.is_empty():
		var mano := esqueleto.find_bone(HUESO_MANO + lado)
		var padre_mano := esqueleto.get_bone_parent(mano)
		var deseada := Basis(pose.mano_derecha if lado == "R" else pose.mano_izquierda)
		if lado == "L" and pose.has("anclaje_apoyo"):
			deseada = esqueleto.global_basis.inverse() * (soporte.global_transform * pose.anclaje_apoyo).basis
		var local := esqueleto.get_bone_global_pose(padre_mano).basis.inverse() * deseada
		esqueleto.set_bone_pose_rotation(mano, local.orthonormalized().get_rotation_quaternion())
		return
	## Orienta la muneca DEDUCIENDOLA del arma, no con angulos a ojo.
	##
	## Al agarrar una pistola la mano queda asi respecto al arma:
	##   - el dorso de la mano mira al lado derecho del arma
	##   - el hueso de la mano (muneca -> nudillos) va casi paralelo al
	##     canon, inclinado hacia abajo por la caida de la empunadura
	##   - la linea de los nudillos (menique -> indice) apunta hacia
	##     arriba, porque el indice queda mas alto que el menique
	##
	## O sea: la base de la mano es la del arma girada -90 grados sobre su
	## X, mas la inclinacion de la empunadura. De ahi sale todo solo.
	var i := esqueleto.find_bone(HUESO_MANO + lado)
	if i < 0:
		return
	var espejo := 1.0 if lado == "R" else -1.0
	var deseada: Basis = global_transform.basis \
		* Basis(Vector3.RIGHT, deg_to_rad(-90.0 + rake)) \
		* Basis(Vector3.FORWARD, deg_to_rad(giro_palma * espejo + roll))

	# de mundo al espacio del esqueleto, y de ahi a local del padre
	var en_esqueleto: Basis = esqueleto.global_transform.basis.inverse() * deseada
	var padre := esqueleto.get_bone_parent(i)
	var base_padre := Basis()
	if padre >= 0:
		base_padre = esqueleto.get_bone_global_pose(padre).basis
	var local: Basis = base_padre.inverse() * en_esqueleto
	esqueleto.set_bone_pose_rotation(i, local.orthonormalized().get_rotation_quaternion())


func _agarrar_con_izquierda() -> void:
	## IK de dos huesos para la mano izquierda, apuntando al guardamanos
	## del arma. El resultado se aplica como DIRECCIONES locales, no como
	## poses globales: misma pose, sin romper el deformado.
	var i_sup := esqueleto.find_bone(BRAZO_SUP + "L")
	var i_inf := esqueleto.find_bone(BRAZO_INF + "L")
	var i_man := esqueleto.find_bone(HUESO_MANO + "L")
	if i_sup < 0 or i_inf < 0 or i_man < 0 or soporte == null:
		return

	# punto del arma donde agarra la izquierda, en mundo
	var local := Vector3.ZERO
	if arma_actual < tomas.size():
		local = tomas[arma_actual]
	var toma: Vector3 = soporte.global_transform * (local + ajuste_toma)
	var pose := _pose_autorada()
	if pose.has("anclaje_apoyo"):
		toma = (soporte.global_transform * (pose.anclaje_apoyo as Transform3D)).origin

	# hombro izquierdo en mundo
	var hombro: Vector3 = (esqueleto.global_transform
		* esqueleto.get_bone_global_pose(i_sup)).origin
	var r_sup := esqueleto.get_bone_global_rest(i_sup)
	var r_inf := esqueleto.get_bone_global_rest(i_inf)
	var r_man := esqueleto.get_bone_global_rest(i_man)
	var escala: float = esqueleto.global_transform.basis.get_scale().x
	var l1: float = r_sup.origin.distance_to(r_inf.origin) * escala
	var l2: float = r_inf.origin.distance_to(r_man.origin) * escala

	var hacia := toma - hombro
	var dist: float = clampf(hacia.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	if dist < 0.0001:
		return
	var dir := hacia.normalized()

	# angulo con que se abre el codo (ley del coseno)
	var coseno: float = clampf(
		(l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var eje := dir.cross(global_transform.basis * codo_izq)
	if eje.length() < 0.0001:
		eje = dir.cross(Vector3.UP)
	eje = eje.normalized()

	var dir_sup := dir.rotated(eje, acos(coseno) if not pose.is_empty() else -acos(coseno))
	var codo := hombro + dir_sup * l1
	var dir_inf := (toma - codo).normalized()

	# de mundo a coordenadas de camara, que es lo que come _apuntar
	var a_camara := global_transform.basis.inverse()
	_apuntar(BRAZO_SUP + "L", a_camara * dir_sup)
	_apuntar(BRAZO_INF + "L", a_camara * dir_inf)
	_orientar_muneca("L", rake_apoyo, giro_apoyo)


func _guardar_izquierda() -> void:
	## Con un arma de una mano el brazo izquierdo sobra: se encoge y
	## desaparece en vez de quedarse cruzando la pantalla.
	var i := esqueleto.find_bone(BRAZO_SUP + "L")
	if i >= 0:
		esqueleto.set_bone_pose_scale(i, Vector3.ONE * 0.001)


func _cerrar_mano(lado: String, pose: String, fuerza := 1.0) -> void:
	var autorada := _pose_autorada()
	if not autorada.is_empty():
		for indice: int in autorada[lado]:
			esqueleto.set_bone_pose_rotation(indice, autorada[lado][indice])
		return
	if lado == "L":
		var i := esqueleto.find_bone(BRAZO_SUP + "L")
		if i >= 0:
			esqueleto.set_bone_pose_scale(i, Vector3.ONE)
	var p: Dictionary = POSES.get(pose, POSES["gatillo"])
	var f := fuerza_cierre * fuerza
	for dedo in DEDOS:
		var angulos: Vector3 = p[dedo]
		for falange in range(1, 4):
			_curvar("%s.0%d.%s" % [dedo, falange, lado],
				angulos[falange - 1] * f * signo_dedos, lado)

	var pulgar: Vector3 = p["pulgar"]
	if bool(p["cruzado"]):
		# Puño: el pulgar cae por encima de los dedos ya cerrados, no se
		# queda estirado al frente. Un puño con el pulgar fuera no es un
		# puño, es una mano a medio cerrar.
		_curvar("%s.01.%s" % [PULGAR, lado], pulgar.x * f * signo_pulgar, lado)
	else:
		# Con algo en la mano el pulgar se tumba a lo largo de la pieza.
		# Enrollado parece que agarra un palo, no un arma.
		_apuntar("%s.01.%s" % [PULGAR, lado],
			Vector3(0.12 * (1.0 if lado == "R" else -1.0), -0.18, -0.98))
	for falange in range(2, 4):
		_curvar("%s.0%d.%s" % [PULGAR, falange, lado],
			pulgar[falange - 1] * f * signo_pulgar, lado)


func _curvar(hueso: String, grados: float, lado: String) -> void:
	var i := esqueleto.find_bone(hueso)
	if i < 0:
		return
	var reposo := esqueleto.get_bone_rest(i).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(
		i, reposo * Quaternion(_eje_cierre(i, lado), deg_to_rad(grados)))


func _eje_cierre(i: int, lado: String) -> Vector3:
	## Eje sobre el que cierra un dedo, medido del propio rig.
	##
	## Un dedo se cierra girando sobre el eje que cruza la mano de lado a
	## lado (del menique al indice). Cada rig pone ese eje en un sitio
	## distinto -el anterior lo tenia en Z local y este en X-, asi que en
	## vez de escribir el numero a mano se calcula una vez y se guarda.
	##
	## Se saca del PROPIO DEDO y por lado, no de la anchura de la palma.
	##
	## Antes se tomaba la linea menique->indice de la mano derecha y se
	## usaba para las dos manos. Eso da la direccion del eje pero no su
	## sentido, y en la izquierda, que esta reflejada, el sentido sale
	## al reves: los dedos se abrian en vez de cerrarse. Por eso la mano
	## de apoyo de la escopeta salia como un muñon.
	##
	## Un rig en reposo nunca trae los dedos perfectamente rectos: llevan
	## una curva minima de relajacion. Comparando hacia donde mira la
	## primera falange y hacia donde mira la tercera sale el eje de
	## flexion CON su sentido, porque es el movimiento que el propio rig
	## ya tiene empezado. Se mide una vez por hueso y se guarda.
	if ejes_cierre.has(i):
		return ejes_cierre[i]
	var eje := eje_dedos.normalized()
	var dedo := esqueleto.get_bone_name(i).get_slice(".", 0)
	var medido := _flexion(dedo, lado, i)
	if medido == Vector3.ZERO and dedo != "f_middle":
		# Dedo demasiado recto en reposo (suele pasar con el pulgar):
		# se cae al corazon, que es el que mejor marca la flexion.
		medido = _flexion("f_middle", lado, i)
	if medido != Vector3.ZERO:
		eje = medido
	ejes_cierre[i] = eje
	return eje


func _flexion(dedo: String, lado: String, hueso: int) -> Vector3:
	## Eje de flexion de un dedo, en coordenadas locales de `hueso`.
	var i_a := esqueleto.find_bone("%s.01.%s" % [dedo, lado])
	var i_b := esqueleto.find_bone("%s.03.%s" % [dedo, lado])
	if i_a < 0 or i_b < 0:
		return Vector3.ZERO
	var d0: Vector3 = esqueleto.get_bone_global_rest(i_a).basis.y.normalized()
	var d1: Vector3 = esqueleto.get_bone_global_rest(i_b).basis.y.normalized()
	var giro := d0.cross(d1)
	if giro.length() < 0.004:
		return Vector3.ZERO
	var local: Vector3 = esqueleto.get_bone_global_rest(hueso).basis.inverse() \
		* giro.normalized()
	local.y = 0.0     # quitar lo que va a lo largo del hueso
	if local.length() < 0.01:
		return Vector3.ZERO
	return local.normalized()


func _buscar_esqueleto(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for h in n.get_children():
		var r := _buscar_esqueleto(h)
		if r != null:
			return r
	return null


func _medir_hombro() -> void:
	## El rig trae el origen en los pies. Se mide donde queda el hombro
	## en reposo y se corre el modelo para anclarlo donde se pida.
	var i := esqueleto.find_bone(BRAZO_SUP + "R")
	if i < 0:
		return
	var reposo := esqueleto.get_bone_global_rest(i).origin
	var en_modelo: Vector3 = (modelo.global_transform.affine_inverse()
		* esqueleto.global_transform) * reposo
	desfase_mano = modelo.basis * en_modelo


# ===========================================================================
#  ARMAS
# ===========================================================================
func _colocar_arma() -> void:
	## El arma va a la palma: el punto entre la muneca y los nudillos.
	if soporte == null:
		return
	var i_man := esqueleto.find_bone(HUESO_MANO + "R")
	var i_nud := esqueleto.find_bone("f_middle.01.R")
	if i_man < 0:
		return
	var t_man: Transform3D = esqueleto.global_transform * esqueleto.get_bone_global_pose(i_man)
	var pose := _pose_autorada()
	if not pose.is_empty():
		# Anclaje rigido autorado: no depende de la curvatura de los dedos.
		soporte.global_transform = t_man * (pose.anclaje_arma as Transform3D)
		return
	# El hueco del puno -donde entra una empunadura- cae entre la base de
	# la mano y la falange media del dedo corazon ya cerrado. Se saca de
	# los propios huesos, asi que vale aunque cambie el rig o la pose.
	var punto := t_man.origin
	var i_med := esqueleto.find_bone("f_middle.02.R")
	if i_med >= 0:
		var t_med: Transform3D = esqueleto.global_transform \
			* esqueleto.get_bone_global_pose(i_med)
		punto = t_man.origin.lerp(t_med.origin, palma)
	elif i_nud >= 0:
		var t_nud: Transform3D = esqueleto.global_transform \
			* esqueleto.get_bone_global_pose(i_nud)
		punto = t_man.origin.lerp(t_nud.origin, palma)
	punto += t_man.basis * agarre_en_mano
	soporte.global_position = punto
	soporte.rotation_degrees = ajuste_giro
	soporte.position += ajuste_arma


func _cargar_armas() -> void:
	material = _material_armas()
	for datos in ARMAS:
		if String(datos.get("propio", "")) == "cuchillo":
			var hoja := _crear_cuchillo()
			soporte.add_child(hoja)
			hoja.visible = false
			piezas.append(hoja)
			tomas.append(Vector3.ZERO)
			continue
		if datos["escena"] == "":
			piezas.append(null)
			tomas.append(Vector3.ZERO)
			continue
		var esc: PackedScene = load(datos["escena"])
		if esc == null:
			piezas.append(null)
			tomas.append(Vector3.ZERO)
			continue
		var pieza := esc.instantiate() as Node3D
		soporte.add_child(pieza)
		tomas.append(Vector3.ZERO if datos.get("autorado", false) else _encajar(pieza, datos))
		pieza.visible = false
		if not datos.get("autorado", false):
			_pintar(pieza)
		piezas.append(pieza)


func _encajar(pieza: Node3D, datos: Dictionary) -> Vector3:
	## Se mide la caja del modelo, se averigua cual eje es el canon (el
	## mas largo), se gira al frente y se corre el arma para que la
	## empunadura caiga en el origen, que es donde va la mano. Sirve con
	## cualquier FBX que llegue despues sin tocar codigo.
	##
	## Devuelve ademas el punto del guardamanos, que sale de la misma
	## caja: antes era una constante a ojo por arma y la mano de apoyo
	## acababa flotando al lado del arma en vez de encima de ella.
	var caja: Variant = _caja(pieza, Transform3D.IDENTITY)
	if caja == null:
		return Vector3.ZERO
	var tam: Vector3 = (caja as AABB).size
	var ejes := [0, 1, 2]
	ejes.sort_custom(func(a, b): return tam[a] > tam[b])
	var col := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	col[ejes[0]] = Vector3(0.0, 0.0, -1.0)
	col[ejes[1]] = Vector3(0.0, 1.0, 0.0)
	col[ejes[2]] = Vector3(1.0, 0.0, 0.0)
	var base := Basis(col[0], col[1], col[2])
	if base.determinant() < 0.0:
		col[ejes[2]] = -col[ejes[2]]
		base = Basis(col[0], col[1], col[2])
	if invertir_canon:
		base = Basis(Vector3.UP, PI) * base

	var girada: AABB = Transform3D(base, Vector3.ZERO) * (caja as AABB)
	var largo: float = girada.size.z
	if largo <= 0.0001:
		return Vector3.ZERO
	var f: float = float(datos["largo"]) / largo
	var agarre := Vector3(
		girada.position.x + girada.size.x * 0.5,
		girada.position.y + girada.size.y * float(datos["alza"]),
		girada.end.z - largo * float(datos["agarre"]))
	pieza.basis = base.scaled(Vector3.ONE * f)
	pieza.position = -agarre * f

	# Guardamanos: mismo eje del arma, mas adelante y un pelo mas alto,
	# que es donde la mano de apoyo rodea el canon por debajo.
	var apoyo := Vector3(
		agarre.x,
		agarre.y,
		girada.end.z - largo * float(datos.get("apoyo", 0.86)))
	return (apoyo - agarre) * f


func _crear_cuchillo() -> Node3D:
	## El cuchillo no tiene FBX, asi que se arma con dos cajas y se
	## cuelga de la mano como las demas armas.
	##
	## Antes lo pintaba el visor del arsenal, que va pegado a la camara
	## y no al brazo: por eso la hoja se quedaba flotando sola en cuanto
	## la mano se movia, y en el tajo se iba por un lado mientras el
	## brazo se iba por otro.
	var raiz := Node3D.new()
	raiz.name = "Cuchillo"

	var mango := MeshInstance3D.new()
	var caja_mango := BoxMesh.new()
	caja_mango.size = Vector3(0.028, 0.034, 0.10)
	mango.mesh = caja_mango
	mango.position = Vector3(0.0, 0.0, 0.026)
	mango.material_override = _material_simple(Color(0.07, 0.09, 0.18), 0.0)
	raiz.add_child(mango)

	var hoja := MeshInstance3D.new()
	var caja_hoja := BoxMesh.new()
	caja_hoja.size = Vector3(0.012, 0.042, 0.17)
	hoja.mesh = caja_hoja
	hoja.position = Vector3(0.0, 0.004, -0.11)
	hoja.material_override = _material_simple(Color(0.62, 0.92, 1.0), 1.5)
	raiz.add_child(hoja)
	return raiz


func _material_simple(color: Color, brillo: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.32
	m.metallic = 0.55
	if brillo > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = brillo
	return m


func _material_armas() -> StandardMaterial3D:
	## Atlas Batch1: el ORM trae tres mapas en un PNG (oclusion en rojo,
	## rugosidad en verde, metal en azul).
	const BASE := "res://modelos/armas/T_Guns_Batch1_"
	var m := StandardMaterial3D.new()
	var color := load(BASE + "BaseColor.png") as Texture2D
	if color != null:
		m.albedo_texture = color
	var normal := load(BASE + "Normal.png") as Texture2D
	if normal != null:
		m.normal_enabled = true
		m.normal_texture = normal
	var orm := load(BASE + "ORM.png") as Texture2D
	if orm != null:
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.5
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic_specular = 0.6
	# el emisivo queda apagado: cubre casi toda la pieza y tinta el arma
	m.emission_enabled = false
	return m


func _caja(n: Node, acum: Transform3D) -> Variant:
	var aqui := acum
	if n is Node3D:
		aqui = acum * (n as Node3D).transform
	var total = null
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		total = aqui * (n as MeshInstance3D).get_aabb()
	for h in n.get_children():
		var sub = _caja(h, aqui)
		if sub == null:
			continue
		total = sub if total == null else (total as AABB).merge(sub)
	return total


func _pintar(n: Node) -> void:
	if n is MeshInstance3D:
		n.material_override = material
	for h in n.get_children():
		_pintar(h)


# ===========================================================================
#  PUBLICO
# ===========================================================================
func mostrar_arma(indice: int) -> void:
	arma_actual = clampi(indice, 0, ARMAS.size() - 1)
	for i in range(piezas.size()):
		if piezas[i] != null:
			piezas[i].visible = (i == arma_actual)
	dos_manos = ARMAS[arma_actual]["dos"]
	# sacarla: entra desde abajo en vez de aparecer de golpe
	objetivo_pos += Vector3(0.0, -0.16, 0.07)
	objetivo_rot += Vector3(-16.0, 0.0, 0.0)


func atacar() -> void:
	## Lo que se ve al atacar. Un arma de fuego retrocede; un puño o un
	## cuchillo salen hacia delante. Antes los dos usaban la patada del
	## arma de fuego, asi que al pegar el brazo se iba hacia atras, que
	## es justo lo contrario de lo que hace un golpe.
	if arma_actual < ARMAS.size() and ARMAS[arma_actual].has("sup_golpe"):
		_golpear(ARMAS[arma_actual])
	else:
		patada()


func _golpear(d: Dictionary) -> void:
	var izquierda: bool = bool(d.get("alterna", false)) and turno_izq
	if bool(d.get("alterna", false)):
		turno_izq = not turno_izq
	var cual := "golpe_izq" if izquierda else "golpe_der"
	# Rapido al salir y mas lento al volver: asi el golpe tiene chasquido
	# y la vuelta a la guardia no se lee como un segundo golpe.
	var t := create_tween()
	t.tween_property(self, cual, 1.0, 0.06).set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	t.tween_property(self, cual, 0.0, 0.17).set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_IN_OUT)
	# Y el cuerpo acompaña: un empujon corto hacia delante, no un
	# retroceso.
	var lado := 1.0 if izquierda else -1.0
	objetivo_pos += Vector3(0.022 * lado, -0.018, -0.085)
	objetivo_rot += Vector3(-3.5, 2.5 * lado, 4.5 * lado)


func patada() -> void:
	## Retroceso: el arma salta hacia atras y arriba. Se mete en el
	## objetivo del muelle, asi que sale y vuelve sola con peso.
	if recargando or arma_actual >= ARMAS.size():
		return
	var d: Dictionary = ARMAS[arma_actual]
	var fuerza: float = d["patada"]
	var giro: float = d["sacudida"]
	objetivo_pos += Vector3(randf_range(-0.004, 0.004), fuerza * 0.3, fuerza)
	objetivo_rot += Vector3(-giro, randf_range(-giro, giro) * 0.3, randf_range(-1.0, 1.0))


func recargar() -> void:
	if recargando or arma_actual < 2:
		return
	recargando = true
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "recarga")
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(self, "objetivo_pos", Vector3(-0.03, -0.11, 0.05), 0.22) \
		.set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "objetivo_rot", Vector3(26.0, -14.0, 0.0), 0.22)
	t.tween_interval(0.2)
	t.tween_property(self, "objetivo_pos", Vector3(0.0, -0.16, 0.02), 0.09) \
		.set_ease(Tween.EASE_IN)
	t.tween_interval(0.12)
	t.tween_property(self, "objetivo_pos", Vector3.ZERO, 0.25).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(self, "objetivo_rot", Vector3.ZERO, 0.25)
	await t.finished
	recargando = false


func inspeccionar() -> void:
	if recargando:
		return
	recargando = true
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(self, "objetivo_pos", Vector3(-0.05, 0.03, 0.10), 0.3) \
		.set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "objetivo_rot", Vector3(10.0, 55.0, -18.0), 0.3)
	t.tween_interval(0.25)
	t.tween_property(self, "objetivo_pos", Vector3.ZERO, 0.3).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(self, "objetivo_rot", Vector3.ZERO, 0.3)
	await t.finished
	recargando = false


func ocupado() -> bool:
	return recargando
