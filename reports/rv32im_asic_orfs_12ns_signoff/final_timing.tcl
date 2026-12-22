read_liberty /OpenROAD-flow-scripts/flow/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
read_liberty /volare/sky130A/libs.ref/sky130_sram_macros/lib/sky130_sram_1kbyte_1rw1r_8x1024_8_TT_1p8V_25C.lib
read_db /run/results/sky130hd/rv32im_asic/base/6_final.odb
read_sdc /run/results/sky130hd/rv32im_asic/base/6_final.sdc
read_spef /run/results/sky130hd/rv32im_asic/base/6_final.spef
set_propagated_clock [all_clocks]
report_wns
report_tns
report_checks -path_delay max -group_path_count 5 -format full_clock_expanded
report_checks -path_delay min -group_path_count 5 -format full_clock_expanded
