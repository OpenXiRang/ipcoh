"""cohdir testbench parameter generator."""
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".")
out.mkdir(parents=True, exist_ok=True)
k = (json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}).get("knobs", {})
sets = int(k.get("sets", 16))
sharers = int(k.get("sharers", 4))

(out / "CohdirCfg.bsv").write_text(
    "package CohdirCfg;\n\n"
    f"typedef {sets} SETS;\n"
    f"typedef {sharers} SHARERS;\n\n"
    "endpackage\n", encoding="utf-8")
