# RV32IM SKY130A sign-off investigation

**Status: sign-off is not complete.** The existing GDS is preserved as the physical baseline. The installed PDK DRC deck reports zero markers when run in its documented SRAM-exclusion mode, but a strict run with SRAM exclusion disabled reports 21 implant markers inside the SRAM macros. LVS still fails because extracted SRAM subcircuits do not compare against the supplied transistor-level model. No physical changes or new GDS were made in this investigation.

## Baseline artifacts

| Artifact | Path | SHA-256 |
|---|---|---|
| GDS | `results/rv32im_asic_orfs_12ns.gds` | `95bf4bbc082edbe3c0a82d5d8fd82a25389a4824ce18d24ed688c7759343650a` |
| DEF | `results/rv32im_asic_orfs_12ns.def` | `14529577e86a10b5cbea0c7aa3f852b756fdc6068738d4076268cc5b6ceb7627` |
| ODB | `results/rv32im_asic_orfs_12ns.odb` | `2aa3e4dfb002e32e7166ffe1be3627948ec3d01b523b5c3bf3ff0cec9580855b` |
| Routed netlist | `results/rv32im_asic_orfs_12ns.v` | `d22825bb996a911b16f977168440d93a2249eca8caaba320f8eb6bac90528748` |
| Timing report | `reports/rv32im_asic_orfs_12ns_signoff/final_timing.rpt` | `c5e2ba4beaa523a189e38bb806cfc46e1d040e1d44367cfffd40ce93f0be0dff` |

Hashes were recorded before this investigation. The baseline GDS, DEF, ODB, netlist, and existing summary remain unchanged. The GDS merge log states all LEF cells have matching GDS/OAS cells and no orphan cells; the routed netlist and ODB contain all four `sky130_sram_1kbyte_1rw1r_8x1024_8` instances.

## Toolchain and rule identity

- Container: official `openroad/orfs:latest`, pinned image digest `sha256:0a65aa84a070345024809f883ecf48279af750346f3984307c40b5300c619d90`.
- OpenROAD: bundled binary reports `unknown`; Yosys: `0.68+post (git sha1 UNKNOWN)`; KLayout: `0.30.12`.
- Installed PDK: SKY130A release `2024.2.11_01.09`, Volare version directory `0fe599b2afb6708d281543108caf8310912f54af`.
- Current PDK DRC deck: `reports/rv32im_asic_orfs_12ns_signoff/sky130A_mr.drc`, SHA-256 `6cbb73fc445eae75e7827a7eaa94d79dd107205dbef28b01c9a15685746919e2`.
- Historical ORFS DRC deck: `reports/rv32im_asic_orfs_12ns_signoff/sky130hd.lydrc`, SHA-256 `029722ea1fc2cf8c48f09fc670c0b72efb295f799c4eb236b7e9767930ecf772`.
- ORFS KLayout layer map: `reports/rv32im_asic_orfs_12ns_signoff/orfs_klayout.lyt`, SHA-256 `e0558b9b04b7d601997dbce4a3b88a4308deab9644c377b8365acffe9d3aba5d`.
- PDK LVS deck: `reports/rv32im_asic_orfs_12ns_signoff/sky130.lvs`, SHA-256 `447865a68283a0b21ed3ed48162a273f60703bb11851cc9f59e393bf0120bfa2`.

The old ORFS deck's `m1.4`, `li.1`, `li.3`, `ct.4`, and `li.5` are respectively M1 enclosure of MCON, LI width, LI spacing, LI coverage of MCON, and LI enclosure of licon. The 131,838 old-deck markers are entirely within the standalone SRAM GDS; a standalone macro run reproduces the exact same histogram. These are incompatible generic core-interconnect rules applied to macro internals. The PDK deck defines SRAM-core-specific rules and its `SRAM_EXCLUDE` option only excludes listed SRAM FEOL checks (nwell and n/p implant), while checking the rest of the chip. This is why the results are reported separately below; the strict run is not silently waived.

## DRC results

| Deck/run | Count | By-rule count | Interpretation |
|---|---:|---|---|
| Historical ORFS deck, full chip | 131,838 | `m1.4` 120,966; `li.1` 8,524; `li.3` 2,082; `ct.4` 264; `li.5` 2 | Reproduced; all markers are inside the SRAM macro hierarchy and match the standalone macro run. Not a valid PDK sign-off result. |
| Installed PDK deck, SRAM exclusion disabled | 21 | `nsdm.1` 1; `nsdm.2` 7; `psdm.1` 11; `psdm.2` 2 | Strict result; all 21 are implant geometry markers in SRAM `control_logic_r`, `control_logic_rw`, or `pinv_8` cells. No LI, contact, or M1 markers remain. |
| Installed PDK deck, documented `SRAM_EXCLUDE=true` | 0 | none | Completed on the exact baseline GDS with FEOL, BEOL, and off-grid checks enabled. SRAM FEOL implant checks listed by the deck are excluded; this is an explicit macro exception, not a full unwaived zero-violation result. |

The ORFS deck also reported zero detailed-route DRC in the existing physical run. This is a different check from full-chip KLayout DRC.

Detailed artifacts: `fullchip_drc_before.lyrdb`, `fullchip_drc_final.lyrdb`, `fullchip_drc_pdk.lyrdb`, `fullchip_drc_signoff.lyrdb`, corresponding logs, and `drc_marker_analysis.md`, all under `reports/rv32im_asic_orfs_12ns_signoff/`.

Final PDK DRC command (run in the pinned ORFS container; `/work` is the repository mount):

```sh
/usr/bin/klayout -b \
  -rd input=/work/results/rv32im_asic_orfs_12ns.gds \
  -rd top_cell=rv32im_asic \
  -rd report=/work/reports/rv32im_asic_orfs_12ns_signoff/fullchip_drc_signoff.lyrdb \
  -rd feol=true -rd beol=true -rd offgrid=true -rd sram_exclude=true \
  -r /work/reports/rv32im_asic_orfs_12ns_signoff/sky130A_mr.drc
```

The strict counterpart used the same command with `sram_exclude=false` and wrote `fullchip_drc_pdk.lyrdb`.

## LVS

The original CDL omitted SRAMs because OpenROAD's `write_cdl` had not been given the SRAM macro master. A fresh CDL was generated from the preserved final ODB with standard-cell and macro masters; it contains four SRAM instance calls. The reference source combines that CDL with the ORFS SKY130HD CDL and the installed macro transistor-level SPICE model at `/home/amit/.volare/sky130A/libs.ref/sky130_sram_macros/spice/sky130_sram_1kbyte_1rw1r_8x1024_8.spice`. The macro model declares 52 pins; the instance pin order and supply connections were checked against it.

LVS remains **failed/unresolved**. The installed PDK KLayout LVS deck completed extraction and comparison but reported `ERROR : Netlists don't match`. Its database identifies the SRAM macro comparison as failing through `sky130_fd_bd_sram__openram_dp_nand2_dec`, `...dp_nand3_dec`, `...sense_amp`, and `...write_driver` on the reference side and additional internal SRAM cells on the extracted side. The database also reports nonmatching device pins such as `A`, `B`, `VPB`, `VNB`, `VPWR`, and `VGND`. This is an internal transistor-netlist/model comparison mismatch, not a missing top-level SRAM instance or absent SRAM SPICE model. No mismatch was waived. A supported model/deck reconciliation or root-cause correction is still required before LVS can pass.

LVS files: `rv32im_asic_12ns_final.cdl`, `reference_orfs.cdl`, `lvs_pdk_extracted.cir`, `lvs_pdk.lvsdb`, `lvs_pdk.log`, and the earlier failed ORFS-deck attempt, all under `reports/rv32im_asic_orfs_12ns_signoff/`.

## Timing

Read-only timing analysis was run against the preserved final ODB, SDC, and SPEF at the existing 12 ns clock target. Worst setup slack is **+0.05 ns**, worst hold slack is **+0.35 ns**, setup and hold violation counts are both zero, and minimum period is 11.95 ns (83.69 MHz). This timing corresponds to the same physical baseline GDS and no implementation changes were made afterward.

Exact analysis script: `reports/rv32im_asic_orfs_12ns_signoff/final_timing.tcl`; captured output: `final_timing_check.log`; detailed report: `final_timing.rpt`.

## Sign-off disposition

- Existing GDS is retained unchanged with the SHA-256 above.
- Timing checks pass at 12 ns on the preserved implementation.
- PDK DRC is zero only under the deck's documented SRAM FEOL exclusion. The strict unexcluded result has 21 SRAM implant markers. Therefore zero unwaived full-chip DRC violations have **not** been established.
- LVS has **not** passed; the SRAM transistor-level subcircuit comparison remains unresolved.
- Sign-off is **not complete**. No synthesis or place-and-route rerun was justified or performed during this investigation.
