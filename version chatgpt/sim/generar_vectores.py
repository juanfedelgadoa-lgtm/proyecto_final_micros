"""Escribe constantes para el banco de pruebas VHDL-93."""
import argparse
from pathlib import Path
from random import Random

from datos import TABLERO, referencia, rom_de


def juegos():
    yield "tablero", TABLERO, 2, False
    yield "semillas_iguales", [(7, -3)] * 3, 2, False
    yield "extremos", [(-512, 511), (511, -512), (-510, 511), (510, -511), (0, 0)], 2, False
    yield "diez_dimensiones", [tuple((127*i+97*r) % 1024-512 for r in range(10))
                              for i in range(7)], 3, False
    yield "tablero_extendido", TABLERO, 2, True
    yield "identicos_32", [(7, -3, 7, -3)] * 32, 4, False
    yield "separados_64", [tuple(-400+250*(i % 4)+((i//4+r) % 7) for r in range(8))
                           for i in range(64)], 4, False
    rng = Random(73)
    yield "dispersos_64", [tuple(rng.randrange(-512, 512) for _ in range(10))
                          for _ in range(64)], 6, False
    maximo = [tuple(64*(i % 15)-448+((i//15+r) % 7)-3 for r in range(10)) for i in range(1024)]
    yield "maximo_1024", maximo, 15, True
    yield "frontera_127", maximo[:127], 15, False
    yield "frontera_128", maximo[:128], 15, True
    yield "costo_24_bits", [(-512,) * 10] * 2 + [(511,) * 10] * 1022, 2, True
    yield "una_lista_1024", [(-7, 11)] * 1024, 2, True
    yield "poda_128", [(-512,) * 4] * 2 + [(511,) * 4] * 126, 2, True
    yield "k_menos_uno", [(i-8, 2*i) for i in range(16)], 15, False

    rng = Random(263)
    for n in range(100):
        m = rng.randrange(3, 32)
        k = rng.randrange(2, min(15, m-1)+1)
        d = rng.randrange(2, 11)
        a, b = (-2, 2) if n % 3 == 0 else (-512, 511)
        puntos = [tuple(rng.randint(a, b) for _ in range(d)) for _ in range(m)]
        if n % 4 == 0:
            puntos[1] = puntos[0]
        if n % 4 == 1:
            puntos[-1] = puntos[0]
        yield f"aleatorio_{n:03d}", puntos, k, n % 9 == 0


def bits(v, n):
    return f'"{v % (1 << n):0{n}b}"'


def palabra(punto):
    return bits(sum((v & 1023) << (10*r) for r, v in enumerate(punto)), 100)


def escribir(path):
    casos = list(juegos())
    with path.open("w", encoding="ascii") as f:
        f.write("""library ieee;
use ieee.std_logic_1164.all;
use work.km_tipos.all;
package vectores_km is
  type imagen_rom is array(0 to 10247) of palabra_t;
  type centros_rom is array(0 to 14) of centro_t;
  type caso_t is record
    nombre : string(1 to 22);
    rom : imagen_rom;
    esperado : centros_rom;
    dim_in : grupo_t;
    k, d : natural;
  end record;
  type tabla_t is array(natural range <>) of caso_t;
""")
        f.write(f"  constant CASOS : tabla_t(0 to {len(casos)-1}) := (\n")
        for n, (nombre, p, k, extendida) in enumerate(casos):
            d = len(p[0])
            rom = rom_de(p, k, extendida)
            esperado, limitada = referencia(p, k)
            assert not limitada
            f.write(f'    {n} => ("{nombre:<22}", (\n')
            for i, v in enumerate(rom):
                f.write(f"      {i} => {bits(v, 11)},\n")
            f.write("      others => (others => '0')), (\n")
            for j, centro in enumerate(esperado):
                f.write(f"      {j} => {palabra(centro)},\n")
            f.write("      others => (others => '0')), ")
            f.write(f"{bits(0 if extendida else d-1, 4)}, {k}, {d})")
            f.write(",\n" if n+1 < len(casos) else ");\n")
        f.write("end vectores_km;\n")


if __name__ == "__main__":
    opciones = argparse.ArgumentParser(description=__doc__)
    opciones.add_argument("salida", type=Path)
    opciones.add_argument("--rom-grande", type=Path)
    args = opciones.parse_args()
    escribir(args.salida)
    if args.rom_grande:
        from generar_rom import escribir_rom

        _, puntos, k, extendida = next(c for c in juegos() if c[0] == "maximo_1024")
        escribir_rom(args.rom_grande, puntos, k, extendida)
