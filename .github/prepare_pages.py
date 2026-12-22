"""Add content versions to the disposable Pages checkout before upload."""
import hashlib
import json
from pathlib import Path

site = Path(__file__).resolve().parents[1] / "site"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()[:16]


def url(path):
    return f"{path.name}?v={digest(path)}"


def replace(path, old, new):
    source = path.read_text(encoding="utf-8")
    if source.count(old) != 1:
        raise ValueError(f"Expected one {old!r} in {path}")
    path.write_text(source.replace(old, new), encoding="utf-8")


def prepare_game(folder):
    page = folder / "index.html"
    loader = folder / "index.js"
    # Keep Godot's virtual filenames and progress keys intact. Only change network URLs.
    resources = {}
    for suffix in ("pck", "wasm", "audio.worklet.js", "audio.position.worklet.js"):
        asset = folder / ("index." + suffix)
        resources[asset.name] = url(asset)
    replace(loader, "return fetch(file).then(",
            "return fetch(window.gameAssets[file] || file).then(")
    for suffix in ("audio.worklet.js", "audio.position.worklet.js"):
        name = "index." + suffix
        replace(loader, "return `${loadPath}." + suffix + "`;",
                f'return window.gameAssets["{name}"];')
    replace(page, '<script src="index.js"></script>',
            f'<script>window.gameAssets = {json.dumps(resources)};</script>\n'
            f'<script src="{url(loader)}"></script>')
    for image in folder.glob("*.png"):
        replace(page, f'"{image.name}"', f'"{url(image)}"')


home = site / "index.html"
for game in ("luck-proof", "watermelon", "alkkagi"):
    directory = site / "games" / game
    prepare_game(directory)
    base = f"./games/{game}/"
    replace(home, f'data-src="{base}"', f'data-src="{base}{url(directory / "index.html")}"')

replace(site / "firebase.js", '"./firebase-config.js"',
        f'"./{url(site / "firebase-config.js")}"')
replace(site / "firebase.js", '"./alkkagi-rtdb.js"',
        f'"./{url(site / "alkkagi-rtdb.js")}"')
replace(site / "calendar.js", '"./calendar-dates.js"',
        f'"./{url(site / "calendar-dates.js")}"')
replace(site / "calendar.js", '"./calendar-events.js"',
        f'"./{url(site / "calendar-events.js")}"')
replace(site / "firebase.js", '"./calendar.js"',
        f'"./{url(site / "calendar.js")}"')
replace(home, 'href="./calendar.css"', f'href="./{url(site / "calendar.css")}"')
for script in ("firebase.js", "updates.js", "calendar.js"):
    replace(home, f'src="./{script}"', f'src="./{url(site / script)}"')
bag = site / "images" / "shrimp-bag.png"
replace(home, f'src="images/{bag.name}"', f'src="images/{url(bag)}"')

# The home page now includes the versions of all its dependencies.
version = digest(home)
replace(home, 'name="site-version" content="local"', f'name="site-version" content="{version}"')
(site / "version.json").write_text(json.dumps({"version": version}), encoding="utf-8")
print(f"Pages version {version}")
