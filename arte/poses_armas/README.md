# Poses de agarre por arma

Fuente editable: `agarres_fps.blend`, Blender 5.2.3. Cambia de escena en la
barra superior: `01_Puno`, `02_Cuchillo`, `03_Pistola`, `04_Escopeta` y
`05_Ametralladora`. Cada una tiene su rig, su acción `Agarre_<arma>` y el modelo
de referencia correspondiente. Las mallas comparten datos para reducir el tamaño.

Para retocar: selecciona `Rig_<arma>`, entra en Pose Mode, modifica la acción y
guarda las claves del fotograma 1. Los objetos `Referencia_<arma>` establecen el
anclaje del arma. El apoyo izquierdo se obtiene de la pose de `hand.L`.

Desde la raíz del proyecto (ajustar la ruta de los ejecutables):

```powershell
blender --background arte/poses_armas/agarres_fps.blend --python arte/poses_armas/exportar_poses.py
godot --headless --path . --script herramientas/poses/generar_biblioteca.gd
godot --headless --path . --script tests/probar_agarres.gd
```

El exportador lee las acciones guardadas, convierte los espacios de reposo y
genera `agarres.json`. Godot crea `animaciones/agarres_fps.tres`, una
AnimationLibrary nativa con 38 pistas de rotación por pose y metadatos de anclaje.
La carpeta de autoría está excluida de la importación automática mediante
`.gdignore`; el juego solo necesita la biblioteca y los modelos.

`SMG_Compacta.glb` es un modelo sencillo creado para este ajuste. Sustituye en
el visor al recurso `Gun_SMG_Ammo.fbx`, que representa un cargador. El archivo
original y los modelos compartidos se conservan. La escopeta sigue utilizando
el modelo de rifle que ya empleaba el proyecto. El filtro antiphishing reutiliza
la pose de pistola mediante el arsenal existente.

Las poses son ajustes artísticos sobre la malla y los pesos originales. No
constituyen una certificación de anatomía perfecta ni una nueva animación de
recarga con extracción del cargador; esa secuencia procedural se conserva.
