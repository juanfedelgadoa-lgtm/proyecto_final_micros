# Variante: lectura de la ROM en 1 ciclo

`kmedoides_rom_1ciclo.vhd` reemplaza a `vhdl/kmedoides.vhd` (misma entidad y
mismos puertos) **solo si la ROM del profesor es síncrona**, es decir, si entrega
`y` un ciclo después de recibir `x`, como `vhdl/rom_datos.vhd`. Con una ROM
combinacional da resultados equivocados.

## Qué cambia

Hoy cada palabra de la ROM tarda 2 ciclos (S3 pide, S4 guarda), así el diseño
sirve con ROM síncrona o combinacional. En la variante la dirección va un paso
adelante y cada ciclo se pide una palabra y se guarda la anterior:

| Ciclo | Diseño actual (2 ciclos por palabra) | Variante (1 ciclo por palabra) |
|---|---|---|
| 1 | S1: pide ROM[0] | S1: pide ROM[0] |
| 2 | S2: lee la cabecera | S2: lee la cabecera y pide ROM[1] |
| 3 | S3: pide ROM[1] | S3: guarda ROM[1], pide ROM[2] |
| 4 | S4: guarda ROM[1] | S3: guarda ROM[2], pide ROM[3] |
| 5 | S3: pide ROM[2] | … |

S3 y S4 se juntan en un estado (`s_lee`) y la carta queda con 16 estados.

## Resultados

| | Actual | Variante |
|---|---|---|
| Estados | 17 | 16 |
| Ciclos de la carga | 2·m·D + 1 | m·D + 1 |
| tablero | 224 | 214 (−4,5 %) |
| separados (ROM de la tarjeta) | 13 473 | 12 961 (−3,8 %) |
| grande_aleatorio (1024 × 10, k = 15) | 1 929 818 | 1 919 578 (−0,5 %) |
| LUT (estimación Yosys, procesador) | 510 | 513 |
| Pruebas | 53 casos, ROM síncrona y combinacional, 300 de estrés, LCD | 53 casos y 300 de estrés con ROM síncrona, LCD |

Para usarla en ISE: quitar `kmedoides.vhd` del proyecto y agregar
`kmedoides_rom_1ciclo.vhd`. Para simularla con el banco de pruebas, usar
`ROM_SINC = '1'` (el valor por omisión).
