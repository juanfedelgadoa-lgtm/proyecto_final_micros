# Proyectos en ISE

Las dos versiones tienen la misma entidad `k_medoides`, así que van en proyectos
de ISE separados.

## Versión 3 (RTL)

| Archivo | Asociación |
|---|---|
| `rtl/ram_x.vhd`, `rtl/ram_g.vhd`, `rtl/ram_l.vhd`, `rtl/banco_c.vhd` | All |
| `rtl/camino_datos.vhd`, `rtl/unidad_control.vhd`, `rtl/k_medoides.vhd` | All |
| `rtl/ram_salida.vhd` | Simulation |
| `sim/tb_k_medoides.vhd` | Simulation |

## Versión 4 (alto nivel)

| Archivo | Asociación |
|---|---|
| `rtl/ram_x.vhd`, `rtl/ram_g.vhd`, `rtl/banco_c.vhd` | All |
| `alto_nivel/ram_lc.vhd`, `alto_nivel/k_medoides.vhd` | All |
| `rtl/ram_salida.vhd` | Simulation |
| `sim/tb_k_medoides.vhd` | Simulation |

## Simular en ISim

1. Copiar `sim/casos/` dentro de la carpeta del proyecto de ISE (queda
   `<proyecto>/casos/tablero.rom`).
2. Vista *Simulation*, `tb_k_medoides`, *Simulate Behavioral Model*; en la consola
   `run all`.
3. El caso se elige en el genérico `CASO` de `tb_k_medoides.vhd`. Si pasa, la
   consola muestra `tablero: OK, T = 152 ciclos` (v3) o `142` (v4).

No hace falta ninguna opción para `std_logic_unsigned`: ISE la trae por omisión.

## Sintetizar

Módulo superior `k_medoides`, *Synthesize – XST*. En el informe, *Macro
Statistics* lista los sumadores/restadores, comparadores, contadores y RAM; *Device
Utilization Summary* da los slices. Para el sistema completo con la LCD se agregan
`rtl/ajuste_bcd.vhd`, `bcd_secuencial.vhd`, `presentacion.vhd`, `lcd_hd44780.vhd`,
`hex7seg.vhd`, `rom_datos.vhd` y `top_de2_115.vhd` (este último está hecho para la
DE2-115; en una tarjeta Xilinx falta el `.ucf`).
