# Procesador K-medoides en ASM

Proyecto final de Análisis y Diseño de Microprocesadores · Universidad Distrital Francisco José de Caldas.

El procesador trabaja con coordenadas de 10 bits en complemento a dos, de 2 a 10 dimensiones, de 2 a 15 centros y hasta 1024 puntos. `top_spartan3a` conecta `asm_k_medoides`, `visualizador_lcd` y `rom_km`. Cada ASM usa un proceso de reloj con un `case` de estados y transferencias de registros. Las cinco RAM de trabajo, la RAM de resultados y sus interfaces están en `rtl/`.

## Montaje en ISE 14.7

1. Crea un proyecto con **Top-Level Source Type = HDL**. Selecciona el dispositivo de la tarjeta, **XC3S700A** o **XC3S700AN** (encapsulado **FGG484**), y el grado de velocidad que figure en el chip. Selecciona **XST (VHDL/Verilog)**.
2. Agrega los archivos `.vhd` de `ise/fuentes.txt` y `ise/spartan3a_3an.ucf`. Selecciona **top_spartan3a** como módulo superior. Los archivos de `sim/` se ejecutan en el computador.
3. Ejecuta **Synthesize – XST** y abre **View RTL Schematic**. En el nivel superior están el algoritmo, el visualizador y la ROM. Abre el algoritmo para ver sus memorias y su aritmética. **Keep Hierarchy = Yes** facilita la inspección de cada entidad.
4. Ejecuta **Implement Design** y revisa el informe de temporización después de Place & Route. La UCF fija **20 ns**. Genera el bitstream y carga la FPGA con iMPACT.

La síntesis disponible se hizo con GHDL y Yosys en la familia `xc3sa`. La cifra de slices y la temporización de la placa se confirman en el informe de ISE. Los pines corresponden al UCF oficial de la **UG334**, capítulo 5. Los cuatro bits inferiores de la LCD se fijan en alto y `LCD_RW` se fija en bajo.

## Prueba de la tarjeta

| Entrada o indicador | Función |
| --- | --- |
| **BTN_SOUTH** | Reinicia el procesador y la LCD. |
| **BTN_EAST** | Inicia una ejecución. Para repetirla, pulsa reinicio y luego inicio. |
| **SW3 a SW0** | Seleccionan la dirección de grupo de 0 a `k-1`. |
| **BTN_NORTH** | Muestra el conteo decimal `T` mientras se mantiene pulsado. |
| **LED0** | Cálculo activo y habilitación general de escritura. |
| **LED1** | Resultados disponibles para consultar. |
| **LED2** | Cabecera inválida. |
| **LED3** | Se alcanzó el máximo de recálculos sin convergencia. La LCD muestra `*`. |

Con la ROM incluida, **SW=0000** muestra `(0,0)` y **SW=0001** muestra `(5,0)`. La LCD pasa automáticamente por las dimensiones del centro seleccionado. El conteo esperado es **228 ciclos**, equivalentes a **4,56 µs** a 50 MHz. El cronómetro del algoritmo se congela antes de que termine de actualizarse la pantalla.

## Cargar otros datos

### Formato de la ROM

`x` es la dirección de 14 bits. `y` es la palabra de 11 bits. Las coordenadas se guardan sin separadores entre puntos, en los diez bits bajos de la palabra.

| Dirección | Cabecera de la guía | Cabecera extendida de este diseño |
| --- | --- | --- |
| 0 | `k[3:0] & m[6:0]` | `k[3:0] & "0000000"` |
| 1 | Primera coordenada del punto 0 | `'0' & (m-1)[9:0]` |
| 2 | Segunda coordenada del punto 0 | Siete ceros y `(D-1)[3:0]` |
| Comienzo de datos | Dirección 1 | Dirección 3 |
| Dimensión | `d_menos1` de la entidad. La tarjeta trae `x"1"` para D=2. | Viene en la ROM. |

La extensión usa el cero, que queda libre en el campo `m`. Confirmar su codificación con el profesor para los juegos comunes de más de 127 puntos o cuando él suministre D en la ROM. Para conectar una ROM combinacional, usa `ROM_SINCRONA => '0'` en la instancia del algoritmo y conecta sus salidas a `y`. La ROM registrada incluida usa `'1'` y entrega la palabra tras un flanco con `leer_rom='1'`.

Para un archivo CSV sin encabezado, con un punto por fila y una coordenada por columna, ejecuta desde la raíz del proyecto:

```bash
python3 sim/generar_rom.py puntos.csv --grupos 4 --salida nueva_rom.vhd
```

Agrega `nueva_rom.vhd` en lugar de `rtl/rom_km.vhd`. Ambos archivos declaran la entidad `rom_km`. Las ROM generadas a partir de CSV incluyen D en la cabecera extendida. Para restaurar la ROM pequeña del tablero, usa `python3 sim/generar_rom.py --salida rtl/rom_km.vhd` sin CSV.

Cuando `final='1'`, cada dirección válida tiene una palabra de 100 bits. `x1` ocupa `[9:0]`, `x2` ocupa `[19:10]` y `x10` ocupa `[99:90]`. La salida es válida con `consulta_valida='1'`. Los campos de dimensiones sobrantes quedan en cero.

## Reproducir las comprobaciones

```bash
bash sim/simular.sh
bash ise/estimar_recursos.sh
```

El primer script necesita **Python 3** y **GHDL**. Genera los juegos PC, compara las salidas con una implementación de referencia, vigila los pulsos de escritura y reconstruye lo que ve la LCD a partir de sus pines. El segundo requiere también **Yosys** con mapeo `xc3sa` y produce informes de recursos. Si está instalado **Graphviz**, también genera el esquema RTL superior. Se pueden suministrar ejecutables mediante `GHDL` y `YOSYS`. Los resultados reproducidos se escriben en `build/`.

En `evidencia/` se incluyen los ciclos de los casos y los recursos estimados. En `doc/` quedan el fuente del informe y los diagramas. Las reglas de desempate del recálculo conservan el centro previo si sigue siendo óptimo y, en otro caso, toman el primero por índice. Si un grupo queda vacío, conserva su último centro. El máximo configurable de recálculos es 255 por defecto.

Referencias de tarjeta y síntesis. [UG334](https://docs.amd.com/api/khub/documents/pRTmYYGHuaCy3junh3EWCQ/content) y [UG627](https://docs.amd.com/api/khub/documents/TRSkTbERlQzP8~B_44CW7A/content).
