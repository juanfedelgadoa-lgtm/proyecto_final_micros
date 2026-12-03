"""Genera rtl/rom_contenido_pkg.vhd con los datos que se cargan en la tarjeta.

Uso:
  python3 modelo/generar_rom_vhdl.py                  juego "separados" (por omisión)
  python3 modelo/generar_rom_vhdl.py dispersos        otro juego de kmedoides_ref.py
  python3 modelo/generar_rom_vhdl.py --csv datos.csv  archivo propio

Formato CSV: la primera línea contiene k; cada línea siguiente es un punto con
D coordenadas enteras separadas por comas (-512..511).

El script imprime los centros que debe mostrar la LCD.
"""
import os
import sys

import kmedoides_ref as ref

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "rtl", "rom_contenido_pkg.vhd")


def leer_csv(ruta):
    with open(ruta) as f:
        filas = [l.strip() for l in f if l.strip() and not l.startswith("#")]
    k = int(filas[0])
    X = [tuple(int(v) for v in fila.split(",")) for fila in filas[1:]]
    return X, k


def main():
    args = sys.argv[1:]
    if args and args[0] == "--csv":
        X, k = leer_csv(args[1])
        nombre = os.path.basename(args[1])
    else:
        nombre = args[0] if args else "separados"
        juegos = {**ref.juegos_documento(), **ref.juegos_borde()}
        X, k = juegos[nombre]
    palabras = ref.codificar_rom(X, k)
    w_dir = max(1, (len(palabras) - 1).bit_length())
    C, _, rondas = ref.kmedoides(X, k)

    lineas = []
    lineas.append("-- " + "=" * 77)
    lineas.append("-- rom_contenido_pkg.vhd  (GENERADO por modelo/generar_rom_vhdl.py, no editar)")
    lineas.append("-- Juego: {}   m = {}   D = {}   k = {}".format(nombre, len(X), len(X[0]), k))
    lineas.append("-- Centros esperados (posición de la RAM: coordenadas):")
    for j, c in enumerate(C):
        lineas.append("--   C{:02d} = X[{}] = {}".format(j, c, X[c]))
    lineas.append("-- " + "=" * 77)
    lineas.append("library ieee;")
    lineas.append("use ieee.std_logic_1164.all;")
    lineas.append("")
    lineas.append("package rom_contenido_pkg is")
    lineas.append("  constant ROM_W_DIR : natural := {};".format(w_dir))
    lineas.append("  type t_rom_contenido is array (natural range 0 to 2**ROM_W_DIR - 1) of std_logic_vector(17 downto 0);")
    lineas.append("  constant ROM_CONTENIDO : t_rom_contenido := (")
    for i, w in enumerate(palabras):
        lineas.append('    {:5d} => "{}",'.format(i, format(w, "018b")))
    lineas.append("    others => (others => '0'));")
    lineas.append("end package rom_contenido_pkg;")
    with open(SALIDA, "w") as f:
        f.write("\n".join(lineas) + "\n")

    print("Escrito", SALIDA, "({} palabras, {} bits de dirección)".format(len(palabras), w_dir))
    print("Rondas del algoritmo:", rondas)
    for j, c in enumerate(C):
        print("  C{:02d} = X[{}] = {}".format(j, c, X[c]))


if __name__ == "__main__":
    main()
