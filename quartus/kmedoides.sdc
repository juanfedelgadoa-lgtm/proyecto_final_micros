# =============================================================================
# kmedoides.sdc  -  restricciones de tiempo (reloj de 50 MHz de la DE2-115)
# =============================================================================
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty

# Entradas y salidas lentas: pulsadores, interruptores, LEDs, displays y LCD.
# Las entradas pasan por dos flip-flops de sincronización en top_de2_115.
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to   [get_ports {LEDG[*] LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*] HEX6[*] HEX7[*]}]
set_false_path -to   [get_ports {LCD_DATA[*] LCD_EN LCD_RS LCD_RW LCD_ON LCD_BLON}]
