# Pseudoalgoritmo y carta ASM del procesador K-medoides

Este documento sigue el orden del Taller 6 (pseudoalgoritmo → carta ASM → señales
de la unidad de control). Corresponde a `vhdl/kmedoides.vhd`: cada estado de la
carta es un estado del `case st` y dura un ciclo de reloj.

Las figuras están en `docs/figuras/` (PNG para el informe, SVG para ampliar sin
perder calidad). Se generan con `python3 docs/figuras/generar_figuras.py` y Graphviz.

## 1. Pseudoalgoritmo

![Pseudoalgoritmo](figuras/pseudoalgoritmo.png)

*Figura 1. Pseudoalgoritmo. En naranja, el estado de la carta ASM que ejecuta cada línea.*

El pseudoalgoritmo tiene cuatro bloques principales y dos sub-bloques:

1. **Rosa (inicio, cabecera y carga).** Con `FINAL = 0` se espera `INICIO`. Se
   leen k, D y m de la posición 0 de la ROM y luego las m·D coordenadas, que se
   guardan en la memoria X. Los primeros k puntos son las semillas: `C[h] = h`
   y `G[h] = h` (pasos 1 y 2 de la guía).
2. **Rojo (grupo más cercano).** Cada punto se asigna al centro con menor
   distancia. La primera vez se empieza en `i0 = k` (las semillas ya tienen
   grupo, paso 3); las demás veces se recorren todos los puntos (paso 5). Si
   ninguna etiqueta cambió, se va a la salida (paso 6).
   * **Azul (distancia Manhattan).** `ACC` suma `|X[i,r] − X[C[h],r]|` sobre las
     D coordenadas. Solo una distancia estrictamente menor cambia el ganador,
     así un empate queda en el grupo de menor índice.
3. **Verde (medoides, paso 4).** Para cada grupo j se arma la lista L de sus
   miembros recorriendo G, y se busca el miembro con menor suma de distancias.
   Un grupo vacío conserva su centro. Si ningún centro se movió, la
   reasignación daría las mismas etiquetas, así que también se va a la salida.
   * **Amarillo (costo del candidato con poda).** Se suma la distancia del
     candidato L[u] a cada miembro L[t]. En cuanto el costo parcial ya no puede
     ganar (`NO MENOR`), se pasa al siguiente candidato: sumar más términos solo
     lo haría crecer. `MENOR` deja ganar al centro anterior en un empate.
4. **Morado (salida).** Se copian las D coordenadas de cada centro a la RAM de
   salida y se baja `HAB` (termina el conteo de T).

Versión en texto (para copiar al informe):

```
FINAL = 0 ; HAB = 0                                              S0
SI INICIO = 1                                                    S0
[ T = 0 ; x = 0                                                  S0
  k = ROM[0](17:14) ; D = ROM[0](13:10)                          S1, S2
  m = ROM[0](9:0)          (0 = 1024)                            S2
  CICLO i = 0 : m-1
  [ CICLO r = 1 : D
    [ X[i,r] = ROM[x] ; x = x + 1                                S3, S4
      SI r = 1 : [ G[i] = i ; C[i] = i ]        (semillas)       S4
  ] ]
  CAMBIO = 1 ; i0 = k                                            S3
  MIENTRAS 1
  [ CICLO i = i0 : m-1                          (grupo más cercano)
    [ MEJOR = máx                                                S3, S6, S13
      CICLO h = 0 : k-1
      [ ACC = 0                                                  S5
        CICLO r = 1 : D [ ACC = ACC + |X[i,r] - X[C[h],r]| ]     S5
        SI ACC < MEJOR : [ MEJOR = ACC ; GAN = h ]               S5, S6
      ]
      SI G[i] ≠ GAN : CAMBIO = 1                                 S6
      G[i] = GAN                                                 S6
    ]
    SI CAMBIO = 0 : ir a SALIDA                 (paso 6)         S5
    CAMBIO = 0                                                   S5
    CICLO j = 0 : k-1                           (medoides)
    [ ÚLT = -1 ; MEJOR = máx                                     S7
      CICLO q = 0 : m-1
      [ SI G[q] = j : [ ÚLT = ÚLT + 1 ; L[ÚLT] = q ] ]           S8
      CICLO u = 0 : ÚLT                         (candidato L[u])
      [ ACC = 0                                                  S9
        CICLO t = 0 : ÚLT ; CICLO r = 1 : D
        [ ACC = ACC + |X[L[u],r] - X[L[t],r]|                    S10
          SI NO MENOR : siguiente u             (poda)           S10
        ]
        SI MENOR : [ MEJOR = ACC ; GAN = L[u] ]                  S11, S12
      ]
      SI ÚLT ≠ -1 : [ SI GAN ≠ C[j] : CAMBIO = 1 ; C[j] = GAN ]  S13
    ]
    SI CAMBIO = 0 : ir a SALIDA                                  S13
    CAMBIO = 0 ; i0 = 0                                          S13
  ]
  SALIDA:
  CICLO j = 0 : k-1 ; CICLO r = 1 : D
  [ RAM[j,r] = X[C[j],r] ]                                       S14, S15
  HAB = 0 ; FINAL = 1                                            S16
]
MENOR: ACC < MEJOR, o ACC = MEJOR si L[u] = C[j] (solo en el medoide)
ÚLT:   índice del último miembro de la lista L (-1 = lista vacía)
```

## 2. Carta ASM

### 2.1 Vista general

![Vista general](figuras/asm_general.png)

*Figura 2. Fases del algoritmo y estados de cada una.*

### 2.2 Carta detallada

La carta tiene **17 estados** (S0 … S16). Para que se lea mejor está partida en
cuatro figuras; los círculos punteados indican a qué figura sigue el flujo
("a S5 (fig. B)"). La carta en una sola figura está en
[`figuras/asm_completo.png`](figuras/asm_completo.png).

| Figura | Estados | Fase |
|---|---|---|
| [A](figuras/asm_a_carga.png) | S0 … S4 | inicio, cabecera y carga de X |
| [B](figuras/asm_b_cercano.png) | S5, S6 | grupo más cercano |
| [C](figuras/asm_c_medoides.png) | S7 … S13 | lista de miembros y medoides |
| [D](figuras/asm_d_salida.png) | S14 … S16 | escritura de la RAM de salida y fin |

![Fig. A](figuras/asm_a_carga.png)

*Figura 3 (fig. A). Inicio, cabecera y carga.*

![Fig. B](figuras/asm_b_cercano.png)

*Figura 4 (fig. B). Grupo más cercano.*

![Fig. C](figuras/asm_c_medoides.png)

*Figura 5 (fig. C). Medoides.*

![Fig. D](figuras/asm_d_salida.png)

*Figura 6 (fig. D). Salida y fin.*

### 2.3 Cómo leer la carta

* **Rectángulo:** caja de estado; lo que dice se hace en ese ciclo.
  **Rombo:** decisión (señal de estado que viene del camino de datos).
  **Rectángulo redondeado:** asignación condicional (solo se hace si se llega
  por ese camino). **Recuadro punteado:** bloque ASM (un estado con sus
  decisiones).
* Las salidas de la caja negra dependen solo del estado (Moore):
  `HAB_RAM = 1` en S1 … S15, `LEER_ROM = 1` en S1 … S4, `WE_RAM = 1` en S15 y
  `FINAL = 1` en S16. En todos los estados con `HAB_RAM = 1` se hace
  `T ← T + 1`, por eso T cuenta desde la primera lectura de la ROM hasta la
  última escritura de la RAM.
* Las transferencias de registros sí usan cajas condicionales (como el ejemplo
  Mealy del contador de unos visto en clase). Así un estado como S5 hace varias
  cosas en el mismo ciclo y la carta queda con 17 estados.
* Todas las asignaciones se cumplen al final del ciclo; las decisiones usan el
  valor que tienen los registros durante el ciclo.
* `avanzar {i, r}` es el contador anidado: `r ← r + 1`, y si `r = D` entonces
  `r ← 1` e `i ← i + 1`. Lo hace un solo sumador (U3) con máscara.
* **Estados de espera.** X, G y L tienen lectura síncrona: el dato sale un ciclo
  después de dar la dirección. S1 y S3 esperan la ROM, S14 espera X y S11
  espera que el último término entre al acumulador. En S5 y S10 el flujo es
  continuo: cada ciclo se pide una coordenada nueva mientras el acumulador suma
  la anterior (tubería de dos etapas); por eso la distancia completa se compara
  dos ciclos después de pedir su última coordenada.

### 2.4 Pasos de la guía en la carta

| Paso de la guía | Estados |
|---|---|
| 1. Leer el número de clusters | S1, S2 |
| 2. Los primeros l datos son los centros | S4 (`C[i] ← i`, `G[i] ← i`) |
| 3. Asignar x_i (i = l+1 … m) al centro más cercano | S5, S6 desde `i = k` |
| 4. Recalcular el medoide de cada grupo | S7 … S13 |
| 5. Asignar todos los x_i | S5, S6 desde `i = 0` |
| 6. Si un punto cambió de grupo, volver al paso 4 | decisión `CAMBIO = 0` en S5 |
| (extra) Si ningún centro se movió, el paso 5 no cambiaría nada | decisión en S13 |
| Escribir los centros en la RAM | S14, S15 |

## 3. Señales de la unidad de control

Igual que en el Taller 6, la descripción es de alto nivel: la carta define los
estados y las señales de estado, y XST arma la palabra de control.

**Entradas de la unidad de control:** `INICIO` y 10 señales de estado:

| Señal (VHDL) | Pregunta | Estados que la usan |
|---|---|---|
| `a_es_m` | i = m (o q = m) | S3, S5, S8 |
| `b_es_k` | h = k | S5 |
| `c_es_d` | r = D | S10, S15 |
| `b_es_n` | t = ÚLT | S10 |
| `a_es_n` | u = ÚLT | S10, S12 |
| `vacio` | ÚLT = −1 | S9, S13 |
| `poda` | el costo parcial ya no gana | S10 |
| `cambio` | alguna etiqueta o centro cambió | S5, S13 |
| `movio` | el centro del grupo j cambió | S13 |
| `jmas_es_k` | j + 1 = k | S13, S15 |

Otras decisiones solo escogen una asignación condicional y no cambian el estado
siguiente: `menor` y la marca de distancia completa (S5, S12), `G[i] ≠ GAN`
(S6), `G[q] = j` (S8), `r = 1` (S4).

**Salidas:** `FINAL` y la palabra de control.

**Dimensiones (implementación canónica de clase):**

* Registro de estado: 5 bits (17 estados, hasta 32).
* ROM de entrada: recibe el estado (5 bits) y las 11 entradas → 2^16 × 5 bits.
* ROM de salida: recibe el estado y las decisiones de las cajas condicionales;
  entrega la palabra de control y `FINAL`.

El informe de síntesis de XST lo confirma: *Found finite state machine for
signal st — States 17, Transitions 36, Inputs 11, Outputs 20*. XST escogió
codificación one-hot (17 flip-flops) porque en FPGA es más rápida que la binaria
de 5 bits.

## 4. Comprobación de la carta

Se simularon 7 juegos (tablero, empates, extremos, d10_k15, separados y dos con
grupos vacíos: aleatorio_22 y aleatorio_38), cada uno dos veces seguidas,
registrando el estado del VHDL en cada ciclo. El hardware recorrió 32
transiciones distintas entre estados y son exactamente las 32 flechas de la
carta: ninguna sobra y ninguna falta. Además, el número de ciclos fuera de S0 y
S16 es igual a T (224 en tablero, 13 473 en separados).
