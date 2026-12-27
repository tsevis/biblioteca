#!/usr/bin/env python3
"""Copies the command-line tools biblioteca uses into the app bundle.

Runs as a build phase. The tools come from Homebrew on the build machine;
inside the app they live in Contents:

    Helpers/bin/        mutool, the DjVuLibre tools, tesseract
    Helpers/lib/        every non-system library they load, rewritten to load from here
    Resources/tessdata/ Tesseract's English, Greek and polytonic Greek models
    Resources/Licences/ the licence of each, and components.json: versions and links to the source code

(Helpers may hold only code, or the app cannot be signed; the models are data.)

so the built app needs nothing installed. Each file is re-signed ad hoc after
its load paths are rewritten, since rewriting breaks the signature.

Usage: bundle-tools.py APP_CONTENTS_DIR
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

HOMEBREW = os.environ.get("HOMEBREW_PREFIX", "/opt/homebrew")
TOOLS = ["mutool", "ddjvu", "cjb2", "c44", "djvm", "djvused", "djvutxt", "tesseract"]
# Tesseract is only used where Apple Vision cannot read: Greek, with English beside it.
TESSDATA = ["eng", "ell", "grc"]
# Homebrew package: (name shown, licence, files with its text). A library that is not here stops the
# build: someone has to read its licence before it is given to others.
PACKAGES = {
    "mupdf-tools": ("MuPDF", "AGPL 3", ["COPYING", "mupdf-tools-{version}.txt"]),
    "djvulibre": ("DjVuLibre", "GPL 2", ["COPYRIGHT", "COPYING"]),
    "tesseract": ("Tesseract", "Apache 2", ["LICENSE"]),
    "tesseract-lang": ("Tesseract language models", "Apache 2", ["LICENSE"]),
    "leptonica": ("Leptonica", "BSD 2-Clause", ["leptonica.txt"]),
    "libarchive": ("libarchive", "BSD 2-Clause", ["COPYING"]),
    "libb2": ("libb2", "CC0", ["COPYING"]),
    "jpeg-turbo": ("libjpeg-turbo", "IJG, BSD 3-Clause, zlib", ["LICENSE.md", "README.ijg"]),
    "libpng": ("libpng", "libpng 2", ["LICENSE"]),
    "libtiff": ("LibTIFF", "libtiff", ["LICENSE.md"]),
    "webp": ("WebP", "BSD 3-Clause", ["COPYING"]),
    "giflib": ("GIFLIB", "MIT", ["COPYING"]),
    "openjpeg": ("OpenJPEG", "BSD 2-Clause", ["LICENSE"]),
    "lz4": ("LZ4", "BSD 2-Clause", ["LICENSE"]),
    "xz": ("XZ Utils (liblzma)", "0BSD", ["COPYING", "COPYING.0BSD"]),
    "zstd": ("Zstandard", "BSD 3-Clause", ["LICENSE"]),
}
# Licence texts that Homebrew leaves out of its packages. MuPDF has the libraries and fonts of others built in, and
# they change: a new version stops the build until their licences are gathered again from its source code.
OWN_LICENCES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "licences")
SYSTEM_PREFIXES = ("/usr/lib/", "/System/")


def run(*args: str) -> str:
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def references(path: str) -> list[str]:
    """Libraries a Mach-O file loads, as written in it."""
    lines = run("otool", "-L", path).splitlines()[1:]
    return [line.strip().split(" (")[0] for line in lines]


def rpaths(path: str) -> list[str]:
    lines = run("otool", "-l", path).splitlines()
    return [lines[i + 2].split()[1] for i, line in enumerate(lines) if "LC_RPATH" in line]


def resolve(reference: str, loader: str) -> str | None:
    """The real file behind a reference, or None for a system library."""
    if reference.startswith(SYSTEM_PREFIXES):
        return None
    if not reference.startswith("@"):
        return os.path.realpath(reference)
    name = reference.split("/", 1)[1]
    folder = os.path.dirname(os.path.realpath(loader))
    candidates = [os.path.join(folder, name)] + [
        os.path.join(rpath.replace("@loader_path", folder), name) for rpath in rpaths(loader)
    ]
    found = next((c for c in candidates if os.path.exists(c)), None)
    if found is None:
        sys.exit(f"bundle-tools: cannot find {reference} loaded by {loader}")
    return os.path.realpath(found)


def library_closure(binaries: set[str]) -> dict[str, str]:
    """Every non-system library the binaries need: {name inside the app: real file}."""
    libraries, pending = {}, list(binaries)
    while pending:
        loader = pending.pop()
        for reference in references(loader):
            real = resolve(reference, loader)
            if real is None or real in binaries:
                continue
            name = os.path.basename(reference)
            if libraries.get(name) != real:
                libraries[name] = real
                pending.append(real)
    return libraries


def relink(path: str, prefix: str, libraries: dict[str, str]) -> None:
    """Points every bundled reference at the copy inside the app."""
    arguments = []
    for reference in references(path):
        name = os.path.basename(reference)
        if name in libraries and not reference.startswith(SYSTEM_PREFIXES):
            arguments += ["-change", reference, f"{prefix}/{name}"]
    if path.endswith(".dylib"):
        arguments += ["-id", f"@loader_path/{os.path.basename(path)}"]
    if arguments:
        run("install_name_tool", *arguments, path)
    run("codesign", "--force", "--sign", "-", path)


def version_tuple(text: str) -> tuple[int, ...]:
    """Three numbers, so that "15" and "15.0" compare as equal."""
    return tuple(([int(part) for part in text.split(".")] + [0, 0])[:3])


def minimum_macos(path: str) -> tuple[int, ...]:
    """The oldest macOS a Mach-O file was built for."""
    lines = run("vtool", "-show-build", path).splitlines()
    versions = [line.split()[1] for line in lines if line.split()[:1] in (["minos"], ["version"])]
    return version_tuple(versions[0] if versions else "0")


def stop_if_too_new(files: list[str]) -> None:
    """Homebrew may build for this Mac's macOS only, newer than the app promises to run on."""
    target = os.environ.get("MINIMUM_MACOS")
    if not target:
        return
    promised = version_tuple(target)
    too_new = sorted({os.path.basename(path) for path in files if minimum_macos(path) > promised})
    if too_new:
        sys.exit(f"error: bundle-tools: these need a macOS newer than {target}, MINIMUM_MACOS in project.yml: "
                 f"{', '.join(too_new)}")


def package_folder(path: str) -> str:
    """The folder of the Homebrew package a real file belongs to: …/Cellar/NAME/VERSION."""
    match = re.match(r".*/Cellar/[^/]+/[^/]+", path)
    if match is None:
        sys.exit(f"error: bundle-tools: {path} is not from Homebrew, so its licence is unknown")
    return match.group()


def source_link(folder: str, name: str) -> str:
    """Where Homebrew took the source code of this version from."""
    with open(os.path.join(folder, ".brew", f"{name}.rb"), encoding="utf-8") as formula:
        match = re.search(r'^  url "([^"]+)"', formula.read(), re.MULTILINE)
    if match is None:
        sys.exit(f"error: bundle-tools: no source link for {name}")
    return match.group(1)


def licence_text(folder: str, name: str, files: list[str]) -> str:
    """The licence of a package, from the package itself or from Scripts/licences."""
    if name == "tesseract-lang":
        folder = os.path.realpath(os.path.join(HOMEBREW, "opt", "tesseract"))
    places = [folder, os.path.join(folder, "share", "doc", "libjpeg-turbo"), OWN_LICENCES]
    version = os.path.basename(folder)
    texts = []
    for file in (file.format(version=version) for file in files):
        found = next((path for place in places if os.path.exists(path := os.path.join(place, file))), None)
        if found is None:
            sys.exit(f"error: bundle-tools: {name} has no {file}, the text of its licence")
        with open(found, encoding="utf-8", errors="replace") as handle:
            texts.append(handle.read())
    return "\n\n".join(texts)


def write_licences(files: list[str], target: str) -> int:
    """Writes the licence of every package the files come from, and the list the app shows."""
    packages = {os.path.basename(os.path.dirname(folder)): folder for folder in map(package_folder, files)}
    unknown = sorted(set(packages) - set(PACKAGES))
    if unknown:
        sys.exit(f"error: bundle-tools: add the licence of {', '.join(unknown)} to PACKAGES")
    shutil.rmtree(target, ignore_errors=True)
    os.makedirs(target)
    components = []
    for name in (known for known in PACKAGES if known in packages):
        folder, (title, licence, texts) = packages[name], PACKAGES[name]
        with open(os.path.join(target, f"{name}.txt"), "w", encoding="utf-8") as handle:
            handle.write(licence_text(folder, name, texts))
        components.append({"name": title, "version": os.path.basename(folder).split("_")[0], "licence": licence,
                           "source": source_link(folder, name), "file": f"{name}.txt"})
    with open(os.path.join(target, "components.json"), "w", encoding="utf-8") as handle:
        json.dump(components, handle, indent=2)
    return len(components)


def fingerprint(files: list[str]) -> str:
    digest = hashlib.sha256()
    for path in sorted(files):
        digest.update(f"{path}:{os.path.getmtime(path)}".encode())
    return digest.hexdigest()


def main() -> None:
    contents = sys.argv[1]
    helpers = os.path.join(contents, "Helpers")
    tessdata = os.path.join(contents, "Resources", "tessdata")
    binaries = {tool: os.path.realpath(os.path.join(HOMEBREW, "bin", tool)) for tool in TOOLS}
    missing = [tool for tool, path in binaries.items() if not os.path.exists(path)]
    if missing:
        sys.exit(f"bundle-tools: install {', '.join(missing)} with Homebrew to build biblioteca")
    models = {f"{lang}.traineddata": os.path.realpath(f"{HOMEBREW}/share/tessdata/{lang}.traineddata")
              for lang in TESSDATA}
    # The "tsv" output config biblioteca asks Tesseract for.
    models["configs/tsv"] = os.path.realpath(f"{HOMEBREW}/share/tessdata/configs/tsv")
    libraries = library_closure(set(binaries.values()))
    stop_if_too_new(list(binaries.values()) + list(libraries.values()))

    stamp = os.path.join(contents, "Resources", ".bundled-tools-fingerprint")
    wanted = fingerprint(list(binaries.values()) + list(libraries.values()) + list(models.values())
                         + [os.path.abspath(__file__)]
                         + [entry.path for entry in os.scandir(OWN_LICENCES)])
    if os.path.exists(stamp) and open(stamp).read() == wanted:
        print("bundle-tools: up to date")
        return

    for folder in (helpers, tessdata):
        shutil.rmtree(folder, ignore_errors=True)
    for folder in (os.path.join(helpers, "bin"), os.path.join(helpers, "lib"), tessdata):
        os.makedirs(folder)
    for name, real in libraries.items():
        target = os.path.join(helpers, "lib", name)
        shutil.copyfile(real, target)
        os.chmod(target, 0o755)
        relink(target, "@loader_path", libraries)
    for tool, real in binaries.items():
        target = os.path.join(helpers, "bin", tool)
        shutil.copyfile(real, target)
        os.chmod(target, 0o755)
        relink(target, "@loader_path/../lib", libraries)
    for name, real in models.items():
        target = os.path.join(tessdata, name)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        shutil.copyfile(real, target)
    licences = write_licences(list(binaries.values()) + list(libraries.values()) + list(models.values()),
                              os.path.join(contents, "Resources", "Licences"))
    with open(stamp, "w") as handle:
        handle.write(wanted)
    print(f"bundle-tools: {len(binaries)} tools, {len(libraries)} libraries, {len(TESSDATA)} OCR models, {licences} licences")


if __name__ == "__main__":
    main()
