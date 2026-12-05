"""Convierte un CSV de puntos en la entidad ROM de la tarjeta."""
import argparse
import csv
from pathlib import Path

from datos import TABLERO, rom_de


def escribir_rom(destino, puntos, grupos, extendida):
    palabras = rom_de(puntos, grupos, extendida)
    # La mayor parte es de 10 bits. El undécimo solo se usa en la cabecera.
    bancos = []
    for base, fin in ((0, 8192), (8192, 10240), (10240, 10243)):
        datos = palabras[base:fin]
        if datos:
            bits = max(1, (len(datos) - 1).bit_length())
            bancos.append((datos, bits, f"{base >> bits:0{14-bits}b}"))

    with destino.open("w", encoding="ascii") as archivo:
        archivo.write("""library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity rom_km is
  port (clk, leer : in std_logic; x : in dirrom_t; y : out palabra_t);
end rom_km;

architecture rtl of rom_km is
  signal cabecera_alta : std_logic;
""")
        for n, (datos, bits, _) in enumerate(bancos):
            archivo.write(f"""  type memoria_{n}_t is array ({(1 << bits)-1} downto 0) of coord_t;
  constant BANCO_{n} : memoria_{n}_t := (
""")
            for i, palabra in enumerate(datos):
                bajo = palabra & 1023
                if bajo:
                    archivo.write(f'    {i} => "{bajo:010b}",\n')
            archivo.write(f"""    others => (others => '0'));
  signal dato_{n} : coord_t;
  signal seleccionado_{n} : std_logic;
""")
        if any(bits >= 9 for _, bits, _ in bancos):
            archivo.write("  attribute rom_style : string;\n")
            for n, (_, bits, _) in enumerate(bancos):
                if bits >= 9:
                    archivo.write(f'  attribute rom_style of dato_{n} : signal is "block";\n')

        archivo.write("""begin
  process(clk)
  begin
    if rising_edge(clk) then
      if leer = '1' then
""")
        if palabras[0] & 1024:
            archivo.write("""        if x = "00000000000000" then cabecera_alta <= '1';
        else cabecera_alta <= '0'; end if;
""")
        else:
            archivo.write("        cabecera_alta <= '0';\n")
        for n, (_, bits, prefijo) in enumerate(bancos):
            archivo.write(f"""        if x(13 downto {bits}) = "{prefijo}" then
          dato_{n} <= BANCO_{n}(conv_integer(x({bits-1} downto 0)));
          seleccionado_{n} <= '1';
        else
          seleccionado_{n} <= '0';
        end if;
""")
        archivo.write("""      end if;
    end if;
  end process;

  y(10) <= cabecera_alta;
  y(9 downto 0) <= """)
        for n, _ in enumerate(bancos):
            if n:
                archivo.write("                  ")
            archivo.write(f"dato_{n} when seleccionado_{n} = '1' else\n")
        archivo.write("""                  (others => '0');
end rtl;
""")


def main():
    opciones = argparse.ArgumentParser(description=__doc__)
    opciones.add_argument("csv", nargs="?", type=Path,
                          help="un punto por fila y una coordenada por columna, sin encabezado")
    opciones.add_argument("--grupos", "-k", type=int, default=2)
    opciones.add_argument("--salida", "-o", type=Path, required=True)
    args = opciones.parse_args()

    try:
        if args.csv is None:
            escribir_rom(args.salida, TABLERO, args.grupos, extendida=False)
        else:
            with args.csv.open(newline="", encoding="utf-8-sig") as archivo:
                puntos = [tuple(int(v) for v in fila) for fila in csv.reader(archivo) if fila]
            escribir_rom(args.salida, puntos, args.grupos, extendida=True)
    except (OSError, ValueError) as error:
        opciones.error(str(error))


if __name__ == "__main__":
    main()
