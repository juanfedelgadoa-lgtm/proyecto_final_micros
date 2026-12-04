# Requisitos de la guía y de la clase, y cómo los cumple el diseño

Fuentes: guía `Proyecto_final_263.pdf`, notas de voz del 23 de noviembre de 2026
(marcas de tiempo como `12:50:16 · 01:53`, relativas a cada grabación) y el apunte
con el dibujo de dos grupos. Aplica a las dos versiones: `rtl/` (v3) y `alto_nivel/`
(v4).

## 1. Tabla de cumplimiento

| # | Requisito | Fuente | Cómo se cumple | Estado |
|---|---|---|---|---|
| 1 | 2 a 10 dimensiones, 2 a 15 grupos, k < m ≤ 1024 | Guía p. 1; `12:28:40 · 01:01` | Índices de 10 bits (punto), 4 bits (grupo y coordenada). Casos de prueba con D = 2…10, k = 2…15 y m = 1024 | Cumple |
| 2 | Coordenadas de 10 bits con signo (complemento a 2) | Guía p. 2; `12:43:45 · 02:10` | Resta con extensión de signo a 11 bits (U2); casos con −512 y 511 | Cumple |
| 3 | Primeros k datos como centros iniciales | Guía paso 2; `12:28:40 · 06:46` | C[j] = j y G[j] = j durante la carga | Cumple |
| 4 | Distancia Manhattan para todos | `12:28:40 · 09:21` | Σ\|a_r − b_r\|, una coordenada por ciclo | Cumple |
| 5 | Empate de distancia: grupo de menor índice | `12:39:23 · 07:51` | Centros en orden ascendente y solo mejora estricta | Cumple |
| 6 | Medoide = dato real del grupo con menor suma de distancias | Guía paso 4; `12:39:23 · 02:38` | Candidatos en orden fijo, costo completo, mejora estricta | Cumple |
| 7 | Grupo de un solo punto: él mismo es el centro | `12:39:23 · 04:29` | Caso `m_igual_k_mas_1` y grupos unitarios en los aleatorios | Cumple |
| 8 | Repetir mientras cambie alguna etiqueta; máximo de iteraciones como otro criterio | Guía paso 6; `12:39:23 · 04:29` | Convergencia por etiquetas + salida por centros estables; tope de 255 rondas solo como seguridad (no se alcanza en ninguna prueba) | Cumple; el tope es decisión propia |
| 9 | Desempate de costo y grupo vacío | No lo fijó | Centro anterior primero, luego índice ascendente; grupo vacío conserva su centro | Decisión documentada |
| 10 | ROM: cabecera en la posición 0, luego D coordenadas por punto, consecutivas | Guía p. 2; `12:43:45 · 00:01` | Mismo orden. Cabecera de 18 bits propia (sección 4) | Supuesto por confirmar |
| 11 | ROM con dirección `x` y palabra `y`, en minúsculas | `12:50:16 · 04:51`; `12:59:44 · 02:39` | Puertos `x` y `y` de `k_medoides`. Genérico `ROM_SINCRONA` para ROM síncrona o combinacional | Cumple |
| 12 | Habilitador de lectura inicia en 0; al subir arranca el contador | Guía p. 2; `12:43:45 · 02:29` | `leer_rom` sube en CAB0, el mismo ciclo en que empieza a contar T. El banco de pruebas lo verifica | Cumple |
| 13 | RAM de salida con l posiciones, misma codificación que la ROM | Guía p. 2; `12:43:45 · 02:57` | k palabras de 100 bits, coordenada r en [10r+9:10r] | Supuesto por confirmar (ancho) |
| 14 | Habilitador general de escritura en alto; al bajar termina el conteo | Guía p. 2; `12:43:45 · 03:30` | `hab_ram` en 1 desde CAB0 hasta la última escritura. El banco de pruebas exige T = ciclos con `hab_ram` = 1 | Cumple |
| 15 | Un solo bus de datos de entrada/salida y un bus de direcciones | Guía p. 2 | `datos_ram` bidireccional y `dir_ram` | Cumple |
| 16 | LCD: centro del grupo elegido con switches, todas sus coordenadas | Guía p. 2; `12:50:16 · 04:02–04:51` | SW[3:0] = grupo, SW[6:4] = página de dos coordenadas | Cumple |
| 17 | LCD: también el conteo de ciclos | `12:43:45 · 02:57` | Línea 2 de la LCD: `T=` y 10 dígitos decimales, siempre visible; HEX7…0 en hexadecimal | Cumple |
| 18 | Contador para 1–2 s, del orden de millones | `12:43:45 · 02:29` | T de 32 bits (85 s a 50 MHz). Peor caso medido: 1,86 M ciclos (37 ms a 50 MHz) | Cumple |
| 19 | Caja negra y caja gris antes del VHDL | Guía p. 2 | `01_diseno.md` secciones 1 y 2; sección 5 de este documento | Cumple |
| 20 | Algoritmo con modelado ASM | Guía p. 2 | Carta ASM en `01_diseno.md` §5 (v3) y `05_alto_nivel.md` §5 (v4); tabla por estado en la sección 6 | Cumple |
| 21 | Máximo 5 sumadores/restadores | Guía p. 2; `12:50:16 · 02:48` | 5 unidades U1…U5; la pantalla no usa sumadores | Cumple |
| 22 | Máximo 10 RAM bipuerto (guía) o 15 (anuncio en clase), modeladas como RAM | Guía p. 2; `12:50:16 · 01:53–03:15` | 4 RAM (X, G, L y salida), todas como RAM con lectura síncrona | Cumple con cualquiera de los dos límites |
| 23 | Recomendación: lectura asíncrona de la RAM de trabajo | `12:52:27 · 00:16` | Se usa lectura registrada en X, G y L, y asíncrona en el banco C (sección 3) | Decisión justificada |
| 24 | El profesor revisa sumadores, RAM y slices en la síntesis de ISE | `12:50:16 · 03:15`; `12:59:44 · 01:20` | Estimación para Spartan-3E y Spartan-6 en la sección 2 (`sim/estimar_xilinx.sh`) | Falta XST real |
| 25 | Solo `std_logic`/`std_logic_vector`, sin variables; FSM separada del camino de datos | Reglas del curso | `sim/revisar_reglas.py`; `04_reglas_vhdl.md` | Cumple |
| 26 | Saber sustentar el diseño propio | `12:59:44 · 00:32` | Guía de sustentación en la sección 9 | Para preparar |
| 27 | Entrega en Aulas el 9 de diciembre | `12:43:45 · 04:00` | – | Pendiente |

## 2. Recursos que verá el profesor en ISE

El profesor ordena por slices de la síntesis (`12:59:44 · 01:20`) y mira el tiempo
solo si los slices son parecidos (`01:43`). No hay ISE en este entorno, así que las
cifras salen de GHDL + Yosys (`synth_xilinx`). Son estimaciones para comparar las
versiones; las que cuentan son las del informe de XST.

### Spartan-3E (por ejemplo XC3S500E: 4 656 slices, 9 312 LUT, 20 RAMB16)

| | LUT | Flip-flops | RAMB16 | RAM distribuida (banco C) | Slices (cota inferior) |
|---|---:|---:|---:|---:|---:|
| v3, procesador | 815 | 427 | 12 | 20 RAM16X1D | ≈ 428 |
| v4, procesador | 2 035 | 523 | 13 | 20 RAM16X1D | ≈ 1 038 |
| v3, sistema completo con LCD | 1 902 | 830 | 12 | 120 | ≈ 1 071 |
| v4, sistema completo con LCD | 3 085 | 926 | 13 | 120 | ≈ 1 663 |

### Spartan-6 (por ejemplo XC6SLX9: 1 430 slices, 5 720 LUT, 32 RAMB16)

| | LUT | Flip-flops | RAMB16 | Slices (cota inferior) |
|---|---:|---:|---:|---:|
| v3, procesador | 516 | 427 | 12 | ≈ 130 |
| v4, procesador | 923 | 523 | 13 | ≈ 232 |
| v3, sistema completo | 1 126 | 830 | 12 | ≈ 286 |
| v4, sistema completo | 1 516 | 926 | 13 | ≈ 384 |

La cota de slices es máx(LUT, FF) dividido entre lo que cabe en un slice; el
empaquetado real de MAP suele dar algo más. En el "sistema completo" Yosys deja la
ROM de prueba (un `case`) en LUT; XST normalmente la lleva a un bloque RAM. De todos
modos esa ROM la reemplaza la del profesor.

**Consecuencia para la entrega.** v4 usa 29 % menos ciclos, pero en estas
estimaciones ocupa entre 1,3 y 2,4 veces los slices de v3. Con el criterio que dio el
profesor (primero slices, el tiempo solo desempata), **conviene entregar v3** y
presentar v4 como estudio de alternativas. Hay que confirmarlo sintetizando las dos
en ISE con la FPGA del laboratorio: si XST diera slices parecidos, v4 ganaría por
tiempo.

Al revisar esta parte apareció un problema de la v4: borrar la palabra de salida de
100 bits en las transiciones que decide la cadena de acarreo hacía que la síntesis
copiara esa lógica en los 100 bits (4 131 LUT). Ahora la palabra se borra en S_LEE0 y
la v4 queda en unas 2 000 LUT con el mismo comportamiento.

### Cómo lo va a contar XST

* **Sumadores/restadores:** U2 (resta de E1), U3 y U5 aparecen como *Adders/Subtractors*;
  U1 (T + 1) puede aparecer como *Counter*. En v3, U4 aparece como *Comparator*
  (`>=`); en v4, como sumador. En cualquier caso son 5.
* **Fuera del procesador:** los contadores de tiempo de la LCD (`lcd_hd44780.vhd`)
  aparecen como *Counters*. La conversión a decimal y el signo de las coordenadas
  ya no usan sumadores (el valor absoluto se hace con un OR de prefijo).
* **RAM:** X (10 RAMB16 de 16K × 1), G (1), L (1 en v3, 2 en v4) y la ROM de prueba
  si se sintetiza el sistema completo. El banco C sale como RAM distribuida.

## 3. Lectura asíncrona o registrada

El profesor recomienda leer de forma asíncrona, como en el banco de registros, para
no perder un ciclo (`12:52:27 · 00:16`). El diseño hace eso donde conviene y usa
lectura registrada donde la asíncrona costaría slices:

| Memoria | Tamaño | Lectura | Motivo |
|---|---|---|---|
| X | 16 384 × 10 (160 Kbit) | registrada | En XST solo la lectura registrada va a bloques RAMB16, que no gastan slices. Con lectura asíncrona X iría a RAM distribuida: 16 bits por LUT en Spartan-3E y dos puertos de lectura, unas 20 000 LUT solo para guardar los datos. La XC3S500E tiene 9 312 LUT y solo la mitad pueden ser RAM, así que no cabe. |
| G | 1 024 × 4 | registrada | Igual: en RAM distribuida serían unos 512 LUT más los multiplexores; en bloque, 1 RAMB16 y 0 slices. |
| L | 1 024 × 10 (v3) / × 34 (v4) | registrada | Igual. |
| Banco C | 16 × 10 | asíncrona | Es pequeño: 20 RAM16X1D. Se lee en el mismo ciclo para formar la dirección de X. |
| RAM de salida | 16 × 100 | registrada | Se lee solo en la consulta; un ciclo no se nota. |

**Cómo se absorbe el ciclo de la lectura registrada.** El motor de distancia presenta
la dirección de X un ciclo antes de usar el dato (etapa de emisión → E1 → E2). En
régimen permanente procesa una coordenada por ciclo, igual que con lectura asíncrona.
La lista L se lee con la dirección del elemento siguiente (`l_dir_b = cnt_sig`). El
costo de la lectura registrada queda en el llenado de la tubería: un ciclo al empezar
cada pasada, cada candidato (v3) o cada fila (v4), y un ciclo en B_ANT y B_ANT2 al
leer G. En el tablero eso suma unos 10 ciclos; en el caso de 1024 puntos, menos de
0,2 %.

## 4. Cabecera de la ROM y número de dimensiones

Lo que dijo el profesor (`12:43:45 · 00:01–00:58`): en la posición 0, los primeros 4
bits son el número de clústeres y los siguientes el "número de datos por dimensión";
con 20 datos hay 20 valores de x₁ y 20 de x₂. Es decir, ese campo es m. La guía le
da 7 bits (0 a 127) aunque m llega a 1024, y no dice dónde va D, que el procesador
necesita para saber cuántas palabras forman un punto.

Decisión de diseño (hasta que el profesor confirme): palabra de 18 bits con
`[17:14] = k − 1`, `[13:10] = D − 1`, `[9:0] = m − 1`. Guardar el último índice
(valor − 1) deja m = 1024 en 10 bits y ahorra restas. Si la ROM de prueba usa otro
formato, se cambian solo las tres líneas de la carga de la cabecera (estado CAB) y
`codificar_rom` en `modelo/kmedoides_ref.py`.

El genérico `ROM_SINCRONA` cubre la otra incógnita: con `'0'` el procesador acepta
una ROM combinacional (la palabra cambia en el mismo ciclo que `x`) registrando `y`
por dentro. `simular.sh` prueba los dos modos y los T son iguales.

## 5. Caja negra y caja gris (resumen)

Puertos de `k_medoides` (detalle en `01_diseno.md` §1):

| Puerto | Dir. | Bits | Función |
|---|---|---|---|
| `clk`, `rst`, `inicio` | in | 1 | Reloj, reset síncrono, inicio de una ejecución |
| `x` | out | 14 | Dirección de la ROM |
| `leer_rom` | out | 1 | Habilitador de lectura de la ROM |
| `y` | in | 18 | Palabra de la ROM |
| `dir_ram` | out | 4 | Dirección de la RAM de salida (j al escribir; switches al consultar) |
| `hab_ram` | out | 1 | Habilitador general de escritura; su flanco de bajada cierra el conteo |
| `pulso_ram` | out | 1 | Escritura de un centro |
| `datos_ram` | inout | 100 | Bus único de datos de la RAM |
| `sel_grupo` | in | 4 | Grupo que se consulta (switches) |
| `final` | out | 1 | Resultado disponible |
| `t_ciclos` | out | 32 | Tiempo de procesamiento en ciclos |
| `k_menos1`, `d_menos1` | out | 4, 4 | Configuración leída (para la LCD) |

Caja gris: unidad de control (FSM) + camino de datos con cuatro bloques: almacén
(X, G, L, banco C), motor de distancia (emisión → E1 → E2), índices y contadores, y
tiempo/salida. Uso de los dos puertos de cada memoria:

| Memoria | Puerto A | Puerto B | ¿Ambos a la vez? |
|---|---|---|---|
| X | escribe en la carga; lee el punto i (Cercano), el candidato p (Medoide) y el centro que se escribe | lee el centro C[h] (Cercano) o el compañero L[t] (Medoide) | Sí: en Cercano y Medoide cada ciclo lee dos coordenadas |
| G | escribe semillas y la etiqueta nueva G[i] | lee la etiqueta previa, G[C[j]] y el barrido del grupo | Sí, en Cercano (lee G[i] y escribe al terminar el punto) |
| L | escribe la lista; v3: lee el siguiente candidato; v4: escribe los costos | lee el compañero (v3) o L[b] (v4) | Sí, en Medoide |
| RAM de salida | un solo bus (escribe en S_ESC, se lee en la consulta) | – | No |

Unidades compartidas (v3; la de v4 está en `05_alto_nivel.md` §4):

| Unidad | Operación | Estados |
|---|---|---|
| U1 | T + 1 | todos menos REPOSO y FIN |
| U2 | X[a,r] − X[b,r] | CER, MED (E1) |
| U3 | acc + \|d\|; x + 1; npos + 1 | CER y MED (E2); CAB0, CAB, CARGA; B_ANT2, B_SCAN |
| U4 | suma ≥ mejor | CER y MED (E2) |
| U5 | {t,r} siguiente; i + 1; k; u + 1; q + 1; j + 1; ronda + 1 | uno por flanco, según el estado |

## 6. Carta ASM de v3, estado por estado

"Presenta" es la dirección que sale hacia una memoria en ese ciclo; "lee" es el dato
disponible en ese ciclo (pedido en el anterior); "registra" es lo que cambia en el
flanco.

| Estado | Presenta | Lee | Registra | Condición → siguiente |
|---|---|---|---|---|
| REPOSO | – | Inicio | T ← 0; x ← 0 | Inicio → CAB0 |
| CAB0 | ROM x = 0 (Leer_ROM = 1) | – | x ← 1 (U3); T + 1 | → CAB |
| CAB | ROM x = 1 | y = cabecera | K, U, M ← y; x ← 2; {i,r} ← 0; semilla, primera ← 1; ronda ← 0 | → CARGA |
| CARGA | ROM x; X[A] = i & r (escritura) | y = coordenada (i, r) | X[i,r] ← y; x + 1; con semilla: C[i] ← i, G[i] ← i; {i,r} siguiente (U5) | r = U y i = K: semilla ← 0. r = U y i = M: i ← k; emitir → CER |
| CER | X[A] = i & r; X[B] = C[h] & r; G[B] = i_E2 | X → E1 (U2); E1 → E2 (U3, U4); G[i] previa | acc; mejor y ganador si la distancia es completa; al terminar el punto G[i] ← ganador y cambio; índices según la emisión | Fin de pasada y (primera o cambio) → B_ANT; fin de pasada sin cambios → S_LEE0 |
| B_ANT | G[B] = C[j] | – | q, npos ← 0; hay ← 0 | → B_ANT2 |
| B_ANT2 | G[B] = 0 | G[C[j]] | si G[C[j]] = j: L[0] ← C[j]; npos ← 1; q ← 1 | → B_SCAN |
| B_SCAN | G[B] = q; L[A] = npos | G[q − 1] | si es del grupo y no es C[j]: L[npos] ← q − 1; npos + 1; q + 1 | q − 1 = M → B_FIN |
| B_FIN | – | – | ≥ 2 miembros: p ← L[0]; u ← 1; {t,r} ← {1,0}; emitir. 1 miembro: C[j] ← L[0] | ≥ 2 → MED; si no, fin de grupo |
| MED | X[A] = p & r; X[B] = L[t] & r; L[B] = t siguiente; L[A] = u | X → E1 → E2; L[t]; L[u] | acc, mejor, ganador; poda; siguiente candidato; al terminar C[j] ← ganador, mov | fin y j < K → B_ANT; fin, j = K y (primera o mov) → CER; fin, j = K, centros estables o ronda 255 → S_LEE0 |
| S_LEE0 | X[A] = C[j] & 0 | – | r ← 1 | → S_LEE |
| S_LEE | X[A] = C[j] & r | X[C[j], r − 1] | palabra[r − 1] ← dato; r + 1 | r = U → S_CAP |
| S_CAP | – | X[C[j], U] | palabra[U] ← dato | → S_ESC |
| S_ESC | dir_ram = j; datos_ram = palabra | – | RAM[j] ← palabra (Pulso_RAM); j + 1; palabra ← 0 | j < K → S_LEE0; j = K → FIN |
| FIN | dir_ram = switches; bus liberado | RAM[switches] | Final = 1; Hab_RAM = 0; T congelado | Inicio → CAB0 |

La de v4 está en `05_alto_nivel.md` §5. Las decisiones internas de E2 (corte,
completo, costo cero, fin de búsqueda y anulación de elementos en vuelo) están en
`01_diseno.md` §4.2.

## 7. Prueba de escritorio con dos grupos

Datos del tablero: (0,0), (2,0), (4,0), (5,0), (6,0); k = 2; D = 2. Tablas generadas
con `modelo/kmedoides_ref.py`.

**Semillas.** C = [0, 1] → centros (0,0) y (2,0); G = [0, 1, –, –, –].

**Asignación inicial** (puntos 2 a 4):

| Punto | d₁ a (0,0) | d₂ a (2,0) | mín | Grupo |
|---|---:|---:|---:|---:|
| X[2] = (4,0) | 4 | 2 | 2 | 1 |
| X[3] = (5,0) | 5 | 3 | 3 | 1 |
| X[4] = (6,0) | 6 | 4 | 4 | 1 |

G = [0, 1, 1, 1, 1].

**Ronda 1, medoides.** Grupo 0 = {X[0]}: unitario, gana X[0]. Grupo 1 = {1, 2, 3, 4}
(el centro anterior X[1] primero):

| Candidato | Costo | ¿Mejora? |
|---|---:|---|
| X[1] = (2,0) | 0 + 2 + 3 + 4 = 9 | sí (primero) |
| X[2] = (4,0) | 2 + 0 + 1 + 2 = 5 | sí |
| X[3] = (5,0) | 3 + 1 + 0 + 1 = 5 | no (empate, llegó después) |
| X[4] = (6,0) | 4 + 2 + 1 + 0 = 7 | no |

C = [0, 2]; mov = 1.

**Reasignación 1:**

| Punto | d₁ a (0,0) | d₂ a (4,0) | Grupo | |
|---|---:|---:|---:|---|
| X[0] | 0 | 4 | 0 | |
| X[1] = (2,0) | 2 | 2 | 0 | cambia (empate → menor índice) |
| X[2] | 4 | 0 | 1 | |
| X[3] | 5 | 1 | 1 | |
| X[4] | 6 | 2 | 1 | |

G = [0, 0, 1, 1, 1]; cambio = 1 → otra ronda.

**Ronda 2, medoides.** Grupo 0 = {0, 1}: costos 2 y 2, se queda X[0] (anterior,
empate). Grupo 1 = {2, 3, 4} (anterior X[2] primero): costos 3, 2 y 3, gana X[3] =
(5,0). C = [0, 3]; mov = 1.

**Reasignación 2:** distancias a (0,0) y (5,0): 0/5, 2/3, 4/1, 5/0, 6/1 → G = [0, 0,
1, 1, 1], igual que antes: cambio = 0 → converge.

**Salida.** RAM[0] = (0,0), RAM[1] = (5,0). Con SW[3:0] = 1 la LCD muestra
`C01 x0 +005 +000` / `T=0000000152`. T = 152 ciclos (v3) o 142 (v4).

## 8. Verificación

| Qué se pidió verificar | Dónde | Resultado |
|---|---|---|
| Asignación, costos, cambio de medoides y convergencia | Sección 7 y caso `tablero` | Centros (0,0) y (5,0) en ambas versiones |
| Empates de distancia y de costo | `empates`, `tablero`, `identicos`, `semillas_identicas` | OK |
| Coordenadas negativas y extremos −512 / 511 | `extremos`, `dispersos` | OK; la LCD muestra `-512` y `+511` |
| Grupos unitarios y vacíos | `m_igual_k_mas_1`, `grupo_vacio` | OK |
| 1024 puntos, 10 dimensiones, 15 grupos | `grande_aleatorio` | OK; T = 1 862 942 (v3) y 1 343 541 (v4) |
| Escrituras de RAM | `tb_k_medoides` | k pulsos en las direcciones 0…k−1, en orden; contenido leído por el mismo bus |
| Consulta por switches | `tb_sistema` | 7 pantallas de LCD comprobadas (centros, páginas, grupo inexistente, T) |
| Inicio y detención del contador | `tb_k_medoides` | T = ciclos con Hab_RAM = 1; el conteo empieza con Leer_ROM y termina con el último Pulso_RAM; T no cambia después de Final |
| ROM combinacional | `simular.sh` | Mismos centros y mismos T |
| Reglas de VHDL | `revisar_reglas.py` | 17 archivos sin variables, constantes, integer, funciones ni ciclos; `unsigned` solo en memorias |

Total: 53 casos + prueba de la LCD en las dos versiones y 300 casos aleatorios
adicionales, todos iguales al modelo de referencia.

Ciclos con los mismos datos:

| Datos (m/D/k) | v3 | v4 |
|---|---:|---:|
| tablero (5/2/2) | 152 | 142 |
| empates (7/2/2) | 140 | 124 |
| extremos (7/2/3) | 158 | 141 |
| separados (64/8/4) | 11 140 | 7 821 |
| dispersos (64/10/6) | 41 823 | 31 348 |
| d10_k15 (40/10/15) | 17 472 | 16 367 |
| grande_agrupado (1024/4/8) | 1 127 460 | 726 642 |
| grande_aleatorio (1024/10/15) | 1 862 942 | 1 343 541 |

## 9. Cómo sustentarlo

1. **Del algoritmo a la caja negra.** Mostrar la tabla del apunte (datos, d₁, d₂,
   mínimo, grupo) y decir qué entra (ROM `x`/`y`, Inicio) y qué sale (RAM de un
   centro por posición, Final, T). La prueba de escritorio de la sección 7 es el
   mismo ejemplo.
2. **La "matriz" como vector.** El profesor lo preguntó en clase (`12:59:44 · 00:00`).
   X[i, r] vive en una sola RAM con dirección `i & r` (10 + 4 bits): concatenar evita
   multiplicar i·D y deja libres las direcciones r = D…15.
3. **Caja gris.** Separar quién decide (FSM) de quién guarda y calcula (X, G, L, C, 5
   unidades). Señalar en la tabla de la sección 5 qué memoria usa los dos puertos y
   cuándo.
4. **El motor de distancia.** Emisión → E1 (resta, U2) → E2 (acumula, U3; compara,
   U4): una coordenada por ciclo sin pausas entre centros ni entre puntos. Explicar
   que la lectura registrada no frena el flujo porque la dirección sale un ciclo antes.
5. **Por qué las paradas anticipadas no cambian el resultado.** Todas las distancias
   suman términos ≥ 0: si la suma parcial ya alcanzó al mejor, ese centro o candidato
   no puede ganar, porque además llegó después y pierde el empate.
6. **Los 5 sumadores.** Recorrer la tabla de unidades por estado: cada unidad hace una
   operación por flanco y los índices comparten un incrementador.
7. **Recursos y tiempo.** Presentar el informe de XST (slices, RAM, sumadores) y T
   en la LCD. Si muestra v4, explicar el intercambio: menos ciclos a cambio de más
   slices.

## 10. Preguntas para el profesor

1. ¿Cómo viene la cabecera de la ROM de prueba: cuántos bits tiene la palabra, cómo
   se representa m hasta 1024 y dónde está D?
2. ¿La ROM de prueba lee en el mismo ciclo (combinacional) o un ciclo después? (El
   diseño acepta las dos con `ROM_SINCRONA`.)
3. ¿La RAM de salida la provee él o es la del grupo? ¿Una palabra por centro o una
   por coordenada?
4. ¿Qué valor tiene el máximo de iteraciones, si lo quiere?
5. ¿El contador T y los contadores de la LCD cuentan dentro de los 5
   sumadores/restadores?
6. ¿Qué FPGA va a usar para la síntesis y la prueba?
