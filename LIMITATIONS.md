# Known Limitations

Notes on the scope of the preserved RV32IM Sky130A implementation (`12 ns` run):

- **Timing corner scope:** Setup (`+0.052 ns`) and hold (`+0.35 ns`) are verified at the typical corner (`TT, 25 C, 1.8 V`, 83.69 MHz). The 52 ps setup margin is tight; multi-corner PVT closure (SS/FF) has not been completed.
- **Foundry SRAM macro DRC:** Core logic, routing, and PDN are DRC-clean in both ORFS detailed-route DRC (`0`) and Magic (`0`, macro abstract). Full-chip transistor-level KLayout DRC reports 21 `nsdm`/`psdm` markers strictly inside the pre-built foundry `sky130_sram_1kbyte_1rw1r_8x1024_8` macro cells (`control_logic_r`, `control_logic_rw`, `pinv_8`).
- **LVS methodology:** Top-level Netgen LVS passes (`Circuits match uniquely`, 8,385 devices, 8,466 nets) with the foundry OpenRAM SRAM treated as a 52-pin blackbox macro (standard SoC macro-integration flow). Full transistor-level LVS inside the OpenRAM GDS itself fails under KLayout due to known open-pdks port-1 extraction issues.
- **M-extension:** Iterative shift-and-add multiplier/divider (32 cycles, stalls pipeline while busy, no early-out).
- **ISA & features:** Covers RV32I + M (no F/D/C/A extensions, CSRs, interrupts, caches, JTAG, or scan chain).