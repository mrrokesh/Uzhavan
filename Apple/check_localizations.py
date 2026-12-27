"""Check the shared iOS catalog without running a device or sending requests."""
from collections import Counter
import json
from pathlib import Path
import re

root = Path(__file__).parent / "Shared"
strings = json.loads((root / "Localizable.xcstrings").read_text())["strings"]
errors = []
tokens = re.compile(r"%(?:lld|@|\.\d+f|%)")
for key, entry in strings.items():
    for language in ("ta", "ta-Latn"):
        value = entry["localizations"].get(language, {}).get("stringUnit", {}).get("value", "")
        if not value.strip():
            errors.append(f"{language}: missing {key}")
        if Counter(tokens.findall(key)) != Counter(tokens.findall(value)):
            errors.append(f"{language}: format arguments differ for {key}")
        if language == "ta-Latn" and re.search("[஀-௿]", value):
            errors.append(f"{language}: Tamil script in {key}")
for name in ("English", "தமிழ்", "Tanglish"):
    if name in strings:
        errors.append(f"Language name must stay verbatim: {name}")

# Literal labels in controls, excluding brand names. Dynamic labels have UI tests.
control = re.compile(
    r'\b(?:Button|NavigationLink|Picker|Toggle|TextField|SecureField|DisclosureGroup|'
    r'Section|Submit|LabeledContent|Label|MenuTile|navigationTitle|DatePicker|Link|'
    r'accessibilityLabel|ProgressView|(?<!\.)field|action)\(\s*(?:name: |label: )?"([^"\\]+)"'
)
for path in root.glob("*.swift"):
    for key in control.findall(path.read_text()):
        if key not in strings and key not in {"WhatsApp", "Razorpay"}:
            errors.append(f"{path.name}: missing control label {key}")
if errors:
    raise SystemExit("\n".join(errors))
print(f"Verified {len(strings)} keys in Tamil and Tanglish")
