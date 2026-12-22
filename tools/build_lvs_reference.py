#!/usr/bin/env python3
"""Build the SKY130A LVS reference for this design from PDK source views.

The installed sky130_fd_sc_hd.cdl contains an unused macro_sparecell subcircuit
whose internal conb_1 call has a pin-count error in this PDK release. The
processor's routed netlist does not instantiate it, so omit only that unused
definition and retain every used standard-cell and SRAM model.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--netlist", type=Path, required=True)
    parser.add_argument("--stdcell-cdl", type=Path, required=True)
    parser.add_argument("--sram-spice", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    netlist = args.netlist.read_text()
    stdcell = args.stdcell_cdl.read_text()
    sram = args.sram_spice.read_text()

    if re.search(r"(?im)^\s*\S+\s+.*\bsky130_fd_sc_hd__macro_sparecell\s*$", netlist):
        raise SystemExit("macro_sparecell is instantiated; refusing to omit its model")

    pattern = re.compile(
        r"(?ims)^\.SUBCKT\s+sky130_fd_sc_hd__macro_sparecell\b.*?"
        r"^\.ENDS\s+sky130_fd_sc_hd__macro_sparecell\s*$\n?"
    )
    stdcell, removed = pattern.subn(
        "* Omitted unused malformed PDK macro_sparecell definition; not instantiated.\n",
        stdcell,
    )
    if removed != 1:
        raise SystemExit(f"expected exactly one macro_sparecell definition; found {removed}")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        "* Reference netlist + SKY130A PDK standard-cell CDL + SRAM SPICE.\n"
        + netlist
        + "\n"
        + stdcell
        + "\n"
        + sram
    )


if __name__ == "__main__":
    main()
