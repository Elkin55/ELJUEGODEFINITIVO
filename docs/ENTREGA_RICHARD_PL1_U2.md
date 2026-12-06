# Entrega de Richard — bots, colisiones y combate v2

Fecha de verificación: **6 de diciembre de 2026**. Motor: **Godot 4.7.2 stable**.

Versión para compartir en un solo archivo: [descargar Word con las ocho imágenes incrustadas](ENTREGA_RICHARD_PL1_U2.docx).

Rama: `feat/ia-avanzada-armas-v2`, creada desde `origin/main` en `7657ca4` después de actualizar el repositorio. La implementación v1 de bots, tanque y armas ya estaba incorporada en `main`.

## Abrir y probar

1. Importar el `project.godot` de esta copia del repositorio en Godot 4.7.2.
2. Abrir **`res://escenas/richard/Nivel_Richard_IA.tscn`**.
3. Pulsar **F6**, que ejecuta esta escena. F5 ejecuta el recorrido principal del equipo y no selecciona automáticamente esta variante.
4. Esperar aproximadamente 4,5 segundos: comienza la primera oleada. Se completan cinco oleadas y después aparece el jefe.

La escena reutiliza el escenario, el jugador FPS, el arsenal, la cámara y el HUD del proyecto. El director, los bots v2 y la presentación de mejoras/jefe son componentes de Richard. Esta entrega no está conectada todavía al menú principal.

| Control | Acción |
| --- | --- |
| WASD y ratón | Moverse y mirar |
| Espacio | Saltar |
| 1–5 o rueda del ratón | Seleccionar arma |
| Clic izquierdo / derecho | Ataque principal / secundario del arma |
| Q con cuchillo | Lanzar el cuchillo |
| U | Comprar el siguiente nivel del arma seleccionada |
| F | Activar sobrecarga temporal del arsenal |
| Esc | Liberar el ratón / controles de pausa existentes |

Las mejoras requieren créditos obtenidos al eliminar enemigos. Al iniciar directamente con F6, el saldo inicial es cero: las tres bajas de la primera oleada permiten comprar la primera mejora de 60 créditos. El saldo pertenece al autoload `Creditos` existente y dura la sesión; las mejoras de armas duran el intento actual.

## Qué se implementó y verificó

| Pendiente de Richard | Resultado |
| --- | --- |
| Balance de Killer, Tirador y Tanque | Parámetros diferenciados, crecimiento por oleada y pruebas de las cinco rondas. Pendiente de ajuste subjetivo con jugadores. |
| Cuerpo, cabeza y señales del Tanque | Cápsula física y esfera de impacto separadas; alineación con el modelo; comprobaciones con rayos y capturas del editor. |
| IA avanzada | `NavigationAgent3D`, destinos de flanqueo, búsqueda de cobertura y enlaces de salto. |
| Armas con créditos | Tres niveles por arma y sobrecarga temporal; cobro validado y protección contra acumulación de multiplicadores. |
| Miniboss | Tres fases, proyectiles, ataque de área anunciado, barra de vida y victoria condicionada a su muerte. |
| Evidencia y explicación técnica | Ocho capturas PNG, cuatro registros de pruebas y texto técnico en esta guía. |
| Ajuste visual de la arena, solicitado después de la entrega inicial | Materiales de aspecto industrial e iluminación neutra en la arena oficial y en la variante de Richard. |

El sistema de cámara FPS ya existente se reutiliza y se comprobó activo. Los nuevos bots usan `AnimationPlayer` con los estados `Idle`, `Correr`, `Atacar`, `Impacto`, `Cubrirse` y `Muerte`, con mezcla de 0,12 s. Son animaciones del pivote del modelo; no se presentan como un nuevo conjunto de animaciones esqueléticas. El controlador de tercera persona y el `AnimationTree` del personaje de Adolfo pertenecen a su implementación.

## Balance y progresión

Valores base, antes de aplicar el crecimiento de cada ronda:

| Enemigo | Vida | Velocidad | Daño por ataque/proyectil | Intervalo base | Créditos por baja |
| --- | ---: | ---: | ---: | ---: | ---: |
| Killer | 90 | 5,2 | 10 | 1,8 s | 20 |
| Tirador | 75 | 4,0 | 9 | 2,4 s | 25 |
| Tanque | 220 | 3,2 | 18 | 2,4 s | 40 |
| Jefe | 900 | 3,6 | 18; pulso: 28 | 3,2 s inicialmente | 200 |

Las cinco oleadas generan **3, 5, 7, 9 y 11 enemigos**. El Tirador aparece desde la segunda y el Tanque desde la tercera. Por cada ronda posterior a la primera se añade, respecto al valor base, 12 % de vida, 3,5 % de velocidad y 6 % de daño. Los valores de vida y daño se redondean a enteros.

El Tanque conserva las resistencias de v1: reducción del empuje del 70 %, reducción del aturdimiento del 65 % y umbral de interrupción de 18 puntos de daño. Cada baja paga una sola vez aunque se reciba una notificación repetida. Tras las cinco oleadas aparece el jefe; la victoria se emite después de su muerte.

Las mejoras cuestan **60, 110 y 180 créditos**. Cada nivel añade 20 % del daño base y reduce la dispersión multiplicándola por 0,82. La sobrecarga cuesta **25 créditos**, dura **5 s**, multiplica el daño por 1,25 y el intervalo entre disparos por 0,65. Su reutilización se permite 13 s después de activarla: 5 s activa y 8 s adicionales de espera. Al terminar se restauran los valores correspondientes a las mejoras compradas.

## Colisiones, detección y navegación

El Tanque tiene un `CharacterBody3D` con una cápsula de radio **0,52 m** y altura **1,763 m**, centrada a **0,8815 m** sobre su origen. El modelo mide **2,15 m**. La cápsula se limita al torso para dejar expuesta la zona de impacto crítico. El `Area3D` de cabeza utiliza una esfera de radio **0,35 m**, ubicada a partir de los huesos de cabeza del modelo; acompaña el giro y la animación del pivote.

| Elemento | Capa (valor) | Máscara (valor) | Función |
| --- | ---: | ---: | --- |
| Cuerpo del bot | 2 | 3 | Chocar con capas 1 y 2: escenario/jugador y enemigos |
| Cabeza del bot | 2 | 0 | Recibir consultas de rayos que incluyan áreas |
| Jugador en la variante | 1 | 3 | Colisionar con el escenario y los bots |
| `ZonaPulso` del jefe | 0 | 1 | Detectar cuerpos de la capa 1 y filtrar el grupo `jugador` |

La cabeza es una zona pasiva de impacto: no necesita `body_entered` para recibir disparos. `ZonaPulso`, en cambio, conecta `body_entered` y `body_exited` para mantener la lista de posibles víctimas. Al morir un enemigo, se desactivan sus colisiones de cuerpo y cabeza y se cancelan los ataques pendientes.

`NavigationAgent3D.link_reached` está conectado a `_on_enlace`; al alcanzar un enlace de salto, el bot aplica velocidad vertical y continúa con física real. El agente calcula la ruta; el desplazamiento conserva `CharacterBody3D`, gravedad y colisiones. La búsqueda de cobertura comprueba tanto la existencia de un camino como la ocultación respecto al jugador. Cuando no hay visión se utiliza el último punto observado.

**Dependencia del trabajo de Elkin:** el `main` utilizado no incluía un NavMesh oficial conectado a toda la arena. La variante genera uno de prueba a partir de los cuerpos estáticos y añade cuatro enlaces de salto para la plataforma central. Si encuentra una región de navegación existente con polígonos, la reutiliza. Esto permite probar los bots ahora; la incorporación al nivel oficial y la validación con las rampas/NavMesh definitivos de Elkin siguen siendo un paso de integración del equipo.

## Jefe por fases

1. **Fase 1:** vida superior a 600; lanza un proyectil por ataque.
2. **Fase 2:** vida entre 301 y 600; lanza tres proyectiles en abanico.
3. **Fase 3:** vida de 300 o menos; a corta distancia prepara un pulso de radio 5 m, anunciado durante 1,15 s por un anillo visible. A distancia utiliza el abanico de proyectiles.

Salir del área durante el aviso permite evitar el pulso. También se comprueba la línea de visión antes de aplicar daño. Una muerte o interrupción válida cancela el ataque anunciado. Las señales `fase_cambiada`, `vida_jefe_cambiada` y `ataque_anunciado` actualizan el HUD.

## Pruebas guardadas

Las pruebas se ejecutaron con Godot 4.7.2. **176 comprobaciones correctas, cero fallos** en los cuatro registros siguientes:

| Registro | Comprobaciones | Alcance |
| --- | ---: | --- |
| [pruebas_v2.log](evidencias_richard/pruebas_v2.log) | 138 | Rayos a cabeza/torso, estados, obstáculos, cobertura, fases, área de daño, economía y balance de cinco oleadas |
| [integracion.log](evidencias_richard/integracion.log) | 13 | Arena real, cámara, cuatro rutas, subida física de Killer y Tanque a la plataforma, HUD, oleadas y victoria |
| [regresion_bots.log](evidencias_richard/regresion_bots.log) | 12 | Percepción, memoria, obstáculos, ataques interrumpidos y disparos del sistema existente |
| [regresion_armas.log](evidencias_richard/regresion_armas.log) | 13 | Tanque, resistencias, disparo secundario y generación de oleadas existentes |

La prueba de integración acelera las esperas entre apariciones y aplica daño por código para recorrer las cinco rondas. El recorrido de los bots utiliza física real. Estos resultados verifican funcionamiento técnico; no sustituyen una sesión de juego del grupo para valorar dificultad, diversión y duración.

Para repetirlas desde la raíz del repositorio, sustituir `godot` por la ruta al ejecutable si no está en PATH:

```powershell
godot --headless --path . --script res://tests/probar_richard_v2.gd --fixed-fps 60
godot --headless --path . --script res://tests/probar_integracion_richard.gd --fixed-fps 60
godot --headless --path . --script res://tests/probar_bots_fps.gd --fixed-fps 60
godot --headless --path . --script res://tests/probar_tanque_armas.gd --fixed-fps 60
```

En la importación inicial aparecieron referencias de los FBX originales a texturas `Character_Monster_*.png` ausentes en el repositorio. Los bots aplican sus materiales durante la ejecución; las pruebas indicadas terminaron sin errores de ejecución. La recuperación de esas texturas originales es un pendiente de recursos gráficos, independiente de estas comprobaciones.

## Capturas para insertar en el documento

Las figuras 01–03 corresponden a las pruebas anteriores al ajuste visual; documentan las mecánicas con colisiones visibles. Las figuras **07–08 muestran el aspecto actual del mapa**, sin superposición de colisiones.

Las capturas 04–06 son del editor real de Godot. Las capturas 01–03 son de una ejecución controlada con colisiones visibles y parámetros preparados para mostrar cada función. La 03 utiliza un saldo de prueba de 200 créditos; después de comprar una mejora y una sobrecarga quedan 115. No son fotografías de una sesión de aula ni prueba de que una persona haya superado las cinco oleadas.

Si solo se utilizan cuatro imágenes, se recomiendan **04, 06, 02 y 03**. Los siguientes textos pueden usarse como pies de figura:

**Figura 1. Verificación del Tanque durante la ejecución.** Se muestran las formas de colisión, la jerarquía consultada en ejecución y el estado de conexión de las señales del módulo.

![Tanque en ejecución con colisiones](evidencias_richard/01_tanque_colisiones_senales.png)

**Figura 2. Ataque anunciado del jefe en su tercera fase.** El anillo delimita la zona del pulso y el HUD comunica el peligro antes de aplicar daño.

![Jefe en fase tres](evidencias_richard/02_jefe_fase3_pulso.png)

**Figura 3. Mejora de armas mediante créditos.** Demostración controlada de una mejora comprada y una sobrecarga activa; el HUD muestra el nivel, el saldo restante y la duración del efecto.

![Mejoras con créditos](evidencias_richard/03_armas_creditos.png)

**Figura 4. Cuerpo físico del Tanque en el editor.** El árbol de nodos y el inspector muestran `CollisionShape3D` con `CapsuleShape3D`, radio de 0,52 m y altura de 1,763 m.

![Colisión de cuerpo en el editor](evidencias_richard/04_editor_tanque_cuerpo.png)

**Figura 5. Zona de impacto de la cabeza del Tanque.** Se utiliza `Area3D` con una forma esférica de radio 0,35 m, alineada con la cabeza del modelo para distinguir los impactos críticos.

![Colisión de cabeza en el editor](evidencias_richard/05_editor_tanque_cabeza.png)

**Figura 6. Señal de navegación conectada en el editor.** `link_reached` invoca `_on_enlace` para ejecutar el salto físico al alcanzar un enlace de navegación.

![Señal de navegación en el editor](evidencias_richard/06_editor_senal_navegacion.png)

Las tres capturas de ejecución se pueden regenerar con:

```powershell
godot --path . --script res://tests/capturar_richard.gd --fixed-fps 60
```

Al regenerarlas después de este cambio, las mecánicas se capturarán con la paleta actual.

## Ajuste visual de la arena en primera persona

Se sustituyó el aspecto fluorescente por una paleta industrial de grises, azul apagado y señalización ocre. El piso, las paredes, la plataforma central y las franjas decorativas utilizan materiales mates sin emisión. La iluminación general es blanca ligeramente cálida; las lámparas mantienen una emisión moderada y los fosos conservan una referencia ámbar tenue.

Se desactivaron el resplandor global (`glow`) y la niebla morada. La saturación pasó de 1,45 a 1,00 y el contraste de 1,30 a 1,02. También se redujo la intensidad de la oclusión ambiental para conservar la lectura del volumen sin oscurecer excesivamente las superficies. La finalidad es facilitar la identificación del suelo, las coberturas y los recorridos durante el combate.

El componente `EstiloArena` aplica el cambio tanto en `Nivel_Arena.tscn` como en `Nivel_Richard_IA.tscn`, incluida su previsualización en el editor mediante `@tool`. Duplica los materiales y el recurso `Environment` antes de ajustarlos; el GLB original y la sala de servidores conservan sus recursos. La intervención es visual: no desplaza objetos ni modifica formas de colisión, navegación, enemigos, armas o reglas de oleadas. El HUD y los avisos de combate mantienen sus colores funcionales.

Después del ajuste se repitieron las 13 comprobaciones de integración, todas correctas, y se ejecutó la arena oficial hasta la aparición de su primera oleada sin errores. También se inspeccionaron visualmente ambas capturas y la validación del proyecto en modo headless terminó con código 0.

**Figura 7. Vista actual desde la cámara de primera persona.** Materiales mates y luz blanca permiten reconocer paredes, coberturas y plataforma central sin el brillo cian y la dominante morada anteriores. Captura de ejecución, sin colisiones visibles.

![Arena con paleta industrial desde primera persona](evidencias_richard/07_arena_colores_naturales_fps.png)

**Figura 8. Vista general de la arena después del ajuste visual.** Se conserva la distribución del mapa y se distinguen las pasarelas, las coberturas y los bordes de los fosos mediante tonos neutros y señalización ocre.

![Vista general de la arena con tonos naturales](evidencias_richard/08_arena_colores_naturales_general.png)

Estas dos imágenes se regeneran mediante:

```powershell
godot --path . --script res://tools/capturar_estilo_arena.gd --fixed-fps 60
```

## Texto técnico para incorporar al informe

Como parte del trabajo de Richard se implementó una variante de combate con tres tipos de enemigos y un jefe de malware. Cada enemigo dispone de un cuerpo físico y una zona de impacto de cabeza diferenciada. El ajuste de sus formas de colisión permite mantener el desplazamiento sobre el escenario y distinguir impactos normales y críticos. La configuración se verificó mediante consultas de rayos, pruebas de ejecución y capturas del árbol de nodos e inspector de Godot.

El ciclo de vida se organiza mediante `_ready()`, `_physics_process(delta)` y señales. La inicialización establece las referencias al agente de navegación y al reproductor de animaciones. La actualización física gestiona la selección de destinos, el movimiento y la respuesta a obstáculos, mientras que `AnimationPlayer` representa los estados de reposo, desplazamiento, ataque, impacto, cobertura y muerte. La señal `murio` permite contabilizar bajas y asignar créditos una sola vez. En el jefe, las señales de vida, fase y ataque anunciado mantienen sincronizada la interfaz con el combate.

La progresión combina cinco oleadas con incrementos controlados de vida, velocidad y daño. Los créditos permiten mejorar el arma seleccionada o activar una sobrecarga temporal. Las transacciones comprueban el saldo y los límites de mejora; al terminar un efecto temporal se recalculan las propiedades desde sus valores base. Las pruebas automatizadas y de integración registraron 176 comprobaciones correctas y cero fallos. El ajuste final de dificultad requiere una prueba de juego del grupo y la integración con el NavMesh definitivo del responsable del escenario.

Además, se ajustó la presentación visual del mapa de primera persona para reducir la saturación y el exceso de superficies emisivas. Se utilizaron materiales mates, colores industriales y una iluminación blanca, manteniendo tonos de advertencia en los bordes y fosos. El cambio se aplicó mediante un componente independiente de presentación y se documentó con capturas de la cámara FPS y una vista general, conservando la distribución y las colisiones del escenario.

## Archivos de implementación y entrega al equipo

| Archivo | Responsabilidad |
| --- | --- |
| `scripts/ia/enemigo_tactico.gd` | Navegación, flanqueo, cobertura, estados y muerte |
| `scripts/ia/director_richard.gd` | Balance, oleadas, créditos y aparición del jefe |
| `scripts/ia/jefe_malware.gd` | Fases, proyectiles y área de pulso |
| `scripts/armas/mejoras_arsenal.gd` | Compras, sobrecarga y restauración de propiedades |
| `scripts/ia/hud_richard.gd` | Presentación de mejoras, fases y avisos |
| `scripts/ia/navegacion_pruebas.gd` | NavMesh y enlaces temporales de la variante |
| `escenas/richard/` | Tres bots, jefe y nivel de prueba |
| `tools/generar_richard.gd` | Generación de escenas mediante la API de Godot |
| `scripts/ambiente/estilo_arena.gd` y `escenas/ambiente/EstiloArena.tscn` | Paleta industrial, materiales mates e iluminación neutra |
| `tools/instalar_estilo_arena.gd` | Instalación del componente visual en ambas arenas mediante la API de Godot |
| `tools/capturar_estilo_arena.gd` | Capturas reproducibles del aspecto actual del mapa |

El generador utiliza `PackedScene` y `ResourceSaver`; no requiere editar manualmente el texto de las escenas. Los modelos existentes se referencian sin duplicar sus binarios. Esta rama añade componentes y una variante del nivel. A petición del usuario, la arena oficial incorpora también el componente visual `EstiloArena`; sus mecánicas conservan la configuración anterior. Para incorporar el módulo de combate v2 al recorrido oficial, el responsable de `Nivel_Arena.tscn` debe conectar el director, las escenas v2 y el HUD de Richard y comprobarlos con el NavMesh definitivo.
