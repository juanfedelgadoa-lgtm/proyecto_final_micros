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
   * k−1 y D−1 bien decodificados de la cabecera;
   * en el caso `tablero`, una segunda ejecución sin reset con el mismo resultado y el mismo T.
4. `sim/tb_sistema.vhd` simula la tarjeta completa (`top_de2_115`): ROM generada,
   procesador, RAM, presentación y controlador de la LCD. Un modelo del HD44780
   reconstruye la pantalla a partir de las escrituras del controlador y se compara
   con el texto esperado de cada pantalla.
5. `sim/simular.sh` primero ejecuta `sim/revisar_reglas.py` (reglas de codificación,
   ver `04_reglas_vhdl.md`) y luego compila RTL y bancos de prueba como VHDL-93
   estricto (`ghdl -a --std=93`), el estándar que aceptan ISE/XST, ISim y Quartus.

```bash
python3 modelo/generar_casos.py       # opcional: simular.sh lo hace si faltan casos
./sim/simular.sh                      # todos los casos (unos 2 minutos)
./sim/simular.sh tablero empates      # casos sueltos
python3 modelo/comparar_ciclos.py     # tabla v2.0 frente a v3
python3 modelo/generar_casos.py --estres 300   # casos extra en sim/casos_estres/
```

Requisitos: GHDL 3 o posterior y Python 3. Se probó con GHDL 4.1.0 (mcode).

## 2. Resultados

Los 53 casos coinciden con el modelo de referencia. Además se generaron y simularon
300 casos aleatorios adicionales (`--estres 300`, semilla 777) con duplicados,
coordenadas de un solo valor, empates y k hasta 15: los 300 coinciden.

| Caso | m | D | k | T (ciclos) | Resultado |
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

La tabla completa queda en `sim/casos/resultados.txt` después de cada ejecución.

Casos de borde incluidos: tres semillas idénticas (obliga la primera reasignación),
coordenadas −512 y 511, D = 10 con k = 15, m = k + 1, un grupo que se vacía, empates
de distancia y de costo, y puntos repetidos.

## 3. Comparación de ciclos con v2.0

| Datos | m/D/k | Base v2.0 | A+B v2.0 | v3 (VHDL) | v3 / A+B |
|---|---|---:|---:|---:|---:|
| tablero | 5/2/2 | 419 | 392 | 152 | 38,8 % |
| identicos | 32/4/4 | 4 884 | 1 712 | 1 034 | 60,4 % |
| separados | 64/8/4 | 23 881 | 22 459 | 11 140 | 49,6 % |
| dispersos | 64/10/6 | 88 559 | 81 339 | 41 823 | 51,4 % |
| grande_aleatorio | 1024/10/15 | 5 797 658 | 5 529 504 | 1 862 942 | 33,7 % |
| grande_agrupado | 1024/4/8 | 5 187 501 | 5 154 191 | 1 127 460 | 21,9 % |

Las columnas de v2.0 vienen de su modelo de flancos (p. 49 del documento v2.0); el
script reproduce exactamente las cifras de su p. 48 para los cuatro primeros juegos.
Las de v3 son el T del contador del hardware en simulación, sin esperas de ROM ni de
RAM (ambas leen en un ciclo).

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

* RAM inferidas: X de 16 384 × 10, G de 1 024 × 4, L de 1 024 × 10 y el banco C de
  16 × 10 (C es pequeño; en Cyclone IV queda en registros porque se lee de forma
  combinacional).
* Operadores aritméticos en la netlist del procesador: una resta (U2), dos sumas
  (U3 y U5), el incremento de T (U1) y un comparador de orden `>=` (U4). Total 5.

Esta comprobación no sustituye la síntesis en Quartus: el número de M9K, de
elementos lógicos y la frecuencia máxima hay que leerlos en el informe de Quartus
(ver `03_tarjeta.md`).
