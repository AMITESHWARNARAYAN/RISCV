#!/usr/bin/env bash
# Reproducible blackbox-macro Magic DRC/extraction + Netgen LVS for rv32im_asic (4x OpenRAM SRAM).
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PDK_ROOT="${PDK_ROOT:-/home/amit/.volare}"
OUT_DIR="${1:-/tmp/rv32im_signoff}"
OPENLANE_IMG="${OPENLANE_IMG:-ghcr.io/efabless/openlane2:2.3.10}"
ORFS_IMG="${ORFS_IMG:-openroad/orfs:latest}"

mkdir -p "$OUT_DIR"

cat > "$OUT_DIR/extract_and_drc.tcl" <<'TCL'
drc off
lef read /volare/sky130A/libs.ref/sky130_fd_sc_hd/techlef/sky130_fd_sc_hd__nom.tlef
lef read /volare/sky130A/libs.ref/sky130_fd_sc_hd/lef/sky130_fd_sc_hd.lef
lef read /volare/sky130A/libs.ref/sky130_sram_macros/lef/sky130_sram_1kbyte_1rw1r_8x1024_8.lef
def read /work/results/rv32im_asic_orfs_12ns.def
load rv32im_asic
extract do local
extract no capacitance
extract no coupling
extract no resistance
extract no adjust
extract unique
extract all
ext2spice lvs
ext2spice -o /out/rv32im_magic_extracted.spice
drc check
drc catchup
puts "MAGIC_DRC_COUNT: [drc list count total]"
quit -noprompt
TCL

docker run --rm --memory=6g \
  -e PDK_ROOT=/volare \
  -v "$REPO_DIR:/work:ro" \
  -v "$PDK_ROOT:/volare:ro" \
  -v "$OUT_DIR:/out" \
  -w /out \
  --entrypoint bash "$OPENLANE_IMG" -lc \
  'magic -dnull -noconsole -rcfile /volare/sky130A/libs.tech/magic/sky130A.magicrc /out/extract_and_drc.tcl' \
  > "$OUT_DIR/magic.log" 2>&1

cat > "$OUT_DIR/write_pnl.tcl" <<'TCL'
read_db /work/results/rv32im_asic_orfs_12ns.odb
write_verilog -include_pwr_gnd /out/rv32im_asic_pnl.v
exit
TCL

docker run --rm \
  -v "$REPO_DIR:/work:ro" \
  -v "$OUT_DIR:/out" \
  --entrypoint /OpenROAD-flow-scripts/tools/install/OpenROAD/bin/openroad \
  "$ORFS_IMG" -no_init -exit /out/write_pnl.tcl > "$OUT_DIR/write_pnl.log" 2>&1

python3 - "$OUT_DIR" <<'PY'
import re, sys, pathlib
out = pathlib.Path(sys.argv[1])
magic_txt = (out / "rv32im_magic_extracted.spice").read_text()
subckts = {}
cur_name, cur_pins, reading_hdr = None, [], False
for line in magic_txt.splitlines():
    if line.startswith(".subckt "):
        parts = line.split()
        cur_name, cur_pins, reading_hdr = parts[1], parts[2:], True
    elif reading_hdr and line.startswith("+"):
        cur_pins.extend(line[1:].split())
    elif cur_name and reading_hdr:
        subckts[cur_name] = cur_pins
        cur_name, cur_pins, reading_hdr = None, [], False

top_pins = subckts.pop("rv32im_asic")
lines = (out / "rv32im_asic_pnl.v").read_text().splitlines()
start_idx = next(i for i, l in enumerate(lines) if l.strip().startswith("wire "))
body = "\n".join(
    l for l in lines[start_idx:]
    if not l.strip().startswith(("wire ", "input ", "output ", "inout ", "assign ", "endmodule"))
)

nc = 0
insts = []
pat = re.compile(r"((?:sky130_fd_sc_hd__\w+|sky130_sram_1kbyte_1rw1r_8x1024_8))\s+(\S+)\s*\((.*?)\);\s*", re.S)
for m in pat.finditer(body):
    cell, inst, conns_str = m.group(1), m.group(2), m.group(3)
    pin_map = {}
    for pm in re.finditer(r"\.(\w+)\s*\(([^)]*)\)", conns_str):
        pname = pm.group(1)
        expr = re.sub(r"\s+", "", pm.group(2))
        if expr.startswith("{") and expr.endswith("}"):
            bits = expr[1:-1].split(",")
            for i, b in enumerate(bits):
                pin_map[f"{pname}[{len(bits)-1-i}]"] = b
        else:
            pin_map[pname] = expr
    nets = []
    for p in subckts[cell]:
        if p in pin_map and pin_map[p] != "":
            nets.append(pin_map[p].replace("\\", ""))
        else:
            nc += 1
            nets.append(f"_OPEN_{nc}")
    insts.append((inst, cell, nets))

with (out / "rv32im_ref_exact.spice").open("w") as f:
    f.write("* Powered reference SPICE translated from rv32im_asic_orfs_12ns.odb\n")
    for cname, pins in subckts.items():
        f.write(f".subckt {cname} " + " ".join(pins) + "\n.ends\n")
    f.write(".subckt rv32im_asic " + " ".join(top_pins) + "\n")
    for inst, cell, nets in insts:
        clean_inst = inst.replace("\\", "").replace("[", "_").replace("]", "_")
        f.write(f"X{clean_inst} " + " ".join(nets) + f" {cell}\n")
    f.write(".ends\n")
PY

cat > "$OUT_DIR/run_netgen_exact.tcl" <<'TCL'
lvs "/out/rv32im_magic_extracted.spice rv32im_asic" "/out/rv32im_ref_exact.spice rv32im_asic" /volare/sky130A/libs.tech/netgen/sky130A_setup.tcl /out/netgen_lvs_exact.rpt -blackbox
TCL

docker run --rm \
  -e PDK_ROOT=/volare \
  -v "$PDK_ROOT:/volare:ro" \
  -v "$OUT_DIR:/out" \
  -w /out \
  --entrypoint bash "$OPENLANE_IMG" -lc \
  'netgen -batch source /out/run_netgen_exact.tcl' > "$OUT_DIR/netgen_exact.log" 2>&1

grep -E "MAGIC_DRC_COUNT:" "$OUT_DIR/magic.log"
grep -E "Number of devices:|Number of nets:|Final result:" "$OUT_DIR/netgen_lvs_exact.rpt" | tail -n 5