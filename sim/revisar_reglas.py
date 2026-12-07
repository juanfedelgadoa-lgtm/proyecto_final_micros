"""Revisa que el VHDL sintetizable (vhdl/) cumpla las reglas de codificación.

Reglas:
  1. No hay variables (ni compartidas).
  2. Toda señal, puerto, genérico y constante es std_logic, std_logic_vector,
     o un arreglo de std_logic_vector (memorias). No hay integer, natural,
     boolean, character ni string. El único tipo enumerado es el de los
     estados de la carta ASM (estados_asm), como en los ejemplos de clase.
  3. No hay funciones, procedimientos, ciclos (for/while/loop) ni generate.
  4. No hay construcciones solo de simulación: wait, after, now, file, textio,
     report/assert, access, real.
  5. Los procesos son síncronos (rising_edge(clk)) o combinacionales con lista
     de sensibilidad.
  6. No hay constantes ni subtipos.
  7. Sin unsigned, signed ni numeric_std. conv_integer solo en las memorias
     (RAM y banco de registros) para convertir la dirección en índice, como en
     el modelo de RAM de clase. La aritmética usa std_logic_unsigned sobre
     std_logic_vector (complemento a 2 con extensión de signo).

Uso:  python3 sim/revisar_reglas.py      (código de salida 1 si hay fallas)
"""
import os
import re
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARPETAS = [os.path.join(RAIZ, "vhdl")]

PROHIBIDO = [
    (r"\bvariable\b", "variable"),
    (r"\bshared\b", "variable compartida"),
    (r"\b(integer|natural|positive|real|boolean|character|string|time)\b\s*(range|;|:=|\)|$)",
     "tipo no permitido"),
    (r"\bfunction\b", "función"),
    (r"\bprocedure\b", "procedimiento"),
    (r"\bfor\b[^;]*\b(loop|generate)\b", "ciclo for / generate"),
    (r"\bwhile\b", "ciclo while"),
    (r"\bloop\b", "loop"),
    (r"\bgenerate\b", "generate"),
    (r"\bwait\b", "wait"),
    (r"\bafter\b", "after"),
    (r"\bnow\b", "now"),
    (r"\bfile\b", "file"),
    (r"\btextio\b", "textio"),
    (r"\breport\b", "report"),
    (r"\bassert\b", "assert"),
    (r"\baccess\b", "access"),
    (r"\btype\s+(?!estados_asm\b)\w+\s+is\s*\(", "tipo enumerado distinto del de estados"),
    (r"\bconstant\b", "constante"),
    (r"\bsubtype\b", "subtipo"),
]

# Memorias: únicos archivos donde se permite numeric_std / unsigned / to_integer
MEMORIAS = {"ram_x.vhd", "ram_g.vhd", "ram_l.vhd", "ram_salida.vhd", "banco_c.vhd", "rom_datos.vhd"}
SOLO_MEMORIA = [(r"\bconv_integer\b", "conv_integer")]
NUNCA = [(r"\bnumeric_std\b", "numeric_std"), (r"\bunsigned\s*\(", "unsigned"),
         (r"\bsigned\s*\(", "signed"), (r"\bto_integer\b", "to_integer")]

DECL = re.compile(
    r"^\s*(?:signal|constant)?\s*([\w\s,]+?)\s*:\s*(?:inout|buffer|in|out)?\s*([A-Za-z_]\w*)", re.I)


def sin_comentarios(texto):
    return "\n".join(l.split("--", 1)[0] for l in texto.split("\n"))


def main():
    fallas = []
    archivos = sorted(os.path.relpath(os.path.join(c, f), RAIZ) for c in CARPETAS if os.path.isdir(c)
                      for f in os.listdir(c) if f.endswith(".vhd"))
    permitidos = {"std_logic", "std_logic_vector", "estados_asm"}
    # subtipos y arreglos de std_logic_vector declarados en cualquier archivo
    for f in archivos:
        t = sin_comentarios(open(os.path.join(RAIZ, f), encoding="utf-8").read())
        for m in re.finditer(r"\bsubtype\s+(\w+)\s+is\s+std_logic_vector\b", t, re.I):
            permitidos.add(m.group(1).lower())
    for f in archivos:
        t = sin_comentarios(open(os.path.join(RAIZ, f), encoding="utf-8").read())
        for m in re.finditer(r"\btype\s+(\w+)\s+is\s+array\s*\([^)]*\)\s*of\s+(\w+)", t, re.I):
            if m.group(2).lower() in permitidos:
                permitidos.add(m.group(1).lower())
            else:
                fallas.append((f, 0, "arreglo de un tipo no permitido: " + m.group(0)))

    # componentes declarados (paquete pack_kmedoides): "etiqueta : componente" es una instancia
    componentes = set()
    for f in archivos:
        t = sin_comentarios(open(os.path.join(RAIZ, f), encoding="utf-8").read())
        componentes.update(m.group(1).lower() for m in re.finditer(r"\bcomponent\s+(\w+)", t, re.I))

    conversiones = 0
    for f in archivos:
        texto = sin_comentarios(open(os.path.join(RAIZ, f), encoding="utf-8").read())
        conversiones += len(re.findall(r"\bconv_integer\s*\(", texto))
        for n, linea in enumerate(texto.split("\n"), 1):
            l = linea.strip()
            if not l:
                continue
            for patron, que in PROHIBIDO:
                if re.search(patron, l, re.I):
                    fallas.append((f, n, que + ": " + l))
            for patron, que in NUNCA:
                if re.search(patron, l, re.I):
                    fallas.append((f, n, que + ": " + l))
            if os.path.basename(f) not in MEMORIAS:
                for patron, que in SOLO_MEMORIA:
                    if re.search(patron, l, re.I):
                        fallas.append((f, n, que + " fuera de una memoria: " + l))
            # tipo de cada declaración de señal, puerto, genérico o constante
            m = DECL.match(l)
            if m and not re.match(r"^\s*(when|if|elsif|case|with|use|library|end|port map|generic map)\b", l, re.I) \
                    and "=>" not in l and "<=" not in l and "port map" not in l.lower():
                tipo = m.group(2).lower()
                if tipo in ("entity", "process", "for", "work") or tipo in componentes \
                        or l.lower().startswith(("type", "subtype")):
                    continue
                if ":" in l and tipo not in permitidos:
                    fallas.append((f, n, "tipo '{}' no permitido: {}".format(tipo, l)))
        # procesos: síncronos o combinacionales con lista de sensibilidad
        for m in re.finditer(r"(\bend\s+)?\bprocess\b\s*(\([^)]*\))?", texto, re.I):
            if m.group(1) is None and m.group(2) is None:
                fallas.append((f, 0, "proceso sin lista de sensibilidad"))

    print("Archivos revisados:", len(archivos))
    print("Tipos permitidos:", ", ".join(sorted(permitidos)))
    print("Conversiones conv_integer (solo en memorias):", conversiones)
    if fallas:
        for f, n, que in fallas:
            print("FALLA {}:{}: {}".format(f, n, que))
        sys.exit(1)
    print("Reglas cumplidas: solo std_logic y std_logic_vector (y el tipo de estados);"
          " sin variables, constantes, subtipos, integer, funciones ni ciclos;"
          " sin unsigned/signed; conv_integer solo en memorias.")


if __name__ == "__main__":
    main()
