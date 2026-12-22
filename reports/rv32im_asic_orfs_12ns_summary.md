# RV32IM SKY130A ORFS run (isolated)

Run artifacts were produced under `/tmp/rv32im-orfs-out-12ns` with the official `openroad/orfs:latest` image pinned to `sha256:0a65aa84a070345024809f883ecf48279af750346f3984307c40b5300c619d90`. Its bundled OpenROAD reports `unknown`; bundled Yosys is `0.68+post (git sha1 UNKNOWN)`. The tested GCD example completed synthesis, routing, LEC, and GDS export before this processor run.

- Synthesis preserved four `sky130_sram_1kbyte_1rw1r_8x1024_8` instances; their LEF, Liberty, GDS, and SPICE views were supplied. GDS merge reports all LEF cells matched GDS/OAS cells and no orphan cells.
- ORFS final logic equivalence passed.
- Final detailed-route DRC: 0 violations. The original met4 VSS/q_lanes[7] collision was avoided by moving SRAM lane 0 from y=50 to y=60 um in the isolated macro-placement Tcl.
- Timing at 12 ns target: worst setup slack +0.05 ns; minimum period 11.95 ns, fmax 83.69 MHz.
- Independent KLayout full-chip DRC: 131,838 markers: `m1.4` 120,966; `li.1` 8,524; `li.3` 2,082; `ct.4` 264; `li.5` 2. This check does not pass.
- LVS: unresolved/failing. An earlier KLayout LVS run reported netlists do not match because the generated CDL netlist omitted the SRAM macro instances. The attempted rerun did not regenerate the CDL stage, so no LVS pass is claimed.

The original checked-in-directory DB, DEF, and `drc.rpt` remain unchanged; a point-in-time backup is in `/tmp/rv32im-state-backup-20261023`.
