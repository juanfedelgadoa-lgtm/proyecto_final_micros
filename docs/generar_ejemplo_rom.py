"""Escribe solo la subsección «Ejemplo con la ROM de la tarjeta» en docs/ejemplo_rom.docx.

Sirve para pegarla en un informe que ya se editó a mano: tiene la misma
plantilla (página, fuente, estilos y tablas) que docs/informe_final.docx. El
título sale numerado como 4., el lugar que ocupa dentro de «Resultados en ISE».

Uso:  python3 docs/generar_ejemplo_rom.py
"""
import os

from docx.oxml import OxmlElement
from docx.oxml.ns import qn

import generar_informe as gi

SALIDA = os.path.join(gi.AQUI, "ejemplo_rom.docx")


def numeracion_desde(num, inicio):
    """Nueva lista con el mismo formato que la lista num, pero que empieza en inicio."""
    numeracion = gi.doc.part.numbering_part.element
    base = [n for n in numeracion.findall(qn("w:num")) if n.get(qn("w:numId")) == str(num)][0]
    nuevo_id = max(int(n.get(qn("w:numId"))) for n in numeracion.findall(qn("w:num"))) + 1
    n = OxmlElement("w:num")
    n.set(qn("w:numId"), str(nuevo_id))
    a = OxmlElement("w:abstractNumId")
    a.set(qn("w:val"), base.find(qn("w:abstractNumId")).get(qn("w:val")))
    n.append(a)
    o = OxmlElement("w:lvlOverride")
    o.set(qn("w:ilvl"), "0")
    s = OxmlElement("w:startOverride")
    s.set(qn("w:val"), str(inicio))
    o.append(s)
    n.append(o)
    numeracion.append(n)
    return nuevo_id


if __name__ == "__main__":
    gi.ejemplo_rom(numeracion_desde(gi.N_RESULTADOS, 4))
    gi.doc.core_properties.title = "Ejemplo con la ROM de la tarjeta"
    gi.doc.save(SALIDA)
    print("escrito:", SALIDA)
