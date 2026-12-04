"""Stage pinned offline keyword inputs for the debug APK."""

import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tarfile
import urllib.request
import wave

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".keyword-inputs"
ASSETS = CACHE / "assets" / "keyword"
SHERPA = "https://github.com/k2-fsa/sherpa-onnx/releases/download/"
MODEL = "sherpa-onnx-kws-zipformer-gigaspeech-3.3M-2024-01-01"
MODELS = {
    f"{kind}-epoch-12-avg-2-chunk-16-left-64.int8.onnx": f"{kind}.onnx"
    for kind in ("encoder", "decoder", "joiner")
}
MODELS["tokens.txt"] = "tokens.txt"
READY = CACHE / "ready"
PHRASE = "▁HE LL O ▁WORLD @HELLO_WORLD\n"


def require_download(filename, url, expected):
    target = CACHE / filename
    if not target.is_file() or digest(target) != expected:
        partial = target.with_suffix(target.suffix + ".part")
        with urllib.request.urlopen(url, timeout=90) as response, partial.open("wb") as file:
            shutil.copyfileobj(response, file)
        if digest(partial) != expected:
            partial.unlink()
            raise ValueError(f"Hash mismatch for {filename}")
        partial.replace(target)
    return target


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def stage_fixtures():
    subprocess.run(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                    str(ROOT / "tools" / "new-keyword-fixtures.ps1"),
                    "-Destination", str(CACHE)], check=True)
    for name in ("positive", "negative"):
        with wave.open(str(CACHE / f"{name}.wav"), "rb") as file:
            if (file.getnchannels(), file.getsampwidth(), file.getframerate()) != (1, 2, 48000):
                raise ValueError("Expected 48 kHz mono PCM16")
            frames = file.readframes(file.getnframes())
        # Exercise the resampler and allow the same trailing pause as a live test.
        (ASSETS / f"{name}.pcm").write_bytes(frames + bytes(48000 * 2))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--with-fixtures", action="store_true", help="generate local Windows SAPI samples")
    args = parser.parse_args()
    ASSETS.mkdir(parents=True, exist_ok=True)
    READY.unlink(missing_ok=True)
    require_download("sherpa-onnx-2.0.2.aar", SHERPA + "v2.0.2/sherpa-onnx-2.0.2.aar",
                     "6420cfb86c2ef8462dadd77b2202b7430487bdfb2bc715e9ce2864871209a80e")
    archive = require_download("kws-model.tar.bz2", SHERPA + f"kws-models/{MODEL}.tar.bz2",
                               "f170013b4716e41b62b9bfd809687c207cef798ef9bc6534d524e17af9b6561a")
    license_file = require_download("SHERPA-LICENSE.txt",
            "https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/v2.0.2/LICENSE",
            "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30")
    shutil.copyfile(license_file, ASSETS / "SHERPA-LICENSE.txt")
    with tarfile.open(archive, "r:bz2") as model:
        for member, output in MODELS.items():
            entry = model.getmember(f"{MODEL}/{member}")
            if not entry.isfile():
                raise ValueError(f"Unexpected model member type for {member}")
            with model.extractfile(entry) as source, (ASSETS / output).open("wb") as dest:
                shutil.copyfileobj(source, dest)
    (ASSETS / "keywords.txt").write_text(PHRASE, encoding="utf-8", newline="\n")
    for name in ("positive", "negative"):
        (ASSETS / f"{name}.pcm").unlink(missing_ok=True)
    if args.with_fixtures:
        stage_fixtures()
    READY.write_text("sherpa-onnx-2.0.2\n", encoding="utf-8")
    print(f"Prepared offline keyword inputs under {CACHE}")


if __name__ == "__main__":
    main()
