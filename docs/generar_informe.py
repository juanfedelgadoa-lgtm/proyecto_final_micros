"""Genera el informe del proyecto en Word: docs/informe_final.docx

Sigue el formato y la estructura del informe del Taller 5: hoja carta
horizontal, fuente del tema (Aptos), título en 20 pt, secciones en negrita de
16 pt (Descripción, Análisis del problema y planteamiento, Resultados en ISE,
Conclusiones) y subsecciones numeradas. Las figuras van sin pie, como en el
Taller 5.

docs/plantilla_informe.docx es el Word del Taller 5 sin su contenido: deja los
estilos, la página, la numeración de las listas y el estilo de tabla.

Usa las figuras PNG de docs/figuras/ (exportadas de los .drawio). Donde va una
captura de ISE o una foto de la tarjeta queda un recuadro gris con la
descripción de lo que se debe pegar. Las tablas del ejemplo con la ROM salen
del modelo de referencia (modelo/kmedoides_ref.py).

docs/generar_ejemplo_rom.py escribe solo esa subsección en
docs/ejemplo_rom.docx, para pegarla en un Word ya editado.

Requiere:  pip install python-docx pillow
Uso:       python3 docs/generar_informe.py
"""
import io
import os
import re
import sys

from docx import Document
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_ROW_HEIGHT_RULE, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
FIG = os.path.join(AQUI, "figuras")
PLANTILLA = os.path.join(AQUI, "plantilla_informe.docx")
SALIDA = os.path.join(AQUI, "informe_final.docx")
GRIS = RGBColor(0x59, 0x59, 0x59)

sys.path.insert(0, os.path.join(AQUI, os.pardir, "modelo"))
from kmedoides_ref import codificar_rom, juegos_documento, kmedoides, man  # noqa: E402

ANCHO_UTIL = 27.94 - 2 * 2.5      # cm, carta horizontal con las márgenes del Taller 5
ALTO_FIG = 14.6                   # cm, alto máximo de una figura (alto útil: 15,59 cm)

# Listas numeradas y con viñetas de la plantilla (las mismas del Taller 5)
N_ESTUDIANTES = 1     # viñeta
N_PLANTEAMIENTO = 3   # 1. ... 7. de "Análisis del problema y planteamiento"
N_GUION = 16          # guion, análisis del algoritmo
N_RECTANGULOS = 19    # 1. ... rectángulos del pseudoalgoritmo
N_ESTADOS = 21        # viñeta, relación estados / bloques
N_UC_ENTRADAS = 23    # viñeta
N_UC_SALIDAS = 22     # viñeta
N_VISUALIZADOR = 24   # viñeta, rectángulos del visualizador
N_BLOQUES = 25        # viñeta, bloques del sistema
N_RESULTADOS = 27     # 1. ... de "Resultados en ISE"
N_FSM = 28            # viñeta, entradas de la FSM
N_CONCLUSIONES = 30   # 1. ... conclusiones

doc = Document(PLANTILLA)
for p in doc.element.body.findall(qn("w:p")):
    doc.element.body.remove(p)


# ----------------------------------------------------------------------------- texto
def agregar(p, texto, negrita=False, tam=None, color=None):
    """**así** va en negrita y ~así~ en cursiva."""
    for parte in re.split(r"(\*\*.+?\*\*|~.+?~)", texto):
        if not parte:
            continue
        b, i = negrita, False
        if parte.startswith("**"):
            parte, b = parte[2:-2], True
        elif parte.startswith("~"):
            parte, i = parte[1:-1], True
        r = p.add_run(parte)
        r.bold = b or None
        r.italic = i or None
        if tam:
            r.font.size = Pt(tam)
        if color:
            r.font.color.rgb = color
    return p


def parrafo(texto="", centrar=False, justificar=False, negrita=False, tam=None, seguir=False):
    p = doc.add_paragraph()
    if centrar:
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    elif justificar:
        p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    if seguir:
        p.paragraph_format.keep_with_next = True
    if texto:
        agregar(p, texto, negrita, tam)
    return p


def numerar(p, num):
    numpr = p._p.get_or_add_pPr().get_or_add_numPr()
    numpr.get_or_add_ilvl().val = 0
    numpr.get_or_add_numId().val = num


def lista(items, num, negrita=False, justificar=False):
    for t in items:
        p = doc.add_paragraph(style="List Paragraph")
        numerar(p, num)
        if justificar:
            p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
        agregar(p, t, negrita)


def seccion(texto, nueva_pagina=False):
    """Título de sección del Taller 5: párrafo normal, negrita de 16 pt."""
    if not nueva_pagina:
        parrafo()
    p = parrafo(texto, negrita=True, tam=16, seguir=True)
    p.paragraph_format.page_break_before = nueva_pagina or None
    return p


def subseccion(texto, num, nueva_pagina=False, antes=False):
    """Subsección numerada del Taller 5: párrafo de lista, negrita. antes: deja una línea en blanco."""
    if antes:
        parrafo()
    p = doc.add_paragraph(style="List Paragraph")
    numerar(p, num)
    p.paragraph_format.keep_with_next = True
    p.paragraph_format.page_break_before = nueva_pagina or None
    agregar(p, texto, negrita=True)
    return p


# ----------------------------------------------------------------------------- figuras y tablas
def figura(origen, ancho=None, alto=ALTO_FIG):
    """Figura centrada sin pie. origen = nombre de archivo en figuras/ o imagen PIL."""
    if isinstance(origen, Image.Image):
        im = origen
        buf = io.BytesIO()
        im.save(buf, "PNG")
        buf.seek(0)
        fuente = buf
    else:
        fuente = os.path.join(FIG, origen)
        im = Image.open(fuente)
    w, h = im.size
    ancho = min(ancho or ANCHO_UTIL, ANCHO_UTIL)
    if ancho * h / w > alto:
        ancho = alto * w / h
    p = parrafo(centrar=True)
    p.paragraph_format.line_spacing = 1.0
    p.add_run().add_picture(fuente, width=Cm(ancho))
    return p


def _bordes(celda, estilo="dashed", color="808080", grosor=8):
    tcpr = celda._tc.get_or_add_tcPr()
    b = OxmlElement("w:tcBorders")
    for lado in ("top", "left", "bottom", "right"):
        e = OxmlElement("w:" + lado)
        e.set(qn("w:val"), estilo)
        e.set(qn("w:sz"), str(grosor))
        e.set(qn("w:color"), color)
        b.append(e)
    tcpr.append(b)


def _sombra(celda, color):
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    celda._tc.get_or_add_tcPr().append(shd)


def _recuadro(celda, descripcion):
    _bordes(celda)
    _sombra(celda, "F2F2F2")
    celda.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
    p = celda.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    agregar(p, "[Espacio para imagen]", negrita=True, tam=11, color=GRIS)
    p2 = celda.add_paragraph()
    p2.alignment = WD_ALIGN_PARAGRAPH.CENTER
    agregar(p2, "~" + descripcion + "~", tam=10, color=GRIS)


def espacio(descripcion, alto=7.0, ancho=16.0):
    """Recuadro gris donde se pega una captura o una foto."""
    t = doc.add_table(rows=1, cols=1)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    t.rows[0].height = Cm(alto)
    t.rows[0].height_rule = WD_ROW_HEIGHT_RULE.EXACTLY
    t.columns[0].width = Cm(ancho)
    t.cell(0, 0).width = Cm(ancho)
    _recuadro(t.cell(0, 0), descripcion)
    parrafo()


def espacios_pareja(desc1, desc2, alto=6.5, ancho=10.0):
    t = doc.add_table(rows=1, cols=3)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    t.rows[0].height = Cm(alto)
    t.rows[0].height_rule = WD_ROW_HEIGHT_RULE.EXACTLY
    for k, w in enumerate((ancho, 0.8, ancho)):
        t.columns[k].width = Cm(w)
        t.cell(0, k).width = Cm(w)
    _recuadro(t.cell(0, 0), desc1)
    _recuadro(t.cell(0, 2), desc2)
    parrafo()


def tabla(encabezado, filas, anchos, tam=11):
    """Tabla del Taller 5: estilo Table Grid, centrada, encabezado en negrita."""
    t = doc.add_table(rows=1 + len(filas), cols=len(encabezado))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    for j, a in enumerate(anchos):
        t.columns[j].width = Cm(a)
    for i, fila in enumerate([encabezado] + filas):
        trpr = t.rows[i]._tr.get_or_add_trPr()
        trpr.append(OxmlElement("w:cantSplit"))          # una fila no se parte entre dos hojas
        if i == 0:
            trpr.append(OxmlElement("w:tblHeader"))      # el encabezado se repite si la tabla sigue
        for j, valor in enumerate(fila):
            c = t.cell(i, j)
            c.width = Cm(anchos[j])
            p = c.paragraphs[0]
            p.paragraph_format.keep_with_next = (i == 0) or None
            agregar(p, str(valor), negrita=(i == 0), tam=tam)
    parrafo()
    return t


# ----------------------------------------------------------------------------- carta ASM por columnas
def cortar_carta(archivo, partes):
    """Parte una carta ASM alta en franjas, cortando solo entre cajas."""
    im = Image.open(os.path.join(FIG, archivo)).convert("RGB")
    w, h = im.size
    rgb = im.load()
    relleno = (0xda, 0xe8, 0xfc)              # cajas de estado, centradas en la columna
    cuenta = [sum(1 for y in range(0, h, 2) if rgb[x, y] == relleno) for x in range(w)]
    tope = max(cuenta)
    llenas = [x for x in range(w) if cuenta[x] >= 0.99 * tope]
    cx = (llenas[0] + llenas[-1]) // 2
    px = im.convert("L").load()
    zona = [x for x in range(cx - 110, cx + 111) if abs(x - cx) > 6 and 0 <= x < w]

    def libre(y):
        return all(px[x, yy] > 245 for yy in range(max(0, y - 6), min(h, y + 7)) for x in zona)

    cortes = [0]
    for k in range(1, partes):
        meta = h * k // partes
        for d in range(0, h // partes):
            if meta - d > cortes[-1] and libre(meta - d):
                cortes.append(meta - d)
                break
            if meta + d < h and libre(meta + d):
                cortes.append(meta + d)
                break
    cortes.append(h)
    return [im.crop((0, a, w, b)) for a, b in zip(cortes, cortes[1:])]


def carta_por_columnas(archivo, partes, por_pagina, separacion=80):
    """Pone las franjas lado a lado, por_pagina franjas en cada hoja, todas a la misma escala."""
    franjas = cortar_carta(archivo, partes)
    grupos = [franjas[i:i + por_pagina] for i in range(0, len(franjas), por_pagina)]
    hojas = []
    for g in grupos:
        w = sum(f.size[0] for f in g) + separacion * (len(g) - 1)
        h = max(f.size[1] for f in g)
        hoja = Image.new("RGB", (w, h), "white")
        x = 0
        for f in g:
            hoja.paste(f, (x, 0))
            x += f.size[0] + separacion
        hojas.append(hoja)
    ancho_max = max(hj.size[0] for hj in hojas)
    alto_max = max(hj.size[1] for hj in hojas)
    escala = min(ANCHO_UTIL / ancho_max, ALTO_FIG / alto_max)     # cm por píxel
    for k, hj in enumerate(hojas):
        p = figura(hj, ancho=hj.size[0] * escala, alto=hj.size[1] * escala + 0.01)
        if k > 0:
            p.paragraph_format.page_break_before = True


# ----------------------------------------------------------------------------- contenido
def portada():
    p = parrafo()
    agregar(p, "Proyecto final – ", negrita=True, tam=20)
    agregar(p, "~Implementación del algoritmo K-medoides con diagramas ASM~", negrita=True, tam=20)
    parrafo("Estudiantes:", negrita=True)
    lista(["Juan Felipe Delgado Arciniegas – 20241005088 – jfdelgadoa@udistrital.edu.co",
           "Juan Camilo Cupasachoa Gómez – 20241005087 – jccupasachoag@udistrital.edu.co",
           "Sergio Gómez Vera – 20241005063 – segomezv@udistrital.edu.co"], N_ESTUDIANTES, negrita=True)

    seccion("Descripción")
    parrafo("El proyecto pide diseñar un microprocesador dedicado que agrupe ~m~ datos de 2 a 10 dimensiones "
            "(~D~) en ~k~ grupos, de 2 a 15 y con ~k~ < ~m~, con el algoritmo K-medoides, y que muestre "
            "los centros en la LCD de la tarjeta Spartan-3A/3AN Starter Kit. Los primeros ~k~ datos son los "
            "centros iniciales y cada dato se asigna al centro más cercano con la distancia Manhattan:")
    parrafo("d(x(i), c(j)) = Σ | x(i,r) − c(j,r) | ,   con r = 1 … D", centrar=True)
    parrafo("Luego el centro de cada grupo pasa a ser su medoide, el miembro con la menor suma de distancias a "
            "los demás miembros del grupo:")
    parrafo("c(j) = arg min Σ d(x(i), x(p)) ,   con x(i) y x(p) en el grupo j", centrar=True)
    parrafo("Estos dos pasos se repiten mientras algún dato cambie de grupo.")


def planteamiento():
    seccion("Análisis del problema y planteamiento", nueva_pagina=True)
    parrafo("Inicialmente, reconocemos las restricciones del proyecto: como máximo 10 memorias RAM bipuerto y "
            "cinco sumadores/restadores; modelado ASM en alto nivel; solo tipos std_logic y std_logic_vector, "
            "en complemento a 2, sin variables, constantes, genéricos ni los tipos unsigned y signed; y las "
            "memorias con el modelo de RAM del curso. La tarjeta tiene la FPGA XC3S700AN-FGG484, velocidad −5, "
            "y un reloj de 50 MHz.")
    parrafo("Teniendo en cuenta lo anterior, primero definimos la caja negra del circuito a implementar en la FPGA",
            seguir=True)
    figura("caja_negra_top.png", ancho=19.0)
    parrafo("Las entradas son el reloj de 50 MHz (CLK_50MHZ), el reinicio (BTN_SOUTH), el botón de inicio "
            "(BTN_NORTH), el botón BTN_EAST, que pasa a la coordenada siguiente en la LCD, y los cuatro switches "
            "SW3..SW0, que eligen el centro que se muestra. Los datos no entran por switches porque están "
            "guardados en la ROM, como pide el enunciado. La palabra 0h de la ROM es la cabecera, con el formato "
            "que definió el profesor: 4 bits para el número de centros ~k~ (bits 14 a 11), 4 para la dimensión "
            "~D~ (bits 10 a 7) y 7 para el número de datos ~m~ (bits 6 a 0), 15 bits en total. Desde la 1h están "
            "las coordenadas, dato a dato, en los bits 9 a 0, tal como se muestra en el ejemplo", seguir=True)
    figura("rom_formato.png", ancho=16.5)
    parrafo("Con 7 bits la cabecera puede traer hasta ~m~ = 127 datos. Las memorias del procesador se "
            "dimensionaron para los 1024 datos que da el enunciado, así que ese límite no las afecta; la cabecera "
            "solo se lee en el estado S2 del ASM.")
    parrafo("Las salidas son la LCD (LCD_E, LCD_RS, LCD_RW y el bus LCD_DB de 8 bits), que muestra en la línea 1 "
            "el centro y la coordenada elegidos, por ejemplo C00 x01 = -399, y en la línea 2 el número de ciclos, "
            "por ejemplo T=000013473; y los LED: LED0 (final), LED1 (hab_ram, el conteo está activo), LED2 "
            "(leer_rom) y LED7..LED4 (~k~ leído de la ROM).", seguir=True)
    tabla(["Puerto", "Dir.", "Bits", "Pines", "Elemento de la tarjeta"], [
        ["CLK_50MHZ", "E", "1", "E12", "Reloj de 50 MHz"],
        ["BTN_SOUTH", "E", "1", "T15", "Reinicio (rst)"],
        ["BTN_NORTH", "E", "1", "T14", "Inicio"],
        ["BTN_EAST", "E", "1", "T16", "Coordenada siguiente"],
        ["SW[3:0]", "E", "4", "T9, U8, U10, V8", "SW3 … SW0 (centro que se muestra)"],
        ["LED[7:0]", "S", "8", "W21, Y22, V20, V19, U19, U20, T19, R20", "LED7 … LED0"],
        ["LCD_E", "S", "1", "AB4", "Pulso de habilitación de la LCD"],
        ["LCD_RS", "S", "1", "Y14", "Orden (0) o carácter (1)"],
        ["LCD_RW", "S", "1", "W13", "Escritura (siempre 0)"],
        ["LCD_DB[7:0]", "S", "8", "Y15, AB16, Y16, AA12, AB12, AB17, AB18, Y13", "Bus de datos DB7 … DB0"],
    ], [3.0, 1.3, 1.3, 8.4, 6.6])
    parrafo("Dentro de esa caja está el microprocesador dedicado de K-medoides, cuya caja negra es la siguiente:",
            seguir=True)
    figura("caja_negra.png", ancho=12.5)
    parrafo("Sus entradas son clk, rst, inicio (un pulso de un ciclo que entrega el antirrebote) e y(17:0), la "
            "palabra que entrega la ROM. Sus salidas son la dirección de la ROM x(13:0) y leer_rom; la dirección "
            "de la RAM de salida dir_ram(7:0) = {~j~, ~r~}, su habilitador general hab_ram y su escritura we_ram; "
            "el bus de datos datos_ram(9:0), de entrada y salida; final; t_ciclos(26:0), los ciclos contados; y "
            "num_k y num_d, los valores de ~k~ y ~D~ leídos de la cabecera, que usa el visualizador.")
    parrafo("El nombre y el tamaño de cada puerto del procesador se escogieron así:", seguir=True)
    tabla(["Puerto", "Dir.", "Bits", "Por qué el nombre", "Por qué ese tamaño"], [
        ["clk", "E", "1", "Reloj (clock), como en los ejemplos de clase", "Un bit; todo cambia en el flanco de subida"],
        ["rst", "E", "1", "Reset: lleva la carta al estado S0", "Un bit, asíncrono"],
        ["inicio", "E", "1", "Inicia el proceso", "Un pulso de un ciclo que entrega el antirrebote"],
        ["x", "S", "14", "Puerto de dirección de la ROM, con el nombre que se le dio en clase",
         "Se dimensionó para los 1024 datos del enunciado: la última coordenada quedaría en m·D = 1024 · 10 = "
         "10 240, y 2¹³ = 8192 < 10 240 < 2¹⁴. Con la cabecera de 7 bits la última está en 127 · 10 = 1270"],
        ["leer_rom", "S", "1", "Habilitador de lectura de la ROM que pide la guía", "Un bit"],
        ["y", "E", "15", "Puerto de dato de la ROM, con el nombre que se le dio en clase",
         "La cabecera del profesor tiene k (4) + D (4) + m (7) = 15 bits; las coordenadas usan los bits 9 a 0"],
        ["dir_ram", "S", "8", "Dirección de la RAM de salida", "{j (4), r (4)}: j llega a 14 y r a 10"],
        ["hab_ram", "S", "1", "Habilitador general de la RAM de salida que pide la guía", "Un bit"],
        ["we_ram", "S", "1", "Escritura de la RAM (write enable)", "Un bit"],
        ["datos_ram", "E/S", "10", "Bus de datos único de la RAM de salida (inout)",
         "Una coordenada: 10 bits en complemento a 2, la misma codificación de la ROM"],
        ["final", "S", "1", "Fin del proceso", "Un bit"],
        ["t_ciclos", "S", "27", "Tiempo (T) contado en ciclos de reloj", "El ancho del registro t (tabla de registros)"],
        ["num_k, num_d", "S", "4", "Número de centros k y dimensión D leídos de la cabecera",
         "k llega a 15 y D a 10: caben en 4 bits"],
    ], [2.9, 1.2, 1.2, 8.3, 9.2], tam=10)


def analisis_algoritmo():
    subseccion("Análisis del algoritmo", N_PLANTEAMIENTO)
    parrafo("Teniendo en cuenta la función del algoritmo K-medoides, podemos plantear lo siguiente:")
    lista([
        "**Distancia con un solo restador y un solo sumador.** Cada ciclo entra una coordenada: el restador "
        "calcula X[i,r] − X[c,r] en 11 bits y el sumador acumula su valor absoluto. El valor absoluto no necesita "
        "otro sumador: |d| = (d xor s) + s, donde s es el bit de signo y entra como acarreo de entrada del "
        "acumulador.",
        "**Empates.** En la asignación los centros se recorren en orden y solo una distancia estrictamente menor "
        "cambia el ganador, así el empate queda en el grupo de menor índice. En el medoide gana el centro "
        "anterior: el comparador hace 2·acc < 2·mejor + es_ant. Un grupo de un solo dato queda con ese dato como "
        "centro y un grupo vacío conserva su centro.",
        "**Lista de miembros y poda.** Antes de calcular el medoide del grupo ~j~ se recorre G y se guardan en L "
        "los índices de sus miembros, así el costo de cada candidato solo recorre su grupo. Un candidato se "
        "descarta (poda) apenas su costo parcial deja de ser menor que el mejor; esto no cambia el resultado.",
        "**Terminación.** El proceso para cuando una fase completa (reasignación o medoides) no cambia nada. Como "
        "el centro anterior gana los empates, el costo total baja en cada ronda que sigue, así que no hace falta "
        "un tope de rondas.",
        "**Hardware disponible.** Cinco memorias bipuerto (X, G, L, el banco C y la RAM de salida) y cinco "
        "sumadores/restadores (U1 a U5), descritos en las tablas siguientes. Las direcciones de las memorias se "
        "arman juntando bits, sin sumadores. U3 recorre los lazos anidados con una máscara: cuando un campo "
        "llega a su límite se llena de unos, el +1 lo vuelve 0 y el acarreo pasa al campo siguiente.",
        "**Nombres.** Las variables del pseudoalgoritmo van en mayúscula y sus registros en el VHDL en "
        "minúscula, con el mismo nombre (t, j, acc, cambio, poda), una abreviatura (nk = número k, nm = número m, "
        "cnt = contador, aux = auxiliar) o una palabra corta en inglés (best = mejor, win = ganador). Las "
        "señales de estado se nombran por la pregunta que responden: a_es_m se lee «el campo a es m».",
    ], N_GUION, justificar=True)
    parrafo()
    parrafo("Las cinco unidades funcionales y el porqué de su tamaño son:", seguir=True)
    tabla(["Unidad", "Operación", "Bits", "Uso", "Por qué ese tamaño"], [
        ["U1", "t + 1", "27", "Contador de ciclos T (mientras hab_ram = 1)", "El ancho del registro t"],
        ["U2", "aux + 1  o  j + 1", "14", "Dirección de la ROM, último de la lista L y grupo j",
         "El operando más ancho es la dirección de la ROM (14 bits); j entra con 10 ceros adelante"],
        ["U3", "(cnt or masc) + 1", "25", "Índices {i, r}, {i, h, r}, q, {u, p, r} y r de la salida",
         "El ancho de cnt = {a (11), b (10), c (4)}"],
        ["U4", "X[A] − X[B]", "11", "Diferencia de una coordenada",
         "Las coordenadas van de −512 a 511 y la diferencia de −1023 a 1023: se extiende el signo a 11 bits "
         "para que la resta no se desborde"],
        ["U5", "acc + |dif|", "24 + 1", "Acumula distancias y costos",
         "El ancho de acc; el bit de más a la derecha mete el signo de dif como acarreo de entrada"],
    ], [2.0, 3.3, 1.5, 6.8, 9.2], tam=10)
    parrafo("Las memorias se dimensionaron para el máximo del enunciado, ~m~ = 1024 datos (la cabecera de 7 bits "
            "solo deja escribir hasta 127, así que sobra capacidad). Tienen el siguiente tamaño:", seguir=True)
    tabla(["Memoria", "Tamaño", "Dirección", "Contenido", "Por qué ese tamaño"], [
        ["X (ram_x)", "16 384 × 10", "{i (10), r (4)}", "Coordenada r del dato i",
         "1024 datos × 16 posiciones (r de 4 bits; solo se usan 1 a 10) y 10 bits por coordenada. Con la "
         "dirección i·D + r bastarían 10 240 palabras, pero se necesitaría un multiplicador o un sumador más. "
         "Ocupa 10 RAMB16 de 16K × 1"],
        ["G (ram_g)", "1024 × 4", "i (10)", "Grupo del dato i",
         "Un grupo por dato (m ≤ 1024); el grupo va de 0 a 14 y cabe en 4 bits"],
        ["L (ram_l)", "1024 × 10", "Posición en la lista (10)", "Índice de un miembro del grupo J",
         "En el peor caso los 1024 datos quedan en un solo grupo; cada índice va de 0 a 1023 (10 bits). Tiene "
         "dos puertos de lectura para leer L[U] y L[P] en el mismo ciclo"],
        ["Banco C (banco_c)", "16 × 10", "j (4)", "Índice del dato que es el medoide del grupo j",
         "k ≤ 15 da una dirección de 4 bits (16 posiciones, la 15 no se usa). Guarda el índice (10 bits) y no "
         "las coordenadas, porque con {C[j], r} se leen de X. Son 160 bits y se leen en el mismo ciclo (lectura "
         "asíncrona), así que quedan en 20 LUT y no gastan un RAMB16"],
        ["RAM de salida (ram_salida)", "256 × 10", "{j (4), r (4)}", "Coordenada r del centro j",
         "La dirección de 8 bits junta j y r (se usan hasta 15 × 10 = 150 posiciones). Cada palabra es una "
         "coordenada de 10 bits en complemento a 2, la codificación de la ROM, como pide la guía"],
        ["ROM de prueba (rom_datos)", "1024 × 15", "x(9:0)", "Cabecera y coordenadas",
         "El juego «separados» usa 64 · 8 + 1 = 513 palabras, y la potencia de 2 siguiente es 1024. Cada palabra "
         "tiene los 15 bits de la cabecera; 1024 × 15 cabe en un bloque RAMB16 de 1K × 18"],
    ], [3.6, 2.6, 2.9, 4.4, 9.3], tam=10)
    parrafo("Los registros del procesador, el porqué de su nombre y de su tamaño:", seguir=True)
    tabla(["Registro", "Bits", "Por qué el nombre", "Por qué ese tamaño"], [
        ["st", "17 estados", "Estado (state) de la carta, como en los ejemplos de clase",
         "Bastan 5 bits (17 ≤ 32); XST eligió one-hot y usa 17 flip-flops"],
        ["t", "27", "T: tiempo, contado en ciclos",
         "Con los 1024 datos en un solo grupo y D = 10, una fase de medoides puede tomar 1024 · (1024 · 10 + 3) "
         "≈ 1,05 × 10⁷ ciclos, y 2²⁴ ≈ 1,68 × 10⁷ no deja margen para varias rondas. 2²⁷ − 1 = 134 217 727 "
         "(2,68 s) alcanza para unas 12 y tiene 9 dígitos, los que caben en la línea 2 de la LCD"],
        ["cnt", "25", "Contador de los lazos anidados",
         "{a (11), b (10), c (4)}: a es I, Q o U y llega a M = 1024 (11 bits); b es H o P, hasta 1023 (10 "
         "bits); c es R, hasta 10 (4 bits)"],
        ["aux", "14", "Auxiliar: tiene dos usos",
         "Es DIR, la dirección de la ROM, hasta 10 240 (14 bits); en los medoides es ULT, hasta 1023 (10 "
         "bits), y su bit 10 en 1 indica ULT = −1 (lista vacía)"],
        ["nk, nd", "4", "Número k (centros) y número D (dimensión)", "k ≤ 15 y D ≤ 10"],
        ["nm", "11", "Número m (datos)", "Para m = 1024 = 2¹⁰ del enunciado hacen falta 11 bits; la cabecera de 7 bits "
         "llena los 7 bajos y los 4 altos quedan en 0"],
        ["j", "4", "J: grupo en curso", "De 0 a 14"],
        ["acc", "24", "Acumulador (ACC)",
         "Costo máximo de un candidato: 1023 miembros × 10 coordenadas × 1023 ≈ 1,05 × 10⁷ < 2²⁴"],
        ["best", "24", "Mejor (MEJOR) distancia o costo", "El ancho de acc; MÁX = 2²⁴ − 1, todos los bits en 1"],
        ["win", "10", "Ganador (winner, GAN)", "Grupo (4 bits) en la asignación o índice de dato (10 bits) en el medoide"],
        ["h1, h2", "4", "H atrasado 1 y 2 ciclos", "Número de centro; acompaña a su distancia por la tubería"],
        ["v1", "1", "Válido, etapa 1: el término emitido entra a acc", "Un bit"],
        ["f1", "1", "First, etapa 1: primera coordenada, acc parte de 0", "Un bit"],
        ["l1, l2", "1", "Last, etapas 1 y 2: última coordenada; l2 = 1 es distancia completa", "Un bit"],
        ["cambio", "1", "CAMBIO: algún dato o centro cambió en la fase", "Un bit"],
        ["poda", "1", "PODA: el costo parcial ya no gana (se registra)", "Un bit"],
    ], [2.0, 2.2, 7.8, 10.8], tam=10)


def pseudoalgoritmo():
    subseccion("Pseudoalgoritmo", N_PLANTEAMIENTO)
    parrafo("Después se planteó el pseudoalgoritmo con el hardware disponible: los nombres son los de los "
            "registros del procesador, X, G, L y C son las memorias, y cada distancia se calcula con el único "
            "restador y el único acumulador.")
    figura("pseudoalgoritmo.png")
    parrafo("Como se observa, el algoritmo tiene siete bloques:")
    lista([
        "El **rectángulo rosa** es el procedimiento previo: pone FINAL y HAB en 0 y, cuando llega INICIO, pone T "
        "en 0, lee K, D y M de la posición 0 de la ROM y copia las coordenadas en la RAM X. Los primeros K datos "
        "quedan como centros (C[I] = I) y en su propio grupo (G[I] = I).",
        "El **rectángulo rojo** asigna cada dato al grupo más cercano. En la primera pasada empieza en I0 = K, "
        "porque los K primeros ya son centros, y en las siguientes en 0. Si algún G[I] cambia, pone CAMBIO = 1; "
        "si no cambió nada, sale.",
        "El **rectángulo azul** es la distancia Manhattan entre el dato I y el centro C[H], coordenada por "
        "coordenada; si es menor que MEJOR, H es el nuevo ganador.",
        "El **rectángulo verde** recorre los grupos J y elige el medoide de cada uno. Si el centro de algún grupo "
        "cambia, pone CAMBIO = 1; si ninguno cambió, sale.",
        "El **rectángulo amarillo** arma la lista L con los índices de los miembros del grupo J; ULT es la "
        "posición del último (−1 si el grupo está vacío).",
        "El **rectángulo café** calcula el costo del candidato L[U], la suma de sus distancias a los miembros "
        "L[P]. El lazo sigue mientras el candidato pueda ganar (GANA); así se hace la poda.",
        "El **rectángulo morado** escribe los centros en la RAM de salida, coordenada por coordenada, y termina "
        "con HAB = 0 y FINAL = 1.",
    ], N_RECTANGULOS)
    parrafo()
    parrafo("Las variables del pseudoalgoritmo representan lo siguiente:", seguir=True)
    tabla(["Variable", "Qué representa", "Por qué el nombre", "En el VHDL"], [
        ["FINAL", "1 cuando terminó el proceso", "Fin del proceso", "final"],
        ["HAB", "Habilitador general de la RAM de salida; mientras vale 1 se cuenta T", "HABilitador", "hab_ram"],
        ["INICIO", "Botón de inicio (pulso)", "Inicia el proceso", "inicio"],
        ["T", "Ciclos de reloj del proceso", "Tiempo", "t"],
        ["K", "Número de centros (grupos)", "La K de K-medoides (en la guía, l)", "nk"],
        ["D", "Dimensión: coordenadas por dato", "Dimensión", "nd"],
        ["M", "Número de datos", "La m de la guía", "nm"],
        ["ROM[DIR], DIR", "Palabra de la ROM y su dirección", "DIRección", "y; x = aux"],
        ["I", "Índice del dato x(i)", "La i de x(i) en la guía", "Campo a de cnt"],
        ["R", "Coordenada del dato, de 1 a D", "La r de la distancia Manhattan", "Campo c de cnt"],
        ["X[I,R]", "Coordenada R del dato I", "La x de los datos en la guía", "ram_x"],
        ["C[J]", "Índice del dato que es el centro del grupo J", "Centro, c(j) en la guía", "banco_c"],
        ["G[I]", "Grupo al que pertenece el dato I", "Grupo", "ram_g"],
        ["I0", "Primer dato que se asigna: K en la primera pasada y 0 después", "I inicial (I cero)",
         "Valor que se carga en el campo a de cnt"],
        ["CAMBIO", "1 si en la fase algún dato cambió de grupo o algún centro se movió", "Hubo cambio", "cambio"],
        ["H", "Centro con el que se compara el dato I", "Otra letra para no confundirlo con J, que recorre los "
         "grupos en los medoides", "Campo b de cnt"],
        ["ACC", "Distancia o costo parcial", "ACumulador", "acc"],
        ["MEJOR, MÁX", "Menor distancia o costo encontrado; MÁX es su valor inicial", "Mejor; MÁXimo", "best"],
        ["GAN", "Ganador: grupo más cercano o mejor candidato", "GANador", "win"],
        ["J", "Grupo que se procesa", "La j de c(j) en la guía", "j"],
        ["Q", "Dato que se revisa al armar la lista", "Otro índice de dato, porque I es el de la asignación",
         "Campo a de cnt"],
        ["L[ ], ULT", "Lista de los miembros del grupo J y posición del último (−1 si está vacía)", "Lista; ÚLTimo",
         "ram_l; aux"],
        ["U", "Posición en L del candidato a medoide L[U]", "Otro índice, porque M ya es el número de datos",
         "Campo a de cnt"],
        ["P", "Posición en L del miembro L[P] contra el que se mide el candidato", "Punto del grupo",
         "Campo b de cnt"],
        ["GANA", "ACC < MEJOR, o ACC = MEJOR si L[U] es el centro anterior C[J]", "El candidato todavía puede ganar",
         "menor (con es_ant)"],
        ["RAM[J,R]", "RAM de salida: coordenada R del centro J", "La RAM de la guía", "ram_salida"],
        ["SALIR", "Etiqueta: salta a escribir la salida", "Sale de los lazos", "Paso a S14"],
    ], [2.6, 8.6, 7.0, 4.6], tam=10)


def carta_asm():
    subseccion("Diagrama ASM", N_PLANTEAMIENTO, antes=True)
    parrafo("Posteriormente, se tradujo el pseudoalgoritmo al diagrama ASM. Por su tamaño, la carta se lee por "
            "columnas, de izquierda a derecha; las líneas que llegan al borde de una columna siguen en la "
            "columna siguiente.")
    carta_por_columnas("asm_kmedoides.png", 6, 2)
    parrafo("Cada caja rectangular (azul) es un estado con todas las operaciones que se hacen en él, los rombos "
            "(amarillos) son las decisiones (salidas 1 y 0) y las cajas redondeadas (verdes) son las salidas "
            "condicionales.")
    parrafo("El diagrama tiene 17 estados (S0 a S16). Como tiene cajas de salida condicional, describe una "
            "máquina de estados tipo Mealy: algunas asignaciones dependen de una decisión dentro del mismo "
            "estado. La relación con el pseudoalgoritmo es directa:")
    lista([
        "S0 a S4 son el bloque rosa: S0 espera INICIO; S1 y S2 leen la cabecera (K, D y M), y S3 y S4 copian una "
        "coordenada de la ROM cada dos ciclos, porque la ROM entrega el dato un ciclo después de recibir la "
        "dirección. En S4 también se guardan las semillas C[I] = I y G[I] = I.",
        "S5 y S6 son el bloque rojo y el azul: S5 emite una coordenada por ciclo de la distancia entre el dato I "
        "y el centro C[H] y, dos ciclos después, compara la distancia completa con MEJOR; S6 guarda el grupo "
        "ganador en G[I] y pasa al dato siguiente.",
        "S7 y S8 son el bloque amarillo: arman la lista L del grupo J, revisando un dato por ciclo.",
        "S9 a S12 son el bloque café: S9 inicia el costo del candidato L[U], S10 suma una distancia por ciclo y "
        "hace la poda, y S11 y S12 esperan el último término y comparan el costo con MEJOR.",
        "S13 cierra el bloque verde: guarda el medoide en C[J] y decide si sigue con el grupo siguiente (S7), si "
        "vuelve a asignar (S5) o si escribe la salida (S14).",
        "S14 a S16 son el bloque morado: S14 y S15 escriben una coordenada cada dos ciclos en la RAM de salida "
        "(WE_RAM = 1 en S15) y S16 pone FINAL = 1. Si llega otro INICIO, el proceso empieza de nuevo en S1.",
    ], N_ESTADOS)
    parrafo("Las salidas hacia afuera son de tipo Moore: HAB_RAM = 1 en todos los estados menos S0 y S16, "
            "LEER_ROM = 1 de S1 a S4, WE_RAM = 1 en S15 y FINAL = 1 en S16. T suma 1 en cada ciclo con "
            "HAB_RAM = 1, así cuenta desde la primera lectura de la ROM hasta la última escritura en la RAM.")
    parrafo("Además de las variables del pseudoalgoritmo, la carta usa estos nombres:", seguir=True)
    tabla(["Nombre en el ASM", "Qué representa", "En el VHDL"], [
        ["LEER_ROM", "Habilitador de lectura de la ROM", "leer_rom"],
        ["WE_RAM", "Escritura de la RAM de salida (write enable)", "we_ram"],
        ["AVANZA (I, R)", "R ← R + 1; si R = D, R ← 1 e I ← I + 1. Igual con (H, R) y (P, R)", "cnt ← sig (U3)"],
        ["GAN*", "Ganador contando la última distancia del dato, que termina de sumarse en S6", "win_now"],
        ["PODA", "GANA estuvo en 0 en el ciclo anterior", "poda"],
        ["MOVIÓ", "El grupo no está vacío y GAN ≠ C[J]: el centro cambió", "movio"],
        ["ESPERA", "Ciclo de espera: la memoria entrega el dato un ciclo después de la dirección", "s_cab1, s_lee1, s_md1, s_sal1"],
    ], [3.4, 13.4, 6.0], tam=10)
    parrafo("Y cada estado tiene en el VHDL un nombre corto de lo que hace:", seguir=True)
    tabla(["Estado", "Nombre en el VHDL", "Por qué el nombre"], [
        ["S0", "s0", "Estado inicial"],
        ["S1, S2", "s_cab1, s_cab2", "Cabecera de la ROM, ciclos 1 y 2"],
        ["S3, S4", "s_lee1, s_lee2", "Lee la ROM, ciclos 1 y 2"],
        ["S5, S6", "s_cer, s_cerf", "Centro más cercano y fin del cercano (guarda G[I])"],
        ["S7, S8", "s_lis, s_scan", "Lista vacía y recorrido (scan) de G"],
        ["S9", "s_mc0", "Medoide: costo del candidato en 0"],
        ["S10", "s_med", "Medoide: suma las distancias del candidato"],
        ["S11, S12", "s_md1, s_md2", "Medoide: etapas 1 y 2 de la tubería"],
        ["S13", "s_gf", "Grupo: fin (guarda C[J])"],
        ["S14, S15", "s_sal1, s_sal2", "Salida, ciclos 1 y 2"],
        ["S16", "s_fin", "Fin"],
    ], [2.6, 5.0, 10.0], tam=10)
    parrafo("Con esta representación en diagrama ASM es posible identificar las señales de estado. Sin embargo, "
            "no es posible deducir el tamaño ni las especificaciones de la palabra de control, pues el "
            "microprocesador dedicado se describe en alto nivel: no hay un diseño de camino de datos del cual "
            "deducir el tamaño y los campos de la palabra de control.")


def caja_gris():
    subseccion("Caja gris del microprocesador", N_PLANTEAMIENTO, antes=True)
    parrafo("La caja gris del microprocesador queda de la siguiente manera", seguir=True)
    figura("uc_cd.png", ancho=17.0)
    parrafo("En el diagrama se puede apreciar que para la unidad de control (UC) las entradas son:")
    lista(["inicio (1 bit)",
           "Señales de estado (a_es_m, b_es_k, c_es_d, c_es_1, a_es_n, b_es_n, g_es_j, g_q ≠ win_now, vacio, "
           "jmas_es_k, menor, poda, l2, cambio, movio) (15 bits)",
           "clk y rst"], N_UC_ENTRADAS)
    parrafo("y las salidas:")
    lista(["hab_ram, leer_rom, we_ram y final (4 bits)",
           "Palabra de control (bits desconocidos)"], N_UC_SALIDAS)
    parrafo("Para el camino de datos (CD) las entradas son la palabra de control (bits desconocidos), y(17:0), "
            "clk y rst, y las salidas son x(13:0), dir_ram(7:0), datos_ram(9:0), t_ciclos(26:0), num_k(3:0), "
            "num_d(3:0) y las 15 señales de estado. Por dentro, el camino de datos tiene las memorias, las "
            "cinco unidades U1 a U5, el acumulador y el comparador de la sección 1:")
    figura("caja_gris.png", alto=11.5)
    parrafo("Todas las señales de estado son de 1 bit, porque cada una responde una pregunta de sí o no:",
            seguir=True)
    tabla(["Señal", "Pregunta en el ASM", "Por qué el nombre", "Estados que la usan"], [
        ["inicio", "INICIO (entrada externa)", "Entrada de inicio", "S0, S16"],
        ["a_es_m", "I = M, Q = M", "El campo a de cnt es m", "S3, S5, S8"],
        ["c_es_1", "R = 1", "El campo c es 1", "S4"],
        ["l2", "DISTANCIA COMPLETA", "Last, etapa 2: la última coordenada ya entró a acc", "S5"],
        ["menor", "ACC < MEJOR, GANA", "Salida del comparador «menor que»", "S5, S10, S12"],
        ["b_es_k", "H = K", "El campo b es k", "S5"],
        ["cambio", "CAMBIO = 0", "El registro cambio", "S5, S13"],
        ["g_q ≠ win_now", "GAN* ≠ G[I]", "Lo leído de G (q) es distinto del ganador de ahora", "S6"],
        ["g_es_j", "G[Q] = J", "Lo leído de G es j", "S8"],
        ["vacio", "ULT = −1", "La lista está vacía", "S9, S13"],
        ["poda", "PODA", "El registro poda", "S10"],
        ["c_es_d", "R = D", "El campo c es d", "S10, S15"],
        ["b_es_n", "P = ULT", "El campo b llega al último de los n miembros (n − 1)", "S10"],
        ["a_es_n", "U = ULT", "El campo a llega al último de los n miembros (n − 1)", "S10, S12"],
        ["movio", "MOVIÓ", "El centro del grupo se movió", "S13"],
        ["jmas_es_k", "J + 1 = K", "j más 1 es k", "S13, S15"],
    ], [3.4, 4.8, 10.4, 3.6], tam=10)
    parrafo("Las señales internas del camino de datos conectan las unidades funcionales y las memorias. Los nombres "
            "de las memorias siguen los puertos del modelo de RAM de clase (data, q, we, add, wr_add, rd_add):",
            seguir=True)
    tabla(["Señal", "Bits", "Qué es y por qué el nombre", "Por qué ese tamaño"], [
        ["t_mas", "27", "t + 1 (U1): «t más uno»", "El ancho de t"],
        ["op2, aux_mas", "14", "Operando de U2 (aux, o j con ceros adelante) y su resultado «aux más uno»", "El ancho de aux"],
        ["masc", "25", "Máscara de U3: unos en los campos de cnt que llegaron a su límite", "El ancho de cnt"],
        ["cnt_mas", "25", "(cnt or masc) + 1 (U3)", "El ancho de cnt"],
        ["sig", "25", "Valor siguiente de cnt: cnt_mas con el bit 0 en 1 cuando R vuelve a empezar, porque R va de 1 a D",
         "El ancho de cnt"],
        ["dif", "11", "Diferencia X[A] − X[B] (U4)", "De −1023 a 1023"],
        ["mag", "10", "Magnitud: dif xor su signo; |dif| = mag + signo", "La diferencia sin el bit de signo"],
        ["base", "24", "Lo que se suma a |dif|: 0 en la primera coordenada (f1 = 1), si no acc", "El ancho de acc"],
        ["suma_ext", "25", "Suma extendida (U5): (base & 1) + (mag & signo); el bit 0 mete el signo como acarreo",
         "24 bits más el bit del acarreo"],
        ["suma", "24", "suma_ext sin el bit 0: base + |dif|", "El ancho de acc"],
        ["es_ant", "1", "«Es el anterior»: L[U] es el centro anterior C[J]; desempata a su favor", "Un bit"],
        ["win_now", "4", "Ganador de ahora (GAN*): h2 si la última distancia es menor, si no win", "Número de grupo"],
        ["salto, mc, mb", "1", "Saltar al siguiente valor del campo a; máscara del campo c y del campo b", "Un bit"],
        ["medoide, hab", "1", "1 en los estados S9 a S13; habilitador interno (= hab_ram)", "Un bit"],
        ["xa_add, xb_add", "14", "Dirección (address) de los puertos A y B de X", "{índice de dato (10), r (4)}"],
        ["qa, qb", "10", "Dato leído (q) de los puertos A y B de X", "Una coordenada"],
        ["la_add, lb_add", "10", "Direcciones de los puertos A y B de L", "Posición en la lista, de 0 a 1023"],
        ["l_qa, l_qb", "10", "Datos leídos de L", "Índice de dato"],
        ["g_add", "10", "Dirección de G (se escribe y se lee en la misma)", "Índice de dato"],
        ["g_data, g_q", "4", "Dato que se escribe en G y dato leído", "Número de grupo"],
        ["c_rd, c_wr", "4", "Direcciones de lectura (read) y escritura (write) de C", "Número de grupo"],
        ["c_data, c_q", "10", "Dato que se escribe en C y dato leído", "Índice de dato"],
        ["x_we, l_we, g_we, c_we", "1", "Escritura (write enable) de X, L, G y C", "Un bit"],
    ], [4.0, 1.4, 11.2, 6.2], tam=10)


def unidad_control():
    subseccion("Unidad de control", N_PLANTEAMIENTO)
    parrafo("La UC estimada del microprocesador diseñado es la siguiente:", seguir=True)
    figura("uc_kmedoides.png", ancho=20.0)
    parrafo("Como se puede observar en el diagrama, el registro de estado es de 5 bits, porque guarda 17 estados, "
            "y con 5 bits podemos representar hasta 32.")
    parrafo("La ROM de entrada, la cual determina el próximo estado, recibe el estado actual, codificado en 5 bits "
            "(realimentación), y las condiciones que cambian el estado siguiente: inicio, a_es_m, b_es_k, cambio, "
            "vacio, poda, c_es_d, b_es_n, a_es_n, jmas_es_k y movio. Las señales c_es_1, l2, menor, g_es_j y "
            "g_q ≠ win_now no cambian el estado siguiente; solo eligen salidas condicionales (por ejemplo, en S5 "
            "la decisión ACC < MEJOR solo actualiza MEJOR y GAN). En total la ROM recibe 16 bits de dirección (5 "
            "del estado y 11 de condiciones) y entrega el próximo estado en 5 bits, así que su dimensión teórica "
            "es de 2¹⁶ × 5, es decir, una ROM de 65 536 × 5 bits.")
    parrafo("La ROM de salida, que determina las señales de control para el camino de datos, al ser un modelamiento "
            "de una máquina de estados de tipo Mealy, necesita el estado actual (5 bits) y también las 16 "
            "condiciones de las que dependen las salidas condicionales (inicio y las 15 señales de estado), es "
            "decir, 21 bits de dirección. Su salida es la palabra de control, cuyo número de bits es "
            "desconocido, más hab_ram, leer_rom, we_ram y final. Por tanto, su dimensión es de 2²¹ × (XX + 4), es "
            "decir, una ROM de 2 097 152 × (XX + 4) bits.")


def visualizador():
    subseccion("Bloque de visualización para la Spartan-3A/3AN", N_PLANTEAMIENTO, antes=True)
    parrafo("La tarjeta Spartan-3A/3AN Starter Kit tiene una pantalla LCD de 2 líneas por 16 caracteres con un "
            "controlador compatible con el HD44780. Se maneja con un bus de 8 bits (LCD_DB) y las señales E, RS "
            "y RW: cada orden o carácter se escribe poniendo el dato en el bus y dando un pulso en E. El "
            "visualizador no participa en el cálculo; cuando el procesador termina (hab_ram = 0) pone la "
            "dirección de la RAM de salida y lee la coordenada elegida.")
    parrafo("En la línea 1 se muestra el centro elegido con SW3..SW0, la coordenada ~r~ (BTN_EAST pasa a la "
            "siguiente, de 1 a ~D~) y su valor con signo, por ejemplo C00 x01 = -399. En la línea 2 se muestra "
            "el número de ciclos, por ejemplo T=000013473.")
    parrafo("Para la conversión a decimal se usó el algoritmo XS3 (sumar 3 y correr): parte del registro "
            "decimal en cero y, en cada iteración, a cada dígito BCD mayor que 4 se le suma 3 "
            "y los dos registros se corren a la izquierda, entrando un bit del binario por la derecha. Un solo "
            "convertidor de 32 iteraciones convierte |coordenada| al empezar la línea 1 y T al empezar la línea "
            "2. El valor absoluto de la coordenada se obtiene sin sumador: se invierten los bits que están por "
            "encima del primer 1. Tampoco hay divisor de frecuencia: el contador CONT trabaja con el mismo reloj "
            "de 50 MHz y marca 2²⁰ ciclos (21 ms) en el arranque y 2¹¹ ciclos (41 µs) en cada escritura, con E "
            "en alto en los ciclos 16 a 31 (320 ns).", seguir=True)
    figura("pseudo_visualizador.png")
    lista([
        "El **rectángulo rosa** es el arranque de la LCD: espera 21 ms y escribe las siete órdenes 38h, 38h, "
        "38h, 38h, 06h, 0Ch y 01h (bus de 8 bits y 2 líneas, avance a la derecha, pantalla encendida, borrar).",
        "El **rectángulo rojo** refresca la pantalla sin parar: por cada línea carga el número (|coordenada| o "
        "T), escribe la dirección de la línea (80h o C0h) y luego sus 16 caracteres.",
        "El **rectángulo verde** es el método XS3: 32 iteraciones de sumar 3 a los dígitos mayores que 4 y "
        "correr.",
        "El **rectángulo azul** es la escritura de una orden o un carácter en la LCD, con el pulso E y su tiempo "
        "de espera.",
        "El **rectángulo morado** es lo que pasa en todo momento: J sale de los switches, BTN_EAST avanza R de 1 "
        "a D, y define los 16 caracteres de cada línea.",
    ], N_VISUALIZADOR)
    parrafo("Las variables de este pseudoalgoritmo representan lo siguiente:", seguir=True)
    tabla(["Variable", "Qué representa", "Por qué el nombre", "En el VHDL"], [
        ["E", "Pulso de habilitación de la LCD", "Pin E (Enable) de la LCD", "lcd_e (registro e_i)"],
        ["RS, LCD_RS", "0 = orden, 1 = carácter", "Pin RS (Register Select)", "lcd_rs"],
        ["LCD_DB", "Bus de datos de la LCD", "Pines DB (Data Bus)", "lcd_db"],
        ["CONT", "Tiempo dentro de la espera o de la escritura", "CONTador", "cont"],
        ["FIN", "Duración: 2²⁰ ciclos en el arranque y 2¹¹ en el refresco", "Fin de la escritura", "fin"],
        ["N", "Número de la orden (0 a 6) y luego la posición {LÍNEA, COL}", "Número", "n"],
        ["ORDEN[N]", "Las 7 órdenes de arranque de la LCD", "Orden de configuración", "orden"],
        ["ESCRIBIR(DATO, RS)", "Pone DATO en LCD_DB y RS y da el pulso E", "Escribe en la LCD", "Estados S1, S2 y S3"],
        ["LÍNEA, COL", "Línea (0 o 1) y columna (0 a 15) de la LCD", "Línea; COLumna", "n(4); col = n(3:0)"],
        ["BIN", "Número que se convierte a decimal", "BINario", "bin"],
        ["NEG", "1 si la coordenada es negativa", "NEGativo", "neg"],
        ["BCD, DIGITO", "Número en decimal (9 dígitos de 4 bits) y cada uno de sus dígitos", "Binary Coded Decimal",
         "bcd; entradas de ajuste_bcd"],
        ["CARACTER(LÍNEA, COL)", "Código ASCII del carácter de esa posición", "Carácter", "car (c1 y c2)"],
        ["J", "Centro que se muestra (SW3..SW0)", "La J del procesador", "grupo"],
        ["R, SIGUIENTE", "Coordenada que se muestra y pulso de BTN_EAST que la avanza", "La R del procesador; "
         "coordenada siguiente", "r; siguiente"],
        ["RAM[J,R], T, D", "Coordenada leída de la RAM de salida, ciclos del proceso y dimensión", "Igual que en el procesador",
         "dato; t_ciclos; num_d"],
    ], [3.8, 8.4, 5.4, 5.2], tam=10)
    parrafo("Ahora, traducimos el pseudoalgoritmo del visualizador al ASM", seguir=True)
    carta_por_columnas("asm_visualizador.png", 2, 2)
    parrafo("Como se puede observar, el ASM del visualizador tiene 4 estados: S0 espera el arranque, S1 escribe "
            "las órdenes, S2 escribe la dirección de la línea y, en sus primeros 32 ciclos, convierte el número a "
            "decimal, y S3 escribe los caracteres. También es de tipo Mealy, por sus salidas condicionales. Al "
            "terminar la línea 2 vuelve a la línea 1, así la pantalla sigue a los switches y al botón.",
            seguir=True)
    tabla(["Señal", "Pregunta en el ASM", "Estado"], [
        ["fin", "CONT = 2²⁰ (S0, S1) o CONT = 2¹¹ (S2, S3)", "S0, S1, S2, S3"],
        ["n(2:0) = 6", "N = 6", "S1"],
        ["cont(11:5) = 0", "CONT < 32", "S2"],
        ["n(3:0) = 15", "COL = 15", "S3"],
        ["n(4)", "LÍNEA = 1", "S3"],
    ], [4.0, 8.0, 4.0])
    parrafo("Ahora, suponemos la unidad de control:", seguir=True)
    figura("uc_visualizador.png", ancho=20.0)
    parrafo("Igual que en el procesador, el ASM permite identificar las señales de estado, pero no el tamaño de la "
            "palabra de control. La UC del visualizador tiene un registro de estado de 2 bits (4 estados), una "
            "ROM de entrada de 2⁵ × 2 = 32 × 2 bits (el estado y las condiciones fin, N = 6 y COL = 15) y una ROM "
            "de salida de 2⁷ × XX = 128 × XX bits (el estado y las 5 condiciones). Las unidades del visualizador "
            "son propias: los contadores CONT (21 bits), N (5 bits) y R (4 bits), y la tabla ajuste_bcd, que no "
            "es un sumador; no comparte los sumadores del procesador.")
    parrafo("Las señales del visualizador, el porqué de su nombre y de su tamaño:", seguir=True)
    tabla(["Señal", "Bits", "Por qué el nombre", "Por qué ese tamaño"], [
        ["st", "4 estados", "Estado: s_espera, s_orden, s_dir (dirección de la línea) y s_car (carácter)",
         "Bastan 2 bits; XST usó one-hot (4 flip-flops)"],
        ["cont", "21", "Contador de tiempo", "La espera más larga es de 2²⁰ ciclos (21 ms): el bit 20 marca el fin"],
        ["n", "5", "Número de orden o posición", "2 líneas × 16 columnas = 32 posiciones; las órdenes 0 a 6 usan n(2:0)"],
        ["r", "4", "Coordenada que se muestra", "De 1 a D ≤ 10"],
        ["bin", "32", "Binario que se convierte",
         "T tiene 27 bits y se completa a 32 para hacer 32 desplazamientos, que se cuentan con cont(11:5) = 0 "
         "(cont < 32) sin comparador"],
        ["bcd, adj", "36", "BCD y BCD ajustado (+3 a los dígitos mayores que 4)",
         "9 dígitos × 4 bits: T llega a 134 217 727, que tiene 9 dígitos"],
        ["neg", "1", "Coordenada negativa", "Un bit"],
        ["e_i", "1", "E interno: el pulso E sale de un registro, sin glitches", "Un bit"],
        ["pre, mag", "10", "Prefijo (1 en los bits por encima del primer 1) y magnitud |coordenada|", "El ancho de la coordenada"],
        ["col", "4", "Columna", "16 columnas"],
        ["v, u", "4", "Valor de dos dígitos (j o r) y su dígito de unidades", "j ≤ 15 y r ≤ 10"],
        ["dig", "4", "Dígito de T que va en esa columna", "Un dígito BCD"],
        ["c1, c2, car, orden", "8", "Carácter de la línea 1, de la línea 2, el que se escribe y la orden",
         "Código ASCII de 8 bits, el ancho del bus de la LCD"],
        ["pulso, fin, carga, linea2, n_cero, n_mas", "1",
         "E en los ciclos 16 a 31; fin de la escritura; cargar el número al empezar la línea; la línea que sigue "
         "es la 2; N ← 0; N ← N + 1", "Un bit"],
    ], [5.0, 1.8, 9.0, 7.0], tam=10)


def sistema():
    subseccion("Caja gris de la implementación completa para la Spartan-3A/3AN", N_PLANTEAMIENTO, antes=True)
    parrafo("El sistema completo tiene cinco bloques, conectados en la entidad top_kmedoides:", seguir=True)
    figura("sistema.png", alto=12.5)
    parrafo("Los bloques que se pueden observar son los siguientes:")
    lista([
        "**antirrebote:** muestrea BTN_NORTH y BTN_EAST cada 2¹⁹ ciclos (10,5 ms) con un contador libre y "
        "entrega un pulso de un ciclo por pulsación. Todo el diseño trabaja con el mismo reloj.",
        "**rom_datos:** ROM de prueba de 1024 × 15 bits con lectura síncrona; tiene el juego «separados» (64 "
        "datos, D = 8, k = 4).",
        "**kmedoides:** el microprocesador dedicado.",
        "**ram_salida:** RAM de 256 × 10 bits con un solo bus de datos de entrada/salida y un bus de "
        "direcciones. La dirección la pone el procesador mientras hab_ram = 1 y el visualizador cuando "
        "hab_ram = 0 (MUX).",
        "**visualizador_lcd:** el ASM de la LCD de la sección 6.",
    ], N_BLOQUES)
    tabla(["Archivo", "Contenido", "Librería"], [
        ["top_kmedoides.vhd", "Tope: conecta los bloques (port map) y el MUX de la dirección de la RAM",
         "std_logic_1164"],
        ["kmedoides.vhd", "ASM del procesador (un process con case st), U1 a U5 y las memorias X, G, L y C",
         "std_logic_unsigned"],
        ["ram_x.vhd, ram_g.vhd, ram_l.vhd", "RAM bipuerto con el modelo del curso y lectura síncrona",
         "std_logic_unsigned"],
        ["banco_c.vhd", "Banco de registros C, lectura asíncrona", "std_logic_unsigned"],
        ["ram_salida.vhd", "RAM de salida con bus de datos inout", "std_logic_unsigned"],
        ["rom_datos.vhd", "ROM de prueba (la genera modelo/generar_rom_vhdl.py)", "std_logic_unsigned"],
        ["visualizador_lcd.vhd", "ASM de la LCD y convertidor XS3", "std_logic_unsigned"],
        ["ajuste_bcd.vhd", "Paso de XS3: suma 3 si el dígito es mayor que 4 (tabla)", "std_logic_1164"],
        ["antirrebote.vhd", "Antirrebote de BTN_NORTH y BTN_EAST", "std_logic_unsigned"],
        ["kmedoides.ucf", "Pines y restricción del reloj (PERIOD = 20 ns)", "—"],
    ], [6.2, 10.6, 4.2])
    parrafo("Las señales del tope y del antirrebote son las siguientes:", seguir=True)
    tabla(["Señal", "Bits", "Por qué el nombre", "Por qué ese tamaño"], [
        ["CLK_50MHZ, BTN_SOUTH, BTN_NORTH, BTN_EAST, SW, LED, LCD_E, LCD_RS, LCD_RW, LCD_DB", "—",
         "Los nombres de la tarjeta en el manual UG334; el archivo .ucf usa los mismos", "Los de la tabla de pines"],
        ["rst", "1", "Reset (es BTN_SOUTH)", "Un bit"],
        ["pulsos", "2", "Salida del antirrebote: pulsos(0) = inicio y pulsos(1) = siguiente", "Un bit por botón"],
        ["dir_p, dir_v, dir", "8", "Dirección de la RAM que pone el procesador (p), la del visualizador (v) y la que "
         "sale del MUX", "{j (4), r (4)}"],
        ["x, y, leer_rom, hab_ram, we_ram, datos_ram, final, t_ciclos, num_k, num_d", "—",
         "Los mismos nombres de los puertos del procesador", "Los mismos tamaños"],
        ["cuenta (antirrebote)", "19", "Cuenta del tiempo entre muestras",
         "2¹⁹ ciclos = 10,5 ms, más largo que el rebote del botón"],
        ["m1, m2, m3 (antirrebote)", "2", "Muestra 1, muestra 2 y m2 atrasada un ciclo; pulso = m2 and not m3",
         "Un bit por botón"],
    ], [7.6, 1.4, 8.4, 5.4], tam=10)


def _num(v):
    return str(v).replace("-", "−")


def _coords(p):
    return ", ".join(_num(v) for v in p)


# Ciclos de cada candidato del grupo 0 en el ejemplo (s_mc0 + s_med + s_md1 + s_md2), medidos con GHDL en el
# estado st de kmedoides. Los dos primeros se calculan completos (n·D + 3 = 131); los demás se podan.
CICLOS_CANDIDATO = [131, 131, 123, 123, 122, 120, 117, 127, 124, 123, 123, 122, 120, 117, 127, 124]


def ejemplo_rom(num=N_RESULTADOS):
    """Ejemplo con la ROM de la tarjeta (juego «separados»): datos, pasos del procesador y resultado."""
    X, k = juegos_documento()["separados"]
    m, D = len(X), len(X[0])
    C, G, rondas = kmedoides(X, k)
    assert (m, D, k) == (64, 8, 4) and C == [4, 5, 6, 7] and rondas == 1
    assert all(X[i][r] == -400 + 250 * (i % 4) + ((i // 4 + r) % 7) for i in range(m) for r in range(D))
    assert G == [i % 4 for i in range(m)]           # la asignación inicial ya es la final
    rom = codificar_rom(X, k)

    def palabra(d):
        b = format(rom[d], "015b")
        return b[:4] + " " + b[4:8] + " " + b[8:] if d == 0 else b[:5] + " " + b[5:]

    def contenido(d):
        i, r = divmod(d - 1, D)
        return "X[{}, {}] = {}".format(i, r + 1, _num(X[i][r]))

    subseccion("Ejemplo con la ROM de la tarjeta", num)
    parrafo("Para mostrar el procedimiento completo se sigue el juego de datos que trae la ROM de la tarjeta "
            "(rom_datos.vhd, juego «separados»): m = 64 datos de D = 8 coordenadas que se agrupan en k = 4 grupos. "
            "La ROM tiene 1 + m·D = 513 palabras de 15 bits: la cabecera y las 512 coordenadas en complemento a "
            "dos, dato por dato.", justificar=True, seguir=True)
    filas = [["0", palabra(0), "Cabecera: k = 0100 = 4, D = 1000 = 8, m = 1000000 = 64"]]
    for d in (1, 2, None, 8, 9, None, 512):
        filas.append(["…", "…", "…"] if d is None else [str(d), palabra(d), contenido(d)])
    tabla(["Dirección", "Palabra (15 bits)", "Contenido"], filas, [3.0, 6.4, 11.0], tam=10)
    parrafo("Cada coordenada vale X[I, R] = −400 + 250·(I mod 4) + ((⌊I/4⌋ + R − 1) mod 7), con I = 0 … 63 y "
            "R = 1 … 8. Así los datos forman cuatro nubes separadas 250 unidades: los datos 0, 4, 8, … quedan "
            "cerca de −400; los 1, 5, 9, … cerca de −150; los 2, 6, 10, … cerca de 100, y los 3, 7, 11, … cerca "
            "de 350. Dentro de una nube cada coordenada cambia a lo sumo 6 unidades, por eso se espera un centro "
            "en cada nube.", justificar=True)

    parrafo("El procesador sigue estos pasos (los estados son los de la carta ASM):", seguir=True)
    tabla(["Paso", "Estados", "Qué hace", "Qué se obtiene", "Ciclos"], [
        ["1. Cabecera", "s_cab1, s_cab2", "Lee la palabra 0 de la ROM", "k = 4, D = 8, m = 64", "2"],
        ["2. Carga", "s_lee1, s_lee2", "Copia las 512 coordenadas en la RAM X, dos ciclos por palabra",
         "X[0] … X[63] en la RAM X", "2·m·D + 1 = 1025"],
        ["3. Semillas y asignación", "s_cer, s_cerf", "Toma como centros los primeros k datos, C[0..3] = 0, 1, "
         "2, 3, y busca el centro más cercano de los datos 4 … 63", "G[I] = I mod 4: 16 datos por grupo",
         "(m − k)(k·D + 2) + 1 = 2041"],
        ["4. Medoides", "s_lis a s_gf", "Arma la lista L de cada grupo y calcula el costo de cada candidato",
         "C[0..3] = 4, 5, 6, 7; CAMBIO = 1", "4 × 2041 = 8164"],
        ["5. Reasignación", "s_cer, s_cerf", "Busca otra vez el centro más cercano de los 64 datos",
         "Ningún G[I] cambia: CAMBIO = 0", "m(k·D + 2) + 1 = 2177"],
        ["6. Salida", "s_sal1, s_sal2", "Escribe las k·D = 32 coordenadas de los centros en la RAM de salida",
         "RAM[J, R] = X[C[J], R]; final = 1", "2·k·D = 64"],
        ["**Total**", "", "", "Un centro en cada nube, con una sola ronda de medoides", "**T = 13 473**"],
    ], [3.6, 2.9, 7.4, 5.4, 3.6], tam=10)

    G0 = list(range(k)) + [min(range(k), key=lambda h: (man(X, i, h), h)) for i in range(k, m)]
    suma = " + ".join(str(abs(a - b)) for a, b in zip(X[4], X[0]))
    parrafo("**Paso 3.** Las semillas son los cuatro primeros datos, uno de cada nube. La distancia es la suma de "
            "las diferencias absolutas de las 8 coordenadas; por ejemplo, d(X[4], X[0]) = {} = {}. Cada dato queda "
            "en el grupo del centro más cercano:".format(suma, man(X, 4, 0)), justificar=True, seguir=True)
    filas = []
    for i in list(range(8)) + [None, m - 1]:
        if i is None:
            filas.append(["…"] * 7)
        elif i < k:
            filas.append(["X[{}]".format(i), _coords(X[i])] + ["—"] * k + ["{} (semilla)".format(i)])
        else:
            filas.append(["X[{}]".format(i), _coords(X[i])] + [str(man(X, i, c)) for c in range(k)] + [str(G0[i])])
    tabla(["Dato", "Coordenadas R = 1 … 8", "d a X[0]", "d a X[1]", "d a X[2]", "d a X[3]", "G[I]"], filas,
          [1.8, 9.0, 2.2, 2.2, 2.2, 2.2, 2.8], tam=10)

    miembros = [p for p in range(m) if G0[p] == 0]
    costos = [sum(man(X, p, q) for q in miembros) for p in miembros]
    assert len(CICLOS_CANDIDATO) == len(miembros) and 66 + sum(CICLOS_CANDIDATO) + 1 == 2041
    assert min(costos) == costos[1] == 269 and costos.count(269) == 3
    parrafo("**Paso 4.** En cada grupo se arma la lista L de sus 16 miembros y se calcula el costo de cada "
            "candidato L[U]: la suma de sus distancias a los miembros del grupo. Para el grupo 0, "
            "L = 0, 4, 8, …, 60:", justificar=True, seguir=True)
    tabla(["Candidato"] + ["X[{}]".format(p) for p in miembros],
          [["Costo"] + costos, ["Ciclos"] + CICLOS_CANDIDATO], [2.5] + [1.27] * 16, tam=9)
    parrafo("Gana X[4] con 269. X[32] y X[60] también suman 269, pero un empate solo lo gana el centro anterior "
            "C[J], así que no cambian el ganador. X[0] y X[4] se calculan completos (16 × 8 = 128 términos, 131 "
            "ciclos); los demás se podan cuando el costo parcial llega a 269, por eso el grupo tarda 2041 ciclos y "
            "no 2163. Los otros tres grupos son la misma nube corrida 250 unidades: dan los mismos costos y ganan "
            "X[5], X[6] y X[7]. Como los centros cambiaron, CAMBIO = 1 y se vuelve a asignar.", justificar=True)

    parrafo("**Paso 5.** Con los centros nuevos cada dato sigue en su nube; por ejemplo, d(X[0], X[4]) = {} y "
            "d(X[0], X[5]) = {}. Ningún G[I] cambia, CAMBIO = 0 y el procesador pasa a la salida sin otra ronda "
            "de medoides.".format(man(X, 0, 4), man(X, 0, 5)), justificar=True)

    parrafo("**Paso 6 y resultado.** Los 32 valores se escriben en la RAM de salida, en la dirección "
            "{J, R} = 16·J + R:", justificar=True, seguir=True)
    tabla(["Grupo J", "Centro C[J]", "Direcciones", "RAM[J, R], R = 1 … 8"],
          [[str(j), "X[{}]".format(c), "{:X}1h … {:X}8h".format(j, j), _coords(X[c])] for j, c in enumerate(C)],
          [2.6, 3.2, 3.8, 11.0], tam=10)
    parrafo("Por ejemplo, la dirección 01h guarda {}, que es {} en complemento a dos. Al terminar, final = 1 y "
            "T = 13 473 ciclos, 0,27 ms a 50 MHz. El 61 % de ese tiempo se va en los medoides, el 31 % en las dos "
            "asignaciones y el 8 % en leer la ROM; sin la poda serían 13 961 ciclos. La prueba en la tarjeta "
            "muestra este resultado en la LCD.".format(format(X[4][0] & 0x3FF, "010b"), _num(X[4][0])),
            justificar=True)


def resultados():
    seccion("Resultados en ISE", nueva_pagina=True)
    subseccion("Caja negra del procesador (top_kmedoides)", N_RESULTADOS)
    parrafo("La caja negra generada por ISE debe tener los mismos puertos de la caja negra planteada: CLK_50MHZ, "
            "BTN_SOUTH, BTN_NORTH, BTN_EAST y SW[3:0] como entradas, y LED[7:0], LCD_E, LCD_RS, LCD_RW y "
            "LCD_DB[7:0] como salidas.", seguir=True)
    espacio("Captura de View RTL Schematic: símbolo de top_kmedoides con sus puertos.", alto=8.0, ancho=13.0)

    subseccion("Caja gris del procesador (kmedoides)", N_RESULTADOS)
    parrafo("El esquema RTL completo del procesador es demasiado grande. Por eso la siguiente tabla lista sus "
            "bloques según el reporte de síntesis de XST, con el diseño completo sintetizado para el "
            "xc3s700an-5-fgg484 y Optimization Goal = Area.", seguir=True)
    espacio("Captura del esquema RTL de top_kmedoides con sus bloques (botones, rom, procesador, ram y pantalla).",
            alto=9.0, ancho=20.0)
    tabla(["Bloque", "Tamaño", "Línea del VHDL", "Uso"], [
        ["RAM X (ram_x)", "16 384 × 10 bipuerto, 10 RAMB16", "141", "Coordenadas {i, r}"],
        ["RAM G (ram_g)", "1024 × 4, 1 RAMB16", "144", "Grupo de cada dato"],
        ["RAM L (ram_l)", "1024 × 10 bipuerto, 1 RAMB16", "147", "Miembros del grupo J"],
        ["Banco C (banco_c)", "16 × 10, RAM distribuida (20 LUT)", "150", "Medoide de cada grupo"],
        ["U1, sumador", "27 bits", "182", "T + 1"],
        ["U2, sumador", "14 bits", "184", "aux + 1 o j + 1"],
        ["U3, sumador", "25 bits", "185", "(cnt or masc) + 1"],
        ["U4, restador", "11 bits", "187", "X[A] − X[B]"],
        ["U5, sumador", "25 bits (24 y el acarreo)", "190", "acc + |dif|"],
        ["Comparador menor", "25 bits", "205", "acc < mejor, con es_ant"],
        ["Comparadores de igualdad", "11, 10 y 4 bits (10 en total)", "194 a 207, 303",
         "Señales de estado (a_es_m, b_es_k, c_es_d, …)"],
        ["Registros", "161 flip-flops", "—", "Camino de datos; XST quita aux_11 … aux_13"],
        ["FSM_0 (st)", "17 estados, one-hot (17 flip-flops)", "217", "Unidad de control"],
        ["ROM de datos (rom_datos)", "1024 × 15, 1 RAMB16", "top: 107", "Cabecera y coordenadas"],
        ["RAM de salida (ram_salida)", "256 × 10, 1 RAMB16", "top: 118", "Centros {j, r}"],
    ], [5.4, 6.8, 3.2, 7.4], tam=10)
    parrafo("El reporte confirma la ruta de datos del ASM: XST encontró 5 sumadores/restadores (un restador de "
            "11 bits, un sumador de 14, dos de 25 y uno de 27), que son U4, U2, U3, U5 y U1, así que se cumple el "
            "máximo de cinco. Cada operación está escrita una sola vez como señal concurrente y los estados solo "
            "toman su resultado; si se escribiera x <= x + 1 en cada estado, XST pondría un sumador por línea.")
    parrafo("El reporte de síntesis de XST reconoció la unidad de control como una FSM (FSM_0, señal st) con 17 "
            "estados, 35 transiciones, 11 entradas y 20 salidas. Usa el reloj clk por flanco de subida y el reset "
            "asíncrono rst, que lleva a s0. Las 11 entradas son inicio y las diez señales de estado que deciden "
            "el estado siguiente (la ROM de entrada de la sección 5):")
    lista(["a_es_m: I = M o Q = M (s_lee1, s_cer y s_scan)",
           "b_es_k: H = K (s_cer)",
           "cambio: CAMBIO = 0 (s_cer y s_gf)",
           "vacio: ULT = −1 (s_mc0)",
           "poda: PODA (s_med)",
           "c_es_d: R = D (s_med y s_sal2)",
           "b_es_n: P = ULT (s_med)",
           "a_es_n: U = ULT (s_med y s_md2)",
           "jmas_es_k: J + 1 = K (s_gf y s_sal2)",
           "movio: MOVIÓ (s_gf)"], N_FSM)
    espacios_pareja("Captura del esquema RTL de la FSM del procesador (FSM_0, señal st).",
                    "Captura del símbolo de la FSM (FSM_0) en el esquema RTL.", alto=7.5, ancho=10.5)
    parrafo("Como se puede observar en la síntesis, aparecen 17 flip-flops (FFd1 a FFd17, uno por estado): en la "
            "optimización el reporte dice Optimizing FSM <procesador/st/FSM> on signal <st[1:17]> with one-hot "
            "encoding. Con la codificación automática XST eligió one-hot, que usa 17 flip-flops en vez de los 5 "
            "de la UC de la sección 5, pero simplifica la lógica de cada transición y de cada salida. En el "
            "visualizador XST también usó one-hot para sus 4 estados (registro st de 4 bits).")

    subseccion("Estadísticas ISE", N_RESULTADOS, antes=True)
    tabla(["Parámetro", "Usado", "Disponible", "Porcentaje de uso"], [
        ["Slices ocupados", "446", "5 888", "7,6 %"],
        ["Slice Flip Flops", "297", "11 776", "2,5 %"],
        ["LUT de 4 entradas (lógica)", "789", "11 776", "6,7 %"],
        ["LUT en total (con route-thru y RAM distribuida)", "848", "11 776", "7,2 %"],
        ["RAMB16BWE", "14", "20", "70 %"],
        ["IOB", "27", "372", "7,3 %"],
        ["BUFGMUX", "1", "24", "4,2 %"],
        ["Memorias RAM bipuerto", "5", "10 (máximo del proyecto)", "50 %"],
        ["Sumadores/restadores", "5", "5 (máximo del proyecto)", "100 %"],
        ["Periodo mínimo estimado por XST", "13,837 ns (72,3 MHz)", "20 ns (reloj de 50 MHz)", "69,2 % del periodo"],
        ["Mejor periodo después de Place & Route", "18,090 ns (55,3 MHz)", "20 ns", "90,5 % del periodo"],
        ["Holgura de setup después de Place & Route", "1,910 ns", "—", "—"],
        ["Holgura de hold", "0,850 ns", "—", "—"],
        ["Restricción PERIOD = 20 ns", "Cumplida", "—", "—"],
    ], [8.6, 4.4, 5.0, 4.0], tam=10)
    parrafo("Según los reportes, el diseño ocupa el 7,6 % de los slices de la FPGA; el recurso que más usa son los "
            "bloques RAMB16 (14 de 20): 10 de la RAM X, 1 de G, 1 de L, 1 de la RAM de salida y 1 de la ROM de "
            "prueba. Para que XST use estos bloques, la lectura de las memorias va dentro del flanco de reloj; "
            "con lectura asíncrona la RAM X (163 840 bits) quedaría en LUT y no cabría en la FPGA. El banco C es "
            "pequeño y queda en RAM distribuida (20 LUT), porque se lee en el mismo ciclo. XST cuenta 307 "
            "flip-flops en total, que son los 297 de los slices más los 10 de los IOB.", justificar=True)
    parrafo("Se probaron las dos opciones de Optimization Goal: con Area el diseño usa 446 slices y con Speed 462. "
            "Las dos cumplen los 20 ns del reloj (18,09 ns con Area y 15,12 ns con Speed), y como la evaluación "
            "prioriza los recursos después de la efectividad, se dejó Area.", justificar=True)
    parrafo("En cuanto al desempeño temporal, XST estima un periodo mínimo de 13,837 ns. Su camino crítico va del "
            "registro de estado al registro mejor (best): pasa por la lectura asíncrona del banco C, la "
            "comparación es_ant (L[U] = C[J]), el comparador menor de 25 bits y los multiplexores de win y best. "
            "Son 38 niveles de lógica y el 59,8 % del retardo es lógica. Después de Place & Route el mejor "
            "periodo es 18,090 ns, con una holgura de setup de 1,910 ns y de hold de 0,850 ns, así que se cumple "
            "PERIOD = 20 ns y el diseño funciona con el reloj de 50 MHz de la tarjeta.", justificar=True)
    parrafo("Por último, las advertencias que manda ISE", seguir=True)
    tabla(["Mensaje", "Explicación"], [
        ["Xst:646: suma_ext<0> is assigned but never used",
         "Ese bit solo sirve para meter el acarreo de entrada (el signo de la diferencia) en la suma de U5. No "
         "afecta el resultado."],
        ["Xst:646: adj<35> is assigned but never used",
         "Al correr el registro BCD del visualizador el bit más alto se descarta; 9 dígitos alcanzan para T."],
        ["Xst:647: Input <x<13:10>> is never used (rom_datos)",
         "La ROM de prueba tiene 1024 palabras y solo usa los 10 bits bajos de la dirección; el procesador "
         "entrega 14 bits para una ROM de hasta 10 241 palabras."],
        ["Xst:1781: Signal <rom> is used but never assigned",
         "La ROM solo tiene valor inicial (es de solo lectura); XST la arma como un bloque RAMB16 con ese "
         "contenido."],
        ["Xst:2677: aux_11 … aux_13 sin conexión",
         "Esos bits de aux solo van a x(13:11), que la ROM de prueba no usa; XST quita los 3 flip-flops."],
        ["Xst:2040 y Xst:2042: tristates replaced by logic (datos_ram)",
         "El bus datos_ram es de entrada/salida, como pide el enunciado. Dentro de la FPGA no hay buffers de "
         "tres estados, así que XST los cambia por multiplexores; el funcionamiento es el mismo."],
        ["PhysDesignRules:812: Dangling pin <DOA…>, <DIA…>",
         "Pines de datos de los RAMB16 que no se usan (las memorias tienen 4, 10 o 15 bits de ancho); no "
         "afecta."],
        ["INFO Xst:3218: RAM <Mram_ram_blk> on LUTs (banco_c)",
         "El banco C tiene lectura asíncrona y queda en RAM distribuida; es lo buscado porque es pequeño."],
    ], [8.2, 14.0], tam=10)

    ejemplo_rom()

    subseccion("Prueba en la tarjeta", N_RESULTADOS)
    parrafo("Con la ROM «separados», al presionar BTN_NORTH el procesador termina en 13 473 ciclos (0,27 ms) y "
            "la LCD muestra el centro y la coordenada elegidos con SW3..SW0 y BTN_EAST, y el número de ciclos.",
            seguir=True)
    espacios_pareja("Foto de la tarjeta con la LCD mostrando «C00 x01 = -399».",
                    "Foto de la LCD mostrando «T=000013473» y los LED.")


def conclusiones():
    seccion("Conclusiones")
    lista([
        "El planteamiento del ASM en alto nivel permitió pasar del pseudoalgoritmo al VHDL casi línea por línea: "
        "cada caja de estado es un when del case y cada rombo es un if. Los lazos (la carga de la ROM, la "
        "distancia, la lista de miembros y el costo de cada candidato) quedaron en estados que se repiten hasta "
        "que se cumple su condición, así el ASM queda en 17 estados.",
        "Escribir cada operación una sola vez como señal concurrente hizo que la síntesis armara solo 5 "
        "sumadores/restadores, como pide el proyecto. El contador con máscara (U3) recorre hasta tres índices "
        "anidados con un solo sumador, y el valor absoluto usa el acarreo de entrada del acumulador.",
        "La lectura síncrona de las memorias fue necesaria para usar los bloques RAMB16: la RAM X tiene 163 840 "
        "bits y en LUT no cabría en la FPGA. El costo es un ciclo de espera en cada lectura, que se cubre con "
        "lecturas anticipadas y una tubería de dos etapas en la distancia.",
        "En el ejemplo de la ROM de la tarjeta el procesador encontró un centro en cada nube con una sola ronda "
        "de medoides, en 13 473 ciclos (0,27 ms). El 61 % del tiempo se va en los medoides, porque cada "
        "candidato suma 128 diferencias; la poda corta 14 de los 16 candidatos de cada grupo y ahorra 488 "
        "ciclos sin cambiar el resultado.",
        "La caja gris y las ROM de la unidad de control muestran que el ASM basta para conocer las señales de "
        "estado y el tamaño del registro de estado y de la ROM de entrada, pero no la palabra de control, que "
        "solo aparece al sintetizar la descripción de alto nivel. El reporte de ISE confirmó la FSM de 17 "
        "estados con 11 entradas, los 5 sumadores/restadores, el 7,6 % de los slices y el cumplimiento del "
        "reloj de 50 MHz.",
    ], N_CONCLUSIONES)


if __name__ == "__main__":
    portada()
    planteamiento()
    analisis_algoritmo()
    pseudoalgoritmo()
    carta_asm()
    caja_gris()
    unidad_control()
    visualizador()
    sistema()
    resultados()
    conclusiones()
    doc.core_properties.title = "Proyecto final – Implementación del algoritmo K-medoides con diagramas ASM"
    doc.save(SALIDA)
    print("escrito:", SALIDA)
