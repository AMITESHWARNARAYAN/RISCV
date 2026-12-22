read_liberty /OpenROAD-flow-scripts/flow/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
read_liberty /volare/sky130A/libs.ref/sky130_sram_macros/lib/sky130_sram_1kbyte_1rw1r_8x1024_8_TT_1p8V_25C.lib
read_db /run/results/sky130hd/rv32im_asic/base/6_final.odb
write_cdl -masters "/OpenROAD-flow-scripts/flow/platforms/sky130hd/cdl/sky130hd.cdl /volare/sky130A/libs.ref/sky130_sram_macros/spice/sky130_sram_1kbyte_1rw1r_8x1024_8.spice" /out/rv32im_asic_12ns_final.cdl
