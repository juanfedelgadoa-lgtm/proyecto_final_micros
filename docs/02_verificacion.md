# Verificación

## 1. Cómo se verifica

1. `modelo/kmedoides_ref.py` implementa el algoritmo de la guía con las reglas de
   desempate del diseño (sección 3.2 de `01_diseno.md`). Es el modelo de referencia.
2. `modelo/generar_casos.py` escribe, por cada caso, la ROM (`.rom`) y los centros
   esperados (`.esp`) en `sim/casos/`.
3. `sim/tb_k_medoides.vhd` carga la ROM, ejecuta el procesador con la RAM de salida
   real y, después de Final, lee cada posición por el mismo bus bidireccional. Exige:
   * las D coordenadas de cada centro iguales a las del modelo y las sobrantes en 0;
   * k pulsos de escritura en las direcciones 0, 1, …, k−1 y en ese orden;
   * Hab_RAM en 0 y T congelado después de Final;
   * T igual al número de ciclos con Hab_RAM = 1, contado por el banco de pruebas; el
     conteo empieza en el ciclo en que sube Leer_ROM y termina con el último Pulso_RAM;
   * k−1 y D−1 bien decodificados de la cabecera;
   * en el caso `tablero`, una segunda ejecución sin reset con el mismo resultado y el mismo T.
4. `sim/tb_sistema.vhd` simula la tarjeta completa (`top_de2_115`): ROM generada,
   procesador, RAM, presentación y controlador de la LCD. Un modelo del HD44780
   reconstruye la pantalla a partir de las escrituras del controlador y se compara
   con el texto esperado de cada pantalla.
5. `sim/simular.sh` repite tres casos con ROM combinacional (`ROM_SINCRONA = '0'`) y
   primero ejecuta `sim/revisar_reglas.py` (reglas de codificación,
   ver `04_reglas_vhdl.md`) y luego compila RTL y bancos de prueba como VHDL-93
   estricto (`ghdl -a --std=93`), el estándar que aceptan ISE/XST, ISim y Quartus.

Las dos versiones del procesador (`rtl/` y `alto_nivel/`) se prueban con los mismos
casos y los mismos bancos de prueba; `DISENO` elige cuál se compila.

```bash
python3 modelo/generar_casos.py       # opcional: simular.sh lo hace si faltan casos
./sim/simular.sh                      # versión RTL: todos los casos (unos 2 minutos)
DISENO=alto_nivel ./sim/simular.sh    # versión en alto nivel
./sim/simular.sh tablero empates      # casos sueltos
python3 modelo/comparar_ciclos.py     # tabla v2.0 frente a v3
python3 modelo/generar_casos.py --estres 300   # casos extra en sim/casos_estres/
```

Requisitos: GHDL 3 o posterior y Python 3. Se probó con GHDL 4.1.0 (mcode).

## 2. Resultados

En las dos versiones los 53 casos coinciden con el modelo de referencia y la prueba
de la LCD pasa. Además se generaron y simularon 300 casos aleatorios adicionales
(`--estres 300`, semilla 777) con duplicados, coordenadas de un solo valor, empates
y k hasta 15: los 300 coinciden en las dos versiones.

La tabla da el T de la versión RTL (v3). Los T de la versión en alto nivel están en
la sección 3 y en `docs/05_alto_nivel.md`; esa versión es más rápida en los 53 casos.

| Caso | m | D | k | T v3 (ciclos) | Resultado |
|---|---:|---:|---:|---:|---|
| tablero | 5 | 2 | 2 | 152 | OK |
| identicos | 32 | 4 | 4 | 1 034 | OK |
| separados | 64 | 8 | 4 | 11 140 | OK |
| dispersos | 64 | 10 | 6 | 41 823 | OK |
| grande_aleatorio | 1024 | 10 | 15 | 1 862 942 | OK |
| grande_agrupado | 1024 | 4 | 8 | 1 127 460 | OK |
| semillas_identicas | 3 | 2 | 2 | 66 | OK |
| extremos | 7 | 2 | 3 | 158 | OK |
| d10_k15 | 40 | 10 | 15 | 17 472 | OK |
| m_igual_k_mas_1 | 4 | 2 | 3 | 81 | OK |
| grupo_vacio | 5 | 2 | 3 | 138 | OK |
| empates | 7 | 2 | 2 | 140 | OK |
| linea_d2 | 30 | 2 | 4 | 2 287 | OK |
| aleatorio_00 … aleatorio_39 | 7–69 | 2–10 | 2–15 | 371 – 43 771 | 40 OK |

Las tablas completas quedan en `sim/casos/resultados_rtl.txt` y
`sim/casos/resultados_alto_nivel.txt`.

Casos de borde incluidos: tres semillas idénticas (obliga la primera reasignación),
coordenadas −512 y 511, D = 10 con k = 15, m = k + 1, un grupo que se vacía, empates
de distancia y de costo, y puntos repetidos.

## 3. Comparación de ciclos con v2.0

Salida de `python3 modelo/comparar_ciclos.py`:

| Datos | m/D/k | Base v2.0 | A+B v2.0 | v3 RTL | v4 alto nivel | v4 / A+B | v4 / v3 |
|---|---|---:|---:|---:|---:|---:|---:|
| tablero | 5/2/2 | 419 | 392 | 152 | 142 | 36,2 % | 93,4 % |
| identicos | 32/4/4 | 4 884 | 1 712 | 1 034 | 1 029 | 60,1 % | 99,5 % |
| separados | 64/8/4 | 23 881 | 22 459 | 11 140 | 7 821 | 34,8 % | 70,2 % |
| dispersos | 64/10/6 | 88 559 | 81 339 | 41 823 | 31 348 | 38,5 % | 75,0 % |
| grande_aleatorio | 1024/10/15 | 5 797 658 | 5 529 504 | 1 862 942 | 1 343 541 | 24,3 % | 72,1 % |
| grande_agrupado | 1024/4/8 | 5 187 501 | 5 154 191 | 1 127 460 | 726 642 | 14,1 % | 64,4 % |

En los 53 casos v4 es más rápida en todos; la suma de T pasa de 3 447 494 (v3) a
2 449 614 ciclos (71,1 %).

Las columnas de v2.0 vienen de su modelo de flancos (p. 49 del documento v2.0); el
script reproduce exactamente las cifras de su p. 48 para los cuatro primeros juegos.
Las de v3 y v4 son el T del contador del hardware en simulación, sin esperas de ROM
ni de RAM (ambas leen en un ciclo).

## 4. Pantallas de la LCD comprobadas

Con el juego `separados` en la ROM (centros X[4], X[5], X[6], X[7]):

| Switches | Línea 1 | Línea 2 |
|---|---|---|
| antes de Inicio | `K-medoides FPGA ` | `KEY1 = Inicio   ` |
| SW = 0 (grupo 0, página 0) | `C00  x0 = -399  ` | `C00  x1 = -398  ` |
| SW[3:0] = 3, SW[6:4] = 1 | `C03  x2 = +353  ` | `C03  x3 = +354  ` |
| SW[3:0] = 2, SW[6:4] = 3 | `C02  x6 = +100  ` | `C02  x7 = +101  ` |
| SW[3:0] = 1, SW[6:4] = 4 (D = 8) | `C01             ` | `C01             ` |
| SW[3:0] = 9 (k = 4) | `Grupo 09 no     ` | `existe, k = 04  ` |
| SW[17] = 1 | `T (ciclos):     ` | `           11140` |

Formato de números con un centro armado a mano: `+5`, `-7`, `+0`, `-512`, `+42`,
`+511`, `-99`, `+100`, todos correctos.

## 5. Síntesis de comprobación con GHDL

`ghdl --synth --std=93 k_medoides` (síntesis genérica, sin tecnología) informa:

| | v3 RTL | v4 alto nivel |
|---|---|---|
| RAM inferidas | X 16 384 × 10, G 1 024 × 4, L 1 024 × 10, banco C 16 × 10 | X 16 384 × 10, G 1 024 × 4, L 1 024 × 34, banco C 16 × 10 |
| Sumas/restas en la netlist | 4 (U1, U2, U3, U5) | 5 (U1 a U5) |
| Comparadores de orden | 1 (U4: `>=`) | 0 (U4 compara con el acarreo de A + ~B + 1) |
| Bits de flip-flop (sin el banco C) | 427 | 523 |

El banco C es pequeño; en Cyclone IV queda en registros porque se lee de forma
combinacional.

Esta comprobación no sustituye la síntesis en Quartus: el número de M9K, de
elementos lógicos y la frecuencia máxima hay que leerlos en el informe de Quartus
(ver `03_tarjeta.md`).
