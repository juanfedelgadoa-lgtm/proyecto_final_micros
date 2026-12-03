# Proyecto final · K-medoides en FPGA

Laboratorio de Análisis y Diseño de Microprocesadores · Ingeniería Electrónica ·
Universidad Distrital Francisco José de Caldas

Procesador que lee m puntos de 2 a 10 dimensiones desde una ROM, los agrupa en k
grupos (2 a 15) con el algoritmo K-medoides y distancia Manhattan, escribe un centro
por posición en la RAM de salida y permite consultarlos en la LCD con los switches.
Diseño con caja negra, caja gris (UC + CD) y carta ASM. El VHDL sintetizable usa
solo `std_logic` y `std_logic_vector`: sin variables, sin `integer`, sin tipos
enumerados, sin funciones ni ciclos ([`docs/04_reglas_vhdl.md`](docs/04_reglas_vhdl.md)).

## Resultado

| | Límite de la guía | Este diseño (v3) |
|---|---|---|
| RAM bipuerto | 10 | **4** (X, G, L y RAM de salida) |
| Sumadores/restadores | 5 | **5** contando el comparador (4 sin contarlo) |

| Datos (m/D/k) | Diseño v2.0 (A+B) | v3 | Reducción |
|---|---:|---:|---:|
| tablero (5/2/2) | 392 | 152 | 61 % |
| dispersos (64/10/6) | 81 339 | 41 823 | 49 % |
| 1024 puntos (1024/10/15) | 5 529 504 | 1 862 942 | 66 % |

Ciclos de reloj desde que se habilita la lectura de la ROM hasta la última escritura
en la RAM. En los 53 casos de prueba y en 300 casos aleatorios adicionales los
centros coinciden con el modelo de referencia en Python.

Qué cambia respecto al diseño v2.0 y por qué: [`docs/01_diseno.md`](docs/01_diseno.md), sección 0.

## Estructura

```
rtl/                    VHDL sintetizable
  kmed_pkg.vhd          subtipos std_logic_vector y constantes
  k_medoides.vhd        procesador (caja gris: UC + CD)
  unidad_control.vhd    FSM de 15 estados + decisiones del motor de distancia
  camino_datos.vhd      registros, 5 unidades aritméticas, memorias X, G, L y banco C
  ram_x/ram_g/ram_l.vhd memorias X, G y L: RAM bipuerto con lectura síncrona
  ram_salida.vhd        RAM de resultados con bus bidireccional
  rom_datos.vhd         ROM de prueba con los datos (generada)
  presentacion.vhd      texto de la LCD (centros, T, mensajes)
  bcd_secuencial.vhd    binario a decimal sin sumadores (usa ajuste_bcd.vhd)
  lcd_hd44780.vhd       controlador de la LCD 16x2
  hex7seg.vhd           displays de 7 segmentos
  top_de2_115.vhd       nivel superior para la DE2-115
sim/
  tb_k_medoides.vhd     banco de pruebas del procesador contra el modelo
  tb_sistema.vhd        tarjeta completa con un modelo de la LCD
  simular.sh            revisa las reglas, compila con GHDL y corre todos los casos
  revisar_reglas.py     comprueba las reglas de codificación sobre rtl/
  casos/                ROM y resultados esperados de cada caso (generados)
modelo/
  kmedoides_ref.py      modelo de referencia, formato de ROM, juegos de datos
  generar_casos.py      escribe sim/casos/
  generar_rom_vhdl.py   escribe rtl/rom_datos.vhd para la tarjeta
  comparar_ciclos.py    ciclos de v2.0 (su modelo) frente a v3 (simulación)
quartus/                proyecto de Quartus para la DE2-115 (.qpf, .qsf, .sdc)
docs/
  01_diseno.md          documento de diseño: caja negra y gris, algoritmo, ASM, recursos
  02_verificacion.md    método de prueba y resultados
  03_tarjeta.md         compilación, programación y uso en la DE2-115
  04_reglas_vhdl.md     cómo cumple el VHDL las reglas del curso
```

## Uso rápido

Simulación (GHDL 3 o posterior y Python 3):

```bash
./sim/simular.sh                  # todos los casos, unos 2 minutos
./sim/simular.sh tablero          # un caso
python3 modelo/comparar_ciclos.py # tabla de ciclos v2.0 frente a v3
```

En ISim, ModelSim o Questa: compilar `rtl/*.vhd` en el orden de `sim/simular.sh` y
los bancos de prueba (todo es VHDL-93), y ejecutar `tb_k_medoides` con los genéricos
`CASO=tablero` y `CARPETA=<ruta a sim/casos>`.

Tarjeta: abrir `quartus/kmedoides.qpf`, compilar y programar. KEY[0] = reset,
KEY[1] = Inicio, SW[3:0] = grupo, SW[6:4] = página de coordenadas, SW[17] = ver T.
Detalle en [`docs/03_tarjeta.md`](docs/03_tarjeta.md).

## Supuestos que conviene confirmar con el docente

1. **Cabecera de la ROM** (palabras de 18 bits): `[17:14] = k−1`, `[13:10] = D−1`,
   `[9:0] = m−1`. La guía da 4 bits para k y 7 para el número de datos, pero admite
   m = 1024 y no dice dónde va D. Cambiarlo afecta solo a `kmed_pkg.vhd` y a
   `kmedoides_ref.py`.
2. **RAM de salida:** k posiciones de 100 bits, un centro completo por posición
   (coordenada r en los bits `[10r+9:10r]`), como indica "l posiciones" en la guía.
3. **Tope de rondas:** 255 (genérico `RONDAS_MAX`), solo como seguridad.
4. **Comparador:** se cuenta como una de las 5 unidades aritméticas para cumplir el
   límite con cualquier interpretación.
