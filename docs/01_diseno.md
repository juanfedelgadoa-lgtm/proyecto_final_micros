# Procesador K-medoides en FPGA · Documento de diseño v3

Laboratorio de Análisis y Diseño de Microprocesadores · Universidad Distrital

Este documento describe la versión v3, que es la que está implementada en `rtl/`.
Parte del diseño v2.0 (A+B: paradas anticipadas y centros estables) y conserva su
algoritmo, sus reglas de desempate y su organización UC/CD. Cambia la forma de
guardar los puntos y de alimentar la unidad de distancia.

## 0. Resumen

| Recurso | Límite de la guía | v2.0 (documento) | v3 (este diseño) |
|---|---|---|---|
| RAM bipuerto | 10 | 12 lógicas (10 bancos de X, G, salida) | 4 (X, G, L, salida) |
| Sumadores/restadores | 5 | 4 + comparadores aparte | 4 + 1 comparador = 5 |
| Ciclos, tablero 5/2/2 | – | 392 | **152** |
| Ciclos, dispersos 64/10/6 | – | 81 339 | **41 823** |
| Ciclos, 1024/10/15 aleatorio | – | 5 529 504 | **1 862 942** |

Las cifras de v2.0 salen de su modelo de la p. 49 (reproducido en
`modelo/comparar_ciclos.py`, que da exactamente las cifras de su p. 48). Las de v3
son el valor del contador T en la simulación VHDL. En los 53 casos de prueba y en
300 casos aleatorios adicionales los centros coinciden con el modelo de referencia.

### Decisiones y motivo

| # | Decisión | Motivo |
|---|---|---|
| 1 | X en **una** RAM bipuerto de 16 384 × 10, dirección = `índice & r` | La unidad de distancia consume un par de coordenadas por ciclo; dos puertos de una sola RAM lo entregan. Los 10 bancos de v2.0 no aportaban velocidad. Concatenar evita multiplicar `índice·D`. |
| 2 | Motor de distancia en **flujo continuo** | Se elimina el protocolo D0/D1/C1/C2/M3/M4/M5 de cada par. Una coordenada por ciclo, sin pausas entre centros, entre puntos ni entre candidatos. |
| 3 | **Lista L** con los miembros del grupo (1024 × 10) | En v2.0 cada candidato recorría los m puntos leyendo G (2 ciclos por punto ajeno al grupo). Ahora se arma la lista una vez por grupo (m + 3 ciclos) y cada candidato solo visita a sus compañeros. |
| 4 | Poda por coordenada y un solo comparador | El acumulador suma todo el costo del candidato coordenada por coordenada; la poda se revisa en cada suma. Las comparaciones de C2 y M6 de v2.0 sobran (sección 3.3). |
| 5 | \|a − b\| sin comparador | E1 resta; E2 suma `(d xor s) + s` metiendo el signo como acarreo de entrada. |
| 6 | Un incrementador para todos los índices | El contador `{t, r}` pasa a `{t+1, 0}` sumando `~r + 1`. Los demás índices usan la misma unidad en los ciclos en que el contador no avanza. |
| 7 | Lectura síncrona en todas las memorias | Es la única forma de que Quartus use bloques M9K. Con lectura combinacional, 160 Kbit de X se volverían flip-flops. |
| 8 | Formato de ROM, salida ancha y tope de rondas | Ver sección 1 y sección 8. |

## 1. Caja negra

```
            +-----------------------------------------+
 clk  ----->|                                         |----> final
 rst  ----->|                                         |----> dir_ram[3:0]
 inicio --->|          Procesador K-medoides          |----> hab_ram, pulso_ram
 y[17:0] -->|                                         |<---> datos_ram[99:0]
 x[13:0] <--|                                         |----> t_ciclos[31:0]
 leer_rom<--|                                         |----> k-1, D-1
 sel_grupo->|                                         |
            +-----------------------------------------+
```

| Señal | Dirección | Función |
|---|---|---|
| `clk`, `rst`, `inicio` | entra | Reloj, reset síncrono, inicio de una ejecución (desde reposo o desde Final). |
| `x`, `leer_rom` | sale | Dirección de la ROM y habilitador de lectura. `leer_rom` arranca en 0 y sube al aceptar `inicio`. |
| `y` | entra | Palabra de la ROM, un ciclo después de presentar `x` (ROM síncrona). |
| `dir_ram`, `hab_ram`, `pulso_ram` | sale | Dirección, habilitador general de escritura (alto durante el procesamiento) y pulso de escritura de cada centro. |
| `datos_ram` | bidireccional | El procesador conduce el bus mientras `hab_ram = 1`; después la RAM entrega la posición `dir_ram`. |
| `sel_grupo` | entra | Posición de la RAM que se consulta después de Final (switches). |
| `final` | sale | Se activa después de escribir el último centro. |
| `t_ciclos` | sale | Tiempo de procesamiento T en ciclos de reloj. |

**Medición de T.** T se pone en 0 al aceptar `inicio` y cuenta un ciclo por flanco
desde que `leer_rom` sube hasta el flanco que escribe el último centro. Cuando
`hab_ram` baja, T queda congelado.

**Formato de la ROM** (palabras de 18 bits).

| Palabra | Bits | Contenido |
|---|---|---|
| 0 (cabecera) | [17:14] | k − 1 (k = 2…15) |
| | [13:10] | D − 1 (D = 2…10) |
| | [9:0] | m − 1 (m = k+1…1024) |
| 1 … m·D | [9:0] | coordenada en complemento a 2; punto por punto, coordenada por coordenada |

La guía asigna 4 bits a k y 7 bits a "datos por dimensión", pero admite m = 1024 y no
dice dónde va D. Este formato conserva el campo de 4 bits del número de grupos,
amplía el conteo a 10 bits y agrega D. Cada campo guarda el último índice (valor − 1),
así m = 1024 cabe en 10 bits y la UC no necesita restar. **Hay que confirmarlo con el
docente**; si cambia, solo se modifican las tres rebanadas de `rom_dato` en el registro
de configuración de `rtl/camino_datos.vhd` y la función `codificar_rom` de
`modelo/kmedoides_ref.py`.

**Formato de la RAM de salida.** La guía pide l = k posiciones con la codificación de
la ROM. Cada posición j guarda el centro del grupo j completo en una palabra de
100 bits: la coordenada r ocupa los bits [10r+9 : 10r] en complemento a 2 y las
coordenadas r ≥ D valen 0. Un bus de datos y un bus de direcciones, como pide la guía.

## 2. Caja gris

```mermaid
flowchart LR
  UC["Unidad de control<br/>FSM de 15 estados<br/>+ decisiones del motor"]
  subgraph CD["Camino de datos"]
    direction TB
    MEM["Almacén<br/>X 16384x10 · G 1024x4 · L 1024x10 · C 15x10"]
    MOT["Motor de distancia<br/>emisión → E1 (U2) → E2 (U3, U4)"]
    IDX["Índices y contadores<br/>{t,r}, i, j, p, u, q · U5"]
    TIE["Tiempo y salida<br/>T (U1) · palabra de 100 bits"]
  end
  UC -- "selectores y habilitaciones" --> CD
  CD -- "comparaciones y marcas" --> UC
  ROM[(ROM)] --> CD
  CD <--> RAM[(RAM de salida)]
```

| Bloque | Tipo | Contenido |
|---|---|---|
| UC (`unidad_control.vhd`) | secuencial + combinacional | Registro de estado de 4 bits (15 estados codificados en binario) y toda la lógica de decisión: siguiente estado, selectores de multiplexores, habilitaciones de registros y memorias, y las decisiones de E2 (corte, completo, cero, fin de búsqueda, anulación de elementos en vuelo). |
| CD (`camino_datos.vhd`) | secuencial + combinacional | Todos los registros, las 3 RAM internas, el banco C, las 5 unidades aritméticas, multiplexores y comparadores de igualdad que informan a la UC. |
| X | RAM bipuerto | Coordenadas. Dirección `i & r` (14 bits). Puerto A: escritura en la carga; lectura del punto i (Cercano), del candidato p (Medoide) o del centro de salida. Puerto B: lectura de C[h] (Cercano) o del compañero q (Medoide). |
| G | RAM bipuerto | Etiqueta de grupo de cada punto. Puerto A escribe; puerto B lee la etiqueta previa (Cercano) o barre el grupo (lista). |
| L | RAM bipuerto | Miembros del grupo en curso. Puerto A escribe la lista y lee el siguiente candidato; puerto B lee el compañero que sigue. |
| C | banco de registros | Índice del medoide de cada grupo; lectura combinacional por h y por j. |

### Unidades aritméticas

| Unidad | Operación | Ancho | Usos |
|---|---|---|---|
| U1 | T + 1 | 32 | contador de ciclos |
| U2 | X[a,r] − X[b,r] | 11 con signo | etapa E1 |
| U3 | A + B + cin | 24 | E2: `acc + (d xor s) + s`; carga: `x + 1`; lista: `npos + 1` |
| U4 | suma ≥ mejor | 24 | corte de Cercano y poda de Medoide |
| U5 | A + B + 1 | 14 | `{t,r}` (con salto a `{t+1,0}`), i + 1, k, u + 1, q + 1, j + 1, ronda + 1 |

U3 y U5 se escriben como `(A & '1') + (B & cin)` para que la herramienta sintetice
un solo sumador con acarreo de entrada. La síntesis de GHDL (`ghdl --synth`) del
procesador produce exactamente 3 sumas/restas de vectores más el incremento de T y
1 comparador de orden (`>=`); el resto son comparaciones de igualdad y multiplexores.

## 3. Algoritmo

### 3.1 Pseudoalgoritmo (notación del curso)

```
Final = '0'; Hab_RAM = Leer_ROM = '0';
si Inicio = '1' [
 1. T = 0; Leer_ROM = Hab_RAM = '1';
    (K, U, M) = cabecera(ROM[0]);                      -- k-1, D-1, m-1
    ciclo i = 0 : M [ ciclo r = 0 : U [ X[i & r] = ROM[1 + i(U+1) + r]; ] ]
 2.   (en la misma pasada) ciclo j = 0 : K [ C[j] = j; G[j] = j; ]
    Leer_ROM = '0';
 3. primera = '1';
    ciclo i = K+1 : M [ G[i] = Cercano(i); ]
 4. repetir [
      mov = '0';
      ciclo j = 0 : K [ nuevo = Medoide(j); mov = mov O (nuevo ≠ C[j]); C[j] = nuevo; ]
      si primera = '0' Y mov = '0' [ salir; ]           -- centros estables (B)
      primera = '0'; cambio = '0';
      ciclo i = 0 : M [ nuevo = Cercano(i);
                        si nuevo ≠ G[i] [ cambio = '1'; ] G[i] = nuevo; ]
    ] hasta que cambio = '0';
 5. ciclo j = 0 : K [ RAM[j] = X[C[j] & 0] ... X[C[j] & U]; ]   -- una palabra por centro
    Hab_RAM = '0'; Final = '1';
 6. mientras Final = '1' [ LCD(RAM[switches], T); ]
]
```

```
Cercano(i) [                       -- centros en orden ascendente
  hay = '0';
  ciclo h = 0 : K [ s = 0; corte = '0';
    ciclo r = 0 : U [ s = s + |X[i&r] − X[C[h]&r]|;
                      si hay Y s ≥ mejor [ corte = '1'; salir ciclo r; ] ]
    si corte = '0' [ mejor = s; gan = h; hay = '1';
                     si s = 0 [ salir ciclo h; ] ] ]
  devolver gan; ]
```

```
Medoide(j) [
  L = [C[j] si G[C[j]] = j] ++ [q ≠ C[j] con G[q] = j, en orden ascendente];
  si L vacía [ devolver C[j]; ]
  si L tiene un elemento [ devolver L[0]; ]
  hay = '0';
  ciclo u = 0 : |L|−1 [ p = L[u]; s = 0; poda = '0';
    ciclo t = 0 : |L|−1 [ si t ≠ u [
      ciclo r = 0 : U [ s = s + |X[p&r] − X[L[t]&r]|;
                        si hay Y s ≥ mejor [ poda = '1'; salir ciclos t, r; ] ] ] ]
    si poda = '0' [ mejor = s; gan = p; hay = '1';
                    si s = 0 [ salir ciclo u; ] ] ]
  devolver gan; ]
```

### 3.2 Reglas que fijan el resultado

* **Cercano:** los centros se visitan en orden ascendente y solo una distancia
  estrictamente menor desplaza al ganador. En empate gana el grupo de menor índice.
* **Medoide:** se visita primero el centro anterior si sigue en el grupo y después
  los demás miembros en orden ascendente; solo una mejora estricta cambia el
  ganador. En empate se conserva el centro anterior y, si no está, el de menor índice.
  Un grupo vacío conserva su centro anterior; un grupo de un solo punto lo toma
  como centro.
* **Siembra:** C[j] = j y G[j] = j para j < k; la primera asignación solo recorre
  los puntos k … m−1 (pasos 2 y 3 de la guía).

Estas reglas son las mismas de v2.0 (pp. 10, 14 y 17 de ese documento), de modo que
v2.0 y v3 devuelven los mismos centros para cualquier entrada.

### 3.3 Por qué cada atajo conserva el resultado

1. **Corte en Cercano.** Cada término |a − b| es ≥ 0, así que la suma parcial solo
   crece. Si ya alcanzó al mejor completo, el centro actual no puede ser
   estrictamente menor y además llegó después: pierde el empate.
2. **La comparación final de C2 sobra.** La prueba `s ≥ mejor` también se hace con
   la última coordenada. Si un centro termina sin corte, su distancia es
   estrictamente menor que la mejor: es mejora sin comparar otra vez.
3. **La comparación de M6 sobra** por la misma razón: un candidato que llega al
   final sin poda tiene costo menor que el mejor.
4. **Cero termina la búsqueda.** Ninguna suma de términos no negativos es menor
   que 0, y una mejora tiene que ser estricta.
5. **No medir el candidato consigo mismo.** d(p,p) = 0; saltarlo no cambia el costo.
6. **Centros estables (B).** Si tras la primera reasignación ningún índice C[j]
   cambió, el paso 5 con los mismos centros y el mismo desempate produciría las
   mismas etiquetas que ya están en G. La primera reasignación es obligatoria
   porque las semillas no pasaron por Cercano (con puntos duplicados, la siembra
   puede dejar etiquetas que la asignación global cambia).

## 4. Motor de distancia en flujo continuo

### 4.1 Etapas

| Etapa | Ciclo | Qué ocurre |
|---|---|---|
| Emisión | c | El contador `{t, r}` y el punto activo forman las dos direcciones de X: puerto A `i & r` o `p & r`; puerto B `C[t] & r` (Cercano) o `L[t] & r` (Medoide). Se registran las marcas del elemento. |
| E1 | c+1 | Llegan X[a,r] y X[b,r]. U2 calcula d (11 bits); se registran `mag = d(9:0) xor s` y `s = d(10)`. |
| E2 | c+2 | U3 calcula `suma = (primero ? 0 : acc) + mag + s`; U4 compara `suma ≥ mejor`. La UC decide. |

Marcas de cada elemento: `válido`, `primero` (empieza la suma), `último` (cierra la
unidad), `última_unidad` (cierra la búsqueda), `unidad` (h en Cercano, p en
Medoide) y `paridad` de búsqueda (distingue el punto i del punto i+1 cuando ambos
están en vuelo).

### 4.2 Decisiones de E2 (UC, combinacionales)

```
corte    = válido Y hay_mejor Y (suma ≥ mejor)
completo = válido Y último Y NO corte            -- mejora estricta
cero     = completo Y (suma = 0)
fin_busq = (válido Y (corte O último) Y última_unidad) O cero
anular_E1      = (fin_busq O (corte Y unidad_E1 = unidad_E2)) Y misma paridad
anular_emisión = (fin_busq O (corte Y unidad_emisión = unidad_E2)) Y misma paridad
```

* Con `completo`: `mejor ← suma`, `ganador ← unidad`, `hay_mejor ← 1`.
* Con `fin_busq`: se publica el ganador (`completo ? unidad : ganador`) y
  `hay_mejor ← 0`. En Cercano se escribe G[i] y se acumula `cambio`; en Medoide se
  escribe C[j] y se acumula `mov`.
* Si la emisión va en la unidad cortada, salta a la siguiente (`{h+1, 0}` o el
  siguiente candidato). Si va en la búsqueda terminada, salta al punto siguiente.
* Un corte desperdicia como máximo 2 ranuras de emisión (los elementos en E1 y en
  emisión). Al pasar de un centro, un punto o un candidato al siguiente no hay
  pausa: el `mejor` actualizado en E2 ya está registrado cuando llega el primer
  elemento de la unidad siguiente.

### 4.3 Ejemplo con el tablero

Puntos (0,0), (2,0), (4,0), (5,0), (6,0); k = 2; D = 2.

Primera asignación del punto 2 = (4,0) con centros (0,0) y (2,0):

| Ciclo | Emisión | E1 | E2 | Decisión |
|---|---|---|---|---|
| c1 | h0 r0 | – | – | |
| c2 | h0 r1 | \|4−0\| = 4 | – | |
| c3 | h1 r0 | \|0−0\| = 0 | suma 4 (primero) | sin mejor aún |
| c4 | h1 r1 | \|4−2\| = 2 | suma 4, último | completo: mejor = 4, gan = 0 |
| c5 | punto 3, h0 r0 | 0 | suma 2 | 2 < 4, sigue |
| c6 | punto 3, h0 r1 | … | suma 2, último, última unidad | completo y fin: G[2] = 1 |

En régimen permanente cada punto ocupa k·D = 4 ciclos. La primera asignación de los
puntos 2, 3 y 4 toma 3·4 + 2 = 14 ciclos (el trazado de la simulación da 14).

Corte en la reasignación del punto 1 = (2,0) con centros (0,0) y (4,0): el centro 0
da distancia completa 2. En el centro 1 la primera coordenada ya suma |2−4| = 2 ≥ 2:
corte, gana el grupo 0 y G[1] pasa de 1 a 0 (el cambio de la p. 15 de v2.0).

Cero en la reasignación del punto 0 = (0,0): el centro 0 da distancia 0; se termina
la búsqueda y los elementos del centro 1 que estaban en vuelo se anulan.

Desglose completo de los 152 ciclos del tablero (traza de la simulación):

| Fase | Ciclos |
|---|---|
| Cabecera y carga (2 + m·D) | 12 |
| Primera asignación (puntos 2–4) | 14 |
| Ronda 1: listas (2 × 8) + Medoide | 16 + 25 |
| Reasignación 1 (5 puntos) | 22 |
| Ronda 2: listas (2 × 8) + Medoide | 16 + 17 |
| Reasignación 2 (sin cambios) | 22 |
| Escritura (k·(D+2)) | 8 |
| **Total** | **152** |

## 5. Carta ASM de la unidad de control

```mermaid
stateDiagram-v2
  [*] --> REPOSO
  REPOSO --> CAB0: Inicio
  CAB0 --> CAB
  CAB --> CARGA
  CARGA --> CARGA: faltan datos
  CARGA --> CER: último dato (i = K+1)
  CER --> CER: falta terminar la pasada
  CER --> B_ANT: fin de pasada Y (primera O cambio)
  CER --> S_LEE0: fin de pasada Y NO primera Y NO cambio
  B_ANT --> B_ANT2
  B_ANT2 --> B_SCAN
  B_SCAN --> B_SCAN: qd < M
  B_SCAN --> B_FIN: qd = M
  B_FIN --> MED: 2 o más miembros
  B_FIN --> B_ANT: 0 o 1 miembro Y j < K
  B_FIN --> CER: 0 o 1 miembro Y j = K Y (primera O mov)
  B_FIN --> S_LEE0: 0 o 1 miembro Y j = K Y NO primera Y NO mov
  MED --> MED: búsqueda en curso
  MED --> B_ANT: fin Y j < K
  MED --> CER: fin Y j = K Y (primera O mov)
  MED --> S_LEE0: fin Y j = K Y NO primera Y NO mov
  S_LEE0 --> S_LEE
  S_LEE --> S_LEE: r < U
  S_LEE --> S_CAP: r = U
  S_CAP --> S_ESC
  S_ESC --> S_LEE0: j < K
  S_ESC --> FIN: j = K
  FIN --> CAB0: Inicio
```

Contar y Hab_RAM valen 1 en todos los estados menos REPOSO y FIN. Leer_ROM vale 1
en CAB0, CAB y CARGA. El reset lleva a REPOSO desde cualquier estado. El tope de
rondas (constante `RONDA_ULTIMA` de `kmed_pkg.vhd`: 255 rondas) fuerza la salida a S_LEE0 al final de una
ronda de Medoide; no se alcanza en ninguno de los casos de prueba.

### 5.1 Bloques ASM por estado

| Estado | Salidas de estado | Condición | Operaciones al flanco | Siguiente |
|---|---|---|---|---|
| REPOSO | todo en 0 | Inicio | T ← 0; x ← 0 | CAB0 |
| CAB0 | Leer_ROM, Contar, Hab_RAM | – | x ← x+1 (U3) | CAB |
| CAB | ídem | – | K, U, M ← cabecera; x ← x+1; {i,r} ← 0; semilla ← 1; primera ← 1; ronda ← 0 | CARGA |
| CARGA | ídem; escribe X[i&r] ← y | – | x ← x+1 (U3), en cada ciclo | |
| | | semilla | C[i] ← i; G[i] ← i | |
| | | r = U Y i = K | semilla ← 0 | |
| | | r = U Y i = M | i_emisión, i_E2 ← K+1 (U5); {t,r} ← 0; emitir ← 1 | CER |
| | | otro caso | {i,r} ← siguiente (U5, salto si r = U) | CARGA |
| CER | motor en modo Cercano | ver 4.2 | emisión y E2 (5.2) | CER |
| | | fin_busq Y i_E2 = M Y (primera O cambio O Δ) | j ← 0; mov ← 0 | B_ANT |
| | | fin_busq Y i_E2 = M, sin cambios | j ← 0; {t,r} ← 0; palabra ← 0 | S_LEE0 |
| B_ANT | lee G[C[j]] | – | q, npos, hay_m, dos_m ← 0 | B_ANT2 |
| B_ANT2 | lee G[0] | G[C[j]] = j | L[0] ← C[j]; npos ← 1 (U3); primero ← C[j] | |
| | | – | q ← 1 (U5) | B_SCAN |
| B_SCAN | lee G[q] | G[qd] = j Y qd ≠ C[j] | L[npos] ← qd; npos ← npos+1 (U3); prevL ← lastL; lastL ← npos | |
| | | – | q ← q+1 (U5); qd ← q | |
| | | qd = M | | B_FIN |
| B_FIN | | 2 o más miembros | p ← L[0]; propio ← 0; u ← 1; {t,r} ← {1,0}; emitir ← 1 | MED |
| | | 1 miembro | C[j] ← primero; mov ← mov O (primero ≠ C[j]) | |
| | | 0 o 1 miembro | j ← j+1 o fin de ronda (ronda ← ronda+1) | B_ANT / CER / S_LEE0 |
| MED | motor en modo Medoide | fin_busq | C[j] ← ganador; mov ← mov O (ganador ≠ C[j]); j ← j+1 o fin de ronda | B_ANT / CER / S_LEE0 |
| S_LEE0 | lee X[C[j] & 0] | – | r ← 1 | S_LEE |
| S_LEE | lee X[C[j] & r] | – | palabra[r−1] ← dato | |
| | | r < U | r ← r+1 | S_LEE |
| | | r = U | | S_CAP |
| S_CAP | | – | palabra[U] ← dato | S_ESC |
| S_ESC | Pulso_RAM; bus = palabra; dir = j | j < K | j ← j+1; r ← 0; palabra ← 0 | S_LEE0 |
| | | j = K | (último flanco contado) | FIN |
| FIN | Final; Hab_RAM = 0; dir = switches | Inicio | T ← 0; x ← 0 | CAB0 |

Δ es el cambio de etiqueta del último punto de la pasada, que se evalúa en el mismo
flanco en que se decide (igual que en S5 de v2.0).

### 5.2 Lado de emisión del motor (rombos en orden de prioridad)

**Cercano** (contador `{h, r}`, punto `i`):

| Condición | Acción |
|---|---|
| anular_emisión Y fin_busq | si i = M: emitir ← 0; si no: i ← i+1 (U5), {h,r} ← 0, paridad ← no paridad |
| anular_emisión (corte del centro que se emite) | {h,r} ← {h+1, 0} (U5 con salto) |
| r < U | r ← r+1 |
| r = U Y h < K | {h,r} ← {h+1, 0} |
| r = U Y h = K Y i < M | i ← i+1; {h,r} ← 0; paridad ← no paridad |
| r = U Y h = K Y i = M | emitir ← 0 |

**Medoide** (contador `{t, r}`, candidato `p = L[propio]`):

| Condición | Acción |
|---|---|
| anular_emisión Y fin_busq | emitir ← 0 |
| anular_emisión (poda del candidato que se emite) | siguiente candidato: p ← L[u]; propio ← u; u ← u+1 (U5); {t,r} ← 0 |
| r = 0 Y t = propio | no emite; {t,r} ← {t+1, 0} |
| r < U | r ← r+1 |
| r = U Y t < último | {t,r} ← {t+1, 0} |
| r = U Y t = último Y quedan candidatos | siguiente candidato |
| r = U Y t = último Y no quedan | emitir ← 0 |

`último` es lastL, o prevL cuando el candidato es el último de la lista. La lectura
de L va un ciclo adelantada: el puerto B recibe la `t` del próximo elemento y el
puerto A ya tiene el próximo candidato `L[u]`.

## 6. Tabla de operaciones y uso de recursos por estado

| Estado | X puerto A | X puerto B | G | L | U1 | U2 | U3 | U4 | U5 |
|---|---|---|---|---|---|---|---|---|---|
| CAB0, CAB | – | – | – | – | T+1 | – | x+1 | – | – |
| CARGA | escribe i&r | – | escribe semilla | – | T+1 | – | x+1 | – | {i,r} / K+1 |
| CER | lee i&r | lee C[h]&r | B lee G[i_E2]; A escribe G[i_E2] | – | T+1 | resta | acumula | corte | {h,r} o i+1 |
| B_ANT … B_SCAN | – | – | B lee G[q] | A escribe L[npos] | T+1 | – | npos+1 | – | q+1 |
| B_FIN | – | – | – | B lee L[1] | T+1 | – | – | – | j+1 / ronda+1 |
| MED | lee p&r | lee L[t]&r | – | A lee L[u]; B lee L[t] | T+1 | resta | acumula | poda | {t,r} / u+1 / j+1 |
| S_LEE0 … S_CAP | lee C[j]&r | – | – | – | T+1 | – | – | – | r+1 |
| S_ESC | – | – | – | – | T+1 | – | – | – | j+1 |

Cada unidad hace a lo sumo una operación por flanco. U5 atiende un solo operando por
flanco: el contador del motor avanza en los ciclos de emisión, y los índices i, u,
j y ronda avanzan en los flancos en que el contador se pone en una constante.

## 7. Recursos

### 7.1 Memorias

| Memoria | Palabras × bits | Bits lógicos | M9K estimados (Cyclone IV) |
|---|---|---|---|
| X | 16 384 × 10 | 163 840 | 20 (8K × 1) |
| G | 1 024 × 4 | 4 096 | 1 |
| L | 1 024 × 10 | 10 240 | 2 |
| RAM de salida | 16 × 100 | 1 600 | 3 (256 × 36) |
| **Total** | 4 RAM bipuerto | 179 776 | 26 |

En v2.0, X ocupa 10 bancos de 1 024 × 10 = 102 400 bits, también 20 M9K (2 por banco
de 10 bits). La concatenación `índice & r` deja sin usar las posiciones r = D…15, pero
en bloques físicos no cuesta más porque cada M9K de 8K × 1 aporta un bit de ancho. La
cifra final de bloques la decide Quartus. La ROM de prueba es aparte (no es RAM) y
su tamaño depende del juego de datos (1 024 × 18 para el juego por omisión).

### 7.2 Registros del camino de datos

| Grupo | Registros | Bits |
|---|---|---|
| Tiempo y configuración | T, k−1, D−1, m−1 | 50 |
| Índices | x, {t,r}, i_emisión, i_E2, j, p, propio, u, último, q, qd, npos, lastL, prevL, primero | 152 |
| Banderas | emitir, primero_pend, paridad, hay_m, dos_m, primera, cambio, mov, semilla, hay_mejor | 10 |
| Tubería | marcas de E1 y E2 (2 × 15), mag, signo | 41 |
| Resultado de búsqueda | acc, mejor, ganador | 58 |
| Banco C | 16 × 10 | 160 |
| Salida | palabra de 100 bits, r retardado, ronda | 112 |
| **Total** | | 583 |

v3 usa más registros que v2.0 (las marcas de la tubería y el manejo de la lista). Son
583 flip-flops frente a los 114 480 elementos lógicos de la EP4CE115; el límite de la
guía está en RAM y sumadores, que es donde v3 ahorra.

## 8. Supuestos y pendientes

1. **Cabecera de la ROM.** Formato propio (sección 1) hasta que el docente confirme.
2. **RAM de salida ancha.** Una palabra de 100 bits por centro (l posiciones). Si el
   docente pide una coordenada por palabra, cambia solo el bloque de salida
   (S_LEE…S_ESC escribirían D palabras por centro).
3. **Tope de rondas.** 255 rondas. La guía no lo exige; en clase se mencionó un
   máximo de iteraciones. Se cambia con la constante `RONDA_ULTIMA` de `kmed_pkg.vhd`.
4. **Frecuencia.** La ruta más larga va de los registros de E2 al contador de emisión
   (U3 → U4 → decisión → U5). Falta medirla con el analizador de tiempos de Quartus a
   50 MHz. Si no cumple, T no cambia (cuenta ciclos): basta con bajar el reloj.
5. **Periféricos.** La conversión a decimal y el controlador de la LCD tienen sus
   propios contadores. No forman parte del procesador K-medoides y no usan sus
   unidades aritméticas.
