"""Genera los casos de simulación en sim/casos/.

Para cada caso escribe:
  <nombre>.rom  contenido de la ROM (una palabra de 15 bits por línea, en binario)
  <nombre>.esp  "k D m" y luego los k centros esperados (D enteros por línea)
y la lista sim/casos/lista.txt que recorre simular.sh.

Uso:  python3 modelo/generar_casos.py [--rapido]
      --rapido omite los dos juegos de 127 puntos (grande_*).
"""
import os
import sys

import kmedoides_ref as ref

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARPETA = os.path.join(RAIZ, "sim", "casos")


def estres(n: int):
    """Casos aleatorios extra en sim/casos_estres/ (no se versionan)."""
    carpeta = os.path.join(RAIZ, "sim", "casos_estres")
    juegos = ref.juegos_aleatorios(n, semilla=777)
    nombres = []
    for nombre, (X, k) in juegos.items():
        ref.escribir_caso(nombre, X, k, carpeta)
        nombres.append(nombre)
    with open(os.path.join(carpeta, "lista.txt"), "w") as f:
        f.write("\n".join(nombres) + "\n")
    print("{} casos de estrés en {}".format(len(nombres), carpeta))


def main():
    if "--estres" in sys.argv:
        estres(int(sys.argv[sys.argv.index("--estres") + 1]))
        return
    rapido = "--rapido" in sys.argv
    juegos = {}
    juegos.update(ref.juegos_documento())
    juegos.update(ref.juegos_profesor())
    juegos.update(ref.juegos_borde())
    juegos.update(ref.juegos_aleatorios())
    if rapido:
        juegos = {n: v for n, v in juegos.items() if not n.startswith("grande")}
    os.makedirs(CARPETA, exist_ok=True)
    nombres = []
    for nombre, (X, k) in juegos.items():
        C, _, rondas = ref.escribir_caso(nombre, X, k, CARPETA)
        nombres.append(nombre)
        print("{:22s} m={:4d} D={:2d} k={:2d} rondas={:3d} C={}".format(
            nombre, len(X), len(X[0]), k, rondas, C))
    with open(os.path.join(CARPETA, "lista.txt"), "w") as f:
        f.write("\n".join(nombres) + "\n")


if __name__ == "__main__":
    main()
