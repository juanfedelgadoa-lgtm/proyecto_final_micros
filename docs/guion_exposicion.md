# Guion de exposición: procesador K-medoides en la Spartan-3A/3AN

**Duración sugerida:** 20 minutos de exposición y unos 10 de preguntas.

**Reparto:** tres partes, una por expositor (pongan ustedes los nombres). El profesor dijo en clase que quien no sepa explicar su diseño saca la nota mínima, así que los tres deben poder responder preguntas de cualquier parte.

**Qué tener abierto:**

- El informe, o diapositivas con sus figuras.
- ISE con el proyecto sintetizado: el reporte de síntesis (sumadores y FSM), el de Map (slices) y el de tiempos de Place & Route.
- `vhdl/kmedoides.vhd`, para señalar el código.
- La tarjeta programada con la ROM del profesor (`rom_kmedoides`).

| Parte | Tema | Tiempo | Figuras del informe |
|---|---|---|---|
| 1 | El problema, el algoritmo, las entradas y las salidas | 6 min | Caja negra del sistema, formato de la ROM, caja negra del procesador |
| 2 | El hardware, el pseudoalgoritmo, la carta ASM y las optimizaciones | 8 min | Caja gris, pseudoalgoritmo, carta ASM |
| 3 | El código VHDL, el visualizador, los resultados de ISE y la demostración | 6 min | Visualizador, sistema, tablas de ISE, ejemplo con la ROM |

En cada punto, **Mostrar** dice qué se pone en pantalla y **Decir** es el texto hablado. No hace falta leerlo palabra por palabra.

---

## Parte 1. El problema y el algoritmo (6 min)

### 1.1 Qué hicimos (1 min)

**Decir:**

> Nuestro proyecto es un microprocesador dedicado que agrupa datos con el algoritmo K-medoides. Los datos están en una ROM: de 2 a 10 dimensiones, de 2 a 15 grupos y, con la cabecera de 7 bits, hasta 127 datos. El procesador encuentra el centro de cada grupo, lo escribe en una RAM de salida, y la LCD de la tarjeta muestra esos centros y el número de ciclos de reloj que tardó.
>
> Lo hicimos en VHDL, modelado como una carta ASM en alto nivel, para la Spartan-3A/3AN Starter Kit, con la FPGA XC3S700AN y el reloj de 50 MHz.
>
> Las reglas eran: máximo 10 memorias RAM bipuerto y 5 sumadores/restadores; solo `std_logic` y `std_logic_vector`, en complemento a dos; y sin variables, constantes, genéricos ni los tipos `unsigned` y `signed`. Usamos 5 memorias y exactamente 5 sumadores/restadores.

### 1.2 El algoritmo (2 min)

**Decir:**

> K-medoides junta los datos que se parecen. El parecido se mide con la distancia Manhattan: la suma de las diferencias absolutas, coordenada por coordenada. Por ejemplo, entre (1, 2) y (4, 0) la distancia es |1 − 4| + |2 − 0| = 5.
>
> Los pasos son:
>
> 1. Se escoge el número de grupos, k.
> 2. Los primeros k datos son los centros iniciales. Les decimos semillas.
> 3. Cada uno de los demás datos va al grupo del centro más cercano.
> 4. En cada grupo se busca el **medoide**: el miembro con la menor suma de distancias a los demás miembros. Ese miembro es el nuevo centro.
> 5. Se vuelven a asignar todos los datos al centro más cercano.
> 6. Si algún dato cambió de grupo, se vuelve al paso 4. Si ninguno cambió, se termina.
>
> La diferencia con K-means es que el centro siempre es uno de los datos, no un promedio. Por eso el hardware no necesita divisiones: solo restas, sumas y comparaciones.

**Decir (las reglas que fijamos):**

> La guía no dice qué hacer en algunos casos, así que fijamos estas reglas:
>
> - **Empate en la asignación:** gana el grupo de menor índice, como se dijo en clase. Recorremos los centros en orden y solo una distancia estrictamente menor cambia el ganador.
> - **Empate en el medoide:** gana el centro anterior. Así un centro solo cambia si el nuevo es estrictamente mejor, el costo total siempre baja y el algoritmo siempre termina. Por eso no necesitamos un tope de rondas.
> - **Grupo vacío:** conserva su centro.
> - **Parada extra:** si después del paso 4 ningún centro se movió, el paso 5 daría las mismas etiquetas. En ese caso salimos de una vez y nos ahorramos una pasada completa.

### 1.3 Ejemplo en la pizarra (1,5 min, opcional)

Para explicarlo a mano sirve el caso de 5 puntos sobre una línea: (0,0), (2,0), (4,0), (5,0) y (6,0), con k = 2. Tiene un empate en cada fase y dos rondas.

| Paso | Qué pasa | Resultado |
|---|---|---|
| Semillas | Los dos primeros datos | Centros (0,0) y (2,0) |
| Asignación | (4,0), (5,0) y (6,0) quedan más cerca de (2,0) | Grupo 0 = {(0,0)}; grupo 1 = {(2,0), (4,0), (5,0), (6,0)} |
| Medoides 1 | Costos del grupo 1: 9, 5, 5 y 7. Gana (4,0); (5,0) empata pero no mejora | Centros (0,0) y (4,0) |
| Reasignación 1 | (2,0) queda a 2 de los dos centros; el empate lo gana el grupo 0 | Grupo 0 = {(0,0), (2,0)}; grupo 1 = {(4,0), (5,0), (6,0)} |
| Medoides 2 | Grupo 0: costos 2 y 2, se queda (0,0). Grupo 1: costos 3, 2 y 3, gana (5,0) | Centros (0,0) y (5,0) |
| Reasignación 2 | Ningún dato cambia de grupo | Fin |

> El resultado son los centros (0,0) y (5,0). El procesador lo resuelve en 224 ciclos, 4,5 µs.

### 1.4 Entradas y salidas: caja negra (1,5 min)

**Mostrar:** la caja negra del sistema (`top_kmedoides`), el formato de la ROM y la caja negra del procesador.

**Decir:**

> Hacia afuera, el sistema usa el reloj de 50 MHz, tres botones y cuatro switches. BTN_SOUTH es el reset, BTN_NORTH inicia el cálculo, los switches SW3 a SW0 eligen qué centro se muestra y BTN_EAST pasa a la coordenada siguiente. Las salidas son la LCD y los LED: LED0 se enciende al terminar y LED7 a LED4 muestran el k que se leyó de la ROM.
>
> Los datos no entran por switches: están en la ROM, como pide el enunciado. La ROM tiene la dirección `x` y el dato `y`, con los nombres que pidió el profesor. La palabra 0 es la cabecera, con el formato que definió el profesor: 4 bits para k (bits 14 a 11), 4 para D (bits 10 a 7) y 7 para m (bits 6 a 0). Desde la dirección 1 vienen las coordenadas, dato por dato, en complemento a dos de 10 bits.
>
> Con 7 bits la ROM trae como mucho 127 datos. Las memorias quedaron dimensionadas para los 1024 datos que da el enunciado, así que ese límite no las afecta. La cabecera solo se lee en un estado de la carta, el S2.
>
> El procesador tiene las señales que pide la guía. `leer_rom` empieza en 0 y, en el ciclo en que sube, empieza a contar T. `hab_ram` es el habilitador general de la RAM de salida: vale 1 mientras se calcula y, cuando baja, T se congela. La RAM de salida tiene un solo bus de datos de entrada y salida, `datos_ram`, y un bus de direcciones, `dir_ram`. Cada posición guarda una coordenada de un centro en la dirección {j, r}: el número del centro en los 4 bits altos y la coordenada en los 4 bajos.

---

## Parte 2. Diseño del hardware y carta ASM (8 min)

### 2.1 Primero, el hardware disponible (1,5 min)

**Mostrar:** la caja gris del procesador.

**Decir:**

> Antes de dibujar el ASM decidimos qué hardware íbamos a usar, porque todo el algoritmo tiene que caber en 5 sumadores/restadores.

Memorias (5 de las 10 permitidas):

| Memoria | Qué guarda | Tamaño |
|---|---|---|
| X | Las coordenadas de todos los datos, en la dirección {i, r} | 16 384 × 10 bits |
| G | El grupo de cada dato | 1024 × 4 |
| L | La lista de los miembros del grupo que se está procesando | 1024 × 10 |
| Banco C | El índice del dato que es el centro de cada grupo | 16 × 10 |
| RAM de salida | Las coordenadas de los centros, en {j, r} | 256 × 10 |

Unidades aritméticas (las 5 permitidas):

| Unidad | Operación | Para qué |
|---|---|---|
| U1 | t + 1 (27 bits) | Contador de ciclos T |
| U2 | aux + 1 o j + 1 (14 bits) | Dirección de la ROM, tamaño de la lista y grupo siguiente |
| U3 | (cnt or masc) + 1 (25 bits) | Todos los índices de los lazos: i, h, r, q, u y p |
| U4 | X[A] − X[B] (11 bits) | Diferencia de una coordenada |
| U5 | acc + \|diferencia\| (24 bits) | Acumula la distancia o el costo |

> La idea central es que una distancia se calcula con un solo restador y un solo sumador. En cada ciclo entra una coordenada: U4 la resta y U5 suma su valor absoluto al acumulador. La misma pareja sirve para la distancia de la asignación y para el costo del medoide.

### 2.2 Consideraciones de hardware (1 min)

**Decir:**

> - **Lectura síncrona de las memorias.** X, G, L, la RAM de salida y la ROM entregan el dato un ciclo después de recibir la dirección. Así lo pide XST para ponerlas en los bloques de RAM de la FPGA (RAMB16). X tiene 163 840 bits: armada con LUT no cabría en la FPGA. El banco C sí se lee en el mismo ciclo, porque es pequeño.
> - **Tamaños.** Una coordenada va de −512 a 511 (10 bits), así que una diferencia va de −1023 a 1023 y necesita 11 bits. El costo más grande de un candidato es cerca de 1023 × 10 × 1023 ≈ 10⁷, que cabe en 24 bits. T tiene 27 bits: cuenta hasta 2,68 s y cabe en los 9 dígitos de la LCD.
> - **Bus único de la RAM de salida.** El procesador maneja `datos_ram` solo mientras `hab_ram` = 1; después lo suelta (alta impedancia, `'Z'`) y la RAM lo usa para entregar los centros.
> - **Un solo reloj.** Todo corre a 50 MHz, sin divisor. Los tiempos lentos de la LCD y de los botones salen de contadores.
> - **Antirrebote.** BTN_NORTH y BTN_EAST se muestrean cada 10,5 ms y dan un pulso de un ciclo. Sin esto, un toque iniciaría el cálculo varias veces o saltaría varias coordenadas.

### 2.3 Pseudoalgoritmo (1,5 min)

**Mostrar:** la figura del pseudoalgoritmo (bloques de colores).

**Decir:**

> El pseudoalgoritmo ya usa los nombres del hardware: X, G, L y C son las memorias, y ACC, MEJOR y GAN son registros. Tiene siete bloques:
>
> - **Rosa:** al llegar INICIO pone T en 0, lee K, D y M de la cabecera y copia las coordenadas a X. Los primeros K datos quedan como centros.
> - **Rojo:** asigna cada dato al grupo más cercano. La primera vez empieza en el dato K, porque las semillas ya tienen grupo. Si ningún dato cambió, sale.
> - **Azul:** la distancia Manhattan entre el dato I y el centro C[H].
> - **Verde:** recorre los grupos y elige el medoide de cada uno. Si ningún centro se movió, sale.
> - **Amarillo:** arma la lista L con los miembros del grupo J.
> - **Café:** calcula el costo de cada candidato y lo descarta apenas deja de poder ganar. Eso es la poda.
> - **Morado:** escribe los centros en la RAM de salida y baja HAB, lo que detiene T.

### 2.4 Carta ASM (2 min)

**Mostrar:** la carta ASM, columna por columna.

**Decir:**

> La carta tiene 17 estados, de S0 a S16. Cada estado dura un ciclo de reloj. Los rectángulos azules son estados, los rombos amarillos son decisiones y las cajas verdes son asignaciones condicionales.
>
> Por grupos:
>
> - **S0:** reposo; espera INICIO.
> - **S1 y S2:** leen la cabecera y guardan k, D y m.
> - **S3 y S4:** copian una coordenada de la ROM a X cada dos ciclos. Son dos porque la ROM entrega el dato un ciclo después de recibir la dirección. En S4 también se escriben las semillas, C[I] = I y G[I] = I.
> - **S5 y S6:** el grupo más cercano. S5 pide una coordenada por ciclo y, cuando la distancia está completa, la compara con la mejor. S6 guarda el ganador en G y pasa al dato siguiente.
> - **S7 y S8:** arman la lista L del grupo J, revisando un dato por ciclo.
> - **S9 a S12:** el costo de cada candidato. S10 suma una distancia por ciclo y hace la poda; S11 y S12 esperan el último término y comparan.
> - **S13:** guarda el medoide en C[J] y decide si sigue con otro grupo, si vuelve a asignar o si termina.
> - **S14 y S15:** escriben las coordenadas de los centros en la RAM de salida.
> - **S16:** final = 1. Si llega otro INICIO, empieza de nuevo.
>
> Las cajas condicionales hacen que por dentro la carta sea tipo Mealy: un estado decide y actúa en el mismo ciclo. Así el algoritmo cabe en 17 estados. Las salidas hacia afuera sí son Moore, porque dependen solo del estado: `hab_ram` vale 1 de S1 a S15, `leer_rom` de S1 a S4, `we_ram` en S15 y `final` en S16. Como T suma 1 en cada ciclo con `hab_ram` = 1, cuenta justo desde la primera lectura de la ROM hasta la última escritura en la RAM.

### 2.5 Unidad de control (0,5 min)

**Decir:**

> Las entradas de la unidad de control son INICIO y las señales de estado. Cada una responde una pregunta de sí o no: `a_es_m` es «¿I llegó a M?», `c_es_d` es «¿R llegó a D?» y `menor` es «¿la distancia es menor que la mejor?». Como el procesador está descrito en alto nivel, la palabra de control no se conoce de antemano: la arma XST al sintetizar. XST reporta una máquina de 17 estados con codificación one-hot.

### 2.6 Dónde están las optimizaciones (1,5 min)

**Decir:**

> El enunciado evalúa primero que funcione, después los recursos y después el tiempo. Optimizamos en ese orden. Estas son las optimizaciones y dónde están en el código.

Las líneas son de `vhdl/kmedoides.vhd`, salvo donde se indica otro archivo.

**Recursos:**

| Optimización | Qué ahorra | Dónde está |
|---|---|---|
| Cada suma se escribe una sola vez como señal y los estados usan su resultado | Si cada `x <= x + 1` estuviera en su estado, XST pondría un sumador por línea. Así quedan exactamente 5 | Líneas 182–191 |
| Contador con máscara: un solo sumador recorre hasta tres índices anidados | Un sumador para i, h y r, en vez de tres | Líneas 185–186 y 209–214 |
| Valor absoluto sin sumador: se invierten los bits y el signo entra como acarreo de U5 | Un sumador | Líneas 188 y 190 |
| Direcciones armadas juntando bits, {i, r} y {j, r}, sin calcular i·D + r | Un multiplicador o un sumador | Líneas 158–171 |
| C guarda el índice del centro y no sus coordenadas | C queda en 160 bits (20 LUT) y no gasta un bloque de RAM | `banco_c.vhd` |
| Lectura síncrona en X, G, L, la salida y la ROM | XST las pone en bloques RAMB16 y no en slices | `ram_x.vhd`, líneas 38–39 |
| Registros compartidos: `acc`, `best` y `win` sirven para la distancia y para el costo; `aux` es la dirección de la ROM y después el último de la lista | Menos flip-flops | Líneas 61–74 |
| El empate del medoide se resuelve con el mismo comparador: 2·acc < 2·mejor + es_ant | Un comparador | Línea 205 |
| En la LCD, el valor absoluto sin sumador y un solo convertidor a decimal para las dos líneas | Sumadores y un segundo convertidor | `visualizador_lcd.vhd`, líneas 76–89 |
| Optimization Goal = Area en ISE | 446 slices contra 462 con Speed | Propiedades de síntesis |

**Tiempo:**

| Optimización | Qué ahorra | Dónde está |
|---|---|---|
| Tubería en la distancia: entra una coordenada por ciclo mientras se suma la anterior | La distancia de un dato a los k centros toma k·D + 2 ciclos | Líneas 225–229 y estado `s_cer` (línea 277) |
| Lecturas anticipadas: se pide G[q + 1] y L[t + 1] un ciclo antes | La lectura síncrona no agrega un ciclo por dato | Líneas 165 y 171 |
| Lista L con los miembros del grupo | El costo de un candidato solo recorre su grupo. En la ROM de la tarjeta son 16 miembros y no 64 datos | Estados `s_lis` y `s_scan` (líneas 311–325) |
| Poda: el candidato se descarta apenas su costo parcial ya no puede ganar | En la ROM de la tarjeta baja de 13 961 a 13 473 ciclos | Línea 337, estado `s_med` |
| Parada doble: si ningún centro se movió, se sale sin reasignar | Una pasada completa de asignación | Estado `s_gf` (línea 366) |
| Las semillas se escriben durante la carga y la primera asignación empieza en el dato k | No hay estados extra para sembrar | Estados `s_lee1` y `s_lee2` |
| El banco C se lee en el mismo ciclo | C[h] sirve de dirección de X sin esperar | `banco_c.vhd`, línea 34 |
| Reloj de 50 MHz sin divisor | El procesador corre a la frecuencia máxima de la tarjeta | Todo el diseño |

---

## Parte 3. Código, resultados y demostración (6 min)

### 3.1 Cómo está escrito el VHDL (2 min)

**Mostrar:** `vhdl/kmedoides.vhd`.

**Decir:**

> El código sigue la carta casi línea por línea, como en los ejemplos de clase. El archivo tiene seis partes:
>
> 1. **La entidad** (líneas 34–51): los puertos de la caja negra.
> 2. **El tipo de estados** (línea 55), con los 17 estados, y **los registros** (líneas 61–74).
> 3. **Las memorias** (líneas 100–179): se declaran como componentes dentro de la arquitectura y se conectan con `port map`. Según el estado, se elige su dirección y si se escribe.
> 4. **Las 5 unidades aritméticas** (líneas 181–191), escritas una sola vez.
> 5. **Las señales de estado y la máscara** (líneas 193–214): las preguntas que usan los rombos de la carta.
> 6. **El proceso de la carta** (líneas 217–402): reset asíncrono, `elsif clk'event and clk = '1'` y un `case st`. Cada estado de la carta es un `when`, cada rombo es un `if` y cada flecha es un `st <= ...`.
>
> Las salidas Moore van fuera del proceso (líneas 404–414). Por ejemplo, `hab <= '0' when st = s0 or st = s_fin else '1'`.

**Mostrar (estado S6 como ejemplo):**

```vhdl
when s_cerf =>                 -- S6: G[I] <- GAN ; I <- I + 1
  if g_q /= win_now then       -- rombo: ¿cambió el grupo del dato?
    cambio <= '1';             -- caja condicional
  end if;
  best <= (others => '1');     -- MEJOR <- MÁX
  cnt  <= sig;                 -- I <- I + 1 ; H <- 0 ; R <- 1 (U3)
  st   <= s_cer;               -- vuelve a S5
```

> La escritura G[I] ← GAN no está dentro del `case`: la hace la memoria G, porque su habilitador de escritura vale 1 en este estado (línea 167).

**Decir (el contador con máscara):**

> `cnt` tiene tres campos: a, b y c. En la asignación son i, h y r. Para pasar a la coordenada siguiente basta con sumar 1. Cuando r llega a D, la máscara llena de unos el campo c; al sumar 1, c vuelve a 0, el acarreo pasa a b y h aumenta. Después forzamos el bit 0 a 1, porque r empieza en 1. Así un solo sumador hace «r + 1», «r = 1 y h + 1» o «r = 1, h = 0 e i + 1».

**Decir (la tubería):**

> Las memorias de bloque entregan el dato un ciclo después de recibir la dirección. Por eso la distancia va en tubería. En el ciclo n se piden X[i, r] y X[C[h], r]. En el ciclo n + 1 llegan los dos valores, U4 los resta y U5 suma el valor absoluto al acumulador. En el ciclo n + 2, si era la última coordenada, la distancia está completa y se compara con la mejor. Mientras tanto ya se están pidiendo las coordenadas siguientes. Los registros `v1`, `f1`, `l1`, `l2`, `h1` y `h2` viajan con cada término para saber si es válido, si es el primero, si es el último y de qué centro es.

**Decir (el valor absoluto):**

> En complemento a dos, el valor absoluto de un número negativo es invertir sus bits y sumar 1. La inversión es un XOR con el bit de signo, y el «+ 1» lo metemos como acarreo de entrada de U5. Así no necesitamos otro sumador.

### 3.2 El visualizador LCD (1 min)

**Mostrar:** la carta ASM del visualizador.

**Decir:**

> El visualizador es otra carta ASM, de 4 estados: la espera de encendido (21 ms), las 7 órdenes de configuración de la LCD, la dirección de cada línea y sus 16 caracteres. Refresca la pantalla sin parar. Una pantalla completa tarda 1,4 ms, así que un cambio de switch se ve al instante.
>
> La línea 1 muestra el centro y la coordenada elegidos, por ejemplo `C00 x01 = -399`, y la línea 2 el tiempo, `T=000013473`. Para pasar a decimal usamos un solo convertidor, el «doble dabble», para las dos líneas: al empezar la línea 1 convierte la coordenada y al empezar la línea 2 convierte T. El paso de «sumar 3 si el dígito vale 5 o más» es una tabla de 16 entradas, no un sumador.

### 3.3 El sistema completo (0,5 min)

**Mostrar:** el diagrama del sistema.

**Decir:**

> `top_kmedoides.vhd` une los bloques: el antirrebote, la ROM, el procesador, la RAM de salida y el visualizador. La dirección de la RAM la pone el procesador mientras `hab_ram` = 1 y el visualizador cuando `hab_ram` = 0 (línea 116). Así la RAM solo se lee cuando ya está la respuesta, como pide la guía.

### 3.4 Resultados de ISE (1 min)

**Mostrar:** la tabla de estadísticas de ISE o el reporte abierto.

**Decir:**

> Con Optimization Goal = Area, el diseño completo usa 446 slices, el 7,6 % de la FPGA, con 297 flip-flops, 789 LUT de lógica y 14 bloques RAMB16. El reporte de XST muestra exactamente 5 sumadores/restadores: un restador de 11 bits, un sumador de 14, dos de 25 y uno de 27. También muestra la máquina de 17 estados.
>
> Después de Place & Route el periodo mínimo es 18,09 ns, menor que los 20 ns del reloj de 50 MHz: el diseño cumple los tiempos con 1,91 ns de margen.
>
> También probamos con Speed y dio 462 slices. Nos quedamos con Area porque el criterio de evaluación son los recursos, y las dos opciones cumplen los 50 MHz.

### 3.5 Ejemplo con la ROM de la tarjeta y demostración (1,5 min)

**Decir:**

> La ROM de la tarjeta tiene 64 datos de 8 dimensiones y k = 4. Los datos forman cuatro nubes, cerca de −400, −150, 100 y 350. Las semillas son los datos 0 a 3, uno de cada nube, así que la primera asignación ya deja cada dato en su nube. En la ronda de medoides los centros pasan a los datos 4, 5, 6 y 7; se reasigna, ningún dato cambia y termina en 13 473 ciclos, 0,27 ms. El 61 % de ese tiempo se va en los medoides.

**Hacer en la tarjeta (con la ROM del profesor, `rom_kmedoides`: m = 34, D = 2, k = 4):**

> En la tarjeta está la ROM que nos dio el profesor. Sus semillas son los datos 0 a 3, y tres de ellas caen en la misma nube, cerca de (310, 85). Por eso esa nube termina partida en dos grupos. El dato 12 empata entre los centros 0 y 1 en la primera asignación (26 y 26) y queda en el grupo 0 por la regla del menor índice. Hay dos rondas de medoides y termina en 2 666 ciclos, 53 µs.

1. Presionar BTN_SOUTH (reset). La línea 2 de la LCD muestra `T=000000000`.
2. Presionar BTN_NORTH (inicio). LED0 se enciende y la LCD muestra `C00 x01 =  330` y `T=000002666`.
3. Presionar BTN_EAST: `C00 x02 =  101`. Otra vez: vuelve a `C00 x01 =  330`, porque D = 2.
4. Con x02 en pantalla, poner SW = 0011: `C03 x02 =  315`. La coordenada no vuelve a x01 al mover los switches.
5. Señalar LED7..4 = 0100, que es k = 4.

| SW | Centro | x01, x02 | Datos del grupo |
|---|---|---|---|
| 0000 | C00 = X[0] | 330, 101 | 8 |
| 0001 | C01 = X[10] | 307, 82 | 10 |
| 0010 | C02 = X[19] | 11, 26 | 7 |
| 0011 | C03 = X[3] | 73, 315 | 9 |

### 3.6 Conclusiones (0,5 min)

**Decir:**

> - Plantear el ASM en alto nivel nos dejó pasar del pseudoalgoritmo al VHDL casi línea por línea.
> - Escribir cada operación una sola vez como señal es lo que dejó la síntesis en 5 sumadores/restadores.
> - La lectura síncrona fue necesaria para usar los bloques de RAM de la FPGA; el ciclo de espera lo cubrimos con la tubería y las lecturas anticipadas.
> - El diseño ocupa el 7,6 % de la FPGA y cumple 50 MHz. El peor caso que probamos con la cabecera de 7 bits, 127 datos de 10 dimensiones con 15 centros, tarda 67 263 ciclos (1,35 ms), muy por debajo de los 2 s que mencionó el profesor.

---

## Preguntas probables y respuestas cortas

1. **¿Por qué solo 5 sumadores si la carta tiene tantos «+ 1»?** Cada operación está escrita una vez como señal concurrente (U1 a U5, líneas 182–191) y los estados solo toman su resultado. Si escribiéramos `i <= i + 1` en un estado y `j <= j + 1` en otro, XST pondría un sumador por cada línea.
2. **¿Cómo cuentan tres índices con un solo sumador?** Con la máscara: el campo que llegó a su límite se llena de unos, el + 1 lo vuelve 0 y el acarreo pasa al campo siguiente.
3. **¿Cómo sacan el valor absoluto sin otro sumador?** |d| = (d xor s) + s, donde s es el bit de signo. El + s es el acarreo de entrada de U5.
4. **¿Por qué la lectura de las memorias es síncrona si se recomendó asíncrona?** XST solo pone una memoria en un bloque RAMB16 si la lectura es síncrona. X tiene 163 840 bits y en LUT ocuparía más que toda la FPGA. El banco C sí es asíncrono, porque es pequeño (160 bits).
5. **¿Por qué X tiene 16 384 posiciones y no 10 240 (1024 × 10)?** Porque la dirección se arma juntando bits, {i, r}. Con i·D + r haría falta un multiplicador o un sumador más. El precio es que X ocupa 10 bloques RAMB16, cuando con direcciones compactas bastarían entre 7 y 9; pero sobran bloques (se usan 14 de 20) y lo que se evalúa son los slices.
6. **¿Por qué C guarda índices y no coordenadas?** Con el índice del centro y r se lee la coordenada en X. Guardar las coordenadas serían 15 × 10 × 10 bits, y habría que copiarlas cada vez que cambia un centro.
7. **¿Qué pasa en un empate?** En la asignación gana el grupo de menor índice. En el medoide gana el centro anterior.
8. **¿Siempre termina? ¿Hay un tope de rondas?** No hay tope. Un centro solo cambia si el nuevo tiene un costo estrictamente menor, y la reasignación nunca sube el costo total. El costo baja en cada ronda y no puede bajar indefinidamente, así que el proceso termina.
9. **¿Qué es la poda? ¿Cambia el resultado?** Un candidato se descarta cuando su costo parcial ya no es menor que el mejor. Las distancias nunca son negativas, así que sumar más términos solo lo haría crecer. El resultado no cambia.
10. **¿Por qué la poda se guarda en un registro?** Para no alargar el camino RAM → resta → suma → comparador dentro del mismo ciclo y así cumplir los 50 MHz. Cuesta como mucho un ciclo por candidato.
11. **¿Por qué T tiene 27 bits?** Una fase de medoides en el peor caso toma del orden de 10⁷ ciclos. Con 27 bits se cuenta hasta 134 millones de ciclos (2,68 s), que caben en los 9 dígitos de la LCD.
12. **¿Por qué las memorias son para 1024 datos si la cabecera solo deja 127?** Porque el enunciado pide hasta 1024 datos, y así lo diseñamos desde el principio. La cabecera solo se lee en el estado `s_cab2` (líneas 247–257); si se quisiera aprovechar el límite de 127 se podrían achicar X, G, L y varios registros.
13. **¿Qué pasa si les doy mi ROM?** Se reemplaza `rom_datos.vhd` (o se genera con `python3 modelo/generar_rom_vhdl.py --csv datos.csv`), se sintetiza y se programa la tarjeta. Los botones y los switches funcionan igual; solo cambian cuántos centros hay, cuántas coordenadas tiene cada uno, los valores y T.
14. **¿Por qué la RAM de salida tiene 256 posiciones si la guía dice k posiciones?** Cada posición guarda una coordenada de 10 bits, con la misma codificación de la ROM. Un centro tiene hasta 10 coordenadas, así que el centro j ocupa las posiciones {j, 1} a {j, D}.
15. **¿Por qué no usaron un divisor de reloj?** T cuenta ciclos de 50 MHz y el procesador debe ir lo más rápido posible. Los tiempos lentos de la LCD salen de contadores que funcionan como habilitadores. Un reloj generado con lógica crearía otro dominio de reloj, que en una FPGA no es recomendable.
16. **¿Por qué la carta es Mealy si las salidas son Moore?** Las asignaciones de registros de las cajas condicionales dependen de las decisiones del estado. Las salidas de la caja negra dependen solo del estado.
17. **¿Cuál es el camino crítico?** Va del registro de estado al registro `best`: la lectura del banco C, la comparación `es_ant`, el comparador `menor` de 25 bits y los multiplexores de `win` y `best`. Son 18,09 ns después de Place & Route.
18. **¿Cómo comprobaron que funciona?** Con un modelo de referencia en Python que usa las mismas reglas. En simulación probamos 53 casos y 300 de estrés, y todos dieron los mismos centros que el modelo. También simulamos el sistema completo con un modelo de la LCD.

---

## Lista para el día de la sustentación

- [ ] Confirmar con el profesor que k va en los bits altos de la cabecera, que los valores son literales y el ancho de palabra de su ROM.
- [ ] Tarjeta programada y probada con la ROM del profesor (`C00 x01 =  330`, `T=000002666`).
- [ ] ISE abierto con los reportes de síntesis, Map y Place & Route.
- [ ] Saber dónde está cada parte del código (punto 3.1 y tablas de 2.6).
- [ ] Los tres expositores pueden explicar todas las partes.
