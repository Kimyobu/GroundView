"""Validate the public demo and the Windows export data policy."""
import json
import math
from pathlib import Path

root = Path(__file__).parent
data = json.loads((root / "demo.json").read_text())
assert data["fps"] > 0 and data["frames"] and data["ids"]
assert len(set(data["ids"])) == len(data["ids"])
for row in data["frames"]:
    assert len(row) == len(data["ids"])
    assert all(len(sample) == 6 and all(map(math.isfinite, sample)) for sample in row)
preset = (root / "export_presets.cfg").read_text()
assert 'include_filter="demo.json,export_from_blender.py"' in preset
assert 'exclude_filter="show.json,' in preset
print("Demo and export policy passed")
