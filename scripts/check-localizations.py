"""Checks every Resources/*.lproj/Localizable.strings against English:
same keys, and the same format placeholders in each translation."""
import pathlib, plistlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "Resources"
PLACEHOLDER = re.compile(r"%(?:\.\d+)?(?:lld|@|f|d)")

def load(path):
    data = subprocess.run(["plutil", "-convert", "xml1", "-o", "-", str(path)], capture_output=True, check=True).stdout
    return plistlib.loads(data)

base = load(ROOT / "en.lproj" / "Localizable.strings")
problems = 0
languages = sorted(p for p in ROOT.glob("*.lproj") if p.name != "en.lproj")
for lproj in languages:
    strings = load(lproj / "Localizable.strings")
    for key in base.keys() - strings.keys():
        print(f"{lproj.name}: missing {key!r}"); problems += 1
    for key in strings.keys() - base.keys():
        print(f"{lproj.name}: unknown key {key!r}"); problems += 1
    for key in base.keys() & strings.keys():
        if sorted(PLACEHOLDER.findall(key)) != sorted(PLACEHOLDER.findall(strings[key])):
            print(f"{lproj.name}: placeholders differ in {key!r}"); problems += 1
print(f"{len(languages)} languages, {len(base)} keys, {problems} problems")
sys.exit(1 if problems else 0)
