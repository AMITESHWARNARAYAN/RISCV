# SKY130A physical run reproduction

The preserved 12 ns physical result uses the official `openroad/orfs:latest` image at digest `sha256:0a65aa84a070345024809f883ecf48279af750346f3984307c40b5300c619d90` and SKY130A Volare version `0fe599b2afb6708d281543108caf8310912f54af`. The run keeps four `sky130_sram_1kbyte_1rw1r_8x1024_8` macros. Inputs and generated files for an isolated rerun are in `runs/rv32im_asic_orfs_12ns_repro/`; original baseline outputs remain in `results/`.

From the repository root, with Docker and the matching PDK installed at `/home/amit/.volare`:

```sh
RUN="$PWD/runs/rv32im_asic_orfs_12ns_repro"
IMAGE='openroad/orfs@sha256:0a65aa84a070345024809f883ecf48279af750346f3984307c40b5300c619d90'
mkdir -p "$RUN/synth_out" "$RUN/results" "$RUN/reports"

# RTL regression.
iverilog -g2012 -o "$RUN/sim.out" tb/rv32im_top_tb.sv rtl/*/*.v
vvp "$RUN/sim.out"

# RTL synthesis (writes only into this isolated run directory).
docker run --rm \
  -v "$PWD:/work:ro" -v "$RUN:/run" -v "$PWD/hex:/run/hex:ro" \
  -v /home/amit/.volare:/volare:ro -e PDK_ROOT=/volare -w /run \
  "$IMAGE" yosys -s /run/sky130_synth.ys

# ORFS floorplan through routing, sign-off reports, and GDS merge.
docker run --rm \
  -v "$PWD:/work:ro" -v "$RUN:/run" -v "$PWD/hex:/work/hex:ro" \
  -v "$RUN/results:/OpenROAD-flow-scripts/flow/results" \
  -v "$RUN/reports:/OpenROAD-flow-scripts/flow/reports" \
  -v /home/amit/.volare:/volare:ro -e PDK_ROOT=/volare -w /OpenROAD-flow-scripts/flow \
  "$IMAGE" /bin/bash -lc \
  'ln -s /work/hex ./hex && source ../env.sh && make DESIGN_CONFIG=/run/config.mk'
```

The first command recreates the netlist consumed by the ORFS run. The checked netlist from the original run is included for hash comparison; synthesis writes only within this isolated run directory. ORFS writes its `6_final.gds`, DEF, ODB, netlist, logs, and reports into the isolated run directory; copy or rename those outputs only after checking their hashes. The ORFS `config.mk`, macro placement, PDN, SDC, and synthesis script are versioned alongside the run. PDK LEF/Liberty/GDS/SPICE files are loaded from the pinned Volare tree.

For the installed PDK full-chip DRC and LVS commands/results, see `reports/rv32im_asic_final_project_report.md` and `reports/rv32im_asic_orfs_12ns_signoff/`. The LVS reference can be rebuilt with:

```sh
python3 tools/build_lvs_reference.py \
  --netlist reports/rv32im_asic_orfs_12ns_signoff/rv32im_asic_12ns_final.cdl \
  --stdcell-cdl /home/amit/.volare/sky130A/libs.ref/sky130_fd_sc_hd/cdl/sky130_fd_sc_hd.cdl \
  --sram-spice /home/amit/.volare/sky130A/libs.ref/sky130_sram_macros/spice/sky130_sram_1kbyte_1rw1r_8x1024_8.spice \
  --output runs/rv32im_asic_orfs_12ns_repro/reference.cdl
```

The installed PDK standard-cell CDL has an unused malformed `macro_sparecell` definition; the helper excludes that definition only after asserting it is not instantiated. No layout checks are disabled by this helper. Detailed-route DRC, PDK DRC, and LVS are distinct checks; consult the sign-off report for their exact commands and dispositions.
