# Versión en alto nivel (v4)

`alto_nivel/k_medoides.vhd` describe el procesador como la carta ASM: cada estado
lista sus transferencias de registros (`x <- x + 1`, `acc <- acc + |a-b|`,
`C[j] <- ganador`) y la herramienta de síntesis deduce las señales de control. Tiene
la misma entidad e interfaz que la versión RTL de `rtl/`, así que usa los mismos
bancos de prueba, la misma tarjeta y los mismos periféricos.

Además del estilo, cambia el algoritmo del medoide para gastar menos ciclos sin
agregar memorias ni sumadores.

## 1. Resultado

| | Límite de la guía | v3 RTL (`rtl/`) | v4 alto nivel (`alto_nivel/`) |
|---|---|---|---|
| RAM bipuerto | 10 | 4 | 4 |
| Sumadores/restadores | 5 | 5 (U4 era comparador) | 5 (U4 es sumador y también compara) |
| Bits de memoria | – | 179 776 | 204 352 |
| Bloques M9K (estimado) | – | 26 | 28 |
| Bits de flip-flop (sin el banco C) | – | 427 | 523 |
| Estados de la UC | – | 15 + lógica del motor | 16 |

| Datos (m/D/k) | A+B v2.0 | v3 RTL | v4 alto nivel | v4 / v3 |
|---|---:|---:|---:|---:|
| tablero (5/2/2) | 392 | 152 | 142 | 93,4 % |
| identicos (32/4/4) | 1 712 | 1 034 | 1 029 | 99,5 % |
| separados (64/8/4) | 22 459 | 11 140 | 7 821 | 70,2 % |
| dispersos (64/10/6) | 81 339 | 41 823 | 31 348 | 75,0 % |
| grande_aleatorio (1024/10/15) | 5 529 504 | 1 862 942 | 1 343 541 | 72,1 % |
| grande_agrupado (1024/4/8) | 5 154 191 | 1 127 460 | 726 642 | 64,4 % |

v4 es más rápido en los 53 casos de prueba; la suma de T de los 53 casos baja de
3 447 494 a 2 449 614 ciclos (71,1 %). Los centros son los mismos que da el modelo
de referencia en los 53 casos y en 300 casos aleatorios adicionales.

Costo: 96 bits de flip-flop más y la lista L pasa de 10 a 34 bits de ancho
(+24 576 bits de memoria, unos 2 bloques M9K más). El número de RAM y de
sumadores, que es lo que limita la guía, no cambia.

Los bits de flip-flop y las sumas/restas salen de `ghdl --synth` (síntesis sin
tecnología). Los bloques M9K son una estimación; las cifras definitivas son las del
informe de Quartus.

## 2. Qué cambia en el algoritmo

### 2.1 Medoide por pares simétricos

En v3 cada candidato p recorre a todos sus compañeros q y suma d(p,q), con poda si
la suma alcanza al mejor costo. Cada distancia se calcula dos veces: d(p,q) como
compañero de p y d(q,p) como compañero de q.

En v4 cada par se calcula una sola vez. Con la lista L del grupo (centro anterior
primero, después los demás miembros en orden ascendente), para cada fila a y cada
b > a:

```
d = Manhattan(L[a], L[b]);
costo(a) = costo(a) + d;     -- acumulador de la fila (U3)
costo(b) = costo(b) + d;     -- costo guardado en L[b] (U4)
```

Al terminar la fila a, costo(a) ya está completo: las filas anteriores sumaron sus
pares (c, a) con c < a en L[a], y la fila a suma los pares (a, b) con b > a. Los
candidatos se comparan en el orden de la lista con mejora estricta, que es el mismo
orden y el mismo desempate de v3 y del modelo de referencia. El último miembro
L[n−1] no tiene fila; su costo queda completo después de la fila n−2.

Trabajo por grupo de n miembros: n(n−1)/2 distancias, la mitad de las n(n−1) que
haría v3 sin poda. v3 sí poda, pero en los juegos de prueba la poda de v3 deja entre
1,5 y 1,9 veces más trabajo que los pares (cifras del modelo en Python). Con todos
los puntos idénticos v3 gana por su salida con costo 0; v4 conserva esa salida: si
una fila termina con costo 0 y gana, ningún candidato posterior puede mejorarla.

### 2.2 Grupos de uno o dos puntos

Con n = 1 el único miembro es el medoide. Con n = 2 los dos tienen el mismo costo
d(L[0], L[1]) y gana L[0] por el desempate. En ambos casos el resultado sale sin
calcular distancias.

### 2.3 Salida en k·D + 1 ciclos

v3 usaba D + 2 ciclos por centro. v4 escribe la palabra en el mismo ciclo en que
llega la última coordenada (el bus lleva la palabra con esa coordenada insertada) y,
en ese mismo ciclo, pide la coordenada 0 del centro siguiente.

### 2.4 Lo que no cambia

Carga, siembra, Cercano en flujo continuo con corte, construcción de la lista, regla
de centros estables y tope de rondas son los de v3 (ver `01_diseno.md`).

## 3. Memorias

| Memoria | Palabras × bits | Uso en v4 |
|---|---|---|
| X | 16 384 × 10 | Coordenadas; dirección `índice & r`. |
| G | 1 024 × 4 | Etiqueta de cada punto. |
| L | 1 024 × 34 | `{índice (33:24), costo (23:0)}` de cada miembro del grupo en curso. |
| RAM de salida | 16 × 100 | Un centro por posición. |

La lista y los costos van en la misma palabra para no agregar una quinta RAM. El
puerto B de L lee `L[b]` un ciclo antes de emitir el par (su índice forma la
dirección de X) y la palabra viaja por la tubería en `w1`, `w2` hasta E2, donde se
suma el costo de la columna y se escribe `{índice, costo nuevo}` en L[b] por el
puerto A.

## 4. Unidades funcionales por estado

Es la tabla de asignación de sumadores del curso. El proceso `unidades` del VHDL la
implementa tal cual: en cada estado elige los operandos de U3, U4 y U5. U1 (T + 1)
y U2 (resta de E1) tienen operandos fijos.

| Estado | U3 (24 bits) | U4 (24 bits + acarreo) | U5 (14 bits) |
|---|---|---|---|
| CAB0, CAB, CARGA | x + 1 | – | {i, r} siguiente; i ← k al final |
| CER | (0 o acc) + \|a−b\| | s3 + ~mejor + 1 (corte si hay acarreo) | {h, r} siguiente o i + 1 |
| B_ANT2, B_SCAN | npos + 1 | – | q + 1 |
| B_FIN, P_ULT | – | P_ULT: costo(L[n−1]) + ~mejor + 1 | j + 1 o ronda + 1 |
| P_PAR | acc + \|a−b\| (fila) | costo(b) + \|a−b\| (columna) | {b, r} siguiente |
| P_CMP | – | acc + ~mejor + 1 | {nxt + 1, 0}, o j + 1 / ronda + 1 al terminar |
| S_LEE0, S_LEE | – | – | r + 1 |
| S_ESC | – | – | j + 1 |

\|a−b\| = (d xor s) + s, donde d = a − b sale de U2 y s es su signo; el + s entra
como acarreo. "A ≥ B" es el acarreo de A + ~B + 1, así que U4 hace las comparaciones
sin un comparador aparte.

Por qué las unidades tienen nombre: escribir `x <= x + 1`, `q <= q + 1`,
`j <= j + 1`, etc. en cada estado haría que Quartus creara un sumador por línea (su
opción de compartir operadores viene apagada) y el diseño pasaría de 5 a unos 12.
`ghdl --synth` sobre la versión final encuentra exactamente 5 sumas/restas y ningún
comparador de orden.

## 5. Carta ASM

```mermaid
stateDiagram-v2
  [*] --> REPOSO
  REPOSO --> CAB0: Inicio
  CAB0 --> CAB
  CAB --> CARGA
  CARGA --> CARGA: faltan datos
  CARGA --> CER: último dato
  CER --> CER: pasada en curso
  CER --> B_ANT: fin de pasada Y (primera O cambio)
  CER --> S_LEE0: fin de pasada sin cambios
  B_ANT --> B_ANT2
  B_ANT2 --> B_SCAN
  B_SCAN --> B_SCAN: qd < M
  B_SCAN --> B_FIN: qd = M
  B_FIN --> P_PAR: 3 o más miembros
  B_FIN --> FG: 0, 1 o 2 miembros
  P_PAR --> P_PAR: fila en curso
  P_PAR --> P_CMP: último elemento de la fila en E2
  P_CMP --> FG: candidato gana con costo 0
  P_CMP --> P_ULT: era la penúltima fila
  P_CMP --> P_PAR: otra fila
  P_ULT --> FG
  FG --> B_ANT: j < K
  FG --> CER: j = K Y (primera O mov)
  FG --> S_LEE0: j = K, centros estables
  S_LEE0 --> S_LEE
  S_LEE --> S_LEE: r < U
  S_LEE --> S_ESC: r = U
  S_ESC --> S_LEE: j < K
  S_ESC --> FIN: j = K
  FIN --> CAB0: Inicio
```

FG no es un estado: es el bloque "fin de grupo" que comparten B_FIN, P_CMP y P_ULT
en el mismo flanco (C[j] ← ganador, mov, j + 1 o ronda + 1, y el destino). En el
VHDL está escrito una sola vez, después del `case`, porque las reglas del curso no
permiten procedimientos.

### 5.1 Transferencias por estado (lo nuevo respecto a v3)

| Estado | Condición | Transferencias al flanco | Siguiente |
|---|---|---|---|
| B_FIN | n ≥ 3 | p ← L[0].idx; acc ← 0; {b, r} ← {1, 0}; nxt ← 1; emitir ← 1; hay ← 0 | P_PAR |
| | n = 1 o 2 | C[j] ← L[0].idx; fin de grupo | FG |
| | n = 0 | fin de grupo (C[j] se conserva) | FG |
| P_PAR | emisión | X[p & r] y X[L[b].idx & r] a E1; r + 1, o {b + 1, 0} si r = U; emitir ← 0 en el último elemento | |
| | elemento en E2 | acc ← acc + \|a−b\|; col ← (primero ? L[b].costo : col) + \|a−b\| | |
| | último del par | L[b] ← {idx, col} | |
| | primer par (b = nxt) | costo_sig ← col; p_sig ← L[b].idx | |
| | último de la fila en E2 | | P_CMP |
| P_CMP | no hay mejor O acc < mejor | mejor ← acc; ganador ← p; hay ← 1 | |
| | ganador con acc = 0 | fin de grupo con p | FG |
| | nxt = n − 1 | | P_ULT |
| | otro caso | acc ← costo_sig; p ← p_sig; {b, r} ← {nxt + 1, 0}; nxt ← nxt + 1; emitir ← 1 | P_PAR |
| P_ULT | costo_sig < mejor | ganador = p_sig (si no, el ganador anterior); fin de grupo | FG |
| S_LEE0 | – | pide X[C[j] & 0]; r ← 1 | S_LEE |
| S_LEE | – | palabra[r − 1] ← dato; pide X[C[j] & r]; r + 1 | S_LEE / S_ESC |
| S_ESC | – | RAM[j] ← palabra con la coordenada D − 1 insertada; pide X[C[j + 1] & 0]; j ← j + 1; r ← 1 | S_LEE / FIN |

Al empezar una fila no hace falta leer L: `costo_sig` y `p_sig` se copian cuando
el primer par de la fila anterior, (a, a + 1), escribe L[a + 1]. Esa escritura ya
lleva el costo completo de a + 1 hasta la fila a, que es justo lo que la fila a + 1
necesita. Por eso entre filas solo se pierden 3 ciclos: 2 de vaciado de la tubería
y P_CMP.

### 5.2 Desglose del tablero (142 ciclos)

| Fase | Ciclos |
|---|---|
| Cabecera y carga (2 + m·D) | 12 |
| Primera asignación (puntos 2–4) | 14 |
| Ronda 1: grupo 0 (1 punto) lista 8; grupo 1 (4 puntos) lista 8 + pares 22 | 38 |
| Reasignación 1 | 22 |
| Ronda 2: grupo 0 (2 puntos) lista 8; grupo 1 (3 puntos) lista 8 + pares 13 | 29 |
| Reasignación 2 (sin cambios) | 22 |
| Escritura (k·D + 1) | 5 |
| **Total** | **142** |

Pares del grupo de 4 puntos: fila 0 con 3 pares (6 + 3 ciclos), fila 1 con 2 pares
(4 + 3), fila 2 con 1 par (2 + 3) y P_ULT (1) = 22.

## 6. Estructura del archivo

| Sección | Contenido |
|---|---|
| 1. Memorias | Instancias de X (`ram_x`), G (`ram_g`) y L (`ram_lc`) y sus direcciones por estado. |
| 2. Unidades funcionales | U1…U5 como asignaciones concurrentes. Son las únicas sumas/restas. |
| 3. Condiciones | Comparaciones de igualdad y decisiones con nombre (`corte`, `completo`, `sdone`, `espia`, `fg`, …). |
| 4. Proceso `unidades` | Operandos de U3, U4 y U5 por estado y valor siguiente de `{t, r}` (direcciona L por adelantado). |
| 5. Procesos `reg_estado` y `siguiente` | Unidad de control: registro de estado de 4 bits y estado siguiente. |
| 6. Proceso `datos` | Camino de datos: transferencias de registros en cada estado. |

Cumple las mismas reglas que la versión RTL: solo `std_logic` y `std_logic_vector`,
estados como literales, sin variables, constantes, funciones, procedimientos ni ciclos
(`sim/revisar_reglas.py` revisa `rtl/` y `alto_nivel/`).

## 7. Cómo usarla

```bash
DISENO=alto_nivel ./sim/simular.sh          # reglas, VHDL-93, 53 casos y LCD
python3 modelo/comparar_ciclos.py           # tabla v2.0 / v3 / v4 (después de simular ambas)
```

En la tarjeta: abrir `quartus_alto_nivel/kmedoides.qpf` en lugar de
`quartus/kmedoides.qpf`. Comparte con la versión RTL los pines, el reloj, la ROM
generada y los controles (`docs/03_tarjeta.md`).

## 8. Cuál entregar

En clase el profesor dijo que ordena por slices y que mira el tiempo solo si los
slices son parecidos (`docs/06_requisitos_clase.md` §2). La estimación para Xilinx da:

| Procesador | LUT Spartan-3E | Slices Spartan-3E (cota) | LUT Spartan-6 |
|---|---:|---:|---:|
| v3 | 815 | ≈ 428 | 513 |
| v4 | 2 035 | ≈ 1 038 | 963 |

Con ese criterio conviene entregar v3. v4 sirve como estudio de alternativas: 29 %
menos ciclos a cambio de unas 2,3 veces los slices. Si la síntesis de XST diera
slices parecidos, v4 ganaría por tiempo.

| Si el profesor mide… | Conviene |
|---|---|
| Slices de la síntesis de ISE, y el tiempo solo si empatan (lo que dijo en clase) | v3 |
| Solo RAM y sumadores (lo que fija la guía) y después tiempo | v4: empata en RAM y sumadores y usa 29 % menos ciclos en total. |
| Que la UC y el camino de datos sean entidades separadas con señales de control | v3 (`rtl/`). |
| Que el VHDL siga la carta ASM estado por estado | v4 (`alto_nivel/`). |
