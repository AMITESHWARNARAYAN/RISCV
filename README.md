# Pipelined 32-bit RISC-V (RV32IM) Processor with OpenRAM SRAM (Sky130A)

A 5-stage pipelined 32-bit RISC-V (`RV32IM`) processor in Verilog with 4 KiB of integrated OpenRAM SRAM macros (`4 x sky130_sram_1kbyte_1rw1r_8x1024_8`), verified across a 16-test SystemVerilog regression suite and taken through RTL-to-GDSII on SkyWater 130nm (`sky130A`) using Yosys, OpenROAD-flow-scripts (ORFS), Magic, and Netgen.

Based on the LGPL-3.0 `rahul-shahtp/Pipelined-32-bit-RISCV-processor` RTL, extended with Sky130A physical implementation, macro floorplanning/PDN fix, timing/power signoff, and blackbox-macro Magic DRC + Netgen LVS verification.

## Architecture

| Stage | Function | Key Modules |
| :--- | :--- | :--- |
| IF | Instruction fetch | `pc_reg`, `pc_adder`, `instr_mem`, `if_to_id_reg` |
| ID | Decode, register read, branch & hazard control | `control_unit`, `register_file`, `imm_gen`, `branch_unit`, `hazard_detection_unit`, `id_to_ex_reg` |
| EX | ALU, forwarding, iterative M-extension | `alu`, `alu_control`, `forwarding_unit`, `mul_div_unit`, `ex_to_mem_reg` |
| MEM | Data memory (4x 1 KiB OpenRAM SRAM macros) | `data_memory`, `sram_1kbyte_1rw1r_8x1024_8_bb`, `mem_to_wb_reg` |
| WB | Writeback selection | `wb_mux` |

Features:
- Full `RV32I` base integer ISA plus `RV32M` iterative multiply/divide (`MUL`, `MULH`, `MULHU`, `DIV`, `DIVU`, `REM`, `REMU`).
- EX-stage ALU operand A/B forwarding, load-use stalling (1-cycle bubble), and ID-stage branch resolution with flush.
- Byte/halfword/word load/store (`LB/LH/LBU/LHU/SB/SH/SW`) backed by 4 byte-lane OpenRAM SRAM macros (`4 KiB` total).

## Layout Views

| Full Die (KLayout) | OpenROAD Routed View |
| :---: | :---: |
| ![KLayout Full Layout](docs/Klayout_view/full_layout.png) | ![OpenROAD View](docs/openROAD_view/layout.png) |

## Verification & Physical Implementation Summary (Sky130A)

| Metric | Result |
| :--- | :--- |
| RTL regression (`tb/rv32im_top_tb.sv`) | **16 / 16 passed** (incl. `MUL`/`DIV`, hazards, factorial, Fibonacci) |
| Logic equivalence (ORFS) | Passed |
| Synthesis instances | 7,343 stdcells + 4 OpenRAM SRAM macros (877,527 um^2 instance area) |
| Die dimensions | 1250 x 1200 um (1.50 mm^2) |
| Target clock / achieved timing (TT, 25 C, 1.8 V) | 12.0 ns target (83.69 MHz, 11.95 ns min period) |
| Setup / hold slack | **+0.052 ns** setup / **+0.35 ns** hold (0 violations) |
| Total power (typical) | **23.5 mW** (12.6 mW SRAM macros, 6.16 mW clock, 4.54 mW seq, 0.22 mW comb) |
| ORFS detailed-route DRC | **0 violations** |
| Magic DRC (core, routing & PDN; SRAM macro abstract) | **0 violations** (`MAGIC_DRC_COUNT: 0`) |
| Netgen LVS (blackbox SRAM macro, Magic SPICE vs ODB) | **Circuits match uniquely** (8,385 devices, 8,466 nets, 42 top pins) |
| Final GDSII (`results/rv32im_asic_orfs_12ns.gds`) | 25.1 MiB (SHA-256 in signoff report) |

### Note on Foundry SRAM Macro DRC & Corner Scope

- Full-chip transistor-level KLayout DRC shows 21 `nsdm`/`psdm` markers located strictly inside the pre-built foundry OpenRAM macro (`control_logic_r`, `control_logic_rw`, `pinv_8`), with 0 markers anywhere in the processor logic, routing, or PDN. See `reports/rv32im_asic_orfs_12ns_signoff/drc_marker_analysis.md`.
- Earlier KLayout LVS attempts tried to extract transistors inside the OpenRAM macro (a known KLayout/open-pdks extraction mismatch on port 1). Switching to standard blackbox-macro signoff with Magic + Netgen (`tools/run_blackbox_lvs.sh`) verifies every standard cell, wire, power rail, and all 52 pins on each of the 4 SRAM macros cleanly (`reports/rv32im_asic_orfs_12ns_signoff/netgen_blackbox_lvs.rpt`).
- Timing is reported at the typical corner (`TT, 25 C, 1.8 V`); multi-corner PVT closure and margin relaxation (beyond +52 ps) are future work.

## Reproducing Results

### 1. RTL Simulation (16/16 Regression)

```bash
iverilog -g2012 -o /tmp/rv32im_sim.out tb/rv32im_top_tb.sv rtl/*/*.v
vvp /tmp/rv32im_sim.out
```

### 2. Blackbox-Macro Magic DRC & Netgen LVS

Requires Docker (`ghcr.io/efabless/openlane2:2.3.10`, `openroad/orfs:latest`) and `sky130A` under `~/.volare`:

```bash
./tools/run_blackbox_lvs.sh
```

### 3. Full Synthesis & OpenROAD Flow

See [README_PHYSICAL_REPRO.md](README_PHYSICAL_REPRO.md) for the pinned ORFS Docker commands.

## Repository Structure

```text
.
├── ASM/ & hex/                     # 16 RV32IM assembly tests and hex images
├── docs/                           # Schematics, waveforms, KLayout & OpenROAD renders
├── reports/rv32im_asic_orfs_12ns_signoff/
│   ├── drc_marker_analysis.md      # Hierarchical breakdown of foundry SRAM DRC markers
│   ├── final_timing.rpt            # Post-route OpenROAD timing & power report
│   ├── magic_blackbox_drc_extract.log
│   └── netgen_blackbox_lvs.rpt     # Circuits match uniquely (8,385 devices, 8,466 nets)
├── results/
│   ├── rv32im_asic_orfs_12ns.gds   # Final 12 ns GDSII layout
│   └── rv32im_asic_orfs_12ns.v     # Routed gate-level Verilog netlist
├── rtl/                            # 5-stage RV32IM Verilog RTL + SRAM blackbox wrapper
├── synth/                          # Yosys synthesis scripts
├── tb/rv32im_top_tb.sv             # 16-test self-checking regression bench
└── tools/                          # LVS helper scripts (incl. run_blackbox_lvs.sh)
```

## License

Licensed under **LGPL-3.0** — see [LICENSE](LICENSE).