"""Genera el escenario del modo Filtro y lo exporta a modelos/CabinaFiltro.glb.

Se ejecuta DENTRO de Blender (pestana Scripting, o `blender --background
--python tools/cabina_filtro.py`). Probado en Blender 5.3.

Por que un script y no un .blend en el repositorio:

  - Un .blend es binario: git no lo sabe fusionar y dos personas no pueden
    tocar el mapa a la vez sin pisarse, que es justo lo que prohibe la
    regla 2 de AGENTS.md para los .glb.
  - Asi el mapa se lee y se revisa en el diff: se ve que una rampa paso de
    2.6 a 2.0 metros, no "cambio un binario de 2 MB".
  - Es parametrico: para mover una salida se cambia un numero y se vuelve
    a ejecutar, sin abrir Blender a mano ni rehacer el modelado.

El modelo se construye en coordenadas de Blender (Z arriba) y se exporta
con Y arriba, asi que en Godot queda: Blender (x, y, z) -> Godot (x, z, -y).
La cinta, que en Blender avanza hacia -Y, en Godot avanza hacia +Z, o sea
hacia la cabina del operador.

OJO: no toca Zona1_SalaServidores.glb ni ningun otro modelo del equipo.
Escribe un unico archivo nuevo, modelos/CabinaFiltro.glb.
"""

import math
import os

import bpy

# La cabina mira hacia +Y. El operador esta en el origen; todo lo que ve
# esta en Y positiva.
RUTA_GLB = os.path.join("modelos", "CabinaFiltro.glb")

COLORES = {
    "metal": ((0.13, 0.15, 0.19), 0.0),
    "suelo": ((0.20, 0.23, 0.28), 0.0),
    "pared": ((0.10, 0.13, 0.20), 0.0),
    "cinta": ((0.08, 0.09, 0.12), 0.0),
    # Un color por salida. Son los mismos cuatro del HUD
    # (PaqueteFiltro.COLOR_DESTINO): lo que se memoriza es el color.
    "cian": ((0.00, 0.94, 0.82), 1.1),      # arriba  -> red interna
    "rojo": ((1.00, 0.22, 0.34), 1.1),      # abajo   -> incinerador
    "ambar": ((1.00, 0.70, 0.13), 1.1),     # izq     -> cuarentena
    "magenta": ((1.00, 0.18, 0.53), 1.1),   # der     -> cifrado
}

NOMBRE_MATERIAL = {
    "metal": "Metal", "suelo": "Suelo", "pared": "Pared", "cinta": "Cinta",
    "cian": "AcentoCian", "rojo": "AcentoRojo",
    "ambar": "AcentoAmbar", "magenta": "AcentoMag",
}

_materiales = {}


def limpiar():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for bloque in (bpy.data.meshes, bpy.data.materials):
        for dato in list(bloque):
            if dato.users == 0:
                bloque.remove(dato)


def materiales():
    for clave, (color, emision) in COLORES.items():
        mat = bpy.data.materials.new(NOMBRE_MATERIAL[clave])
        mat.use_nodes = True
        # Por bl_idname y no por nombre: en un Blender traducido el nodo
        # se llama "BSDF Principista" y buscarlo por "Principled BSDF"
        # devuelve None.
        bsdf = next(n for n in mat.node_tree.nodes
                    if n.bl_idname == "ShaderNodeBsdfPrincipled")

        def pon(campo, valor):
            if campo in bsdf.inputs:
                bsdf.inputs[campo].default_value = valor

        pon("Base Color", (*color, 1.0))
        pon("Roughness", 0.55)
        pon("Metallic", 0.25)
        if emision > 0.0:
            pon("Emission Color", (*color, 1.0))
            pon("Emission Strength", emision)
        _materiales[clave] = mat


def caja(nombre, centro, tam, clave, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=centro, rotation=rot)
    obj = bpy.context.active_object
    obj.name = nombre
    obj.scale = (tam[0] / 2, tam[1] / 2, tam[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    obj.data.materials.append(_materiales[clave])
    return obj


def cabina():
    """La zona de control. Interior de 3.4 x 3.0 m, con la ventana al frente."""
    caja("Cabina_Suelo", (0, -1.4, -0.06), (3.6, 3.4, 0.12), "suelo")
    caja("Cabina_Techo", (0, -1.4, 2.74), (3.6, 3.4, 0.12), "metal")
    caja("Cabina_ParedIzq", (-1.74, -1.4, 1.35), (0.12, 3.4, 2.7), "pared")
    caja("Cabina_ParedDer", (1.74, -1.4, 1.35), (0.12, 3.4, 2.7), "pared")
    caja("Cabina_ParedAtras", (0, -3.04, 1.35), (3.6, 0.12, 2.7), "pared")

    # El hueco de la ventana queda en x [-0.96, 0.96]. Mas ancho que eso y
    # los cantos se salen del campo de vision: deja de parecer una cabina
    # y pasa a parecer que estas a la intemperie.
    caja("Cabina_Antepecho", (0, 0.24, 0.50), (3.6, 0.22, 1.00), "pared")
    caja("Cabina_Dintel", (0, 0.24, 2.35), (3.6, 0.22, 0.80), "pared")
    caja("Cabina_JambaIzq", (-1.36, 0.24, 1.55), (0.80, 0.22, 0.90), "pared")
    caja("Cabina_JambaDer", (1.36, 0.24, 1.55), (0.80, 0.22, 0.90), "pared")
    caja("Cabina_TiraLuz", (0, 0.12, 1.02), (3.3, 0.04, 0.05), "cian")
    caja("Cabina_MarcoSup", (0, 0.13, 1.97), (2.0, 0.05, 0.06), "cian")
    caja("Cabina_MarcoIzq", (-0.99, 0.13, 1.50), (0.05, 0.05, 0.98), "metal")
    caja("Cabina_MarcoDer", (0.99, 0.13, 1.50), (0.05, 0.05, 0.98), "metal")

    caja("Consola", (0, -0.26, 0.92), (2.6, 0.72, 0.10), "metal")
    caja("Consola_Frente", (0, -0.60, 0.46), (2.6, 0.06, 0.90), "metal")


def nave():
    """La sala de servidores por la que llega la cinta."""
    caja("Nave_Suelo", (0, 8.0, -0.08), (18.0, 20.0, 0.16), "suelo")
    caja("Nave_Techo", (0, 8.0, 5.20), (18.0, 20.0, 0.20), "metal")
    caja("Nave_ParedIzq", (-8.9, 8.0, 2.6), (0.2, 20.0, 5.2), "pared")
    caja("Nave_ParedDer", (8.9, 8.0, 2.6), (0.2, 20.0, 5.2), "pared")
    caja("Nave_ParedFondo", (0, 17.9, 2.6), (18.0, 0.2, 5.2), "pared")

    # Los racks no son decoracion: forman un pasillo que encauza la mirada
    # hacia la cinta. Sin ellos la sala es un vacio y el ojo se pierde.
    for i in range(5):
        y = 4.2 + i * 1.9
        caja("Rack_I_%d" % i, (-3.4, y, 1.25), (1.2, 1.4, 2.5), "metal")
        caja("Rack_D_%d" % i, (3.4, y, 1.25), (1.2, 1.4, 2.5), "metal")
        caja("RackLuz_I_%d" % i, (-2.78, y, 1.7), (0.04, 1.0, 0.06), "cian")
        caja("RackLuz_D_%d" % i, (2.78, y, 1.7), (0.04, 1.0, 0.06), "cian")


def cinta():
    """La cinta viene de frente y muere en el desvio, a 2 m de la ventana.

    La superficie esta a z=1.20 y no mas abajo porque el paquete tiene que
    entrar alto en pantalla: la cabecera se lee desde lejos o no se lee.
    """
    caja("Cinta_Plataforma", (0, 6.8, 1.10), (1.40, 8.40, 0.20), "cinta")
    caja("Cinta_BordeIzq", (-0.76, 6.8, 1.22), (0.08, 8.40, 0.10), "cian")
    caja("Cinta_BordeDer", (0.76, 6.8, 1.22), (0.08, 8.40, 0.10), "cian")
    for i in range(4):
        caja("Cinta_Pata_%d" % i, (0, 3.6 + i * 2.2, 0.50),
             (0.9, 0.16, 1.00), "metal")
    # Portal del fondo: los paquetes aparecen ahi, no de la nada.
    caja("Cinta_Portal_Marco", (0, 11.1, 1.90), (2.40, 0.25, 2.60), "metal")
    caja("Cinta_Portal_Luz", (0, 10.96, 1.90), (1.70, 0.04, 1.90), "cian")


def salidas():
    """Las cuatro bocas, una por flecha del teclado.

    Arriba y abajo son verticales y izquierda y derecha horizontales a
    proposito: con la cinta viniendo de frente, las cuatro direcciones se
    corresponden una a una con las flechas sin que haya que traducir nada.
    """
    caja("Desvio_Mesa", (0, 2.0, 1.10), (1.40, 1.60, 0.20), "cinta")
    caja("Desvio_Marca", (0, 1.22, 1.22), (1.40, 0.06, 0.08), "cian")

    # ARRIBA -> RED INTERNA. El tubo arranca en z=2.1, por encima de la
    # linea del horizonte, para no taparle al operador la vista de la cinta.
    caja("Salida_Arriba_Tubo", (0, 2.0, 3.45), (1.05, 1.05, 2.30), "metal")
    caja("Salida_Arriba_Aro", (0, 2.0, 2.25), (1.30, 1.30, 0.10), "cian")

    # ABAJO -> INCINERADOR
    caja("Salida_Abajo_Foso", (0, 2.0, -0.70), (1.30, 1.30, 1.30), "cinta")
    caja("Salida_Abajo_Aro", (0, 2.0, 0.95), (1.50, 1.50, 0.08), "rojo")

    # IZQUIERDA -> CUARENTENA
    caja("Salida_Izq_Rampa", (-1.85, 2.0, 1.01), (2.00, 1.20, 0.14), "cinta",
         rot=(0, math.radians(6), 0))
    caja("Salida_Izq_Aro", (-1.14, 2.0, 1.17), (0.10, 1.30, 0.42), "ambar")
    caja("Salida_Izq_Boca", (-3.00, 2.0, 1.00), (0.60, 1.60, 1.70), "metal")

    # DERECHA -> CIFRADO
    caja("Salida_Der_Rampa", (1.85, 2.0, 1.01), (2.00, 1.20, 0.14), "cinta",
         rot=(0, math.radians(-6), 0))
    caja("Salida_Der_Aro", (1.14, 2.0, 1.17), (0.10, 1.30, 0.42), "magenta")
    caja("Salida_Der_Boca", (3.00, 2.0, 1.00), (0.60, 1.60, 1.70), "metal")

    # Rotulos de color sobre cada boca, para aprender el mapa de un vistazo.
    caja("Rotulo_Arriba", (0.00, 2.30, 2.62), (1.30, 0.08, 0.34), "cian")
    caja("Rotulo_Abajo", (0.00, 2.72, 0.46), (1.30, 0.08, 0.30), "rojo")
    caja("Rotulo_Izq", (-3.00, 2.76, 1.90), (1.50, 0.08, 0.34), "ambar")
    caja("Rotulo_Der", (3.00, 2.76, 1.90), (1.50, 0.08, 0.34), "magenta")


def exportar(raiz_proyecto):
    destino = os.path.join(raiz_proyecto, RUTA_GLB)
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=destino,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )
    return destino


def construir(raiz_proyecto):
    limpiar()
    materiales()
    cabina()
    nave()
    cinta()
    salidas()
    return exportar(raiz_proyecto)


if __name__ == "__main__":
    # Ajusta la ruta si tu copia del repositorio esta en otro sitio.
    RAIZ = os.path.expanduser(os.path.join("~", "Documents", "juegp"))
    print("escrito:", construir(RAIZ))
