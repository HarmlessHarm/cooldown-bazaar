"""Builds dist/CooldownBazaar-<version>.zip, ready to share or upload.
Takes the files the .toc loads plus the icon, changelog and licenses, so drafts that aren't loaded stay out."""
import pathlib, re, zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON = ROOT / "addon" / "CooldownBazaar"

toc = (ADDON / "CooldownBazaar.toc").read_text(encoding="utf-8")
version = re.search(r"^## Version: (\S+)", toc, re.M).group(1)
if f"## {version}\n" not in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8"):
    raise SystemExit(f"CHANGELOG.md has nothing about {version}")
loaded = [line.strip() for line in toc.splitlines() if line.strip() and not line.startswith("#")]
files = [ADDON / name for name in ["CooldownBazaar.toc", *loaded, "Icon.tga"]]
files += [ROOT / name for name in ("CHANGELOG.md", "LICENSE-MIT", "LICENSE-APACHE")]

out = ROOT / "dist" / f"CooldownBazaar-{version}.zip"
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for file in files:
        z.write(file, f"CooldownBazaar/{file.name}")
print(out)
