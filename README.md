# Proyecto final · K-medoides en FPGA

Laboratorio de Análisis y Diseño de Microprocesadores · Ingeniería Electrónica ·
Universidad Distrital Francisco José de Caldas

Procesador que lee m puntos de 2 a 10 dimensiones desde una ROM, los agrupa en k
grupos (2 a 15) con el algoritmo K-medoides y distancia Manhattan, escribe un centro
por posición en la RAM de salida y permite consultarlos en la LCD con los switches.
Diseño con caja negra, caja gris (UC + CD) y carta ASM. El VHDL sintetizable usa
solo `std_logic` y `std_logic_vector`: sin variables, constantes, subtipos,
`integer`, funciones ni ciclos; `unsigned` solo dentro de las memorias y la
aritmética con `std_logic_unsigned` ([`docs/04_reglas_vhdl.md`](docs/04_reglas_vhdl.md)).

## Dos versiones del mismo procesador

| | `rtl/` (v3) | `alto_nivel/` (v4) |
|---|---|---|
| Estilo | Estructural: UC y camino de datos como entidades separadas, unidas por señales de control | Comportamental: la carta ASM estado por estado, con transferencias de registros |
| Medoide | Cada candidato recorre a sus compañeros, con poda | Pares simétricos: cada distancia se calcula una vez y se suma a los dos costos |
| RAM bipuerto (límite 10) | 4 | 4 |
| Sumadores/restadores (límite 5) | 5 | 5 |
| Bits de flip-flop (sin el banco C) | 427 | 523 |
| Bits de memoria | 179 776 | 204 352 |
| LUT estimadas en Spartan-3E (procesador) | 815 | 2 035 |
| Slices estimados en Spartan-3E (procesador) | ≈ 428 | ≈ 1 038 |

Las dos tienen la misma entidad `k_medoides`, la misma interfaz y dan los mismos
centros. Comparten memorias X y G, RAM de salida, periféricos, tarjeta y bancos de
prueba.

| Datos (m/D/k) | Diseño v2.0 (A+B) | v3 RTL | v4 alto nivel |
|---|---:|---:|---:|
| tablero (5/2/2) | 392 | 152 | 142 |
| dispersos (64/10/6) | 81 339 | 41 823 | 31 348 |
| 1024 puntos (1024/10/15) | 5 529 504 | 1 862 942 | 1 343 541 |
| 1024 puntos (1024/4/8) | 5 154 191 | 1 127 460 | 726 642 |

Ciclos de reloj desde que se habilita la lectura de la ROM hasta la última escritura
en la RAM. v4 es más rápida en los 53 casos de prueba (en total, 71 % de los ciclos
de v3) a cambio de 96 flip-flops y unos 24 Kbit de memoria más. En los 53 casos y en
300 casos aleatorios adicionales los centros de ambas versiones coinciden con el
modelo de referencia en Python.

**Cuál entregar.** El profesor ordena por slices y usa el tiempo solo para desempatar
(clase del 23 de noviembre). En la estimación v4 ocupa unas 2,3 veces los slices de
v3, así que conviene entregar **v3** y presentar v4 como alternativa más rápida,
salvo que la síntesis de ISE dé slices parecidos. Detalle en
[`docs/06_requisitos_clase.md`](docs/06_requisitos_clase.md).

* Requisitos de la guía y de la clase, recursos, prueba de escritorio y sustentación: [`docs/06_requisitos_clase.md`](docs/06_requisitos_clase.md).
* Diseño v3 y qué cambia respecto al documento v2.0: [`docs/01_diseno.md`](docs/01_diseno.md).
* Versión en alto nivel y cuál conviene entregar: [`docs/05_alto_nivel.md`](docs/05_alto_nivel.md).

## Estructura

```
rtl/                    VHDL sintetizable
  k_medoides.vhd        procesador (caja gris: UC + CD)
  unidad_control.vhd    FSM de 15 estados + decisiones del motor de distancia
  camino_datos.vhd      registros, 5 unidades aritméticas, memorias X, G, L y banco C
  ram_x/ram_g/ram_l.vhd memorias X, G y L: RAM bipuerto con lectura síncrona
  banco_c.vhd           banco de registros C (medoide de cada grupo), lectura asíncrona
  ram_salida.vhd        RAM de resultados con bus bidireccional
  rom_datos.vhd         ROM de prueba con los datos (generada)
  presentacion.vhd      texto de la LCD: centro elegido y T
  bcd_secuencial.vhd    binario a decimal sin sumadores (usa ajuste_bcd.vhd)
  lcd_hd44780.vhd       controlador de la LCD 16x2
  hex7seg.vhd           displays de 7 segmentos
  top_de2_115.vhd       nivel superior para la DE2-115
alto_nivel/             versión en alto nivel (usa el resto de rtl/)
  k_medoides.vhd        procesador descrito como la carta ASM (16 estados)
  ram_lc.vhd            lista L de 1024 x 34: índice y costo de cada miembro
sim/
  tb_k_medoides.vhd     banco de pruebas del procesador contra el modelo
  tb_sistema.vhd        tarjeta completa con un modelo de la LCD
  simular.sh            revisa las reglas, compila con GHDL y corre todos los casos
                        (DISENO=alto_nivel para la versión en alto nivel)
  revisar_reglas.py     comprueba las reglas de codificación sobre rtl/ y alto_nivel/
  estimar_xilinx.sh     estimación de LUT, FF, BRAM y slices para Xilinx (GHDL + Yosys)
  casos/                ROM y resultados esperados de cada caso (generados)
modelo/
  kmedoides_ref.py      modelo de referencia, formato de ROM, juegos de datos
  generar_casos.py      escribe sim/casos/
  generar_rom_vhdl.py   escribe rtl/rom_datos.vhd para la tarjeta
  comparar_ciclos.py    ciclos de v2.0 (su modelo) frente a v3 y v4 (simulación)
quartus/                proyecto de Quartus para la DE2-115, versión RTL
quartus_alto_nivel/     proyecto de Quartus para la DE2-115, versión en alto nivel
docs/
  01_diseno.md          documento de diseño: caja negra y gris, algoritmo, ASM, recursos
  02_verificacion.md    método de prueba y resultados
  03_tarjeta.md         compilación, programación y uso en la DE2-115
  04_reglas_vhdl.md     cómo cumple el VHDL las reglas del curso
  05_alto_nivel.md      versión en alto nivel: algoritmo, ASM, unidades, comparación
  06_requisitos_clase.md requisitos de la guía y de la clase, recursos en ISE, sustentación
  07_ise.md             archivos de cada versión para ISE, simulación y síntesis
```

## Uso rápido

Simulación (GHDL 3 o posterior y Python 3):

```bash
./sim/simular.sh                        # versión RTL, todos los casos (unos 2 minutos)
DISENO=alto_nivel ./sim/simular.sh      # versión en alto nivel
./sim/simular.sh tablero                # un caso
python3 modelo/comparar_ciclos.py       # tabla de ciclos v2.0 / v3 / v4
```

En ISim, ModelSim o Questa: compilar `rtl/*.vhd` en el orden de `sim/simular.sh` y
los bancos de prueba (todo es VHDL-93), y ejecutar `tb_k_medoides` con los genéricos
`CASO=tablero` y `CARPETA=<ruta a sim/casos>`.

Tarjeta: abrir `quartus/kmedoides.qpf` (RTL) o `quartus_alto_nivel/kmedoides.qpf`
(alto nivel), compilar y programar. KEY[0] = reset,
KEY[1] = Inicio, SW[3:0] = grupo, SW[6:4] = página de coordenadas. La LCD muestra
`C03 x0 -512 +511` en la línea 1 y `T=0001862942` en la línea 2.
Detalle en [`docs/03_tarjeta.md`](docs/03_tarjeta.md).

## Supuestos que conviene confirmar con el docente

La lista completa de preguntas está en `docs/06_requisitos_clase.md` §10.

1. **Cabecera de la ROM** (palabras de 18 bits): `[17:14] = k−1`, `[13:10] = D−1`,
   `[9:0] = m−1`. La guía da 4 bits para k y 7 para el número de datos, pero admite
   m = 1024 y no dice dónde va D. Cambiarlo afecta solo a la carga de la cabecera
   en el procesador (estado CAB) y a `kmedoides_ref.py`.
2. **RAM de salida:** k posiciones de 100 bits, un centro completo por posición
   (coordenada r en los bits `[10r+9:10r]`), como indica "l posiciones" en la guía.
3. **Tope de rondas:** 255 (literal `"11111110"` en la comparación `ronda_ult`), solo como seguridad.
4. **Comparador:** en v3 se cuenta como una de las 5 unidades aritméticas; en v4 la
   comparación la hace un sumador (acarreo de A + ~B + 1), así que son 5 sumadores
   en cualquier interpretación.
