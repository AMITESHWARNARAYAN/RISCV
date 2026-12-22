#!/usr/bin/env python3
"""Build locally corrected SKY130A KLayout LVS inputs without editing the PDK.

The installed PDK CDL uses short MOS model names, while its KLayout extractor
uses fully qualified `sky130_fd_pr__...` device classes. KLayout 0.30 reads
SPICE model identifiers in uppercase while the PDK deck registers them in
lowercase. This helper qualifies the CDL model names and writes a private copy
of the LVS deck that preserves lowercase for MOS classes. An optional FET
model file can be appended when it is compatible with the KLayout reader.

The unused malformed `macro_sparecell` definition is removed only after
checking that the routed design does not instantiate it.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

MOS_ALIASES = {
    "nfet_01v8": "sky130_fd_pr__nfet_01v8",
    "pfet_01v8_hvt": "sky130_fd_pr__pfet_01v8_hvt",
    "special_nfet_01v8": "sky130_fd_pr__nfet_01v8",
    "special_pfet_01v8_hvt": "sky130_fd_pr__pfet_01v8_hvt",
}


def remove_unused_sparecell(stdcell: str, netlist: str) -> str:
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
    return stdcell


def qualify_mos_models(stdcell: str) -> str:
    pattern = re.compile(r"(?im)^(\s*M\S+\s+\S+\s+\S+\s+\S+\s+\S+\s+)(\S+)")
    seen: set[str] = set()

    def replace(match: re.Match[str]) -> str:
        model = match.group(2).lower()
        qualified = MOS_ALIASES.get(model)
        if qualified is None:
            raise SystemExit(f"unmapped MOS model in PDK CDL: {match.group(2)}")
        seen.add(model)
        return match.group(1) + qualified

    result = pattern.sub(replace, stdcell)
    if seen != set(MOS_ALIASES):
        missing = sorted(set(MOS_ALIASES) - seen)
        extra = sorted(seen - set(MOS_ALIASES))
        if extra or not {"nfet_01v8", "pfet_01v8_hvt"}.issubset(seen):
            raise SystemExit(f"unexpected MOS model set; seen={sorted(seen)}, missing={missing}")
    return result


def patch_deck(deck: str) -> str:
    old = '''  def element(circuit, el, name, model, value, nets, params)\n\n    if el == "C" && model.include?('SKY130') && model.include?('VPP')'''
    new = '''  def element(circuit, el, name, model, value, nets, params)\n\n    # KLayout 0.30 uppercases SPICE device models; SKY130 extraction classes\n    # are registered lowercase. Preserve the PDK device-class spelling.\n    if el == "M"\n      return super(circuit, el, name, model.downcase, value, nets, params)\n    elsif el == "C" && model.include?('SKY130') && model.include?('VPP')'''
    if deck.count(old) != 1:
        raise SystemExit("installed SKY130 LVS deck did not match the expected reader block")
    return deck.replace(old, new)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--netlist", type=Path, required=True)
    parser.add_argument("--stdcell-cdl", type=Path, required=True)
    parser.add_argument("--sram-spice", type=Path, required=True)
    parser.add_argument("--fet-spice", type=Path)
    parser.add_argument("--lvs-deck", type=Path, required=True)
    parser.add_argument("--output-reference", type=Path, required=True)
    parser.add_argument("--output-deck", type=Path, required=True)
    args = parser.parse_args()

    netlist = args.netlist.read_text()
    stdcell = remove_unused_sparecell(args.stdcell_cdl.read_text(), netlist)
    stdcell = qualify_mos_models(stdcell)
    sram = args.sram_spice.read_text()
    fet = args.fet_spice.read_text() if args.fet_spice else ""

    args.output_reference.parent.mkdir(parents=True, exist_ok=True)
    args.output_reference.write_text(
        "* Routed RV32IM source plus normalized SKY130A cell and SRAM transistor models.\n"
        + netlist
        + "\n"
        + stdcell
        + "\n"
        + sram
        + ("\n" + fet if fet else "")
    )
    args.output_deck.parent.mkdir(parents=True, exist_ok=True)
    args.output_deck.write_text(patch_deck(args.lvs_deck.read_text()))


if __name__ == "__main__":
    main()
