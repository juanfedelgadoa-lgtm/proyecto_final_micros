# Pseudoalgoritmo y carta ASM del procesador K-medoides

Formato del Taller 6: primero el pseudoalgoritmo por bloques de colores y luego
su traducción a la carta ASM. La carta corresponde a `vhdl/kmedoides.vhd`: cada
estado de la carta es un estado del `case st` y dura un ciclo de reloj.

Las figuras están en `docs/figuras/` (`.png` para el informe, `.svg` para
ampliar sin perder calidad) y se regeneran con
`python3 docs/figuras/generar_figuras.py`.

## 1. Pseudoalgoritmo

![Pseudoalgoritmo](figuras/pseudoalgoritmo.png)

*Figura 1. Pseudo algoritmo propuesto para la solución del problema planteado.*

Como se aprecia en la Figura 1, el pseudoalgoritmo tiene siete bloques:

1. El **rectángulo rosa** es el procedimiento previo al cálculo. Se inicializan
   `FINAL` y `HAB` en 0 y, cuando `INICIO = 1`, se pone el contador de tiempo
   `T` en 0, se leen de la posición 0 de la ROM el número de grupos `K`, las
   dimensiones `D` y el número de datos `M` (`M = 0` en la ROM significa 1024),
   y se copian las `M·D` coordenadas a la memoria `X`. Los primeros `K` puntos
   son los centros iniciales: `C[I] = I` y `G[I] = I` (pasos 1 y 2 de la guía).
2. El **rectángulo rojo** asigna cada punto al grupo más cercano. La primera
   vez empieza en `I0 = K`, porque las semillas ya tienen grupo (paso 3); las
   demás veces recorre todos los puntos (paso 5). Si ningún punto cambió de
   grupo (`CAMBIO = 0`) se termina (paso 6).
3. El **rectángulo azul** calcula la distancia Manhattan entre el punto `I` y
   el centro `H`, sumando `|X[I,R] − X[C[H],R]|` en las `D` coordenadas. Solo
   una distancia estrictamente menor cambia el ganador, así un empate queda en
   el grupo de menor índice.
4. El **rectángulo verde** recalcula el centro (medoide) de cada grupo `J`
   (paso 4). Un grupo vacío (`ULT = −1`) conserva su centro. Si ningún centro
   se movió, la reasignación daría las mismas etiquetas y también se termina.
5. El **rectángulo amarillo** arma la lista `L` con los miembros del grupo `J`
   recorriendo `G`; `ULT` es la posición del último miembro.
6. El **rectángulo café** calcula el costo del candidato `L[U]`: la suma de sus
   distancias a todos los miembros `L[P]`. Los ciclos se detienen en cuanto el
   costo parcial ya no puede ganar (`GANA = 0`), porque sumar más términos solo
   lo haría crecer (poda). `GANA` deja ganar al centro anterior en un empate.
7. El **rectángulo morado** escribe las `D` coordenadas de cada centro en la
   RAM de salida y baja `HAB`, lo que termina el conteo de `T`.

## 2. Carta ASM

![Carta ASM](figuras/asm_kmedoides.png)

*Figura 2. Diagrama ASM del algoritmo de solución propuesto.*

La carta tiene **17 estados** (S0 … S16), con cajas de estado (rectángulos),
cajas de decisión (rombos) y cajas de asignación condicional (rectángulos
redondeados). A diferencia del Taller 6, que no tiene cajas condicionales
(máquina de Moore pura), aquí las transferencias de registros sí usan cajas
condicionales, como en el ejemplo Mealy del contador de unos visto en clase.
Así un mismo estado decide y actúa en el mismo ciclo, y el algoritmo cabe en 17
estados sin ciclos de espera extra. Las salidas de la caja negra sí son de
Moore: dependen solo del estado.

| Estado | Nombre en el VHDL | Qué hace |
|---|---|---|
| S0 | `s0` | reposo: espera `INICIO` |
| S1, S2 | `s_cab1`, `s_cab2` | lee la cabecera de la ROM (K, D, M) |
| S3, S4 | `s_lee1`, `s_lee2` | copia cada coordenada de la ROM a X; siembra C y G |
| S5, S6 | `s_cer`, `s_cerf` | grupo más cercano de cada punto |
| S7, S8 | `s_lis`, `s_scan` | lista L de los miembros del grupo J |
| S9 … S12 | `s_mc0`, `s_med`, `s_md1`, `s_md2` | costo de cada candidato y mejor candidato |
| S13 | `s_gf` | guarda el centro del grupo J y decide si sigue |
| S14, S15 | `s_sal1`, `s_sal2` | escribe los centros en la RAM de salida |
| S16 | `s_fin` | fin: `FINAL = 1`, espera un nuevo `INICIO` |

**Convenciones de la carta**

* Las asignaciones de un estado se cumplen al final del ciclo; las decisiones
  usan el valor que tienen los registros durante el ciclo.
* `HAB_RAM = 1` en S1 … S15, y en todos esos estados `T ← T + 1`; por eso `T`
  cuenta desde la primera lectura de la ROM hasta la última escritura de la
  RAM. `LEER_ROM = 1` en S1 … S4, `WE_RAM = 1` en S15 y `FINAL = 1` en S16.
* `AVANZA (I, R)`: `R ← R + 1`, y si `R = D` entonces `R ← 1` e `I ← I + 1`.
  Lo hace un solo sumador con máscara (lo mismo para `(H, R)` y `(P, R)`).
* `GANA`: `ACC < MEJOR`, o `ACC = MEJOR` si `L[U]` es el centro anterior `C[J]`.
* `PODA`: `GANA` estuvo en 0 en el ciclo anterior (se guarda en un registro).
* `GAN*`: el ganador incluyendo la última distancia del punto, que termina de
  sumarse en S6 (si es menor, `H`; si no, `GAN`).
* `MOVIÓ`: el grupo no está vacío y `GAN ≠ C[J]`.
* **Estados de espera.** Las memorias entregan el dato un ciclo después de
  recibir la dirección. S1 y S3 esperan la ROM, S14 espera X y S11 espera que
  el último término entre a `ACC`. En S5 y S10 cada ciclo se pide una
  coordenada nueva mientras `ACC` suma la anterior; por eso en S5 la distancia
  se compara cuando está completa, dos ciclos después de pedir su última
  coordenada.

**Pasos de la guía en la carta**

| Paso de la guía | Estados |
|---|---|
| 1. Leer el número de clusters | S1, S2 |
| 2. Los primeros l datos son los centros | S4 (`C[I] ← I`, `G[I] ← I`) |
| 3. Asignar x_i (i = l+1 … m) al centro más cercano | S5, S6 desde `I = K` |
| 4. Recalcular el medoide de cada grupo | S7 … S13 |
| 5. Asignar todos los x_i | S5, S6 desde `I = 0` |
| 6. Si un punto cambió de grupo, volver al paso 4 | decisión `CAMBIO = 0` después de S5 |
| (extra) Si ningún centro se movió, el paso 5 no cambiaría nada | decisión después de S13 |
| Escribir los centros en la RAM | S14, S15 |

## 3. Unidad de control

Igual que en el Taller 6, la descripción es de alto nivel: la carta define los
estados y las señales de estado, y XST arma la palabra de control.

**Entradas:** `INICIO`, el reloj, el reset y 10 señales de estado del camino de
datos:

| Señal (VHDL) | Pregunta |
|---|---|
| `a_es_m` | I = M (o Q = M) |
| `b_es_k` | H = K |
| `c_es_d` | R = D |
| `b_es_n` | P = ULT |
| `a_es_n` | U = ULT |
| `vacio` | ULT = −1 |
| `poda` | el costo parcial ya no gana |
| `cambio` | alguna etiqueta o centro cambió |
| `movio` | el centro del grupo J cambió |
| `jmas_es_k` | J + 1 = K |

**Salidas:** `FINAL` y la palabra de control.

El registro de estado necesita 5 bits (17 estados, hasta 32). El informe de
XST lo confirma: *finite state machine for signal st: States 17, Transitions 36,
Inputs 11, Outputs 20*. XST escogió codificación one-hot (17 flip-flops), que
en FPGA es más rápida que la binaria.

## 4. Comprobación de la carta

Se simularon 7 juegos (tablero, empates, extremos, d10_k15, separados y dos con
grupos vacíos: aleatorio_22 y aleatorio_38), cada uno dos veces seguidas,
registrando el estado del VHDL en cada ciclo. El hardware recorrió 32
transiciones distintas entre estados y son exactamente las 32 de la carta:
ninguna sobra y ninguna falta. El número de ciclos fuera de S0 y S16 es igual a
T (224 en tablero, 13 473 en separados).
