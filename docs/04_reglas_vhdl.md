# Reglas de codificación VHDL

Reglas del curso (ISE / Quartus, FPGA) y cómo las cumplen `rtl/` y `alto_nivel/`.
`sim/revisar_reglas.py` las comprueba y `sim/simular.sh` lo ejecuta antes de
compilar; si alguna falla, no se simula.

## 1. Resumen

| Regla | Cómo se cumple |
|---|---|
| Solo `std_logic` y `std_logic_vector` | Todo puerto, señal y genérico es `std_logic` o `std_logic_vector` con su rango escrito (`std_logic_vector(9 downto 0)`). Las memorias son arreglos de `std_logic_vector`. No hay paquete propio ni subtipos. |
| Sin variables | Ningún archivo declara `variable`. Lo que se guarda es una señal registrada en un proceso con `rising_edge(clk)`. |
| Sin constantes | No hay `constant`. Los estados de las FSM son literales (`when "0100" => -- CER`) con una tabla de códigos en el encabezado de la arquitectura; los ceros se escriben `(others => '0')` o como literal. |
| `unsigned` solo en las memorias | `ieee.numeric_std` y `to_integer(unsigned(dir))` aparecen únicamente en `ram_x`, `ram_g`, `ram_l`, `ram_lc`, `ram_salida` y `banco_c`, para convertir la dirección en índice del arreglo, como se modela la RAM en clase. |
| Aritmética sobre `std_logic_vector` | Fuera de las memorias se usa `ieee.std_logic_unsigned`: `t_cnt + 1`, `(a(9) & a) - (b(9) & b)`, `s >= mejor`. La resta con signo se hace extendiendo el signo a mano y restando en 11 bits. XST cuenta cada `+`/`-` como un sumador/restador en su informe. |
| Sin construcciones no sintetizables ni tipo software | Sin `wait`, `after`, `file`, `report`, funciones, procedimientos, `for`, `while`, `loop` ni `generate`. Las tablas son `with … select` o `case`; la réplica de hardware se escribe como instancias (10 de `ajuste_bcd`). |
| FSM separada del camino de datos | v3: `k_medoides` instancia `unidad_control` (FSM) y `camino_datos` (registros, unidades, memorias). v4: un archivo con procesos separados de control, unidades y datos. LCD y pantalla también separan FSM y registros. |

`std_logic_unsigned` es el paquete de Synopsys que ISE usa por omisión para sumar
`std_logic_vector`. GHDL lo acepta con `-fsynopsys -fexplicit`, que `simular.sh`
ya pasa; en ISE no hace falta ninguna opción.

## 2. Genéricos

| Genérico | Archivo | Tipo | Para qué |
|---|---|---|---|
| `ROM_SINCRONA` | `k_medoides` (v3 y v4), `camino_datos` | `std_logic` | `'0'` si la ROM del profesor entrega la palabra en el mismo ciclo (registra `y` por dentro). |
| `T_ENC`, `T_PULSO`, `T_ORDEN`, `T_BORRAR` | `lcd_hd44780` | `std_logic_vector(23 downto 0)` | Tiempos de la LCD en ciclos de 50 MHz. El banco de pruebas pasa valores más cortos para simular rápido. |

Son parámetros de la entidad, no constantes. Si el profesor tampoco los acepta en
la LCD, se escriben los valores de 50 MHz directamente en la comparación de
`limite` y la simulación del sistema tarda unas 50 veces más.

## 3. Organización de cada archivo

| Archivo | Tipo de bloque | Contenido |
|---|---|---|
| `rtl/k_medoides.vhd` | estructural | UC + CD (caja gris). |
| `rtl/unidad_control.vhd` | FSM | Registro de estado de 4 bits + estado siguiente y salidas (proceso combinacional) + decisiones del motor de distancia. |
| `rtl/camino_datos.vhd` | camino de datos | Un proceso síncrono con los registros; multiplexores, las 5 unidades y los comparadores como lógica concurrente; instancias de X, G, L y del banco C. |
| `rtl/banco_c.vhd` | banco de registros | 16 × 10, una escritura síncrona y dos lecturas asíncronas. |
| `rtl/ram_x.vhd`, `ram_g.vhd`, `ram_l.vhd` | memoria | RAM bipuerto con lectura registrada (bloque RAM). |
| `rtl/ram_salida.vhd` | memoria | RAM de resultados con un solo bus bidireccional. |
| `rtl/rom_datos.vhd` | memoria | ROM de prueba (`case`, generada por `modelo/generar_rom_vhdl.py`), puertos `x` e `y`. |
| `rtl/presentacion.vhd` | FSM + camino de datos | Turno de conversión (A, B, T), registros de resultados y texto con un `with … select`. |
| `rtl/bcd_secuencial.vhd` | camino de datos | Registros de desplazamiento y 10 instancias de `ajuste_bcd`. |
| `rtl/lcd_hd44780.vhd` | FSM + camino de datos | Fase y paso de la secuencia de la LCD, contador de espera e índice de carácter. |
| `rtl/ajuste_bcd.vhd`, `hex7seg.vhd` | combinacional | Tablas `with … select`. |
| `rtl/top_de2_115.vhd` | estructural | Instancias del sistema y sincronizadores de entradas. |
| `alto_nivel/k_medoides.vhd` | FSM + camino de datos en un archivo | Procesos de control, de unidades y de datos (ver `05_alto_nivel.md`). |
| `alto_nivel/ram_lc.vhd` | memoria | Lista L de 1 024 × 34. |

## 4. Lo que queda y por qué es hardware

| Construcción | Dónde | Por qué |
|---|---|---|
| `to_integer(unsigned(dir))` | Solo en las 6 memorias (17 usos) | Es como se indexa una RAM modelada como arreglo. Sintetiza al decodificador de direcciones. |
| `+`, `-`, `>=` de `std_logic_unsigned` | Camino de datos (U1…U5), contadores de la LCD | Cada operador es un sumador, restador o comparador; operandos y resultados son `std_logic_vector`. |
| Valores iniciales `:= (others => '0')` | Registros y memorias | Valor de encendido de la FPGA; XST los respeta. La secuencia no depende de ellos (el reset lleva la UC a REPOSO). |
| `'Z'` en `datos_ram` | Bus de la RAM de salida | La guía pide un solo bus bidireccional. Dentro de la FPGA la herramienta lo convierte en multiplexores. |

## 5. Bancos de prueba

`sim/tb_k_medoides.vhd` y `sim/tb_sistema.vhd` no se sintetizan. Usan variables,
`integer`, `numeric_std`, `file`, `wait` y `report` porque leen los casos y
comparan resultados; las reglas aplican al diseño (`rtl/` y `alto_nivel/`).

## 6. Cómo comprobarlo

```bash
python3 sim/revisar_reglas.py
```

Salida actual:

```
Archivos revisados: 17
Tipos permitidos: std_logic, std_logic_vector, t_banco, t_mem
Conversiones to_integer (solo en memorias): 17
Reglas cumplidas: solo std_logic y std_logic_vector; sin variables, constantes,
  subtipos, integer, enumerados, funciones ni ciclos; unsigned solo en memorias.
```

(`t_banco` y `t_mem` son los arreglos de `std_logic_vector` de las memorias.)
Sobre la versión anterior del repositorio el mismo revisor marca 33 constantes,
el paquete de subtipos y 23 usos de `unsigned`/`signed` fuera de las memorias.
