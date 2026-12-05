#!/usr/bin/env bash
set -euo pipefail

raiz="$(cd "$(dirname "$0")/.." && pwd)"
salida="${1:-$raiz/build/sintesis}"
ghdl_cmd="${GHDL:-ghdl}"
yosys_cmd="${YOSYS:-yosys}"
rom_km="${ROM_KM:-$raiz/rtl/rom_km.vhd}"
opts=(--std=93 --ieee=synopsys -fexplicit)

mkdir -p "$salida"
cd "$salida"
fuentes=()
while IFS= read -r archivo; do
  if [[ "$archivo" == 'rtl/rom_km.vhd' ]]; then
    fuentes+=("$rom_km")
  else
    fuentes+=("$raiz/$archivo")
  fi
done < "$raiz/ise/fuentes.txt"

"$ghdl_cmd" -a "${opts[@]}" "${fuentes[@]}"
for top in asm_k_medoides top_spartan3a; do
  "$ghdl_cmd" --synth "${opts[@]}" --out=verilog "$top" > "$top.v" 2> "$top.ghdl.log"
  "$yosys_cmd" -Q -p "read_verilog $top.v; hierarchy -check -top $top; proc; opt; memory_collect; check -assert; tee -o $top.rtl.json stat -json" > "$top.rtl.log"
  "$yosys_cmd" -Q -p "read_verilog $top.v; synth_xilinx -family xc3sa -top $top -ise -nodsp; check -assert; tee -o $top.xc3sa.json stat -json" > "$top.xc3sa.log"
done

if command -v dot >/dev/null; then
  "$yosys_cmd" -Q -p 'read_verilog top_spartan3a.v; hierarchy -check -top top_spartan3a; proc; opt; show -format svg -prefix top_spartan3a -width top_spartan3a' > top_esquematico.log
fi

python3 - <<'PY'
import json
from pathlib import Path

for p in Path.cwd().glob("*.xc3sa.json"):
    c = json.loads(p.read_text())["design"]["num_cells_by_type"]
    lut = sum(n for k, n in c.items() if k.startswith("LUT"))
    ff = sum(n for k, n in c.items() if k.startswith("FD"))
    bram = sum(n for k, n in c.items() if k.startswith("RAMB16"))
    print(f"{p.name}  LUT={lut}  FF={ff}  RAMB16={bram}")
PY
