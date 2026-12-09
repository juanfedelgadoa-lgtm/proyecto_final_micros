"""Lee una ROM en VHDL escrita con case (como la del profesor) y dice qué debe dar.

Imprime la cabecera, los datos, los centros que calcula el modelo de referencia
y lo que debe mostrar la LCD; además escribe sim/casos/<nombre>.rom y .esp para
simularla con:  ./sim/simular.sh <nombre>   (así se obtiene T).

Uso:  python3 modelo/leer_rom_vhdl.py vhdl/rom_kmedoides.vhd [nombre]
"""
import os
import sys

import kmedoides_ref as ref

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    ruta = sys.argv[1]
    nombre = sys.argv[2] if len(sys.argv) > 2 else "profesor"
    palabras = ref.palabras_de_vhdl(ruta)
    X, k = ref.decodificar_rom(palabras)
    m, D = len(X), len(X[0])
    print("Cabecera {}: k = {}, D = {}, m = {} ({} palabras, se usan {})".format(
        format(palabras[0], "015b"), k, D, m, len(palabras), 1 + m * D))
    ref.validar(X, k)
    for i, p in enumerate(X):
        print("  X[{}] = {}".format(i, p))
    C, G, rondas = ref.escribir_caso(nombre, X, k, os.path.join(RAIZ, "sim", "casos"))
    print("Rondas de medoides:", rondas)
    print("Centros (SW = número del centro, BTN_EAST = coordenada):")
    for j, c in enumerate(C):
        n = sum(1 for g in G if g == j)
        print("  SW = {}  C{:02d} = X[{}] = {}   ({} datos)".format(format(j, "04b"), j, c, X[c], n))
    print("LCD al terminar:  C00 x01 = {}{:03d}".format("-" if X[C[0]][0] < 0 else " ", abs(X[C[0]][0])))
    print("Escrito sim/casos/{0}.rom y .esp; T con:  ./sim/simular.sh {0}".format(nombre))


if __name__ == "__main__":
    main()
