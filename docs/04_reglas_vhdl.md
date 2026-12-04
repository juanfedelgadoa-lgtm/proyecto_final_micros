# Reglas de codificación VHDL

Reglas del curso para el VHDL (ISE / Quartus, FPGA) y cómo las cumplen `rtl/` y
`alto_nivel/`.
`sim/revisar_reglas.py` las comprueba automáticamente y `sim/simular.sh` lo ejecuta
antes de compilar; si alguna regla falla, la simulación no corre.

## 1. Resumen

| Regla | Estado | Cómo se cumple |
|---|---|---|
| Sin variables | Cumple | Ningún archivo de `rtl/` declara `variable` ni `shared variable`. Todo valor que se guarda es una señal registrada en un proceso con `rising_edge(clk)`. |
| Solo `std_logic` y `std_logic_vector` | Cumple | Puertos, señales, genéricos y constantes son `std_logic`, `std_logic_vector`, subtipos de `std_logic_vector` (`t_idx`, `t_suma`, …, en `kmed_pkg.vhd`) o arreglos de `std_logic_vector` para las memorias. No hay `integer`, `natural`, `boolean`, `character` ni tipos enumerados. |
| Estados de las FSM | Cumple | Se codifican como `std_logic_vector` con constantes con nombre (`E_REPOSO = "0000"`, …). Cada `case` tiene `when others` que vuelve al estado inicial. |
| Sin construcciones no sintetizables | Cumple | No hay `wait`, `after`, `now`, `file`, `textio`, `report`, `assert`, `real` ni `access` en `rtl/`. Todo el RTL es VHDL-93 estricto (`ghdl -a --std=93`) y `ghdl --synth` sintetiza el sistema completo sin errores. |
| Nada tipo software | Cumple | No hay funciones, procedimientos, `for`, `while`, `loop` ni `generate`. Las tablas son `with … select` o constantes indexadas (ROM); la réplica de hardware se escribe como instancias explícitas (por ejemplo, las 10 instancias de `ajuste_bcd`). |
| Separación FSM / camino de datos | Cumple | El procesador `k_medoides` es estructural: instancia `unidad_control` (FSM) y `camino_datos` (registros, unidades aritméticas, memorias). Los periféricos siguen la misma separación (tabla de la sección 2). |
| Compatible con el esquemático RTL | Cumple | Cada archivo es una entidad con procesos síncronos, lógica concurrente o instancias: el visor RTL de ISE o Quartus muestra registros, multiplexores, sumadores, comparadores, memorias y la FSM. |

## 2. Organización de cada archivo

| Archivo | Tipo de bloque | Contenido |
|---|---|---|
| `k_medoides.vhd` | estructural | UC + CD (caja gris). Sin lógica propia. |
| `unidad_control.vhd` | FSM | Registro de estado de 4 bits (1 proceso síncrono) + siguiente estado y salidas (1 proceso combinacional) + decisiones del motor de distancia (asignaciones concurrentes). |
| `camino_datos.vhd` | camino de datos | 1 proceso síncrono con todos los registros; multiplexores, las 5 unidades aritméticas y los comparadores como lógica concurrente; 3 instancias de memoria. No decide la secuencia: obedece las señales de control de la UC y le devuelve banderas. |
| `ram_x.vhd`, `ram_g.vhd`, `ram_l.vhd` | memoria | RAM bipuerto con lectura síncrona (plantilla de bloque RAM de XST y Quartus). |
| `ram_salida.vhd` | memoria | RAM de resultados con el bus bidireccional que pide la guía. |
| `rom_datos.vhd` | memoria | ROM síncrona con los datos (generada por `modelo/generar_rom_vhdl.py`). |
| `lcd_hd44780.vhd` | FSM + camino de datos | FSM de fase y paso (registro + proceso combinacional) y, aparte, contador de espera, índice de carácter y registro del dato. |
| `presentacion.vhd` | FSM + camino de datos | FSM que ordena las tres conversiones a decimal, registros de resultados y lógica combinacional del texto (tablas ROM de 32 × 8 bits). |
| `bcd_secuencial.vhd` | camino de datos | Registros de desplazamiento y 10 instancias de `ajuste_bcd`. |
| `ajuste_bcd.vhd`, `hex7seg.vhd` | combinacional | Tablas `with … select`. |
| `top_de2_115.vhd` | estructural | Instancias del sistema y sincronizadores de las entradas. |
| `alto_nivel/k_medoides.vhd` | FSM + camino de datos en un archivo | Proceso de control (registro de estado y estado siguiente), proceso de datos (transferencias por estado) y proceso de unidades (operandos de U3, U4, U5). La separación es por procesos; ver `05_alto_nivel.md`. |
| `alto_nivel/ram_lc.vhd` | memoria | Lista L de 1 024 × 34 con lectura síncrona. |

## 3. Lo que queda y por qué es hardware

| Construcción | Dónde | Por qué es correcta |
|---|---|---|
| `to_integer(unsigned(dir))` | Índices de las memorias X, G, L, RAM de salida, ROM, banco C y tablas de texto (26 usos entre las dos versiones) | Es la conversión de tipo que exigen las plantillas oficiales de XST y de Quartus para inferir RAM y ROM. No declara ninguna señal entera: el resultado es el decodificador de direcciones de la memoria. |
| `unsigned(…)`, `signed(…)` | Operandos de los sumadores, la resta y el comparador | Conversiones de tipo que indican si la operación es con o sin signo. No hay señales de esos tipos; las entradas y salidas son `std_logic_vector`. |
| Valores iniciales `:= (others => '0')` | Registros y memorias | Son los valores de encendido de la FPGA (INIT de flip-flops y de bloques RAM); XST y Quartus los respetan. La secuencia no depende de ellos: el reset síncrono lleva la UC a REPOSO. |
| `'Z'` en `datos_ram` | Bus de la RAM de salida | La guía exige un solo bus bidireccional. Dentro de la FPGA, XST y Quartus lo convierten en multiplexores; en pines sería un búfer de tres estados real. |
| Límites literales de arreglos (`0 to 16383`) | Memorias | Son el tamaño de la memoria, no señales. |

## 4. Bancos de prueba

`sim/tb_k_medoides.vhd` y `sim/tb_sistema.vhd` no se sintetizan. Usan variables,
`integer`, `file`, `wait` y `report` porque leer los archivos de casos y comparar
resultados lo requiere; las reglas aplican al diseño (`rtl/`). Los bancos de prueba
también son VHDL-93, así que corren en ISim, ModelSim, Questa o GHDL.

## 5. Cómo comprobarlo

```bash
python3 sim/revisar_reglas.py          # reglas de codificación sobre rtl/
./sim/simular.sh                       # reglas + VHDL-93 estricto + 53 casos + LCD
```

Salida de `revisar_reglas.py` sobre la versión actual:

```
Archivos revisados: 17
Tipos permitidos: std_logic, std_logic_vector, t_banco_c, t_centro, t_contenido, t_coord,
  t_dif, t_dim, t_dirrom, t_dirx, t_grp, t_idx, t_mem, t_rom, t_ronda, t_suma, t_texto, t_tiempo
Conversiones to_integer (índice de memorias y tablas): 26
Reglas cumplidas: sin variables, sin integer/enumerados, sin funciones ni ciclos,
  solo std_logic y std_logic_vector.
```

Sobre la versión anterior del repositorio, el mismo revisor marcaba el tipo
enumerado de estados de la UC, los genéricos `natural` de la RAM, las funciones y el
arreglo de `character` de la presentación, y los `generate`. Todo eso se reescribió
sin cambiar el comportamiento: los 53 casos dan los mismos centros y los mismos T.
