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

## Cuanto cierra cada falange de cada dedo, en grados. No es un numero
## para todos: el indice se queda casi recto sobre el gatillo y el resto
## cierra en abanico, un poco mas cada dedo hacia el menique.
const CIERRE := {
	"f_index": Vector3(16.0, 34.0, 20.0),
	"f_middle": Vector3(68.0, 82.0, 52.0),
	"f_ring": Vector3(74.0, 86.0, 56.0),
	"f_pinky": Vector3(78.0, 88.0, 58.0),
}
## El pulgar no se enrolla: se tumba a lo largo del arma, asi que solo
## lleva una curva minima en sus dos ultimas falanges.
const CIERRE_PULGAR := Vector3(0.0, 14.0, 10.0)

## Cada arma: geometria, postura del brazo derecho y donde agarra la
## izquierda. Las direcciones van en coordenadas de camara
## (x derecha, y arriba, z hacia atras; -z es "al frente").
const ARMAS := [
	{   # 0 PUNO
		"escena": "", "largo": 0.0, "agarre": 0.0, "alza": 0.0,
		"sup": Vector3(0.30, -0.50, -0.81), "inf": Vector3(0.10, -0.18, -0.98),
		"mano": Vector3(0.0, 0.0, -90.0),
		"dos": false, "toma": Vector3.ZERO,
		"patada": 0.045, "sacudida": 2.2,
	},
	{   # 1 CUCHILLO
		"escena": "", "largo": 0.0, "agarre": 0.0, "alza": 0.0,
		"sup": Vector3(0.26, -0.52, -0.81), "inf": Vector3(0.08, -0.16, -0.98),
		"mano": Vector3(0.0, 0.0, -90.0),
		"dos": false, "toma": Vector3.ZERO,
		"patada": 0.035, "sacudida": 1.8,
	},
	{   # 2 PISTOLA
		"escena": "res://modelos/armas/Gun_Pistol.fbx",
		"largo": 0.20, "agarre": 0.16, "alza": 0.30,
		"sup": Vector3(0.22, -0.52, -0.82), "inf": Vector3(0.05, -0.13, -0.99),
		"mano": Vector3(0.0, 0.0, -90.0),
		"dos": false, "toma": Vector3.ZERO,
		"patada": 0.050, "sacudida": 2.6,
	},
	{   # 3 ESCOPETA (modelo de rifle)
		"escena": "res://modelos/armas/Gun_Rifle.fbx",
		"largo": 0.50, "agarre": 0.40, "alza": 0.26,
		"sup": Vector3(0.24, -0.56, -0.79), "inf": Vector3(0.06, -0.15, -0.99),
		"mano": Vector3(0.0, 0.0, -90.0),
		"dos": true, "toma": Vector3(0.11, 0.025, -0.19),
		"patada": 0.095, "sacudida": 5.0,
	},
	{   # 4 AMETRALLADORA (modelo SMG)
		"escena": "res://modelos/armas/Gun_SMG_Ammo.fbx",
		"largo": 0.38, "agarre": 0.34, "alza": 0.26,
		"sup": Vector3(0.23, -0.55, -0.80), "inf": Vector3(0.06, -0.14, -0.99),
		"mano": Vector3(0.0, 0.0, -90.0),
		"dos": true, "toma": Vector3(0.11, 0.025, -0.14),
		"patada": 0.028, "sacudida": 1.6,
	},
]

@export_group("Colocacion")
@export var modelo: Node3D
@export var sitio_hombro := Vector3(0.17, -0.115, 0.25)
@export var giro_brazos := Vector3(0.0, 180.0, 0.0)   ## el rig mira al +Z
@export var codo_der := Vector3(0.9, -0.8, 0.5)       ## hacia donde abre el codo
@export var codo_izq := Vector3(-0.9, -0.8, 0.4)

@export_group("Dedos")
@export var fuerza_cierre := 1.0      ## escala global sobre la tabla CIERRE
@export var eje_dedos := Vector3(0.0, 0.0, 1.0)
@export var signo_dedos := 1.0
@export var signo_pulgar := -1.0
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
@export var invertir_canon := false

var esqueleto: Skeleton3D
var ejes_cierre := {}        ## eje de cierre medido, por hueso
var soporte: Node3D          ## nodo que lleva el arma, pegado a la mano
var piezas: Array = []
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


# ===========================================================================
#  CUADRO A CUADRO
# ===========================================================================
func _process(p: float) -> void:
	if esqueleto == null:
		return
	var d: Dictionary = ARMAS[arma_actual] if arma_actual < ARMAS.size() else ARMAS[0]

	_mover_viewmodel(p)

	# 1. brazo derecho: pose fija del arma + dedos cerrados
	_apuntar(BRAZO_SUP + "R", d["sup"])
	_apuntar(BRAZO_INF + "R", d["inf"])
	_orientar_muneca("R", caida_empunadura + ajuste_mano.x)
	_cerrar_mano("R", 1.0)

	# 2. el arma ya esta colgada de la mano: se actualiza su sitio
	_colocar_arma()

	# 3. y solo ahora la izquierda, que va al arma (nunca antes: si no,
	#    agarra donde el arma estaba el cuadro anterior)
	if dos_manos:
		_agarrar_con_izquierda(d)
		_cerrar_mano("L", -1.0)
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


func _orientar_muneca(lado: String, rake: float) -> void:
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
		* Basis(Vector3.FORWARD, deg_to_rad(giro_palma * espejo))

	# de mundo al espacio del esqueleto, y de ahi a local del padre
	var en_esqueleto: Basis = esqueleto.global_transform.basis.inverse() * deseada
	var padre := esqueleto.get_bone_parent(i)
	var base_padre := Basis()
	if padre >= 0:
		base_padre = esqueleto.get_bone_global_pose(padre).basis
	var local: Basis = base_padre.inverse() * en_esqueleto
	esqueleto.set_bone_pose_rotation(i, local.orthonormalized().get_rotation_quaternion())


func _agarrar_con_izquierda(d: Dictionary) -> void:
	## IK de dos huesos para la mano izquierda, apuntando al guardamanos
	## del arma. El resultado se aplica como DIRECCIONES locales, no como
	## poses globales: misma pose, sin romper el deformado.
	var i_sup := esqueleto.find_bone(BRAZO_SUP + "L")
	var i_inf := esqueleto.find_bone(BRAZO_INF + "L")
	var i_man := esqueleto.find_bone(HUESO_MANO + "L")
	if i_sup < 0 or i_inf < 0 or i_man < 0 or soporte == null:
		return

	# punto del arma donde agarra la izquierda, en mundo
	var toma: Vector3 = soporte.global_transform * ((d["toma"] as Vector3) + ajuste_toma)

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

	var dir_sup := dir.rotated(eje, -acos(coseno))
	var codo := hombro + dir_sup * l1
	var dir_inf := (toma - codo).normalized()

	# de mundo a coordenadas de camara, que es lo que come _apuntar
	var a_camara := global_transform.basis.inverse()
	_apuntar(BRAZO_SUP + "L", a_camara * dir_sup)
	_apuntar(BRAZO_INF + "L", a_camara * dir_inf)
	_orientar_muneca("L", caida_empunadura * 0.4)


func _guardar_izquierda() -> void:
	## Con un arma de una mano el brazo izquierdo sobra: se encoge y
	## desaparece en vez de quedarse cruzando la pantalla.
	var i := esqueleto.find_bone(BRAZO_SUP + "L")
	if i >= 0:
		esqueleto.set_bone_pose_scale(i, Vector3.ONE * 0.001)


func _cerrar_mano(lado: String, signo: float) -> void:
	if lado == "L":
		var i := esqueleto.find_bone(BRAZO_SUP + "L")
		if i >= 0:
			esqueleto.set_bone_pose_scale(i, Vector3.ONE)
	for dedo in DEDOS:
		var angulos: Vector3 = CIERRE[dedo]
		for falange in range(1, 4):
			_curvar("%s.0%d.%s" % [dedo, falange, lado],
				angulos[falange - 1] * fuerza_cierre * signo * signo_dedos)
	# El pulgar no se enrolla: se apunta a lo largo del arma y se le deja
	# una curva minima. Enrollado parece que agarra un palo, no un arma.
	_apuntar("%s.01.%s" % [PULGAR, lado],
		Vector3(0.12 * (1.0 if lado == "R" else -1.0), -0.18, -0.98))
	for falange in range(2, 4):
		_curvar("%s.0%d.%s" % [PULGAR, falange, lado],
			CIERRE_PULGAR[falange - 1] * signo * signo_pulgar)


func _curvar(hueso: String, grados: float) -> void:
	var i := esqueleto.find_bone(hueso)
	if i < 0:
		return
	var reposo := esqueleto.get_bone_rest(i).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(
		i, reposo * Quaternion(_eje_cierre(i), deg_to_rad(grados)))


func _eje_cierre(i: int) -> Vector3:
	## Eje sobre el que cierra un dedo, medido del propio rig.
	##
	## Un dedo se cierra girando sobre el eje que cruza la mano de lado a
	## lado (del menique al indice). Cada rig pone ese eje en un sitio
	## distinto -el anterior lo tenia en Z local y este en X-, asi que en
	## vez de escribir el numero a mano se calcula una vez y se guarda.
	if ejes_cierre.has(i):
		return ejes_cierre[i]
	var eje := eje_dedos.normalized()
	var i_ind := esqueleto.find_bone("f_index.01.R")
	var i_men := esqueleto.find_bone("f_pinky.01.R")
	if i_ind >= 0 and i_men >= 0:
		var cruza: Vector3 = (esqueleto.get_bone_global_rest(i_ind).origin
			- esqueleto.get_bone_global_rest(i_men).origin).normalized()
		var local: Vector3 = esqueleto.get_bone_global_rest(i).basis.inverse() * cruza
		local.y = 0.0     # quitar lo que va a lo largo del hueso
		if local.length() > 0.01:
			eje = local.normalized()
	ejes_cierre[i] = eje
	return eje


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
		if datos["escena"] == "":
			piezas.append(null)
			continue
		var esc: PackedScene = load(datos["escena"])
		if esc == null:
			piezas.append(null)
			continue
		var pieza := esc.instantiate() as Node3D
		soporte.add_child(pieza)
		_encajar(pieza, datos)
		pieza.visible = false
		_pintar(pieza)
		piezas.append(pieza)


func _encajar(pieza: Node3D, datos: Dictionary) -> void:
	## Se mide la caja del modelo, se averigua cual eje es el canon (el
	## mas largo), se gira al frente y se corre el arma para que la
	## empunadura caiga en el origen, que es donde va la mano. Sirve con
	## cualquier FBX que llegue despues sin tocar codigo.
	var caja: Variant = _caja(pieza, Transform3D.IDENTITY)
	if caja == null:
		return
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
		return
	var f: float = float(datos["largo"]) / largo
	var agarre := Vector3(
		girada.position.x + girada.size.x * 0.5,
		girada.position.y + girada.size.y * float(datos["alza"]),
		girada.end.z - largo * float(datos["agarre"]))
	pieza.basis = base.scaled(Vector3.ONE * f)
	pieza.position = -agarre * f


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
