from pathlib import Path
from tempfile import TemporaryDirectory
import json
import os
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parent
schema = json.loads((root / "check.json").read_text(encoding="utf-8"))

def command():
    tools = {"{python}": sys.executable, "{bash}": "bash"}
    if os.name == "nt" and "{bash}" in schema["command"]:
        git = shutil.which("git")
        if not git:
            raise RuntimeError("Git Bash is required on Windows.")
        tools["{bash}"] = str(Path(git).resolve().parents[1] / "bin/bash.exe")
    return [tools.get(element, element) for element in schema["command"]]

def run(fixture):
    return subprocess.run([*command(), fixture], cwd=root, capture_output=True,
                          text=True, encoding="utf-8", timeout=45)

if __name__ == "__main__":
    sample = run(schema["sample"])
    assert sample.returncode == 0, sample.stderr
    data = json.loads(sample.stdout)
    assert data["cueCount"] == 6
    assert [[g["group"], g["programmedSeconds"], g["activeSeconds"], g["overlapCount"],
             [[p["first"], p["second"], p["overlapSeconds"]] for p in g["overlaps"]]]
            for g in data["groups"]] == schema["expected"]
    invalid = run(schema["invalid"])
    assert invalid.returncode == 2 and invalid.stderr, invalid.stdout
    print("Sample and invalid input checks passed.")

root = Path(__file__).resolve().parent
with TemporaryDirectory() as directory:
    path = Path(directory) / "case.json"
    data = json.loads((root / "sample.json").read_text(encoding="utf-8"))
    data.update({'cues': [{'id': 'a0', 'group': 'Stage', 'startSeconds': 0, 'durationSeconds': 2}, {'id': 'a1', 'group': 'Stage', 'startSeconds': 1, 'durationSeconds': 2}, {'id': 'a2', 'group': 'Stage', 'startSeconds': 2, 'durationSeconds': 2}]})
    path.write_text(json.dumps(data), encoding="utf-8")
    args = ['pwsh', '-NoProfile', '-File', 'app.ps1'] + [str(path)]
    actual = json.loads(subprocess.check_output(args, cwd=root, timeout=30))
    assert actual["peakConcurrentCues"] == 2, actual
    path.write_text(json.dumps([data]), encoding="utf-8")
    wrapped = subprocess.run(args, cwd=root, capture_output=True, timeout=30)
    assert wrapped.returncode == 2 and not wrapped.stdout and wrapped.stderr

    data.update({'cues': None})
    path.write_text(json.dumps(data), encoding="utf-8")
    bad = subprocess.run(args, cwd=root, capture_output=True, timeout=30)
    assert bad.returncode == 2 and bad.stderr and not bad.stdout, bad
print("peakConcurrentCues and input validation passed.")
