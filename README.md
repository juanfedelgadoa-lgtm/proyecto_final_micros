# Procesador K-medoides en VHDL (carta ASM)

Proyecto final de Laboratorio de Análisis y Diseño de Microprocesadores (Universidad Distrital).
El procesador lee m puntos de una ROM, los agrupa en k grupos con distancia Manhattan
(K-medoides) y escribe los k centros en una RAM de salida. Una LCD 16x2 muestra el centro
elegido con los interruptores y el número de ciclos.

* Tarjeta: **Spartan-3A/3AN Starter Kit** (la del laboratorio: XC3S700AN-FGG484, velocidad −5, 50 MHz), ver `ug334 (2).pdf`.
* Herramienta: ISE (XST). Simulación: ISim o GHDL.
* Límites: 2 ≤ D ≤ 10 dimensiones, 2 ≤ k ≤ 15 grupos, k < m ≤ 127 puntos (7 bits en la cabecera; las memorias
  están dimensionadas para los 1024 del enunciado), coordenadas de
  10 bits en complemento a 2.
* 5 memorias RAM bipuerto (máximo 10) y 5 sumadores/restadores (máximo 5).
* Solo `std_logic` y `std_logic_vector`; sin variables, constantes, genéricos, `unsigned` ni
  `signed`. El único tipo propio es el de los estados de la carta ASM, como en los ejemplos de clase.

El informe completo (caja negra, caja gris, carta ASM, asignación de sumadores, prueba de
escritorio, verificación, recursos, pasos en ISE y guía de sustentación) está en
[`docs/informe.md`](docs/informe.md). El informe para entregar, en Word con el formato y
la estructura del informe del Taller 5 y con espacios para las capturas de ISE/ISim y las
fotos de la tarjeta, es [`docs/informe_final.docx`](docs/informe_final.docx) (se regenera con
`python3 docs/generar_informe.py`; requiere `pip install python-docx pillow`).

## Archivos

| Archivo | Contenido |
|---|---|
| `vhdl/kmedoides.vhd` | **Bloque 1**: procesador K-medoides (carta ASM y las 5 unidades funcionales) |
| `vhdl/ram_x.vhd`, `ram_g.vhd`, `ram_l.vhd`, `banco_c.vhd` | memorias de trabajo (modelo de RAM de clase) |
| `vhdl/ram_salida.vhd` | RAM de resultados: bus de datos bidireccional y bus de direcciones |
| `vhdl/visualizador_lcd.vhd`, `ajuste_bcd.vhd` | **Bloque 2**: LCD 16x2 (bus de 8 bits) y conversión a decimal |
| `vhdl/antirrebote.vhd` | antirrebote de los botones inicio y siguiente |
| `vhdl/rom_kmedoides.vhd` | ROM del profesor (combinacional, m = 34, D = 2, k = 4); es la que usa `top_kmedoides` |
| `vhdl/rom_datos.vhd` | ROM de prueba (generada; juego "separados": m = 64, D = 8, k = 4), no la usa el top |
| `vhdl/top_kmedoides.vhd`, `kmedoides.ucf` | sistema completo y pines de la tarjeta |
| `modelo/kmedoides_ref.py` | modelo de referencia en Python y formato de la ROM |
| `modelo/generar_casos.py` | casos de prueba en `sim/casos/` (`--estres N` para casos extra) |
| `modelo/generar_rom_vhdl.py` | regenera `vhdl/rom_datos.vhd` con otro juego o un CSV |
| `modelo/leer_rom_vhdl.py` | lee una ROM escrita con `case` (como la del profesor): centros esperados y caso para simular |
| `sim/tb_kmedoides.vhd`, `sim/tb_sistema.vhd` | bancos de prueba del procesador y del sistema |
| `sim/simular.sh`, `sim/revisar_reglas.py`, `sim/estimar_xilinx.sh` | simulación con GHDL, revisión de reglas, estimación de recursos |
| `docs/figuras/*.drawio`, `*.png` | figuras del informe en draw.io (editables en https://app.diagrams.net) y su PNG |
| `docs/figuras/generar_figuras.py`, `drawio.py` | generan los `.drawio` (datos del pseudoalgoritmo y de las cartas ASM) |
| `docs/generar_informe.py`, `docs/informe_final.docx` | informe en Word (formato del Taller 5) |
| `docs/generar_ejemplo_rom.py`, `docs/ejemplo_rom.docx` | solo la subsección «Ejemplo con la ROM de la tarjeta», para pegarla en un informe ya editado |
| `docs/guion_exposicion.md` | guion de la sustentación: qué decir, qué mostrar, dónde están las optimizaciones y preguntas probables |
| `docs/plantilla_informe.docx` | Word del Taller 5 sin contenido: estilos, página y listas que usa `generar_informe.py` |

## Formato de la ROM y de la RAM de salida

* ROM, palabra 0 (15 bits), formato del profesor: `[14:11] = k` (4 bits), `[10:7] = D` (4 bits),
  `[6:0] = m` (7 bits), valores literales.
* ROM, palabras 1 … m·D: coordenadas en `[9:0]`, punto por punto.
* RAM de salida: la coordenada r (1 … D) del centro j (0 … k−1) queda en la posición `{j, r}` = 16·j + r.

La cabecera solo se lee en el estado `s_cab2` de `vhdl/kmedoides.vhd`.

**ROM del profesor.** `top_kmedoides` instancia `rom_kmedoides` con sus puertos (`x` de 8 bits, `y` de
15 bits, combinacional, sin habilitador; `leer_rom` solo va al LED2). Para otra ROM del profesor: reemplazar
`vhdl/rom_kmedoides.vhd`, correr `python3 modelo/leer_rom_vhdl.py vhdl/rom_kmedoides.vhd` (centros
esperados) y `./sim/simular.sh profesor` (T). Si su `x` tiene otro ancho, cambiar el componente y la
línea `x => x(7 downto 0)` del top.

## Uso en la tarjeta

BTN_SOUTH = reset, BTN_NORTH = inicio, SW3 … SW0 = centro mostrado, BTN_EAST = coordenada
siguiente. LED0 = final, LED1 = `hab_ram` (mientras cuenta T), LED2 = `leer_rom`, LED7 … LED4 = k.

Con la ROM del profesor:

```
C00 x01 =  330
T=000002666
```

## Resultados

Todos los casos coinciden con el modelo de referencia: 53 casos con ROM síncrona, 4 con ROM
combinacional, 300 de estrés y la prueba del sistema con la LCD.

| Caso | m | D | k | T (ciclos) |
|---|---|---|---|---|
| tablero | 5 | 2 | 2 | 224 |
| separados | 64 | 8 | 4 | 13 473 |
| profesor (ROM del profesor) | 34 | 2 | 4 | 2 666 |
| dispersos | 64 | 10 | 6 | 46 985 |
| grande_agrupado | 127 | 4 | 8 | 33 893 |
| grande_aleatorio | 127 | 10 | 15 | 67 263 |

Recursos en ISE 14.7 (sistema completo, XC3S700AN-FGG484 −5, después de MAP y PAR):

| | Area | Speed |
|---|---|---|
| Slices | **446** de 5 888 | 462 |
| Flip-flops | 297 | 301 |
| LUT de 4 entradas | 789 | 818 |
| RAMB16 | 14 de 20 | 14 |
| Mejor periodo | 18,09 ns | 15,12 ns |

XST reporta 5 Adders/Subtractors y la FSM de 17 estados del procesador.

## Simular con GHDL

```
python3 modelo/generar_casos.py            # casos en sim/casos/
./sim/simular.sh                           # reglas, 53 casos, ROM combinacional y sistema
./sim/simular.sh tablero dispersos         # solo algunos casos
python3 modelo/generar_casos.py --estres 300 && CARPETA=casos_estres ./sim/simular.sh
./sim/estimar_xilinx.sh                    # estimación de recursos (requiere Yosys)
```

GHDL se usa con `--std=93c -fsynopsys -fexplicit`: VHDL-93 con las mismas reglas de ISE para
enlazar un componente con su entidad y la biblioteca `std_logic_unsigned` de ISE.
