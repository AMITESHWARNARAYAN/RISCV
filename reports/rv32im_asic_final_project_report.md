# RV32IM SKY130A final project report

**Project status: reproducible academic RTL-to-GDS demonstration; physical sign-off and fabrication submission are not established.** The baseline implementation is preserved and its final GDS was not modified during this investigation. The unresolved item is reliable full-chip LVS across the mixed ORFS/Volare views, with strict SRAM FEOL DRC markers also reported separately from the PDK's documented SRAM exclusion run.

## Architecture and memory

The design is a five-stage RV32IM pipeline (IF, ID, EX, MEM, WB) with forwarding and hazard control, branch/JAL support, an iterative M-extension unit, and byte/halfword/word load/store support. Data memory uses four `sky130_sram_1kbyte_1rw1r_8x1024_8` macros, one 1 KiB macro per byte lane, for 4 KiB total. The RTL blackbox pins, macro LEF/Liberty, and transistor-level SPICE model are available. The routed netlist and final ODB contain all four macro instances.

The macros were retained. The PDK and ORFS extraction experiments exposed incompatible hierarchical and pin conventions; replacing the memory would require a new synthesis and full physical run and would not address the independent standard-cell extraction mismatch. No RTL, netlist, floorplan, or physical implementation changes were made for this report.

## Reproduction and tools

The physical run used official `openroad/orfs:latest`, image digest `sha256:0a65aa84a070345024809f883ecf48279af750346f3984307c40b5300c619d90`. The bundled OpenROAD version identifies as `unknown`; Yosys is `0.68+post (git sha1 UNKNOWN)`; KLayout is `0.30.12`. The SKY130A PDK is Volare release `2024.2.11_01.09`, version directory `0fe599b2afb6708d281543108caf8310912f54af`.

An isolated rerun setup is now retained in `runs/rv32im_asic_orfs_12ns_repro/`; concise commands are in [README_PHYSICAL_REPRO.md](../README_PHYSICAL_REPRO.md). This continuation did not rerun synthesis or place-and-route because there was no design change requiring new physical outputs. The preserved baseline GDS therefore remains the final implementation evaluated here. Simulation results below are the recorded 16-test run; simulation was not rerun in this continuation because RTL was unchanged.

## Simulation and synthesis

- RTL regression: **16/16 tests passed** in the prior recorded run (see [original run summary](rv32im_asic_orfs_12ns_summary.md)).
- Synthesis: passed; all four SRAM macros were preserved.
- Synthesis statistics from ORFS `1_synth.json`: 7,343 standard-cell instances, 4 SRAM macros, 7,347 total instances; standard-cell area 64,434.3 µm², macro area 813,093 µm², total instance area 877,527 µm².
- ORFS logic equivalence: passed.
- GDS merge log: all LEF cells had matching GDS/OAS cells; no orphan cells were reported.

## Final physical artifacts

The exact baseline GDS is [results/rv32im_asic_orfs_12ns.gds](../results/rv32im_asic_orfs_12ns.gds).

**SHA-256:** `95bf4bbc082edbe3c0a82d5d8fd82a25389a4824ce18d24ed688c7759343650a`

Corresponding baseline DEF: `results/rv32im_asic_orfs_12ns.def`; ODB: `results/rv32im_asic_orfs_12ns.odb`; routed netlist: `results/rv32im_asic_orfs_12ns.v`. Their hashes were rechecked and still match the baseline manifest. The original files and earlier run reports have not been overwritten.

In the preserved macro placement, byte lane 0 is at y=60 µm; this is the prior physical fix for the observed metal-4 VSS/data-lane collision near (352.64, 49.15) µm. The four macros remain retained in the netlist and GDS assembly.

## Timing

At a **12 ns** clock target, the preserved final implementation has worst setup slack **+0.05 ns**, worst hold slack **+0.35 ns**, zero reported setup/hold violation counts, and minimum period 11.95 ns (83.69 MHz). This is a narrow setup margin and only the recorded TT, 25 °C, 1.8 V timing view; it is not demonstrated robust across process, voltage, and temperature corners.

Detailed report and read-only timing Tcl are in `reports/rv32im_asic_orfs_12ns_signoff/final_timing.rpt` and `final_timing.tcl`. The report is tied to the preserved final ODB/SDC/SPEF.

Exact timing-check command (read-only ODB/SPEF/SDC mount, output in the sign-off directory):

```sh
docker run --rm \
  -v /tmp/rv32im-orfs-out-12ns:/run:ro \
  -v /home/amit/.volare:/volare:ro \
  -v "$PWD/reports/rv32im_asic_orfs_12ns_signoff:/out" \
  --entrypoint /bin/bash openroad/orfs:latest -lc \
  '/OpenROAD-flow-scripts/tools/install/OpenROAD/bin/openroad -no_init -exit /out/final_timing.tcl' \
  > "$PWD/reports/rv32im_asic_orfs_12ns_signoff/final_timing_check.log" 2>&1
```

## Physical verification

### Detailed-route DRC

The ORFS detailed-route DRC reported **zero violations**. This is the router's detailed-route check and is distinct from independent full-chip KLayout DRC.

### Independent full-chip DRC

The old ORFS deck (`sky130hd.lydrc`, SHA-256 `029722ea1fc2cf8c48f09fc670c0b72efb295f799c4eb236b7e9767930ecf772`) produced 131,838 markers: `m1.4` 120,966 (M1 minimum enclosure of MCON); `li.1` 8,524 (LI minimum width); `li.3` 2,082 (LI minimum spacing); `ct.4` 264 (MCON coverage by LI); `li.5` 2 (LI minimum enclosure of licon). All were inside SRAM hierarchy, and running that deck on the standalone SRAM GDS reproduced the same count and histogram. These are not 131,838 distinct processor-core routing errors; they are repeated geometric rule markers from applying this older generic interconnect deck inside the macro.

Using the installed SKY130A PDK deck `sky130A_mr.drc` (SHA-256 `6cbb73fc445eae75e7827a7eaa94d79dd107205dbef28b01c9a15685746919e2`), with FEOL/BEOL/off-grid checks enabled:

| PDK DRC mode | Markers | Result |
|---|---:|---|
| `sram_exclude=false` | 21 (`nsdm.1` 1, `nsdm.2` 7, `psdm.1` 11, `psdm.2` 2) | Strict mode finds these n/p implant markers in SRAM `control_logic_r`, `control_logic_rw`, and `pinv_8` cells. |
| `sram_exclude=true` | 0 | PDK documented SRAM FEOL exclusion is active; other enabled FEOL, BEOL, and off-grid checks run. |

The zero-marker run is a legitimate PDK exception-based result, not a strict no-exclusion result. The strict 21-marker report is preserved. Full report databases, logs, deck copies, and marker locations are under `reports/rv32im_asic_orfs_12ns_signoff/`.

Final zero-marker PDK DRC command, executed in the pinned ORFS container:

```sh
docker run --rm -v "$PWD:/work" -v /home/amit/.volare:/volare:ro \
  -w /work --entrypoint /bin/bash openroad/orfs:latest -lc \
  '/usr/bin/klayout -b \
    -rd input=/work/results/rv32im_asic_orfs_12ns.gds \
    -rd top_cell=rv32im_asic \
    -rd report=/work/reports/rv32im_asic_orfs_12ns_signoff/fullchip_drc_signoff.lyrdb \
    -rd feol=true -rd beol=true -rd offgrid=true -rd sram_exclude=true \
    -r /work/reports/rv32im_asic_orfs_12ns_signoff/sky130A_mr.drc'
```

The strict run used the same command with `sram_exclude=false` and wrote `fullchip_drc_pdk.lyrdb`.

## LVS

LVS is **not passing**. The initial CDL omitted the SRAMs; that was corrected by generating a netlist with four macro calls and supplying the 52-pin macro SPICE model. A subsequent KLayout run with the installed PDK CDL required omitting the unused malformed `sky130_fd_sc_hd__macro_sparecell` definition from the reference because its internal `conb_1` call has a pin-count error. The processor does not instantiate this cell; the helper `tools/build_lvs_reference.py` asserts that before omitting the definition.

The PDK LVS run still reported `Netlists don't match`. Its extracted SRAM top subcircuit exposes 34 terminals, while the supplied SRAM model and generated instance call have 52: extracted connectivity omitted `addr1[9:0]`, `csb1`, and `dout1[7:0]`, and added the implicit `sky130_gnd` substrate terminal. The PDK run also reports standard-cell circuit mismatches: for example, extracted `sky130_fd_sc_hd__inv_16` has pins `VGND A VPWR VPB sky130_gnd`, while the PDK CDL model declares `A VGND VNB VPB VPWR Y`. The LVS database identifies 119 failing reference subcircuits (118 standard-cell types plus the SRAM top) against 118 extracted standard-cell types. This is a library/extraction-view compatibility problem, and no mismatch was waived.

A focused compatibility attempt was also made after finding a known SKY130 KLayout LVS issue: [open-pdks issue #531](https://github.com/fossi-foundation/open-pdks/issues/531) documents MOS model-name/case mismatches between the PDK CDL reader and extracted devices. `tools/build_klayout_lvs_inputs.py` creates local, reproducible normalized copies of the reference and deck; it does not alter the PDK or baseline. The compatible standard-cell model names were fully qualified, the deck's extracted MOS model names lowercased, and the unused malformed `macro_sparecell` removed under the same assertion as above. The corrected full-chip run completed after 284 seconds but still reported `Netlists don't match` (`lvs_pdk_casefix.log`, `.lvsdb`, and `_extracted.cir`). Its extracted SRAM subcircuit has 34 terminals: port-0 address/data/control, port-0 mask/output, `clk1`, power, and an implicit ground; the reference has 52 pins. Port-1 address/control/output pins are not recovered from the layout. Therefore the MOS naming issue was not the only mismatch, and this attempted deck normalization does not provide a valid LVS pass. The optional complete PDK FET model file also could not be consumed by this KLayout deck: it fails parsing at a model parameter expression before comparison. No transistor-level SRAM equivalence is claimed.

I also tested the SRAM GDS by itself against the exact installed SRAM SPICE model with both PDK `deep` and `flat` extraction. Both reported a mismatch. Deep extraction promoted internal hierarchy nets into the top SRAM subcircuit; flat extraction flattened hierarchy into compound net names. Neither run produced a trustworthy macro LVS pass. Reports and extracted netlists are `sram_macro_lvs.*` and `sram_macro_lvs_flat.*` in the sign-off directory.

The ORFS KLayout LVS deck recognizes the standard-cell set but reports the SRAM macro subcircuit as failing. Thus neither deck has produced a passing whole-chip LVS with the current combined views. Detailed artifacts from both attempts, including the extracted netlist and databases, are under `reports/rv32im_asic_orfs_12ns_signoff/` (`lvs_orfs_reference.*`, `lvs_pdk_v2.*`).

The earlier PDK LVS attempt used this exact command against the preserved GDS:

```sh
docker run --rm -v "$PWD:/work" -v /home/amit/.volare:/volare:ro \
  -w /work --entrypoint /bin/bash openroad/orfs:latest -lc \
  '/usr/bin/klayout -b \
    -rd input=/work/results/rv32im_asic_orfs_12ns.gds \
    -rd schematic=/work/reports/rv32im_asic_orfs_12ns_signoff/reference_pdk_v2.cdl \
    -rd report=/work/reports/rv32im_asic_orfs_12ns_signoff/lvs_pdk_v2.lvsdb \
    -rd target_netlist=/work/reports/rv32im_asic_orfs_12ns_signoff/lvs_pdk_v2_extracted.cir \
    -rd thr=4 -rd run_mode=deep -rd scale=false -rd verbose=false \
    -rd spice_net_names=true -rd spice_comments=false -rd schematic_simplify=true \
    -r /volare/sky130A/libs.tech/klayout/lvs/sky130.lvs'
```

The command exited with a netlist mismatch; it is recorded in `lvs_pdk_v2.log`. The generated 52-pin reference, macro/SPICE model source, extracted macro headers, and full `.lvsdb` files preserve the evidence. The latest local-normalized attempt used `reference_casefix_no_fet.cdl`, `sky130_casefix.lvs`, and wrote `lvs_pdk_casefix.*`; it also failed as detailed above. No reported LVS run passes.

Latest normalized attempt command (also failed, exit status was the deck's mismatch result):

```sh
docker run --rm -v "$PWD:/work" -v /home/amit/.volare:/volare:ro \
  -w /work --entrypoint /bin/bash openroad/orfs:latest -lc \
  '/usr/bin/klayout -b -rd input=/work/results/rv32im_asic_orfs_12ns.gds \
    -rd schematic=/work/reports/rv32im_asic_orfs_12ns_signoff/reference_casefix_no_fet.cdl \
    -rd report=/work/reports/rv32im_asic_orfs_12ns_signoff/lvs_pdk_casefix.lvsdb \
    -rd target_netlist=/work/reports/rv32im_asic_orfs_12ns_signoff/lvs_pdk_casefix_extracted.cir \
    -rd thr=4 -rd run_mode=deep -rd scale=false -rd verbose=false \
    -rd spice_net_names=true -rd spice_comments=false -rd schematic_simplify=true \
    -r /work/reports/rv32im_asic_orfs_12ns_signoff/sky130_casefix.lvs'
```

## Disposition and limitations

- **Academic demonstration:** suitable. It demonstrates a simulated, synthesized, equivalent-checked, routed RV32IM processor with four physical SRAM macros and a generated SKY130A GDS.
- **Verified physical implementation:** not yet. PDK DRC has zero markers only with the documented SRAM FEOL exception, while strict mode retains 21 SRAM implant markers; whole-chip LVS does not pass.
- **Fabrication submission:** not suitable. The 50 ps setup margin is narrow, multi-corner timing is not established, and full-chip LVS remains unresolved.
- No DRC rules were suppressed, and no failed LVS result was presented as a pass. The current SRAM was retained because the available LEF/Liberty/GDS/SPICE views support synthesis and physical implementation, while a macro-free substitution would impose a new large physical run without fixing the observed standard-cell extraction mismatch.
