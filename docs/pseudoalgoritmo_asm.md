# Pseudoalgoritmo y carta ASM del procesador K-medoides

Formato del Taller 6: primero el pseudoalgoritmo por bloques de colores y luego
su traducción a la carta ASM. La carta corresponde a `vhdl/kmedoides.vhd`: cada
estado de la carta es un estado del `case st` y dura un ciclo de reloj.

Las figuras están en `docs/figuras/`: cada una es un archivo de draw.io
(`.drawio`, se abre y edita en https://app.diagrams.net) con su `.png` exportado.
Los `.drawio` se regeneran con `python3 docs/figuras/generar_figuras.py`.
Colores de la carta: estados en azul, decisiones en amarillo y asignaciones
condicionales en verde.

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
XST lo confirma: *finite state machine for signal st: States 17, Transitions 35,
Inputs 11, Outputs 20*. XST escogió codificación one-hot (17 flip-flops), que
en FPGA es más rápida que la binaria.

## 4. Del ASM al VHDL

`vhdl/kmedoides.vhd` se escribe directamente desde la carta, como en los
ejemplos de clase (`ASM_contador_unos`, `ASM_Sumax`):

| En la carta | En el VHDL |
|---|---|
| estado S0 … S16 | `type estados_asm is (s0, s_cab1, …, s_fin)` y una rama `when s_xxx =>` del `case st` |
| caja de estado | asignaciones dentro de la rama (`best <= (others => '1');`) |
| caja de decisión | `if … then … else` dentro de la rama |
| caja de asignación condicional | asignación dentro del `if` (`if menor = '1' then best <= acc; …`) |
| flecha al estado siguiente | `st <= s_xxx;` |
| salida de Moore (`HAB_RAM`, `LEER_ROM`, `WE_RAM`, `FINAL`) | `hab <= '0' when st = s0 or st = s_fin else '1';` fuera del proceso |

Ejemplo, S6 de la carta y su rama en el VHDL:

```vhdl
when s_cerf =>                                 -- S6: G[I] <- GAN* ; I <- I + 1
  if g_q /= win_now then                       -- decisión GAN* ≠ G[I]
    cambio <= '1';                             -- asignación condicional
  end if;
  best <= (others => '1');                     -- MEJOR <- MÁX
  cnt  <= sig;                                 -- I <- I + 1 ; H <- 0 ; R <- 1
  st   <= s_cer;                               -- vuelve a S5
```

Tres cosas de la carta no están dentro del `case`, porque son hardware que
trabaja en todos los estados:

1. **Escrituras en memoria** (`X[I,R] ← ROM`, `G[I] ← GAN`, `L[ULT+1] ← Q`,
   `C[J] ← GAN`, `RAM[J,R] ← X`). Las memorias son entidades aparte (modelo de
   RAM de clase), así que el estado activa su `we` y elige su dirección:
   `g_we <= '1' when … or st = s_cerf else '0';`.
2. **Las 5 unidades aritméticas** (`t + 1`, `aux + 1`, `(cnt or masc) + 1`, la
   resta y la suma). Cada una se escribe una sola vez y los estados usan su
   resultado; así XST no pone un sumador por cada `x <= x + 1` de la carta.
3. **`T ← T + 1`** y la tubería del acumulador (`acc <= suma`), que actúan en
   todos los estados con `HAB_RAM = 1`.

**Comprobación.** Se simularon 7 juegos (tablero, empates, extremos, d10_k15,
separados y dos con grupos vacíos: aleatorio_22 y aleatorio_38), cada uno dos
veces seguidas, registrando el estado del VHDL en cada ciclo. El hardware
recorrió 32 transiciones distintas entre estados y son exactamente las 32 de la
carta: ninguna sobra y ninguna falta. El número de ciclos fuera de S0 y S16 es
igual a T (224 en tablero, 13 473 en separados).

## 5. Visualizador (LCD)

El visualizador es el segundo bloque. Toma el centro elegido con los
interruptores (`J = SW`) y la coordenada `R` (botón BTN_EAST), lee
`RAM[J,R]` y la muestra con el número de ciclos `T`:

```
C03 x01 = -512
T=001929818
```

### 5.1 Pseudoalgoritmo

![Pseudoalgoritmo del visualizador](figuras/pseudo_visualizador.png)

*Figura 3. Pseudo algoritmo del visualizador.*

1. El **rectángulo rosa** es el arranque de la LCD: espera 21 ms después del
   encendido y escribe las 7 órdenes de configuración (`38h`: bus de 8 bits y
   2 líneas; `06h`: avance a la derecha; `0Ch`: pantalla encendida; `01h`:
   borrar).
2. El **rectángulo rojo** refresca la pantalla sin parar. Por cada línea carga
   el número que va a mostrar (`|RAM[J,R]|` en la línea 1, `T` en la línea 2),
   lo pasa a decimal, escribe la dirección de la línea (`80h` o `C0h`) y luego
   sus 16 caracteres.
3. El **rectángulo verde** es la conversión a decimal ("doble dabble"): 32
   desplazamientos; antes de cada uno, a cada dígito que vale 5 o más se le
   suma 3 (es una tabla, `ajuste_bcd.vhd`, no un sumador).
4. El **rectángulo azul** es una escritura en la LCD: pone el dato y `RS`,
   sube `E` en los ciclos 16 … 31 (320 ns) y espera a que la LCD termine.
5. El **rectángulo morado** es lo que pasa en todo momento: los interruptores
   eligen `J` y el botón avanza `R` de 1 a `D`.

`|RAM[J,R]|` se obtiene sin sumador: en complemento a 2 basta con invertir los
bits que están por encima del primer 1 (empezando por la derecha).

### 5.2 Carta ASM

![Carta ASM del visualizador](figuras/asm_visualizador.png)

*Figura 4. Diagrama ASM del visualizador.*

| Estado | Nombre en el VHDL | Qué hace | Duración |
|---|---|---|---|
| S0 | `s_espera` | espera de encendido | 21 ms |
| S1 | `s_orden` | una orden de arranque (`N` = 0 … 6) | 21 ms cada una |
| S2 | `s_dir` | dirección de la línea; en los ciclos 0 … 31 convierte el número a decimal | 41 µs |
| S3 | `s_car` | un carácter (`N` = {LÍNEA, COL}) | 41 µs cada uno |

* `N` sirve para las dos cosas: cuenta las órdenes de arranque (0 … 6) y luego
  la posición en pantalla (`LÍNEA = N(4)`, `COL = N(3:0)`). Con 5 bits, después
  de `N = 31` vuelve a 0 (línea 1). `N` solo se borra o suma 1, así XST lo arma como
  contador y no como un sexto sumador.
* Las salidas `LCD_DB`, `LCD_RS` y `E` dependen solo del estado y de `CONT`
  (Moore). `LCD_RW = 0` siempre.
* Una pantalla completa son 34 escrituras (2 direcciones + 32 caracteres):
  1,4 ms. El cambio de interruptor o de coordenada se ve casi al instante.
* El reset (BTN_SOUTH) lleva el visualizador a S0, igual que al procesador.

**Comprobación.** `sim/tb_sistema.vhd` tiene un modelo de la LCD que revisa la
secuencia de arranque `38 38 38 38 06 0C 01`, que `E` dure al menos 230 ns, que
`RS` y el dato estén listos 40 ns antes de subir `E`, que la primera orden
llegue después de 15 ms, y el texto final (`C00 x01 = -399`,
`T=000013473`, `C00 x02 = -398`, `C03 x02 =  352`). Pasa.

## 6. Reloj: ¿hace falta un divisor de frecuencia?

No. Todo el sistema usa el reloj de 50 MHz de la tarjeta:

* **Procesador.** Debe correr lo más rápido posible, porque el tiempo de
  procesamiento es criterio de evaluación y `T` cuenta ciclos de este reloj.
  Con un reloj dividido el mismo algoritmo tardaría más.
* **LCD y botones.** Necesitan tiempos lentos (21 ms, 41 µs, 10,5 ms), pero se
  obtienen con contadores que trabajan con el mismo reloj: `CONT` en el
  visualizador y el contador de 19 bits del antirrebote. Estos contadores
  hacen el papel del divisor, pero como habilitadores (deciden *cuándo* actuar)
  y no como un reloj nuevo.
* Generar un reloj con lógica (un flip-flop que divide) crea un segundo dominio
  de reloj que no pasa por la red global de reloj de la FPGA, con retardos
  distintos entre flip-flops. En FPGA la práctica recomendada es un solo reloj
  y habilitadores.

50 MHz es posible: en ISE, con la velocidad de la tarjeta (−5), la síntesis da
13,8 ns en el camino crítico y después de Place & Route el mejor periodo es
18,09 ns con *Area*. Los dos son menores que 20 ns.
