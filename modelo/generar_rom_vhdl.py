"""Genera rtl/rom_datos.vhd con los datos que se cargan en la tarjeta.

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
SALIDA = os.path.join(RAIZ, "rtl", "rom_datos.vhd")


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
    lineas.append("-- ROM de prueba con lectura síncrona (se infiere en bloques de RAM).")
    lineas.append("--   Palabra 0: [17:14] k-1, [13:10] D-1, [9:0] m-1")
    lineas.append("--   Palabras 1..m*D: coordenadas de 10 bits en complemento a 2 en [9:0]")
    lineas.append("-- Juego: {}   m = {}   D = {}   k = {}".format(nombre, len(X), len(X[0]), k))
    lineas.append("-- Centros esperados (posición de la RAM: coordenadas):")
    for j, c in enumerate(C):
        lineas.append("--   C{:02d} = X[{}] = {}".format(j, c, X[c]))
    lineas.append("-- " + "=" * 77)
    lineas.append("library ieee;")
    lineas.append("use ieee.std_logic_1164.all;")
    lineas.append("use ieee.numeric_std.all;")
    lineas.append("use work.kmed_pkg.all;")
    lineas.append("")
    lineas.append("entity rom_datos is")
    lineas.append("  port (")
    lineas.append("    clk  : in  std_logic;")
    lineas.append("    leer : in  std_logic;")
    lineas.append("    dir  : in  t_dirrom;")
    lineas.append("    dato : out t_rom")
    lineas.append("  );")
    lineas.append("end entity rom_datos;")
    lineas.append("")
    lineas.append("architecture rtl of rom_datos is")
    lineas.append("  type t_contenido is array (0 to {}) of t_rom;".format(2 ** w_dir - 1))
    lineas.append("  constant CONTENIDO : t_contenido := (")
    for i, w in enumerate(palabras):
        lineas.append('    {:5d} => "{}",'.format(i, format(w, "018b")))
    lineas.append("    others => (others => '0'));")
    lineas.append("  signal q : t_rom := (others => '0');")
    lineas.append("begin")
    lineas.append("  process (clk)")
    lineas.append("  begin")
    lineas.append("    if rising_edge(clk) then")
    lineas.append("      if leer = '1' then")
    lineas.append("        q <= CONTENIDO(to_integer(unsigned(dir({} downto 0))));".format(w_dir - 1))
    lineas.append("      end if;")
    lineas.append("    end if;")
    lineas.append("  end process;")
    lineas.append("  dato <= q;")
    lineas.append("end architecture rtl;")
    with open(SALIDA, "w") as f:
        f.write("\n".join(lineas) + "\n")

    print("Escrito", SALIDA, "({} palabras, {} bits de dirección)".format(len(palabras), w_dir))
    print("Rondas del algoritmo:", rondas)
    for j, c in enumerate(C):
        print("  C{:02d} = X[{}] = {}".format(j, c, X[c]))


if __name__ == "__main__":
    main()
