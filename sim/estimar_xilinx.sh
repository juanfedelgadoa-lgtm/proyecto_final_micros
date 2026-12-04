#!/usr/bin/env bash
# =============================================================================
# estimar_xilinx.sh  -  estimación de recursos en FPGA Xilinx sin ISE.
#
# GHDL convierte el VHDL a Verilog (ghdl --synth --out=verilog) y Yosys lo
# sintetiza para la familia indicada (synth_xilinx). Reporta LUT, flip-flops,
# bloques de RAM y una estimación de slices. Es una referencia para comparar
# las dos versiones; las cifras que cuentan son las del informe de XST en ISE.
#
# Uso:   ./sim/estimar_xilinx.sh [familia]      (xc3se por omisión, o xc6s)
# Requisitos: GHDL >= 2 y Yosys (yowasp-yosys sirve: pip install yowasp-yosys)
# =============================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
GHDL="${GHDL:-ghdl}"
YOSYS="${YOSYS:-$(command -v yosys || command -v yowasp-yosys)}"
FAMILIA="${1:-xc3se}"
TRABAJO="$RAIZ/sim/trabajo/xilinx"
mkdir -p "$TRABAJO"

COMUNES=(rtl/ram_x.vhd rtl/ram_g.vhd rtl/banco_c.vhd rtl/ram_salida.vhd)
V3=(rtl/ram_l.vhd rtl/camino_datos.vhd rtl/unidad_control.vhd rtl/k_medoides.vhd)
V4=(alto_nivel/ram_lc.vhd alto_nivel/k_medoides.vhd)
PERIF=(rtl/ajuste_bcd.vhd rtl/bcd_secuencial.vhd rtl/presentacion.vhd rtl/lcd_hd44780.vhd
       rtl/hex7seg.vhd rtl/rom_datos.vhd rtl/top_de2_115.vhd)

sintetizar () {   # nombre, entidad superior, archivos...
  local nombre="$1" top="$2"; shift 2
  local dir="$TRABAJO/$nombre"
  rm -rf "$dir"; mkdir -p "$dir"
  (cd "$RAIZ" && "$GHDL" -a --std=93 -fsynopsys -fexplicit --workdir="$dir" "$@" &&
   "$GHDL" --synth --std=93 -fsynopsys -fexplicit --workdir="$dir" --out=verilog "$top" > "$dir/netlist.v" 2> "$dir/ghdl.txt")
  "$YOSYS" -q -p "read_verilog $dir/netlist.v; synth_xilinx -family $FAMILIA -top $top; \
                  tee -q -o $dir/stat.txt stat" > "$dir/yosys.txt" 2>&1
  python3 - "$dir/stat.txt" "$nombre" "$FAMILIA" <<'EOF'
import re, sys
txt = open(sys.argv[1]).read()
bloque = txt.split("Count including submodules")[-1] if "Count including submodules" in txt else txt
c = {m.group(2): int(m.group(1)) for m in re.finditer(r"^\s+(\d+)\s+(\S+)\s*$", bloque, re.M)}
lut = sum(v for k, v in c.items() if re.fullmatch(r"LUT\d", k))
ff = sum(v for k, v in c.items() if re.fullmatch(r"FD\w*", k))
dram = sum(v for k, v in c.items() if k.startswith("RAM") and not k.startswith("RAMB"))
bram = sum(v for k, v in c.items() if k.startswith("RAMB"))
carry = c.get("MUXCY", 0) + c.get("CARRY4", 0)
if sys.argv[3] == "xc6s":
    lut_tot = lut + dram            # RAM32M/RAM64X1D: una LUT6 por bit aprox.
    slices = max((lut_tot + 3) // 4, (ff + 7) // 8)
else:
    lut_tot = lut + 2 * dram        # RAM16X1D ocupa 2 LUT4
    slices = max((lut_tot + 1) // 2, (ff + 1) // 2)
print("{:22s} LUT={:5d}  (+RAM distribuida {:3d})  FF={:5d}  BRAM={:3d}  slices>={:5d}".format(
    sys.argv[2], lut, dram, ff, bram, slices))
EOF
}

echo "== Familia $FAMILIA (Yosys synth_xilinx; estimación, no reemplaza a XST)"
sintetizar v3_procesador   k_medoides  "${COMUNES[@]}" "${V3[@]}"
sintetizar v4_procesador   k_medoides  "${COMUNES[@]}" "${V4[@]}"
sintetizar v3_sistema      top_de2_115 "${COMUNES[@]}" "${V3[@]}" "${PERIF[@]}"
sintetizar v4_sistema      top_de2_115 "${COMUNES[@]}" "${V4[@]}" "${PERIF[@]}"
echo "Slices: cota inferior = máx(LUT/LUT por slice, FF/FF por slice); el empaquetado real de MAP suele dar más."
