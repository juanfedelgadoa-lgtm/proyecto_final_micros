"""Genera las figuras del pseudoalgoritmo y de la carta ASM con el formato del
Taller 6 (recuadros de color para el pseudoalgoritmo; carta en una columna con
cajas de estado, decisión y asignación condicional).

  pseudoalgoritmo.svg   pseudoalgoritmo
  asm_kmedoides.svg     carta ASM (17 estados, S0 ... S16)

Uso:  python3 docs/figuras/generar_figuras.py
Los PNG se obtienen abriendo el SVG en el navegador o con cualquier conversor
(Inkscape, rsvg-convert, ...).
"""
import os

import svg_taller

AQUI = os.path.dirname(os.path.abspath(__file__))

# ----------------------------------------------------------------------------- pseudoalgoritmo
# Cada columna: (color, items); item = (sangría, texto) o ("sub", color, items).
ROSA, ROJO, AZUL, VERDE, AMARILLO, CAFE, MORADO = (
    "#ff4dff", "#ff0000", "#2f4f9f", "#2e9a3e", "#f0c000", "#8b5a2b", "#7a3fb0")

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

# estado de la carta -> nombre en vhdl/kmedoides.vhd
VHDL = {"S0": "s0", "S1": "s_cab1", "S2": "s_cab2", "S3": "s_lee1", "S4": "s_lee2",
        "S5": "s_cer", "S6": "s_cerf", "S7": "s_lis", "S8": "s_scan", "S9": "s_mc0",
        "S10": "s_med", "S11": "s_md1", "S12": "s_md2", "S13": "s_gf", "S14": "s_sal1",
        "S15": "s_sal2", "S16": "s_fin"}


if __name__ == "__main__":
    with open(os.path.join(AQUI, "pseudoalgoritmo.svg"), "w", encoding="utf-8") as f:
        f.write(svg_taller.pseudoalgoritmo(PSEUDO))
    with open(os.path.join(AQUI, "asm_kmedoides.svg"), "w", encoding="utf-8") as f:
        f.write(svg_taller.carta_asm(CARTA, ARISTAS))
    print("escritos: pseudoalgoritmo.svg, asm_kmedoides.svg")
