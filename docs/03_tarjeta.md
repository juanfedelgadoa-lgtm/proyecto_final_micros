# Uso en la tarjeta DE2-115

Hay dos proyectos de Quartus para la tarjeta Terasic DE2-115 (Cyclone IV E
EP4CE115F29C7, reloj de 50 MHz), uno por versión del procesador:

| Proyecto | Procesador |
|---|---|
| `quartus/kmedoides.qpf` | versión RTL (`rtl/k_medoides.vhd`) |
| `quartus_alto_nivel/kmedoides.qpf` | versión en alto nivel (`alto_nivel/k_medoides.vhd`) |

Los dos usan los mismos pines (hoja de Terasic para la DE2-115), el mismo archivo de
restricciones de reloj, la misma ROM y los mismos controles.

## 1. Compilar y programar

1. (Opcional) Elegir los datos de la ROM:
   ```bash
   python3 modelo/generar_rom_vhdl.py               # juego "separados" (por omisión)
   python3 modelo/generar_rom_vhdl.py dispersos     # otro juego de kmedoides_ref.py
   python3 modelo/generar_rom_vhdl.py --csv mis_datos.csv
   ```
   El CSV lleva k en la primera línea y un punto por línea (`x0,x1,...`). El script
   reescribe `rtl/rom_datos.vhd` e imprime los centros que debe mostrar la LCD.
2. Abrir `quartus/kmedoides.qpf` o `quartus_alto_nivel/kmedoides.qpf` en Quartus
   Prime (Lite 18 o posterior).
3. *Processing → Start Compilation*.
4. Revisar en el informe:
   * *Fitter → Resource Section → RAM Summary*: deben aparecer X (16 384 × 10),
     G (1 024 × 4), L (1 024 × 10 en RTL, 1 024 × 34 en alto nivel), la RAM de
     salida y la ROM, todas en M9K.
   * *TimeQuest → Slow 1200mV 85C Model → Setup Summary*: holgura positiva para
     CLOCK_50. Si fuera negativa, ver la sección 4.
5. *Tools → Programmer*, cable USB-Blaster, archivo `output_files/kmedoides.sof`.

## 2. Operación

| Control | Función |
|---|---|
| KEY[0] | Reset (mantener presionado) |
| KEY[1] | Inicio: lee la ROM, calcula y escribe los centros |
| SW[3:0] | Posición de la RAM de salida (grupo j) que se muestra |
| SW[6:4] | Página p: la LCD muestra las coordenadas x(2p) y x(2p+1) |
| SW[17] | 1: muestra T en ciclos; 0: muestra el centro |
| LEDG[0] | Final |
| LEDG[1] | Hab_RAM (procesando) |
| LEDG[2] | Leer_ROM |
| HEX7…HEX0 | T en hexadecimal |

Secuencia: encender, pulsar KEY[0], pulsar KEY[1]. La LCD pasa de
`Procesando...` a la consulta en cuanto se escribe el último centro. Con el juego
por omisión (`separados`, k = 4, D = 8) se ve:

| SW[3:0] | SW[6:4] | LCD |
|---|---|---|
| 0 | 0 | `C00  x0 = -399` / `C00  x1 = -398` |
| 1 | 2 | `C01  x4 = -145` / `C01  x5 = -144` |
| 2 | 3 | `C02  x6 = +100` / `C02  x7 = +101` |
| 3 | 1 | `C03  x2 = +353` / `C03  x3 = +354` |
| cualquiera | SW[17] = 1 | `T (ciclos):` / `11140` (RTL) o `7821` (alto nivel) |

Con un grupo j ≥ k la LCD muestra `Grupo jj no existe, k = kk`.

## 3. Cambiar de tarjeta

Solo `rtl/top_de2_115.vhd` y `quartus/kmedoides.qsf` dependen de la DE2-115:

* El procesador (`k_medoides.vhd` y lo que instancia) es independiente de la tarjeta.
* `lcd_hd44780.vhd` usa el bus de 8 bits. Para la Spartan-3E Starter Kit (bus de
  4 bits) habría que cambiar el controlador.
* Los genéricos `LCD_T_*` del nivel superior dan los tiempos de la LCD en ciclos de
  reloj; hay que recalcularlos si cambia la frecuencia.

## 4. Si no se cumple el tiempo a 50 MHz

La ruta más larga del procesador va del acumulador de E2 al contador de emisión
(suma de 24 bits, comparación de 24 bits, decisión e incremento de 14 bits). Si el
analizador de tiempos marca holgura negativa:

1. Bajar el reloj: el tiempo T se mide en ciclos, así que el resultado de la
   evaluación no cambia. Por ejemplo, un PLL a 40 MHz o un divisor a 25 MHz que
   alimente a todo el sistema (y los genéricos `LCD_T_*` acordes para la LCD).
2. Alternativa sin bajar el reloj: registrar la decisión de corte en E2. Cuesta una
   ranura de emisión más por cada corte (algunos por ciento más de ciclos).
