#!/usr/bin/env bash
# =============================================================================
# estimar_xilinx.sh  -  estimación de recursos en FPGA Xilinx sin ISE.
#
# GHDL convierte el VHDL a Verilog (ghdl --synth --out=verilog) y Yosys lo
# sintetiza para Spartan-3 (synth_xilinx -family xc3sa). Reporta LUT,
# flip-flops, bloques de RAM, sumadores y una cota de slices. Es una
# referencia; las cifras que cuentan son las del informe de XST en ISE.
#
# Uso:   ./sim/estimar_xilinx.sh [familia]      (xc3sa por omisión)
# Requisitos: GHDL >= 2 y Yosys (yowasp-yosys sirve: pip install yowasp-yosys)
# =============================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
GHDL="${GHDL:-ghdl}"
YOSYS="${YOSYS:-$(command -v yosys || command -v yowasp-yosys)}"
FAMILIA="${1:-xc3sa}"
TRABAJO="$RAIZ/sim/trabajo/xilinx"
mkdir -p "$TRABAJO"

MEM=(vhdl/pack_kmedoides.vhd vhdl/ram_x.vhd vhdl/ram_g.vhd vhdl/ram_l.vhd vhdl/banco_c.vhd vhdl/ram_salida.vhd)
PROC=("${MEM[@]}" vhdl/kmedoides.vhd)
TODO=("${PROC[@]}" vhdl/antirrebote.vhd vhdl/ajuste_bcd.vhd vhdl/visualizador_lcd.vhd vhdl/rom_datos.vhd
      vhdl/top_kmedoides.vhd)

sintetizar () {   # nombre, entidad superior, archivos...
  local nombre="$1" top="$2"; shift 2
  local dir="$TRABAJO/$nombre"
  rm -rf "$dir"; mkdir -p "$dir"
  (cd "$RAIZ" && "$GHDL" -a --std=93c -fsynopsys -fexplicit --workdir="$dir" "$@" &&
   "$GHDL" --synth --std=93c -fsynopsys -fexplicit --workdir="$dir" --out=verilog "$top" > "$dir/netlist.v" 2> "$dir/ghdl.txt")
  # GHDL escribe cada "case st" como un selector one-hot comparado completo
  # (16'b0001000...), que Yosys no simplifica; XST arma la FSM directamente.
  # Para no inflar la cuenta se reescriben esos case como casez paralelos.
  python3 - "$dir/netlist.v" <<'EOF'
import re, sys
f = sys.argv[1]
v = open(f).read()
onehot = set(re.findall(r"assign (n\d+_o) = \{", v))
def fix(m):
    sel, cuerpo = m.group(1), m.group(2)
    pats = re.findall(r"\d+'b([01]+):", cuerpo)
    if sel not in onehot or not pats or any(p.count("1") != 1 for p in pats):
        return m.group(0)
    cuerpo = re.sub(r"(\d+)'b([01]+):", lambda p: p.group(1) + "'b" + p.group(2).replace("0", "?") + ":", cuerpo)
    return "(* parallel_case *) casez (" + sel + ")" + cuerpo + "endcase"
v = re.sub(r"case \((n\d+_o)\)(.*?)endcase", fix, v, flags=re.S)
open(f, "w").write(v)
EOF
  "$YOSYS" -q -p "read_verilog $dir/netlist.v; synth_xilinx -family $FAMILIA -top $top; \
                  tee -q -o $dir/stat.txt stat" > "$dir/yosys.txt" 2>&1
  python3 - "$dir/stat.txt" "$nombre" <<'EOF'
import re, sys
txt = open(sys.argv[1]).read()
bloque = txt.split("Count including submodules")[-1] if "Count including submodules" in txt else txt
c = {m.group(2): int(m.group(1)) for m in re.finditer(r"^\s+(\d+)\s+(\S+)\s*$", bloque, re.M)}
lut = sum(v for k, v in c.items() if re.fullmatch(r"LUT\d", k))
ff = sum(v for k, v in c.items() if re.fullmatch(r"FD\w*", k))
dram = sum(v for k, v in c.items() if k.startswith("RAM") and not k.startswith("RAMB"))
bram = sum(v for k, v in c.items() if k.startswith("RAMB"))
lut_tot = lut + 2 * dram            # RAM16X1D ocupa 2 LUT4
slices = max((lut_tot + 1) // 2, (ff + 1) // 2)
print("{:14s} LUT={:5d} (+RAM distribuida {:3d})  FF={:5d}  BRAM={:3d}  slices>={:5d}".format(
    sys.argv[2], lut, dram, ff, bram, slices))
EOF
}

echo "== Familia $FAMILIA (Yosys synth_xilinx; estimación, no reemplaza a XST)"
sintetizar procesador kmedoides     "${PROC[@]}"
if [ -f "$RAIZ/vhdl/top_kmedoides.vhd" ]; then
  sintetizar sistema  top_kmedoides "${TODO[@]}"
fi
echo "Slices: cota inferior = máx(LUT/2, FF/2); el empaquetado real de MAP suele dar algo más."
echo "Nota: ghdl --synth no sigue un puerto inout a través de una instancia de componente, así"
echo "que en 'sistema' faltan la RAM de salida y su bus (1 RAMB16 y unas 9 LUT). XST sí los incluye."
