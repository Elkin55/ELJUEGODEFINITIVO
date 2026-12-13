<!-- BEGIN:godot-mcp -->
## Godot (managed by godot-mcp; edit outside these markers)

- This is a Godot 4.7 project. Your training data may be older: use Godot 4 APIs and GDScript 2.0 syntax, never Godot 3.
- Use the `godot_*` MCP tools. Start with `godot_status`, then `godot_project_info` for the main scene, autoloads and input actions.
- Change scenes with the scene/node tools, not by hand-editing `.tscn` text. If the editor is open, edits there are undoable; save with `godot_scene_save`.
- Don't edit `.godot/` (generated cache). Keep `*.uid` and `*.import` files next to their resources when moving files.
- Check your work: `godot_run_start` (mode "process"), then `godot_run_output` with level "error".
<!-- END:godot-mcp -->

## Reglas Definitivas del Equipo (Git, Ramas y Godot 4.7)

Todo agente que trabaje en este repositorio **DEBE** cumplir estrictamente estas reglas para evitar conflictos de merge, corrupción de escenas y pérdida de trabajo entre los 3 integrantes (**Elkin**, **Richard** y **Adolfo**):

### 1. Escenas `.tscn` y Composición por Subescenas
- **Prohibido editar el mismo archivo `.tscn` en paralelo entre ramas.** Godot renumera IDs internos (`ext_resource`, `sub_resource`) y resolver conflictos manualmente suele corromper la escena.
- **Usar siempre composición por subescenas:** si se crea un enemigo, prop o módulo nuevo, debe ir en su propia escena independiente (por ejemplo, `escenas/Enemigo_Jefe.tscn`, `escenas/Enemigo_Tanque.tscn`). Solo el responsable del nivel la instancia dentro de `escenas/Nivel_Arena.tscn` o `escenas/Nivel_Sala.tscn`.

### 2. Archivos Binarios `.glb` y Propiedad de Escenarios
- **Git NO puede fusionar archivos `.glb` (son binarios de Blender).** Jamás se debe modificar el mismo `.glb` en dos ramas simultáneas porque un merge pisa el trabajo del otro.
- **Propiedad estricta por escenario:**
  - `modelos/Zona1_SalaServidores.glb` y `escenas/Nivel_Sala.tscn` (modo 3ra persona, servidor, cinta eléctrica, compuertas) → **Adolfo**.
  - `modelos/Zona2_ArenaCombate.glb` y `escenas/Nivel_Arena.tscn` (modo 1ra persona, nivel malware, mapa y escaleras) → **Elkin**.
  - **Archivos globales de escenario/colisión** (`Escenario_FirewallFisico.glb` y `scripts/post_import_colision.gd`): solo **una persona a la vez** puede modificarlos; se deben integrar primero en `main` y el resto debe hacer `git pull` antes de continuar.

### 3. Coordinación de `project.godot`
- **No editar `project.godot` en dos ramas a la vez.** Ahí viven el `InputMap`, los `Autoloads` (como `Opciones`), las capas de física y los plugins (`addons/godot_mcp`).
- Antes de modificar `project.godot` (por ejemplo, agregar teclas o un autoload nuevo), **avisar/confirmar con el usuario** y subir ese cambio en un PR corto a `main` cuanto antes para que los demás hagan `git pull`.

### 4. Higiene de Git y Godot
- **Cerrar Godot antes de cambiar de rama o actualizar:** antes de `git checkout`, `git switch`, `git pull` o `git merge`, recordar/verificar que el editor de Godot esté cerrado para evitar que sobrescriba archivos `.tscn`/`.uid` o mantenga referencias viejas en memoria.
- **Incluir siempre `.uid` y `.import` en el commit:** todo script `.gd`, escena o recurso (`.glb`, `.fbx`, `.png`, audio) nuevo debe versionarse junto a su `.uid` y/o `.import` correspondiente. Nunca ignorar ni eliminar `.uid` o `.import` de archivos activos.
- **Misma versión exacta de Godot 4.7:** usar estrictamente la misma compilación de Godot 4.7 en todo el equipo para evitar reescrituras innecesarias de metadatos en `.tscn` e `.import`.
- **Assets pesados y Git LFS:** el repo contiene modelos y texturas pesadas (como `modelos/Robot.glb`, `modelos/Jugador.glb` y texturas PNG de ~10 MB). Evitar duplicar o reescribir binarios pesados sin necesidad y priorizar **Git LFS** (`*.glb`, `*.fbx`, `*.png`, `*.wav`, `*.ogg`) para no inflar el historial ni superar el límite de 100 MB de GitHub.

### 5. Escenas Activas Oficiales vs. Archivos Legacy/Prueba
Respetar la separación oficial entre ambos modos y no editar escenas equivocadas:
- **Modo 01 — 3ra Persona (Sala de Servidores / Paquetes):** `escenas/Nivel_Sala.tscn`, `escenas/Jugador.tscn`, `escenas/Hud.tscn`, `escenas/Enemigo.tscn`.
- **Modo 02 — 1ra Persona (Zona de Combate / Malware):** `escenas/Nivel_Arena.tscn`, `escenas/JugadorFPS.tscn`, `escenas/HudFPS.tscn`, `escenas/Enemigo_Killer.tscn`, `escenas/Enemigo_Tirador.tscn`.
- **Archivos de prueba/legacy (`node_3d.tscn`, `node_3d.gd`, `area_3d.gd`):** no trabajar sobre ellos ni referenciarlos como escenas oficiales sin confirmación explícita del usuario.

### 6. Verificación Antes de Editar
- Trabajar en ramas cortas por funcionalidad (`feat/...`, `fix/...`) saliendo de `main`.
- Si una tarea requiere modificar un archivo compartido (`project.godot`, niveles `.tscn`, `.glb` o `scripts/post_import_colision.gd`) o un archivo del área de otro integrante, **detenerse y confirmar con el usuario antes de editarlo**.

### 7. Profundidad de la argumentación técnica y los informes

Cuando el usuario solicite argumentación técnica o un informe, explicar **cómo está implementado cada componente y por qué se tomaron esas decisiones**, con evidencia del código y las escenas del proyecto. No basta con describir su función general, por ejemplo: «Se implementó una cámara que sigue al jugador».

Para cada componente documentado, desarrollar los puntos que correspondan:

- Qué nodos, escenas, scripts y recursos lo componen, indicando sus nombres y rutas reales.
- Cómo se relacionan jerárquicamente y cómo se comunican mediante referencias, señales, métodos y autoloads.
- Qué parámetros controlan su comportamiento, sus valores relevantes y el efecto de modificarlos.
- Qué funciones de GDScript implementan el comportamiento, cuándo se ejecutan y cómo modifican el estado, la posición o la rotación.
- Qué algoritmos o mecanismos se utilizan, cómo funcionan y por qué se eligieron.
- Cómo se resuelven las restricciones y los casos relevantes del componente, como colisiones, límites, interrupciones o sincronización.
- Cómo se comprueba el resultado durante la ejecución: escenario, acciones realizadas, resultado esperado, resultado observado y evidencia disponible.

En el caso de la cámara, explicar los nodos y su jerarquía, los parámetros de seguimiento y giro, las funciones que modifican posición y rotación, la interpolación que suaviza el movimiento, el mecanismo que evita atravesar paredes y obstáculos y la comprobación en ejecución. Aplicar una profundidad equivalente a los demás componentes según su naturaleza.

Describir únicamente lo que existe en la implementación revisada. Distinguir entre inspección del código, comprobaciones ejecutadas, resultados observados y validaciones pendientes. Si un mecanismo no está implementado o no se ha comprobado, indicarlo expresamente; no inventar funciones, valores, pruebas ni evidencias para completar el informe.

### 8. Mensajes de commit como respaldo técnico del trabajo

Cuando el usuario autorice crear commits, redactar sus mensajes con el mismo criterio de precisión técnica para que el historial permita reconstruir qué se hizo, por qué y cómo se verificó. Esta regla define el contenido del mensaje; no autoriza por sí sola a hacer commits o push.

- Usar un título breve con tipo, área y cambio concreto, por ejemplo: `fix(camara): suavizar el giro y limitar la inclinación`.
- Añadir un cuerpo con el problema o propósito, el comportamiento anterior y el resultante cuando corresponda.
- Identificar los archivos, nodos, funciones y parámetros relevantes que cambiaron y explicar el mecanismo implementado y el motivo de la decisión.
- Registrar las comprobaciones realmente realizadas y su resultado. Si solo cambió documentación, indicar la revisión documental; no atribuir pruebas de ejecución que no se hicieron.
- Indicar limitaciones, riesgos o validaciones pendientes cuando existan.
- Ajustar el detalle al alcance real del cambio: evitar mensajes genéricos como «mejoras» o «arreglos», así como listas de archivos sin explicación técnica.

Usar esta estructura para el cuerpo, omitiendo los apartados que no correspondan:

```text
Motivo:
Problema concreto o necesidad que resuelve el cambio.

Implementación:
Archivos y componentes modificados, funciones o parámetros relevantes,
mecanismo aplicado y razones de la decisión.

Verificación:
Comprobaciones realizadas y resultados observados, o validación pendiente.

Limitaciones o pendientes:
Aspectos relevantes que todavía requieren atención, si existen.
```
