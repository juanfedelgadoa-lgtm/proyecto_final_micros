# Procesador K-medoides en VHDL (carta ASM) — informe de diseño

Laboratorio de Análisis y Diseño de Microprocesadores, Universidad Distrital.
Tarjeta: **Spartan-3A/3AN Starter Kit** (XC3S700AN o XC3S700A según la versión de la tarjeta, encapsulado FGG484, reloj de 50 MHz, UG334).

## 1. Requisitos y supuestos

| Requisito de la guía / clase | Cómo se cumple |
|---|---|
| Modelado ASM en alto nivel, como los ejemplos de clase | `kmedoides.vhd`: `type estados_asm is (...)`, un proceso con `rst` asíncrono, `elsif clk'event and clk = '1'`, `case st` con las transferencias de registros de cada estado. |
| Máximo 10 RAM bipuerto (15 dichas en clase) | 5: X, G, L, banco C y RAM de salida. |
| Máximo 5 sumadores/restadores | 5 unidades, cada una escrita una sola vez (sección 5). |
| Solo `std_logic` / `std_logic_vector`, complemento a 2 | Sin `unsigned`/`signed`, sin variables, sin constantes, sin genéricos. `conv_integer` solo dentro de las memorias, como en el modelo de RAM de clase. Revisado por `sim/revisar_reglas.py`. |
| Distancia Manhattan; empate → grupo de menor índice; grupo de un punto → él mismo es el centro | Sección 7. |
| Para cuando ninguna etiqueta cambia | Sección 7 (también para si ningún centro se mueve). |
| ROM con puertos `x` (dirección) y `y` (dato) | `x` de 14 bits, `y` de 18 bits; funciona con ROM síncrona o combinacional. |
| Leer ROM empieza en 0; al subir empieza el conteo | `leer_rom` sube en el primer ciclo contado. |
| RAM de salida con habilitador general en alto; al bajar para el conteo; un bus de datos de E/S y uno de direcciones | `hab_ram`, `we_ram`, `dir_ram` (8 bits), `datos_ram` (10 bits, `inout`). |
| La LCD muestra los centros elegidos con los interruptores y el conteo de ciclos | Línea 1 `C03 x01 = -512`, línea 2 `T=001929818`. |

**Supuestos (preguntar al profesor, sección 14):**

* Cabecera de la ROM (palabra 0, 18 bits): `[17:14] = k`, `[13:10] = D`, `[9:0] = m`, valores literales; m = 1024 se escribe 0. La guía da 4 bits para k y 7 bits para m, que no alcanzan para m = 1024 ni dicen dónde va D. Si el formato real es otro, solo cambia el estado `s_cab2`.
* Coordenadas: palabras 1 … m·D, bits `[9:0]`, punto por punto.
* RAM de salida: posición `{j, r}` = 16·j + r, con j = 0 … k−1 y r = 1 … D; cada posición guarda una coordenada de 10 bits en complemento a 2.

## 2. Caja negra

```
                 +---------------------------+
  clk ---------->|                           |---> x(13:0)        dirección de la ROM
  rst ---------->|                           |---> leer_rom
  inicio ------->|        kmedoides          |<--- y(17:0)        dato de la ROM
                 |                           |---> dir_ram(7:0)   {j, r}
                 |                           |---> hab_ram        habilitador general
                 |                           |---> we_ram         escritura de una posición
                 |                           |<--> datos_ram(9:0) bus de datos de la RAM
                 |                           |---> final
                 |                           |---> t_ciclos(26:0) ciclos contados
                 |                           |---> num_k(3:0), num_d(3:0)
                 +---------------------------+
```

`hab_ram` está en 1 desde el primer ciclo con `leer_rom = 1` hasta el ciclo de la última escritura; `t_ciclos` cuenta exactamente esos ciclos (27 bits: hasta 2,68 s a 50 MHz). Con `hab_ram = 0` el procesador suelta `datos_ram` (`'Z'`) y la RAM lo conduce.

Sistema en la tarjeta (`top_kmedoides.vhd`, tres bloques más memorias):

```
 BTN_NORTH, BTN_EAST --> [antirrebote] --inicio--> [kmedoides] <--x/y--> [rom_datos]
                                     \--siguiente--+      |  hab, we, dir, datos
 SW3..0 -----------------------------------------> [visualizador_lcd] <--> [ram_salida]
                                                          |
                                                  LCD_E, LCD_RS, LCD_RW, LCD_DB(7:0)
 BTN_SOUTH = reset          LED0 final, LED1 hab_ram, LED2 leer_rom, LED7..4 = k
```

La dirección de la RAM la pone el procesador mientras `hab_ram = 1` y el visualizador cuando `hab_ram = 0`.

## 3. Caja gris (camino de datos del procesador)

```
          y(9:0)
            |                 +--------- banco C (16x10, lectura asíncrona) ---------+
            v                 |  C[h] (cercano) / C[j] (medoide, salida)             |
   +-----------------+  A: {i | L[u] | C[j], r}                                      |
   |  X 16384 x 10   |<------------------------------------------------------+      |
   |  bipuerto       |  B: {C[h] | L[t], r}                                   |      |
   +-----------------+<---------------------------------------------+       |      |
        qa |  qb |                                                  |       |      |
           v     v                                                  |       |      |
        U4: dif = qa - qb (11 bits) --> |dif| = (dif xor s) + s     |       |      |
                                   |                                |       |      |
        U5: suma = (acc | 0) + |dif| ---> acc (24) ---> menor = acc < best  |      |
                                                   \--> best (24), win (10) |      |
   G 1024x4 (etiquetas)   L 1024x10 (lista del grupo) ---- L[u], L[t] ------+      |
   U3: cnt = {a, b, c} con máscara  -------------------------------- índices ------+
   U2: aux + 1 (x de la ROM / último de la lista) o j + 1
   U1: t + 1
```

Registros del procesador (178 flip-flops en la estimación): `st`, `t` (27), `cnt` (25), `aux` (14), `nk`, `nd` (4 c/u), `nm` (11), `j` (4), `acc`, `best` (24 c/u), `win` (10), `h1`, `h2` (4 c/u), banderas `v1 f1 l1 l2 poda cambio`.

## 4. Memorias

| Memoria | Tamaño | Puertos | Lectura | Implementación | Contenido |
|---|---|---|---|---|---|
| X (`ram_x`) | 16384 × 10 | A: escritura y lectura, B: lectura | síncrona | 10 RAMB16 | coordenada r del punto i en `{i, r}` |
| G (`ram_g`) | 1024 × 4 | escritura y lectura en la misma dirección | síncrona | 1 RAMB16 | grupo de cada punto |
| L (`ram_l`) | 1024 × 10 | A: escritura y lectura, B: lectura | síncrona | 1 RAMB16 | miembros del grupo en curso |
| C (`banco_c`) | 16 × 10 | escritura y lectura | asíncrona (banco de registros) | 10 RAM16X1D (LUT) | índice del medoide de cada grupo |
| Salida (`ram_salida`) | 256 × 10 | un bus de datos `inout` y uno de direcciones | síncrona | 1 RAMB16 | centros `{j, r}` |

Todas siguen el modelo de RAM de clase (`ram_blk(conv_integer(...)) <= data`); la única diferencia es que la lectura `q <= ram_blk(conv_integer(...))` va dentro del flanco de reloj (lectura síncrona), como pide XST para usar bloques RAMB16 en lugar de slices. El dato sale en el ciclo siguiente. C es pequeña y se lee en el mismo ciclo, como recomendó el profesor para el banco de registros.

No se usa la otra plantilla de XST (registrar la dirección de lectura y leer fuera del flanco): en X las dos direcciones comparten la coordenada r, XST une esos registros iguales y ya no reconoce el puerto B, que termina armado con LUT (16384 × 10 en RAM distribuida, más que toda la FPGA).

## 5. Unidades funcionales y su asignación

| Unidad | Operación | Ancho | Uso por estado |
|---|---|---|---|
| U1 | `t + 1` | 27 | todos los estados con `hab_ram = 1` |
| U2 | `op2 + 1`, `op2 = aux` o `j` | 14 | `s_cab2`, `s_lee2`: x ← x + 1 · `s_scan`: último ← último + 1 (dirección de escritura de L) · `s_gf`, `s_sal2`: j ← j + 1 |
| U3 | `(cnt or masc) + 1` | 25 | `s_lee2`: {i, r} · `s_cer`, `s_cerf`: {i, h, r} · `s_scan`: q · `s_med`, `s_md2`: {u, t, r} · `s_sal2`: r |
| U4 | `(qa9 & qa) − (qb9 & qb)` | 11 | `s_cer` (X[i,r] − X[C[h],r]) y `s_med` (X[L[u],r] − X[L[t],r]) |
| U5 | `base + mag + signo` | 24 (+acarreo) | acumulador de distancias (cercano) y de costos (medoide); `|d| = (d xor s) + s` usa el acarreo de entrada |

Además hay un comparador `menor = (acc & '0') < (best & es_ant)` y comparadores de igualdad para los límites de los lazos. Restas como k−1, D−1 o m−1 no hacen falta: r va de 1 a D y los lazos de i, h y j terminan cuando el índice llega a m o a k.

**Contador con máscara (U3).** `cnt = {a(11), b(10), c(4)}`. Cuando un campo llega a su límite, `masc` pone ese campo en unos, así el `+1` lo vuelve 0 y el acarreo pasa al campo siguiente. Con un solo sumador se hace "r ← r + 1, o r ← 1 y h ← h + 1, o r ← 1, h ← 0 e i ← i + 1". El bit 0 se fuerza a 1 cuando c se reinicia, porque r va de 1 a D.

| Estado | a | b | c | límite de c | límite de b |
|---|---|---|---|---|---|
| carga | i | — | r | D | siempre pasa a `a` |
| cercano | i | h | r | D | — (h = k vacía la tubería) |
| lista | q | — | — | siempre pasa a `a` | siempre pasa a `a` |
| medoide | u | t | r | D | n − 1 (`aux`) |
| salida | — | — | r | D | — |

## 6. Carta ASM

El pseudoalgoritmo y la carta ASM dibujada en el estilo de clase (cajas de
estado, decisión y asignación condicional, numeradas S0 … S16) están en
[`pseudoalgoritmo_asm.md`](pseudoalgoritmo_asm.md), con las figuras en
`docs/figuras/`. Resumen de los estados:

```mermaid
stateDiagram-v2
  [*] --> s0
  s0 --> s_cab1: inicio
  s_cab1 --> s_cab2
  s_cab2 --> s_lee1
  s_lee1 --> s_lee2: i < m
  s_lee2 --> s_lee1
  s_lee1 --> s_cer: i = m (i ← k)
  s_cer --> s_cer: emite (i,h,r)
  s_cer --> s_cerf: h = k
  s_cerf --> s_cer: i ← i+1
  s_cer --> s_lis: i = m y cambio
  s_cer --> s_sal1: i = m y no cambio
  s_lis --> s_scan
  s_scan --> s_scan: q < m
  s_scan --> s_mc0: q = m
  s_mc0 --> s_med: hay miembros
  s_mc0 --> s_gf: grupo vacío
  s_med --> s_med: emite (u,t,r)
  s_med --> s_md1: último término
  s_med --> s_mc0: poda
  s_med --> s_gf: poda del último candidato
  s_md1 --> s_md2
  s_md2 --> s_mc0: u < n-1
  s_md2 --> s_gf: u = n-1
  s_gf --> s_lis: j+1 < k
  s_gf --> s_cer: j+1 = k y cambio
  s_gf --> s_sal1: j+1 = k y no cambio
  s_sal1 --> s_sal2
  s_sal2 --> s_sal1
  s_sal2 --> s_fin: último centro, r = D
  s_fin --> s_cab1: inicio
```

| Estado | Transferencias (lo que hace el ciclo) | Salida a |
|---|---|---|
| `s0`, `s_fin` | si inicio: T ← 0, x ← 0 | `s_cab1` |
| `s_cab1` | la ROM recibe x = 0 (`leer_rom = 1`, T empieza a contar) | `s_cab2` |
| `s_cab2` | k, D, m ← y; x ← 1; {i, r} ← {0, 1} | `s_lee1` |
| `s_lee1` | la ROM recibe x. Si i = m: {i, h, r} ← {k, 0, 1}, mejor ← máx, cambio ← 1 | `s_cer` o `s_lee2` |
| `s_lee2` | X[i, r] ← y; si r = 1: G[i] ← i y, si i < 16, C[i] ← i; x ← x + 1; {i, r} avanza | `s_lee1` |
| `s_cer` | emite X[i, r] y X[C[h], r]; dos ciclos después, si la distancia está completa y es menor: mejor ← acc, ganador ← h. Si h = k pasa a vaciar; si i = m termina la pasada | `s_cer`, `s_cerf`, `s_lis`, `s_sal1` |
| `s_cerf` | G[i] ← ganador; si cambió: cambio ← 1; mejor ← máx; {i, h, r} ← {i+1, 0, 1} | `s_cer` |
| `s_lis` | último ← −1; mejor ← máx | `s_scan` |
| `s_scan` | si G[q] = j: L[último+1] ← q, último ← último+1; q ← q+1 | `s_scan` o `s_mc0` |
| `s_mc0` | acc ← 0 (candidato L[u]); si la lista está vacía se conserva C[j] | `s_med` o `s_gf` |
| `s_med` | emite X[L[u], r] y X[L[t], r]; acc ← acc + |dif|. Si acc ya no es menor que el mejor (poda): u ← u+1 | `s_med`, `s_md1`, `s_mc0`, `s_gf` |
| `s_md1` | entra el último término | `s_md2` |
| `s_md2` | si costo < mejor (o = mejor y L[u] es el centro anterior): mejor ← costo, ganador ← L[u]; u ← u+1 | `s_mc0` o `s_gf` |
| `s_gf` | C[j] ← ganador; si se movió: cambio ← 1; j ← j+1. Tras el último grupo decide | `s_lis`, `s_cer`, `s_sal1` |
| `s_sal1` | X recibe {C[j], r} | `s_sal2` |
| `s_sal2` | RAM[{j, r}] ← X[C[j], r] (`we_ram = 1`); r avanza; tras r = D: j ← j+1 | `s_sal1` o `s_fin` |

Salidas de Moore: `hab_ram = 1` salvo en `s0` y `s_fin`; `leer_rom = 1` en `s_cab1 … s_lee2`; `we_ram = 1` en `s_sal2`; `final = 1` en `s_fin`.

### Tuberías y lecturas anticipadas

* Las memorias de bloque entregan el dato un ciclo después de recibir la dirección. En el cercano, la coordenada emitida en el ciclo n se acumula al final del ciclo n+1 y la distancia completa se compara en el ciclo n+2; `f1`, `l1`, `l2`, `h1`, `h2` acompañan a cada término. Entre dos puntos hay dos ciclos (h = k y `s_cerf`).
* En `s_scan` la dirección de G es el valor siguiente del contador (q + 1), así G[q] está listo en el ciclo de q. Igual en `s_med` con L[t]. No hacen falta registros de retardo.
* La poda se registra (`poda`) para no alargar la ruta RAM → resta → suma → comparador.

## 7. Reglas del algoritmo

1. Semillas: los primeros k puntos (C[h] = h, G[h] = h).
2. Asignación inicial de los puntos k … m−1 al centro más cercano (Manhattan). Los centros se recorren en orden; solo una distancia **estrictamente** menor cambia el ganador, así el empate queda en el grupo de menor índice.
3. Medoide de cada grupo: el miembro con menor suma de distancias a los demás. Se recorren los miembros en orden ascendente; gana una mejora estricta, y en empate gana el centro anterior (`es_ant`: el comparador usa `2·acc < 2·mejor + es_ant`). Es el mismo resultado que evaluar primero el centro anterior. Un grupo de un punto da costo 0 y ese punto es su centro; un grupo vacío conserva su centro.
4. Reasignación de todos los puntos. Si una fase completa (medoides o reasignación) no cambia nada, se termina y se escriben los centros.
5. Poda: un candidato se descarta en cuanto su costo parcial deja de ser menor que el mejor; no cambia el resultado.

**Terminación sin tope de rondas.** Con el centro anterior ganando los empates, un centro solo cambia si el nuevo tiene costo estrictamente menor, y la reasignación nunca sube el costo total. El costo total baja en cada ronda que sigue, así que el ciclo termina. (Un centro que no pertenece a su propio grupo solo ocurre si es copia exacta de un centro de menor índice; entonces su grupo queda vacío y conserva el centro.)

## 8. Prueba de escritorio (juego "tablero": (0,0) (2,0) (4,0) (5,0) (6,0), k = 2)

| Paso | Centros | Etiquetas G | Detalle |
|---|---|---|---|
| Semillas | C = [0, 1] → (0,0), (2,0) | G[0] = 0, G[1] = 1 | |
| Asignación inicial | | [0, 1, 1, 1, 1] | (4,0): 4 contra 2 → 1; (5,0): 5/3 → 1; (6,0): 6/4 → 1 |
| Medoides 1 | C = [0, 2] | | grupo 1 = {1,2,3,4}, costos 9, 5, 5, 7 → gana 2 (el 3 empata y no mejora) |
| Reasignación 1 | | [0, 0, 1, 1, 1] | (2,0): 2 contra 2 → empate, grupo 0 |
| Medoides 2 | C = [0, 3] | | grupo 0 = {0,1}: 2 y 2 → se queda 0; grupo 1 = {2,3,4}: 3, 2, 3 → 3 |
| Reasignación 2 | | [0, 0, 1, 1, 1] | sin cambios → salida |
| Salida | (0,0) y (5,0) | | RAM[0,1..2] = 0, 0; RAM[1,1..2] = 5, 0 |

La simulación da los mismos centros con T = 224 ciclos.

## 9. Visualizador (LCD)

`visualizador_lcd.vhd` es una carta ASM de 4 estados (`s_espera`, `s_orden`, `s_dir`, `s_car`) con un contador de tiempo `cont` y un índice `n`. El pseudoalgoritmo y la carta están en [`pseudoalgoritmo_asm.md`](pseudoalgoritmo_asm.md), sección 5.

* Arranque: espera 21 ms y escribe `38 38 38 38 06 0C 01` (bus de 8 bits, 2 líneas, avance a la derecha, pantalla encendida, borrar), cada una con 21 ms de espera.
* Refresco: por cada línea escribe la dirección (`80h` o `C0h`) y luego sus 16 caracteres; la LCD avanza sola de columna. Son 34 escrituras por pantalla (1,4 ms). E sube en los ciclos 16 … 31 de cada escritura (320 ns, con 320 ns de preparación) y cada escritura dura 41 µs.
* Un solo convertidor binario → decimal ("doble dabble", 32 desplazamientos, tabla `ajuste_bcd`) convierte |coordenada| al empezar la línea 1 y T al empezar la línea 2. |coordenada| se obtiene sin sumador: se invierten los bits por encima del primer 1.
* SW3 … SW0 eligen el centro; BTN_EAST avanza la coordenada (1 … D); `antirrebote.vhd` muestrea los botones cada 10,5 ms y da un pulso de un ciclo.

## 10. Verificación

* `modelo/kmedoides_ref.py`: modelo de referencia en Python con las mismas reglas.
* `sim/tb_kmedoides.vhd`: el procesador con la RAM de salida real. Revisa los k·D valores de la RAM (leídos por el mismo bus), T = ciclos con `hab_ram = 1`, que el conteo empiece con `leer_rom` y termine con una escritura, T congelado después de `final`, k y D decodificados y, en "tablero", una segunda ejecución sin reset.
* `sim/tb_sistema.vhd`: el sistema completo con un modelo de la LCD que revisa tiempos (E ≥ 230 ns, preparación ≥ 40 ns, 15 ms antes de la primera orden) y el texto mostrado.

| Prueba | Resultado |
|---|---|
| 53 casos (documento, bordes, 40 aleatorios), ROM síncrona | todos OK |
| 4 casos con ROM combinacional | OK, mismo T |
| 300 casos de estrés (`generar_casos.py --estres 300`) | todos OK |
| Sistema completo con la LCD | `C00 x01 = -399`, `T=000013473`, `C00 x02 = -398`, `C03 x02 =  352` |

| Caso | m | D | k | T (ciclos) | Tiempo a 50 MHz |
|---|---|---|---|---|---|
| tablero | 5 | 2 | 2 | 224 | 4,5 µs |
| separados (ROM de la tarjeta) | 64 | 8 | 4 | 13 473 | 0,27 ms |
| dispersos | 64 | 10 | 6 | 46 985 | 0,94 ms |
| d10_k15 | 40 | 10 | 15 | 22 612 | 0,45 ms |
| grande_agrupado | 1024 | 4 | 8 | 1 162 226 | 23 ms |
| grande_aleatorio | 1024 | 10 | 15 | 1 929 818 | 39 ms |

Ciclos por fase: cabecera 2; carga 2·m·D + 1; asignación (m − i₀)·(k·D + 2) + 1; lista de un grupo m + 3; candidato completo n·D + 3 (menos si se poda); salida 2·k·D.

## 11. Recursos

Resultados de ISE 14.7 (XST + MAP + PAR) del sistema completo `top_kmedoides`, dispositivo XC3S700AN-FGG484 con velocidad −5:

| Recurso | Optimization Goal: Area | Optimization Goal: Speed | Disponible |
|---|---|---|---|
| Slices ocupados | **446** (7 %) | 462 (7 %) | 5 888 |
| Slice flip-flops | 297 (+10 en IOB) | 301 | 11 776 |
| LUT de 4 entradas (lógica) | 789 | 818 | 11 776 |
| LUT en total (con route-thru y RAM distribuida) | 848 | 876 | 11 776 |
| RAMB16 | 14 (70 %) | 14 (70 %) | 20 |
| IOB | 27 | 27 | 372 |
| Mejor periodo después de Place & Route | 18,09 ns | 15,12 ns | 20 ns (50 MHz) |
| Margen respecto a 20 ns | 1,91 ns | 4,88 ns | |
| Sumadores/restadores (XST) | 5 | 5 | máximo 5 |

*Area* usa 16 slices menos (3,5 %) a cambio de menos margen de tiempo. Con velocidad −5 los dos cumplen 50 MHz. Si el chip es −4 (más lento), hay que repetir Place & Route: con *Area* el margen de 1,91 ns puede no alcanzar, y entonces se usa *Speed*.

**Camino crítico** (informe de XST): va del registro de estado, pasa por la lectura asíncrona de C (`c_rd` → `banco_c`), la comparación `es_ant` (`L[u] = C[j]`), el comparador `menor` de 25 bits y los multiplexores de `win` y `best`, hasta el registro `best`. Son 38 niveles de lógica, la mayoría del acarreo del comparador: 13,8 ns en síntesis y 18,09 ns después de Place & Route con *Area*.

Los 14 bloques RAMB16 son: 10 de X, 1 de G, 1 de L, 1 de la RAM de salida y 1 de la ROM de prueba. C usa 20 LUT como RAM distribuida.

Estimación previa con GHDL + Yosys (`sim/estimar_xilinx.sh`), solo como referencia: procesador ≈ 510 LUT, 178 flip-flops, 12 RAMB16 (≈ 265 slices).

XST (ISE) con `kmedoides` como entidad superior reporta en "HDL Synthesis Report": **5 Adders/Subtractors** (11-bit subtractor, 14-bit adder, dos 25-bit adder y 27-bit adder: la resta, `op2 + 1`, `(cnt or masc) + 1`, la suma con acarreo y `t + 1`), una FSM de 17 estados con codificación one-hot y 6 RAM inferidas (X y L aparecen dos veces porque tienen dos puertos de lectura; luego se unen en un bloque bipuerto cada una). El visualizador y el antirrebote tienen sus propios contadores de tiempo. El aviso `suma_ext<0> is assigned but never used` es esperado: ese bit solo sirve para meter el acarreo de entrada en la suma.

## 12. Proyecto en ISE

1. New Project → familia Spartan3A and Spartan3AN, dispositivo XC3S700AN (tarjeta Spartan-3AN) o XC3S700A (tarjeta Spartan-3A), encapsulado FGG484, síntesis XST, lenguaje VHDL. El dispositivo y la velocidad deben ser los que dice el chip: la última línea de la marca termina en `4C` para velocidad −4 (con −5 el informe de tiempos sale optimista).
2. Agregar los archivos de `vhdl/`: `ram_x.vhd`, `ram_g.vhd`, `ram_l.vhd`, `banco_c.vhd`, `ram_salida.vhd`, `kmedoides.vhd`, `rom_datos.vhd`, `ajuste_bcd.vhd`, `antirrebote.vhd`, `visualizador_lcd.vhd`, `top_kmedoides.vhd` y `kmedoides.ucf`.
3. `top_kmedoides` como entidad superior → Synthesize → Implement Design → Generate Programming File → iMPACT para cargar la tarjeta.
4. Simulación en ISim: agregar `sim/tb_kmedoides.vhd` (copiar `sim/casos/tablero.rom` y `.esp` a una carpeta `casos/` junto al proyecto, o cambiar el genérico `CARPETA`) y correr 10 µs para "tablero".
5. Para otro juego de datos: `python3 modelo/generar_rom_vhdl.py <juego>` o `--csv archivo.csv` regenera `vhdl/rom_datos.vhd`.

Uso en la tarjeta: BTN_SOUTH reinicia, BTN_NORTH inicia; LED0 se enciende al terminar; SW3 … SW0 eligen el centro y BTN_EAST la coordenada.

## 13. Guía para la sustentación

* **¿Por qué 5 sumadores?** Cada operación aritmética está escrita una sola vez como señal concurrente (U1 … U5) y los estados toman su resultado. Si se escribiera `x <= x + 1`, `j <= j + 1`, `i <= i + 1` en cada estado, XST pondría un sumador por línea.
* **¿Cómo se cuentan 3 índices con un sumador?** Con la máscara (sección 5): los campos que llegaron a su límite se llenan de unos y el `+1` los reinicia y pasa el acarreo.
* **¿Por qué la lectura síncrona?** Es la forma en que XST reconoce un bloque RAMB16. X tiene 163 840 bits; en LUT ocuparía más que toda la FPGA. C sí es asíncrona porque es pequeña.
* **¿Cómo se calcula |a − b| sin otro sumador?** `|d| = (d xor s) + s`, s = signo; el `+ s` es el acarreo de entrada de U5.
* **¿Qué pasa en un empate?** Cercano: gana el grupo de menor índice (solo mejora estricta, centros en orden). Medoide: gana el centro anterior; si no participa, el miembro de menor índice.
* **¿Por qué termina sin tope de rondas?** Sección 7.
* **¿Qué bibliotecas y construcciones se usan?** Las de los ejemplos de clase: `ieee.std_logic_1164` y `ieee.std_logic_unsigned` en todos los archivos (como `RAM_memory`); el tipo de estados y el `case st` de `ASM_Sumax`; componentes declarados dentro de la arquitectura que los usa y `port map`, como en el banco de prueba `test_FSM_canonica`. Las arquitecturas se llaman `Behavioral` (cartas ASM), `rtl` (memorias) y `estructural` (sistema), como en clase; el nombre es libre y no cambia el circuito.
* **¿Por qué T coincide con `hab_ram`?** T se incrementa en todos los estados con `hab_ram = 1`, que empiezan con `leer_rom` y terminan con la última escritura.

## 14. Preguntas para el profesor

1. Formato exacto de la cabecera de la ROM (¿k, D y m literales o menos uno? ¿en qué bits va D? ¿cómo se escribe m = 1024?) y ancho de palabra.
2. ¿La RAM de salida puede usar la dirección {centro, coordenada} o debe ser consecutiva (j·D + r)?
3. ¿Su ROM es síncrona o combinacional? (El diseño funciona con ambas.)
4. ¿La LCD debe mostrar T en decimal completo o en millones?
