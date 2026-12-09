"""Genera vhdl/rom_datos.vhd con los datos que se cargan en la tarjeta.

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
SALIDA = os.path.join(RAIZ, "vhdl", "rom_datos.vhd")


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
    lineas.append("-- rom_datos.vhd  (GENERADO por modelo/generar_rom_vhdl.py, no editar)")
    lineas.append("-- ROM de prueba: arreglo con valor inicial y lectura síncrona -> bloque RAMB16.")
    lineas.append("--   Palabra 0: [14:11] k, [10:7] D, [6:0] m (4 + 4 + 7 bits)")
    lineas.append("--   Palabras 1..m*D: coordenadas de 10 bits en complemento a 2 en [9:0]")
    lineas.append("-- Juego: {}   m = {}   D = {}   k = {}".format(nombre, len(X), len(X[0]), k))
    lineas.append("-- Centros esperados (RAM de salida, posición {j, r}, r = 1..D):")
    for j, c in enumerate(C):
        lineas.append("--   C{:02d} = X[{}] = {}".format(j, c, X[c]))
    lineas.append("-- " + "=" * 77)
    prof = 1 << w_dir
    lineas.append("library ieee;")
    lineas.append("use ieee.std_logic_1164.all;")
    lineas.append("use ieee.std_logic_unsigned.all;")
    lineas.append("")
    lineas.append("entity rom_datos is")
    lineas.append("  port (")
    lineas.append("    clk  : in  std_logic;")
    lineas.append("    leer : in  std_logic;")
    lineas.append("    x    : in  std_logic_vector(13 downto 0);   -- dirección")
    lineas.append("    y    : out std_logic_vector(14 downto 0)    -- palabra")
    lineas.append("  );")
    lineas.append("end rom_datos;")
    lineas.append("")
    lineas.append("architecture rtl of rom_datos is")
    lineas.append("  type rom_type is array (0 to {}) of std_logic_vector(14 downto 0);".format(prof - 1))
    lineas.append("  signal rom : rom_type := (")
    for i in range(prof):
        w = palabras[i] if i < len(palabras) else 0
        fin_l = "," if i < prof - 1 else ");"
        lineas.append('    "{}"{}'.format(format(w, "0{}b".format(ref.ANCHO_ROM)), fin_l))
    lineas.append("begin")
    lineas.append("  process (clk)")
    lineas.append("  begin")
    lineas.append("    if clk'event and clk = '1' then")
    lineas.append("      if leer = '1' then")
    lineas.append("        y <= rom(conv_integer(x({} downto 0)));".format(w_dir - 1))
    lineas.append("      end if;")
    lineas.append("    end if;")
    lineas.append("  end process;")
    lineas.append("end rtl;")
    with open(SALIDA, "w") as f:
        f.write("\n".join(lineas) + "\n")

    print("Escrito", SALIDA, "({} palabras, {} bits de dirección)".format(len(palabras), w_dir))
    print("Rondas del algoritmo:", rondas)
    for j, c in enumerate(C):
        print("  C{:02d} = X[{}] = {}".format(j, c, X[c]))


if __name__ == "__main__":
    main()
