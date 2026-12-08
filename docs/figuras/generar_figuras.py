"""Genera todas las figuras del informe como archivos de draw.io (.drawio).

  caja_negra_top.drawio        caja negra del circuito completo en la FPGA
  rom_formato.drawio           ejemplo de datos y organización de la ROM
  caja_negra.drawio            caja negra del procesador
  uc_cd.drawio                 caja gris: unidad de control y camino de datos
  uc_kmedoides.drawio          unidad de control estimada del procesador
  uc_visualizador.drawio       unidad de control estimada del visualizador
  sistema.drawio               diagrama de bloques del sistema en la tarjeta
  caja_gris.drawio             camino de datos y unidad de control del procesador
  pseudoalgoritmo.drawio       pseudoalgoritmo del procesador (formato Taller 6)
  asm_kmedoides.drawio         carta ASM del procesador (17 estados, S0 ... S16)
  pseudo_visualizador.drawio   pseudoalgoritmo del visualizador
  asm_visualizador.drawio      carta ASM del visualizador (4 estados, S0 ... S3)

Uso:  python3 docs/figuras/generar_figuras.py
Cada .drawio se abre en https://app.diagrams.net (Archivo > Abrir desde >
Dispositivo) y se exporta con Archivo > Exportar como > PNG. Los PNG de esta
carpeta salieron así, con la biblioteca de draw.io.
"""
import html
import os

import drawio
from drawio import (AMARILLO, AZUL, BLANCO, CAFE, GRIS, MORADO, NARANJA, ROJO, ROSA, VERDE,
                    ancho, caja_color, html_lineas)

AQUI = os.path.dirname(os.path.abspath(__file__))

# ----------------------------------------------------------------------------- pseudoalgoritmo
# Cada columna: (color, items); item = (sangría, texto) o ("sub", color, items).
# color = (relleno, borde), de la paleta de draw.io (drawio.py).

PSEUDO = [
    (ROSA, [
        (0, "FINAL = 0"),
        (0, "HAB = 0"),
        (0, "SI INICIO = 1"),
        (0, "[T = 0"),
        (0, "K = ROM[0](17:14)"),
        (0, "D = ROM[0](13:10)"),
        (0, "M = ROM[0](9:0)"),
        (0, "DIR = 1"),
        (0, "I = 0"),
        (0, "MIENTRAS I < M"),
        (1, "[R = 1"),
        (1, "MIENTRAS R <= D"),
        (2, "[X[I,R] = ROM[DIR]"),
        (2, "DIR = DIR + 1"),
        (2, "R = R + 1"),
        (2, "]"),
        (1, "SI I < K:"),
        (2, "[C[I] = I"),
        (2, "G[I] = I"),
        (2, "]"),
        (1, "I = I + 1"),
        (1, "]"),
        (0, "CAMBIO = 1"),
        (0, "I0 = K"),
    ]),
    (ROJO, [
        (0, "MIENTRAS 1"),
        (0, "[I = I0"),
        (0, "MIENTRAS I < M"),
        (1, "[MEJOR = MÁX"),
        (1, "H = 0"),
        (1, "MIENTRAS H < K"),
        ("sub", AZUL, [
            (2, "[ACC = 0"),
            (2, "R = 1"),
            (2, "MIENTRAS R <= D"),
            (3, "[ACC = ACC + |X[I,R] - X[C[H],R]|"),
            (3, "R = R + 1"),
            (3, "]"),
            (2, "SI ACC < MEJOR:"),
            (3, "[MEJOR = ACC"),
            (3, "GAN = H"),
            (3, "]"),
        ]),
        (2, "H = H + 1"),
        (2, "]"),
        (1, "SI G[I] ≠ GAN: CAMBIO = 1"),
        (1, "G[I] = GAN"),
        (1, "I = I + 1"),
        (1, "]"),
        (0, "SI CAMBIO = 0: SALIR"),
        (0, "CAMBIO = 0"),
    ]),
    (VERDE, [
        (0, "J = 0"),
        (0, "MIENTRAS J < K"),
        ("sub", AMARILLO, [
            (1, "[ULT = -1"),
            (1, "Q = 0"),
            (1, "MIENTRAS Q < M"),
            (2, "[SI G[Q] = J:"),
            (3, "[ULT = ULT + 1"),
            (3, "L[ULT] = Q"),
            (3, "]"),
            (2, "Q = Q + 1"),
            (2, "]"),
        ]),
        (1, "MEJOR = MÁX"),
        (1, "U = 0"),
        (1, "MIENTRAS U <= ULT"),
        ("sub", CAFE, [
            (2, "[ACC = 0"),
            (2, "P = 0"),
            (2, "MIENTRAS P <= ULT Y GANA"),
            (3, "[R = 1"),
            (3, "MIENTRAS R <= D Y GANA"),
            (4, "[ACC = ACC + |X[L[U],R] - X[L[P],R]|"),
            (4, "R = R + 1"),
            (4, "]"),
            (3, "P = P + 1"),
            (3, "]"),
            (2, "SI GANA:"),
            (3, "[MEJOR = ACC"),
            (3, "GAN = L[U]"),
            (3, "]"),
        ]),
        (2, "U = U + 1"),
        (2, "]"),
        (1, "SI ULT ≠ -1:"),
        (2, "[SI GAN ≠ C[J]: CAMBIO = 1"),
        (2, "C[J] = GAN"),
        (2, "]"),
        (1, "J = J + 1"),
        (1, "]"),
        (0, "SI CAMBIO = 0: SALIR"),
        (0, "CAMBIO = 0"),
        (0, "I0 = 0"),
        (0, "]"),
    ]),
    (MORADO, [
        (0, "SALIR:"),
        (0, "J = 0"),
        (0, "MIENTRAS J < K"),
        (1, "[R = 1"),
        (1, "MIENTRAS R <= D"),
        (2, "[RAM[J,R] = X[C[J],R]"),
        (2, "R = R + 1"),
        (2, "]"),
        (1, "J = J + 1"),
        (1, "]"),
        (0, "HAB = 0"),
        (0, "FINAL = 1"),
        (0, "]"),
        (0, ""),
        (0, "GANA: ACC < MEJOR, o"),
        (0, "ACC = MEJOR si L[U] = C[J]"),
    ]),
]

# ----------------------------------------------------------------------------- carta ASM
# Orden de la columna. "estado" = caja de estado (primera línea: nombre),
# "decision" = rombo, "cond" = caja de asignación condicional.
# El nombre de cada estado en vhdl/kmedoides.vhd está en VHDL.
E, D, C = "estado", "decision", "cond"
CARTA = [
    ("S0", E, ["S0", "FINAL = 0 ; HAB = 0"]),
    ("d0", D, ["INICIO"]),
    ("c0", C, ["T ← 0 ; DIR ← 0"]),
    ("S1", E, ["S1", "LEER_ROM = 1", "ESPERA ROM[0]"]),
    ("S2", E, ["S2", "K ← ROM[0](17:14) ; D ← ROM[0](13:10)", "M ← ROM[0](9:0)",
               "DIR ← 1 ; I ← 0 ; R ← 1"]),
    ("S3", E, ["S3", "LEER_ROM = 1", "ESPERA ROM[DIR]"]),
    ("d3", D, ["I = M"]),
    ("S4", E, ["S4", "LEER_ROM = 1", "X[I,R] ← ROM[DIR] ; DIR ← DIR + 1", "AVANZA (I, R)"]),
    ("d4", D, ["R = 1"]),
    ("c4", C, ["C[I] ← I ; G[I] ← I"]),
    ("c3", C, ["I ← K ; H ← 0 ; R ← 1", "MEJOR ← MÁX ; CAMBIO ← 1"]),
    ("S5", E, ["S5", "GRUPO MÁS CERCANO"]),
    ("d5a", D, ["DISTANCIA COMPLETA", "Y ACC < MEJOR"]),
    ("c5a", C, ["MEJOR ← ACC ; GAN ← H"]),
    ("d5b", D, ["I = M"]),
    ("d5e", D, ["H = K"]),
    ("c5e", C, ["ACC ← ACC + |X[I,R] − X[C[H],R]|", "(CON R = 1, ACC PARTE DE 0)", "AVANZA (H, R)"]),
    ("S6", E, ["S6", "G[I] ← GAN* ; MEJOR ← MÁX", "I ← I + 1 ; H ← 0 ; R ← 1"]),
    ("d6", D, ["GAN* ≠ G[I]"]),
    ("c6", C, ["CAMBIO ← 1"]),
    ("d5c", D, ["CAMBIO = 0"]),
    ("c5d", C, ["CAMBIO ← 0 ; J ← 0 ; Q ← 0"]),
    ("S7", E, ["S7", "ULT ← −1 ; MEJOR ← MÁX"]),
    ("S8", E, ["S8", "LEE G[Q]"]),
    ("d8a", D, ["Q = M"]),
    ("d8b", D, ["G[Q] = J"]),
    ("c8b", C, ["L[ULT + 1] ← Q ; ULT ← ULT + 1"]),
    ("c8c", C, ["Q ← Q + 1"]),
    ("c8a", C, ["U ← 0 ; P ← 0 ; R ← 1"]),
    ("S9", E, ["S9", "ACC ← 0"]),
    ("d9", D, ["ULT = −1"]),
    ("S10", E, ["S10", "ACC ← ACC + |X[L[U],R] − X[L[P],R]|", "PODA ← NO GANA"]),
    ("d10a", D, ["PODA"]),
    ("d10c", D, ["R = D Y P = ULT"]),
    ("c10c", C, ["AVANZA (P, R)"]),
    ("d10b", D, ["U = ULT"]),
    ("c10b", C, ["U ← U + 1 ; P ← 0 ; R ← 1"]),
    ("S11", E, ["S11", "ESPERA"]),
    ("S12", E, ["S12", "COSTO COMPLETO"]),
    ("d12a", D, ["GANA"]),
    ("c12a", C, ["MEJOR ← ACC ; GAN ← L[U]"]),
    ("d12b", D, ["U = ULT"]),
    ("c12b", C, ["U ← U + 1 ; P ← 0 ; R ← 1"]),
    ("S13", E, ["S13", "FIN DEL GRUPO J"]),
    ("d13a", D, ["ULT = −1"]),
    ("c13a", C, ["C[J] ← GAN"]),
    ("d13b", D, ["J + 1 = K"]),
    ("d13c", D, ["MOVIÓ"]),
    ("c13c", C, ["CAMBIO ← 1"]),
    ("c13d", C, ["J ← J + 1 ; Q ← 0"]),
    ("d13e", D, ["CAMBIO = 0", "Y MOVIÓ = 0"]),
    ("c13f", C, ["CAMBIO ← 0 ; MEJOR ← MÁX", "I ← 0 ; H ← 0 ; R ← 1"]),
    ("c13e", C, ["J ← 0 ; R ← 1"]),
    ("c5c", C, ["J ← 0 ; R ← 1"]),
    ("S14", E, ["S14", "ESPERA X[C[J],R]"]),
    ("S15", E, ["S15", "WE_RAM = 1", "RAM[J,R] ← X[C[J],R]"]),
    ("d15a", D, ["R = D"]),
    ("c15a", C, ["R ← R + 1"]),
    ("d15b", D, ["J + 1 = K"]),
    ("c15b", C, ["J ← J + 1 ; R ← 1"]),
    ("S16", E, ["S16", "FINAL = 1 ; HAB = 0"]),
    ("d16", D, ["INICIO"]),
    ("c16", C, ["T ← 0 ; DIR ← 0"]),
]

ARISTAS = [
    ("S0", "d0", ""), ("d0", "S0", "0"), ("d0", "c0", "1"), ("c0", "S1", ""),
    ("S1", "S2", ""), ("S2", "S3", ""),
    ("S3", "d3", ""), ("d3", "S4", "0"), ("d3", "c3", "1"),
    ("S4", "d4", ""), ("d4", "c4", "1"), ("d4", "S3", "0"), ("c4", "S3", ""),
    ("c3", "S5", ""),
    ("S5", "d5a", ""), ("d5a", "c5a", "1"), ("d5a", "d5b", "0"), ("c5a", "d5b", ""),
    ("d5b", "d5e", "0"), ("d5b", "d5c", "1"),
    ("d5e", "c5e", "0"), ("d5e", "S6", "1"), ("c5e", "S5", ""),
    ("S6", "d6", ""), ("d6", "c6", "1"), ("d6", "S5", "0"), ("c6", "S5", ""),
    ("d5c", "c5d", "0"), ("d5c", "c5c", "1"), ("c5d", "S7", ""),
    ("S7", "S8", ""), ("S8", "d8a", ""),
    ("d8a", "d8b", "0"), ("d8a", "c8a", "1"),
    ("d8b", "c8b", "1"), ("d8b", "c8c", "0"), ("c8b", "c8c", ""), ("c8c", "S8", ""),
    ("c8a", "S9", ""),
    ("S9", "d9", ""), ("d9", "S10", "0"), ("d9", "S13", "1"),
    ("S10", "d10a", ""), ("d10a", "d10c", "0"), ("d10a", "d10b", "1"),
    ("d10c", "c10c", "0"), ("d10c", "S11", "1"), ("c10c", "S10", ""),
    ("d10b", "c10b", "0"), ("d10b", "S13", "1"), ("c10b", "S9", ""),
    ("S11", "S12", ""), ("S12", "d12a", ""),
    ("d12a", "c12a", "1"), ("d12a", "d12b", "0"), ("c12a", "d12b", ""),
    ("d12b", "c12b", "0"), ("d12b", "S13", "1"), ("c12b", "S9", ""),
    ("S13", "d13a", ""), ("d13a", "c13a", "0"), ("d13a", "d13b", "1"), ("c13a", "d13b", ""),
    ("d13b", "d13c", "0"), ("d13b", "d13e", "1"),
    ("d13c", "c13c", "1"), ("d13c", "c13d", "0"), ("c13c", "c13d", ""), ("c13d", "S7", ""),
    ("d13e", "c13f", "0"), ("d13e", "c13e", "1"), ("c13f", "S5", ""), ("c13e", "S14", ""),
    ("c5c", "S14", ""),
    ("S14", "S15", ""), ("S15", "d15a", ""),
    ("d15a", "c15a", "0"), ("d15a", "d15b", "1"), ("c15a", "S14", ""),
    ("d15b", "c15b", "0"), ("d15b", "S16", "1"), ("c15b", "S14", ""),
    ("S16", "d16", ""), ("d16", "c16", "1"), ("d16", "S16", "0"), ("c16", "S1", ""),
]

# ----------------------------------------------------------------------------- visualizador
PSEUDO_LCD = [
    (ROSA, [
        (0, "E = 0"),
        (0, "CONT = 0"),
        (0, "MIENTRAS CONT < 2^20"),
        (1, "[CONT = CONT + 1"),
        (1, "]"),
        (0, "N = 0"),
        (0, "MIENTRAS N <= 6"),
        (1, "[ESCRIBIR(ORDEN[N], RS = 0)"),
        (1, "N = N + 1"),
        (1, "]"),
        (0, ""),
        (0, "ORDEN[0..6] = 38 38 38 38 06 0C 01"),
    ]),
    (ROJO, [
        (0, "MIENTRAS 1"),
        (0, "[LINEA = 0"),
        (0, "MIENTRAS LINEA <= 1"),
        (1, "[SI LINEA = 0:"),
        (2, "[BIN = |RAM[J,R]|"),
        (2, "NEG = SIGNO DE RAM[J,R]"),
        (2, "]"),
        (1, "SI NO: BIN = T"),
        ("sub", VERDE, [
            (1, "[BCD = 0"),
            (1, "CICLO 32 VECES"),
            (2, "[CADA DIGITO DE BCD:"),
            (3, "SI DIGITO >= 5: DIGITO = DIGITO + 3"),
            (2, "BCD = BCD << 1 ; BCD(0) = BIN(31)"),
            (2, "BIN = BIN << 1"),
            (2, "]"),
            (1, "]"),
        ]),
        (1, "ESCRIBIR(80h + 40h * LINEA, RS = 0)"),
        (1, "COL = 0"),
        (1, "MIENTRAS COL < 16"),
        (2, "[ESCRIBIR(CARACTER(LINEA, COL), RS = 1)"),
        (2, "COL = COL + 1"),
        (2, "]"),
        (1, "LINEA = LINEA + 1"),
        (1, "]"),
        (0, "]"),
    ]),
    (AZUL, [
        (0, "ESCRIBIR(DATO, RS):"),
        (0, "[LCD_DB = DATO ; LCD_RS = RS"),
        (0, "CONT = 0"),
        (0, "MIENTRAS CONT < FIN"),
        (1, "[SI 16 <= CONT < 32: E = 1"),
        (1, "SI NO: E = 0"),
        (1, "CONT = CONT + 1"),
        (1, "]"),
        (0, "]"),
        (0, ""),
        (0, "FIN = 2^20 EN EL ARRANQUE (21 ms)"),
        (0, "FIN = 2^11 EN EL REFRESCO (41 us)"),
    ]),
    (MORADO, [
        (0, "EN TODO MOMENTO:"),
        (0, "J = SW"),
        (0, "SI SIGUIENTE = 1:"),
        (1, "[SI R >= D: R = 1"),
        (1, "SI NO: R = R + 1"),
        (1, "]"),
        (0, ""),
        (0, "CARACTER(0, COL): C J x R = SIGNO BCD"),
        (0, "CARACTER(1, COL): T = BCD"),
    ]),
]

CARTA_LCD = [
    ("S0", E, ["S0", "E = 0", "CONT ← CONT + 1"]),
    ("d0", D, ["CONT = 2^20"]),
    ("c0", C, ["CONT ← 0 ; N ← 0"]),
    ("S1", E, ["S1", "LCD_DB = ORDEN[N] ; LCD_RS = 0", "E = 1 SI 16 ≤ CONT < 32", "CONT ← CONT + 1"]),
    ("d1", D, ["CONT = 2^20"]),
    ("d1b", D, ["N = 6"]),
    ("c1a", C, ["CONT ← 0 ; N ← N + 1"]),
    ("c1b", C, ["CONT ← 0 ; N ← 0 ; BCD ← 0", "BIN ← |RAM[J,R]| ; NEG ← SIGNO"]),
    ("S2", E, ["S2", "LCD_DB = 80h + 40h·LÍNEA ; LCD_RS = 0", "E = 1 SI 16 ≤ CONT < 32", "CONT ← CONT + 1"]),
    ("d2a", D, ["CONT < 32"]),
    ("c2a", C, ["BCD ← AJUSTE(BCD) & BIN(31)", "BIN ← BIN << 1"]),
    ("d2b", D, ["CONT = 2^11"]),
    ("c2b", C, ["CONT ← 0"]),
    ("S3", E, ["S3", "LCD_DB = CARÁCTER(LÍNEA, COL) ; LCD_RS = 1", "E = 1 SI 16 ≤ CONT < 32",
               "CONT ← CONT + 1"]),
    ("d3a", D, ["CONT = 2^11"]),
    ("c3a", C, ["CONT ← 0 ; N ← N + 1"]),
    ("d3b", D, ["COL = 15"]),
    ("d3c", D, ["LÍNEA = 1"]),
    ("c3c", C, ["BCD ← 0 ; BIN ← T"]),
    ("c3d", C, ["BCD ← 0", "BIN ← |RAM[J,R]| ; NEG ← SIGNO"]),
]

ARISTAS_LCD = [
    ("S0", "d0", ""), ("d0", "S0", "0"), ("d0", "c0", "1"), ("c0", "S1", ""),
    ("S1", "d1", ""), ("d1", "S1", "0"), ("d1", "d1b", "1"),
    ("d1b", "c1a", "0"), ("d1b", "c1b", "1"), ("c1a", "S1", ""), ("c1b", "S2", ""),
    ("S2", "d2a", ""), ("d2a", "c2a", "1"), ("d2a", "d2b", "0"), ("c2a", "d2b", ""),
    ("d2b", "S2", "0"), ("d2b", "c2b", "1"), ("c2b", "S3", ""),
    ("S3", "d3a", ""), ("d3a", "S3", "0"), ("d3a", "c3a", "1"), ("c3a", "d3b", ""),
    ("d3b", "S3", "0"), ("d3b", "d3c", "1"),
    ("d3c", "c3c", "0"), ("d3c", "c3d", "1"), ("c3c", "S2", ""), ("c3d", "S2", ""),
]

# estado de la carta -> nombre en vhdl/kmedoides.vhd
VHDL = {"S0": "s0", "S1": "s_cab1", "S2": "s_cab2", "S3": "s_lee1", "S4": "s_lee2",
        "S5": "s_cer", "S6": "s_cerf", "S7": "s_lis", "S8": "s_scan", "S9": "s_mc0",
        "S10": "s_med", "S11": "s_md1", "S12": "s_md2", "S13": "s_gf", "S14": "s_sal1",
        "S15": "s_sal2", "S16": "s_fin"}


# ----------------------------------------------------------------------------- diagramas de bloques
GRIS_TEXTO = "#4d4d4d"


def bloque(f, x, y, w, h, titulo, color, sub=(), tam=12, **kw):
    lineas = [(titulo, True)] + [(s, False) for s in sub]
    return f.caja(x, y, w, h, html_lineas(lineas), caja_color(color, tam, borde=1.5, **kw))


def puerto(f, caja, lado, c, nombre, tam=10):
    """Nombre de un puerto dentro de una caja; c = y (lados izq./der.) o x (arriba/abajo)."""
    x, y, w, h = f.geo[caja]
    if lado == "i":
        f.texto(x + 4, c - 8, nombre, tam, 16, caja)
    elif lado == "d":
        f.texto(x + w - 4, c - 8, nombre, tam, 16, caja, alinear="right")
    elif lado == "a":
        f.texto(c, y + 2, nombre, tam, 16, caja, alinear="center")
    else:
        f.texto(c, y + h - 18, nombre, tam, 16, caja, alinear="center")


def fig_caja_negra():
    f = drawio.Figura("caja_negra")
    bx, by, bw, bh = 150, 20, 320, 440
    b = f.caja(bx, by, bw, bh, html_lineas([("kmedoides", True), "procesador K-medoides (carta ASM)"]),
               caja_color(AZUL, 13, borde=2, verticalAlign="top", spacingTop=8))
    # (nombre, y, bus, descripción, tipo) ; tipo: entrada, salida o ambos
    izq = [("clk", 80, False, "reloj de 50 MHz"),
           ("rst", 112, False, "reinicio asíncrono"),
           ("inicio", 144, False, "pulso de inicio"),
           ("y(17:0)", 208, True, "palabra de la ROM")]
    der = [("x(13:0)", 80, True, "dirección de la ROM", "s"),
           ("leer_rom", 112, False, "lectura de la ROM", "s"),
           ("dir_ram(7:0)", 176, True, "dirección {j, r} de la RAM", "s"),
           ("hab_ram", 208, False, "habilitador general", "s"),
           ("we_ram", 240, False, "escritura de la RAM", "s"),
           ("datos_ram(9:0)", 272, True, "bus de datos (E/S)", "a"),
           ("final", 336, False, "fin del proceso", "s"),
           ("t_ciclos(26:0)", 368, True, "ciclos contados (T)", "s"),
           ("num_k(3:0)", 400, True, "k leído de la ROM", "s"),
           ("num_d(3:0)", 432, True, "D leído de la ROM", "s")]
    largo = 125
    for nombre, y, bus, desc in izq:
        f.flecha([(bx - largo, y), (bx, y)], destino=b, grueso=2 if bus else 1)
        f.texto(bx - largo / 2, y - 21, nombre, 12, 18, alinear="center")
        f.texto(bx + 8, y - 9, desc, 11, 18, b, color=GRIS_TEXTO)
    for nombre, y, bus, desc, tipo in der:
        f.flecha([(bx + bw, y), (bx + bw + largo, y)], origen=b, grueso=2 if bus else 1, doble=(tipo == "a"))
        f.texto(bx + bw + largo / 2, y - 21, nombre, 12, 18, alinear="center")
        f.texto(bx + bw - 8, y - 9, desc, 11, 18, b, alinear="right", color=GRIS_TEXTO)
    return f


def fig_sistema():
    f = drawio.Figura("sistema")
    fpga = f.caja(100, 90, 680, 440, html_lineas([("FPGA XC3S700AN: top_kmedoides", True)]),
                  caja_color(("#fafafa", "#666666"), 12, borde=1.5, dashed=1, align="left",
                             verticalAlign="top", spacingLeft=8, spacingTop=4))
    rom = bloque(f, 290, 120, 200, 50, "rom_datos", NARANJA, ["ROM de datos"])
    anti = bloque(f, 120, 225, 110, 70, "antirrebote", MORADO, ["BTN_NORTH", "BTN_EAST"], tam=11)
    km = bloque(f, 290, 220, 200, 170, "kmedoides", AZUL, ["procesador"], tam=13)
    mux = bloque(f, 530, 228, 60, 44, "MUX", GRIS, [], tam=11)
    ram = bloque(f, 630, 220, 130, 150, "ram_salida", NARANJA, ["256 × 10"], tam=12)
    vis = bloque(f, 520, 405, 240, 105, "visualizador_lcd", VERDE, [], tam=12)
    leds = f.caja(600, 10, 180, 62, html_lineas([("LED", True), "LED0 final · LED1 hab_ram",
                                                  "LED2 leer_rom · LED7…4 k"]),
                  caja_color(GRIS, 11, borde=1.5))
    lcd = f.caja(560, 562, 200, 50, html_lineas([("LCD 16 × 2", True), "C00 x01 = -399 / T=000013473"]),
                 caja_color(GRIS, 11, borde=1.5))
    # puertos del procesador
    for xp, n in ((330, "x"), (390, "leer_rom"), (450, "y")):
        puerto(f, km, "a", xp, n)
    puerto(f, km, "i", 245, "inicio")
    for yp, n in ((250, "dir_ram"), (290, "hab_ram"), (320, "we_ram"), (350, "datos_ram")):
        puerto(f, km, "d", yp, n)
    puerto(f, km, "b", 340, "t_ciclos")
    puerto(f, km, "b", 430, "num_d")
    for yp, n in ((250, "dir"), (290, "hab"), (320, "we"), (350, "datos")):
        puerto(f, ram, "i", yp, n)
    for yp, n in ((425, "t_ciclos"), (448, "num_d"), (471, "siguiente"), (494, "grupo")):
        puerto(f, vis, "i", yp, n)
    puerto(f, vis, "a", 560, "dir")
    puerto(f, vis, "a", 720, "dato")
    # ROM <-> procesador
    f.flecha([(330, 220), (330, 170)], km, rom, grueso=2)
    f.flecha([(390, 220), (390, 170)], km, rom)
    f.flecha([(450, 170), (450, 220)], rom, km, grueso=2)
    # botones
    for yb, n in ((245, "BTN_NORTH"), (275, "BTN_EAST")):
        f.flecha([(10, yb), (120, yb)], destino=anti)
        f.texto(12, yb - 19, n, 11, 18)
    for yb, n, s in ((345, "CLK_50MHZ", "clk"), (380, "BTN_SOUTH", "rst")):
        f.flecha([(10, yb), (116, yb)])
        f.texto(12, yb - 19, n, 11, 18)
        f.texto(120, yb - 9, s + " (a todos los bloques)", 10, 18, color=GRIS_TEXTO)
    f.flecha([(10, 494), (520, 494)], destino=vis, grueso=2)
    f.texto(12, 494 - 19, "SW(3:0)", 11, 18)
    f.flecha([(230, 245), (290, 245)], anti, km)
    f.flecha([(230, 275), (270, 275), (270, 471), (520, 471)], anti, vis)
    # procesador -> RAM y visualizador
    f.flecha([(490, 250), (530, 250)], km, mux, grueso=2)
    f.flecha([(590, 250), (630, 250)], mux, ram, grueso=2)
    f.flecha([(490, 290), (630, 290)], km, ram)
    f.flecha([(490, 320), (630, 320)], km, ram)
    f.flecha([(490, 350), (630, 350)], km, ram, grueso=2, doble=True)
    f.flecha([(340, 390), (340, 425), (520, 425)], km, vis, grueso=2)
    f.flecha([(430, 390), (430, 448), (520, 448)], km, vis, grueso=2)
    f.flecha([(720, 370), (720, 405)], ram, vis, grueso=2)
    f.flecha([(560, 405), (560, 272)], vis, mux, grueso=2, saltos=True)
    f.flecha([(490, 230), (510, 230), (510, 41), (600, 41)], km, leds, "final, hab_ram, leer_rom, num_k",
             (506 - ancho("final, hab_ram, leer_rom, num_k", 10) / 2, 56), tam=10)
    f.flecha([(640, 510), (640, 562)], vis, lcd, "E, RS, RW, DB(7:0)", (645 + ancho("E, RS, RW, DB(7:0)", 10) / 2 + 2, 536))
    return f


def fig_caja_gris():
    f = drawio.Figura("caja_gris")
    c1, c2, c3, w = 150, 380, 610, 180
    ctrl = bloque(f, 135, 20, 685, 50, "Unidad de control", ROJO, ["carta ASM de 17 estados (S0 … S16)"])
    dp = f.caja(135, 120, 685, 690, html_lineas([("Camino de datos", True)]),
                caja_color(("#fafafa", "#666666"), 12, borde=1.5, dashed=1, align="left",
                           verticalAlign="top", spacingLeft=8, spacingTop=4))
    f.flecha([(230, 70), (230, 120)], ctrl, dp, grueso=3)
    f.texto(240, 86, "control: escrituras, máscara, selección", 11, 18, color=GRIS_TEXTO)
    f.flecha([(560, 120), (560, 70)], dp, ctrl, grueso=3)
    f.texto(570, 86, "banderas: fin de lazo, menor, poda", 11, 18, color=GRIS_TEXTO)
    rom = f.caja(10, 150, 100, 60, html_lineas([("ROM", True), "(externa)"]),
                 caja_color(GRIS, 12, borde=1.5, dashed=1))
    sal = f.caja(10, 500, 100, 80, html_lineas([("RAM de", True), ("salida", True), "(externa)"]),
                 caja_color(GRIS, 12, borde=1.5, dashed=1))
    u2 = bloque(f, c1, 150, w, 60, "U2: op2 + 1", AMARILLO, ["x, último + 1, j + 1"])
    u3 = bloque(f, c2, 150, w, 60, "U3: (cnt or masc) + 1", AMARILLO, ["cnt = {a, b, c}"])
    u1 = bloque(f, c3, 150, w, 60, "U1: t + 1", AMARILLO, ["t_ciclos (T)"])
    ramg = bloque(f, c1, 260, w, 60, "RAM G (1024 × 4)", NARANJA, ["grupo de cada punto"])
    raml = bloque(f, c2, 260, w, 60, "RAM L (1024 × 10)", NARANJA, ["miembros del grupo j"])
    banc = bloque(f, c3, 260, w, 60, "Banco C (16 × 10)", NARANJA, ["medoides, lectura asíncrona"])
    kdm = bloque(f, c1, 370, w, 70, "k, D, m", AZUL, ["cabecera de la ROM"])
    mux = bloque(f, c2, 370, w, 70, "MUX de direcciones", GRIS, ["A: {i | L[u] | C[j], r}", "B: {C[h] | L[t], r}"])
    ramx = bloque(f, c2, 490, w, 70, "RAM X (16384 × 10)", NARANJA, ["bipuerto, puertos A y B"])
    u4 = bloque(f, c2, 610, w, 60, "U4: qa − qb", AMARILLO, ["diferencia (11 bits)"])
    u5 = bloque(f, c3, 610, w, 60, "U5: acc + |dif|", AMARILLO, ["|dif| = (dif xor s) + s"])
    best = bloque(f, c1, 720, w, 60, "best, win", AZUL, ["mejor costo y ganador"])
    comp = bloque(f, c2, 720, w, 60, "acc < best", MORADO, ["comparador → menor"])
    acc = bloque(f, c3, 720, w, 60, "acc (24 bits)", AZUL, ["acumulador"])

    f.flecha([(c1, 180), (110, 180)], u2, rom, grueso=2, tam=11)
    f.flecha([(80, 210), (80, 405), (c1, 405)], rom, kdm, "y(17:0)", (108, 395), grueso=2, tam=11)
    f.flecha([(30, 210), (30, 470), (350, 470), (350, 505), (c2, 505)], rom, ramx, "y(9:0)", (190, 460), grueso=2, tam=11)
    f.flecha([(c2, 180), (355, 180), (355, 405), (c2, 405)], u3, mux, grueso=2, tam=11)
    f.flecha([(c2, 180), (355, 180), (355, 290), (c1 + w, 290)], u3, ramg, grueso=2, tam=11)
    f.flecha([(465, 210), (465, 260)], u3, raml, "u, t", (482, 235), grueso=2, tam=11)
    f.flecha([(465, 320), (465, 370)], raml, mux, "L[u], L[t]", (502, 345), grueso=2, tam=11)
    f.flecha([(700, 320), (700, 405), (c2 + w, 405)], banc, mux, "C[h], C[j]", (650, 395), grueso=2, tam=11)
    f.flecha([(470, 440), (470, 490)], mux, ramx, "A, B", (490, 465), grueso=2, tam=11)
    f.flecha([(435, 560), (435, 610)], ramx, u4, "qa", (448, 585), grueso=2, tam=11)
    f.flecha([(505, 560), (505, 610)], ramx, u4, "qb", (518, 585), grueso=2, tam=11)
    f.flecha([(c2 + w, 640), (c3, 640)], u4, u5, "dif", (585, 630), grueso=2, tam=11)
    f.flecha([(700, 670), (700, 720)], u5, acc, grueso=2, tam=11)
    f.flecha([(c3 + w, 750), (805, 750), (805, 640), (c3 + w, 640)], acc, u5, grueso=2, tam=11)
    f.flecha([(c3, 750), (c2 + w, 750)], acc, comp, grueso=2, tam=11)
    f.flecha([(c1 + w, 750), (c2, 750)], best, comp, grueso=2, tam=11)
    f.flecha([(c2, 540), (110, 540)], ramx, sal, "datos_ram = X[C[j], r]", (245, 530), grueso=2, tam=11)
    return f


def fig_caja_negra_top():
    """Caja negra del circuito completo en la FPGA, con los elementos de la tarjeta."""
    f = drawio.Figura("caja_negra_top")
    bx, by, bw, bh = 300, 20, 300, 340
    b = f.caja(bx, by, bw, bh, html_lineas([("top_kmedoides", True), "", "antirrebote", "kmedoides (procesador)",
                                             "rom_datos y ram_salida", "visualizador_lcd", "",
                                             "FPGA XC3S700AN-FGG484", "Spartan-3A/3AN Starter Kit"]),
               caja_color(AZUL, 13, borde=2))
    entradas = [("CLK_50MHZ", "reloj de 50 MHz", 60, "1"),
                ("BTN_SOUTH", "reinicio (rst)", 125, "1"),
                ("BTN_NORTH", "inicio", 190, "1"),
                ("BTN_EAST", "coordenada siguiente", 255, "1"),
                ("SW(3:0)", "centro que se muestra", 320, "4")]
    salidas = [("LED(7:0)", ["LED0 final · LED1 hab_ram", "LED2 leer_rom · LED7…4 k"], 60, "8"),
               ("LCD_E", ["pulso de habilitación"], 135, "1"),
               ("LCD_RS", ["orden (0) o carácter (1)"], 195, "1"),
               ("LCD_RW", ["escritura (siempre 0)"], 255, "1"),
               ("LCD_DB(7:0)", ["bus de datos de la LCD"], 320, "8")]
    for nombre, desc, y, bits in entradas:
        e = f.caja(20, y - 24, 190, 48, html_lineas([(nombre, True), desc]), caja_color(GRIS, 12, borde=1.5))
        f.flecha([(210, y), (bx, y)], e, b, grueso=2 if bits != "1" else 1)
        f.texto(255, y - 22, "/" + bits, 11, 18, alinear="center")
    for nombre, desc, y, bits in salidas:
        alto = 24 + 16 * len(desc)
        s = f.caja(690, y - alto / 2, 210, alto, html_lineas([(nombre, True)] + desc), caja_color(GRIS, 12, borde=1.5))
        f.flecha([(bx + bw, y), (690, y)], b, s, grueso=2 if bits != "1" else 1)
        f.texto(645, y - 22, "/" + bits, 11, 18, alinear="center")
    return f


def fig_rom_formato():
    """a) juego de datos de ejemplo y b) cómo queda guardado en la ROM."""
    f = drawio.Figura("rom_formato")
    f.caja(20, 110, 270, 110, html_lineas([("X = { (0, 0), (2, 0), (4, 0), (5, 0), (6, 0) }", False), "",
                                            "m = 5 datos,  D = 2,  k = 2"]),
           caja_color(AZUL, 13, borde=1.5))
    f.texto(155, 240, "a)", 13, 20, alinear="center", negrita=True)
    x0, w1, w2, w3, fila = 420, 70, 70, 120, 26
    wt = w1 + w2 + w3
    y0 = 40
    for xc, wc, t in ((x0, w1, "17 : 14"), (x0 + w1, w2, "13 : 10"), (x0 + w1 + w2, w3, "9 : 0")):
        f.texto(xc + wc / 2, y0 - 22, t, 10, 18, alinear="center", color=GRIS_TEXTO)
    for xc, wc, t in ((x0, w1, "k = 2"), (x0 + w1, w2, "D = 2"), (x0 + w1 + w2, w3, "m = 5")):
        f.caja(xc, y0, wc, fila, html.escape(t), caja_color(NARANJA, 12, borde=1.5))
    f.texto(x0 - 10, y0 + 4, "0h", 12, 18, alinear="right")
    datos = [(0, 0), (2, 0), (4, 0), (5, 0), (6, 0)]
    n = 0
    for i, punto in enumerate(datos, start=1):
        for r, v in enumerate(punto, start=1):
            n += 1
            y = y0 + n * fila
            f.caja(x0, y, wt, fila, html.escape("x(%d,%d) = %d" % (i, r, v)),
                   caja_color(("#ffffff" if i % 2 else "#f5f5f5", "#000000"), 12, borde=1))
            f.texto(x0 - 10, y + 4, "%Xh" % n, 12, 18, alinear="right")
    f.texto(x0 + wt + 14, y0 + 4, "cabecera", 11, 18, color=GRIS_TEXTO)
    f.texto(x0 + wt + 14, y0 + fila + 4, "coordenadas, dato a dato", 11, 18, color=GRIS_TEXTO)
    f.texto(x0 + wt + 14, y0 + 2 * fila + 4, "(complemento a 2, bits 9 : 0)", 11, 18, color=GRIS_TEXTO)
    f.texto(x0 + wt / 2, y0 + (n + 1) * fila + 14, "b)", 13, 20, alinear="center", negrita=True)
    return f


def fig_uc_cd():
    """Caja gris del procesador: unidad de control y camino de datos."""
    f = drawio.Figura("uc_cd")
    uc = bloque(f, 200, 120, 210, 200, "UNIDAD DE CONTROL", ROJO, ["", "17 estados (S0 … S16)", "tipo Mealy"], tam=13)
    cd = bloque(f, 620, 120, 230, 200, "CAMINO DE DATOS", AZUL,
                ["", "memorias X, G, L y C", "U1 … U5", "registros y comparadores"], tam=13)
    ini = f.caja(255, 20, 100, 40, html_lineas([("inicio", True)]), caja_color(GRIS, 12, borde=1.5))
    f.flecha([(305, 60), (305, 120)], ini, uc)
    f.texto(318, 78, "/1", 11, 18)
    for y, n in ((175, "clk"), (265, "rst")):
        e = f.caja(40, y - 20, 90, 40, html_lineas([(n, True)]), caja_color(GRIS, 12, borde=1.5))
        f.flecha([(130, y), (200, y)], e, uc)
    sal = f.caja(195, 390, 220, 56, html_lineas([("hab_ram, leer_rom,", True), ("we_ram, final", True)]),
                 caja_color(GRIS, 12, borde=1.5))
    f.flecha([(305, 320), (305, 390)], uc, sal)
    f.texto(318, 345, "/4", 11, 18)
    f.flecha([(410, 185), (620, 185)], uc, cd, grueso=3)
    f.texto(515, 160, "palabra de control (XX bits)", 11, 18, alinear="center")
    f.flecha([(620, 260), (410, 260)], cd, uc, grueso=3)
    f.texto(515, 266, "señales de estado (15 bits)", 11, 18, alinear="center")
    ent = f.caja(630, 20, 100, 40, html_lineas([("y(17:0)", True)]), caja_color(GRIS, 12, borde=1.5))
    f.flecha([(680, 60), (680, 120)], ent, cd, grueso=2)
    f.texto(693, 78, "/18", 11, 18)
    rel = f.caja(750, 20, 100, 40, html_lineas([("clk, rst", True)]), caja_color(GRIS, 12, borde=1.5))
    f.flecha([(800, 60), (800, 120)], rel, cd)
    for k, (n, bits) in enumerate((("x(13:0)", "14"), ("dir_ram(7:0)", "8"), ("datos_ram(9:0)", "10"),
                                   ("t_ciclos(26:0)", "27"), ("num_k(3:0)", "4"), ("num_d(3:0)", "4"))):
        y = 140 + 32 * k
        s = f.caja(940, y - 14, 140, 28, html_lineas([(n, True)]), caja_color(GRIS, 11, borde=1.5))
        f.flecha([(850, y), (940, y)], cd, s, grueso=2, doble=(n.startswith("datos")))
        f.texto(895, y - 19, "/" + bits, 10, 16, alinear="center")
    return f


def fig_uc(nombre, cond_e, n_e, rom_e, n_estado, rom_s, cond_s, n_s, salidas):
    """Unidad de control estimada: ROM de entrada, registro de estado y ROM de salida."""
    f = drawio.Figura(nombre)
    ce = bloque(f, 30, 20, 260, 86, "CONDICIONES", AMARILLO, cond_e, tam=12)
    re_ = bloque(f, 30, 170, 260, 80, "ROM DE ENTRADA", NARANJA, rom_e + ["D = estado siguiente"], tam=12)
    reg = bloque(f, 390, 170, 180, 80, "REGISTRO DE ESTADO", AZUL, ["%d flip-flops D" % n_estado, "clk / rst"], tam=12)
    rs = bloque(f, 670, 170, 270, 80, "ROM DE SALIDA", NARANJA, rom_s, tam=12)
    cs = bloque(f, 670, 20, 270, 86, "CONDICIONES (Mealy)", AMARILLO, cond_s, tam=12)
    sal = bloque(f, 700, 310, 210, 22 + 17 * len(salidas), "SALIDAS", GRIS, salidas, tam=12)
    f.flecha([(160, 106), (160, 170)], ce, re_, grueso=2)
    f.texto(172, 128, "/%d bits" % n_e, 11, 18)
    f.flecha([(805, 106), (805, 170)], cs, rs, grueso=2)
    f.texto(817, 128, "/%d bits" % n_s, 11, 18)
    q = "(%d:0)" % (n_estado - 1)
    f.flecha([(290, 210), (390, 210)], re_, reg, grueso=2)
    f.texto(340, 186, "D" + q, 11, 18, alinear="center")
    f.flecha([(570, 210), (670, 210)], reg, rs, grueso=2)
    f.texto(620, 186, "Q" + q, 11, 18, alinear="center")
    f.flecha([(480, 250), (480, 300), (160, 300), (160, 250)], reg, re_, grueso=2)
    f.texto(320, 304, "Q (realimentación)", 11, 18, alinear="center")
    f.flecha([(805, 250), (805, 310)], rs, sal, grueso=2)
    return f


def fig_uc_kmedoides():
    return fig_uc("uc_kmedoides",
                  ["inicio, a_es_m, b_es_k, cambio,", "vacio, poda, c_es_d, b_es_n,", "a_es_n, jmas_es_k, movio"], 11,
                  ["2¹⁶ × 5 = 65 536 × 5"], 5,
                  ["2²¹ × (XX + 4)", "= 2 097 152 × (XX + 4)"],
                  ["inicio y las 15 señales de estado", "(las 11 de la izquierda y c_es_1,", "l2, menor, g_es_j, g_q ≠ win_now)"],
                  16, ["PC (XX bits)", "hab_ram, leer_rom,", "we_ram, final (4 bits)"])


def fig_uc_visualizador():
    return fig_uc("uc_visualizador",
                  ["fin, N = 6, COL = 15"], 3,
                  ["2⁵ × 2 = 32 × 2"], 2,
                  ["2⁷ × XX = 128 × XX"],
                  ["fin, N = 6, COL = 15,", "CONT < 32, LÍNEA"],
                  5, ["PC (XX bits)", "LCD_DB, LCD_RS, E"])


SALIDAS = [
    ("caja_negra_top", fig_caja_negra_top),
    ("rom_formato", fig_rom_formato),
    ("caja_negra", fig_caja_negra),
    ("uc_cd", fig_uc_cd),
    ("uc_kmedoides", fig_uc_kmedoides),
    ("uc_visualizador", fig_uc_visualizador),
    ("sistema", fig_sistema),
    ("caja_gris", fig_caja_gris),
    ("pseudoalgoritmo", lambda: drawio.pseudoalgoritmo("pseudoalgoritmo", PSEUDO)),
    ("asm_kmedoides", lambda: drawio.carta_asm("asm_kmedoides", CARTA, ARISTAS)),
    ("pseudo_visualizador", lambda: drawio.pseudoalgoritmo("pseudo_visualizador", PSEUDO_LCD)),
    ("asm_visualizador", lambda: drawio.carta_asm("asm_visualizador", CARTA_LCD, ARISTAS_LCD)),
]


if __name__ == "__main__":
    for nombre, hacer in SALIDAS:
        hacer().guardar(os.path.join(AQUI, nombre + ".drawio"))
    print("escritos:", ", ".join(n + ".drawio" for n, _ in SALIDAS))
