drc off
set PDK_ROOT /volare
set TECH $PDK_ROOT/sky130A/libs.tech/magic/sky130A.tech
set TLEF $PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/techlef/sky130_fd_sc_hd__nom.tlef
set CLEF $PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/lef/sky130_fd_sc_hd.lef
set SLEF $PDK_ROOT/sky130A/libs.ref/sky130_sram_macros/lef/sky130_sram_1kbyte_1rw1r_8x1024_8.lef

lef read $TLEF
lef read $CLEF
lef read $SLEF
def read /work/results/rv32im_asic_orfs_12ns.def
load rv32im_asic

# Extract using abstract macro (blackbox)
extract do local
extract no capacitance
extract no coupling
extract no resistance
extract no adjust
extract unique
extract all
ext2spice lvs
ext2spice -o /out/rv32im_magic_extracted.spice

# Also check Magic DRC on core/routing/PDN (macro loaded as LEF abstract)
drc check
drc catchup
puts "MAGIC_DRC_COUNT: [drc list count total]"
quit -noprompt
