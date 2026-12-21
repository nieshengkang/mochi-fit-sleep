"""Run from frontend/ on a fresh GitHub-hosted macOS runner."""

import json
import os
import plistlib
import signal
import subprocess
import sys
import time
from pathlib import Path

APP = Path("build/ios/iphonesimulator/Runner.app")
OUTPUT = Path("preview")
TABS = ("01-today", "02-workout", "03-sleep", "04-profile")


def simctl(*args, timeout=90):
    return subprocess.check_output(
        ["xcrun", "simctl", *args], text=True, timeout=timeout
    ).strip()


def choose_phone(devices):
    phones = [
        (tuple(map(int, runtime.split("iOS-")[-1].split("-"))), device)
        for runtime, entries in devices.items()
        if ".iOS-" in runtime
        for device in entries
        if device["name"].startswith("iPhone") and device["isAvailable"]
    ]
    if not phones:
        raise RuntimeError("No iPhone available in the selected Xcode runtime")
    # Prefer the lighter iOS 18 runtime on shared macOS runners.
    return max(phones, key=lambda item: (
        item[0][0] == 18, item[0], item[1]["name"].endswith(" Pro")
    ))


def capture(udid, bundle):
    documents = Path(simctl("get_app_container", udid, bundle, "data")) / "Documents"
    documents.mkdir(exist_ok=True)
    os.environ["SIMCTL_CHILD_MOCHI_CAPTURE_DIR"] = str(documents)
    print(simctl("launch", udid, bundle, timeout=150))

    def wait_for(marker):
        deadline = time.monotonic() + 150
        while not marker.exists():
            if (documents / "failed").exists():
                raise RuntimeError((documents / "failed").read_text())
            if time.monotonic() >= deadline:
                simctl("io", udid, "screenshot", str(OUTPUT / "diagnostic.png"))
                raise TimeoutError(f"Waiting for {marker.name}")
            time.sleep(0.2)
        print(marker.name)

    wait_for(documents / "started")
    wait_for(documents / "tab-0.ready")
    video = OUTPUT / "tour.mp4"
    recorder = subprocess.Popen([
        "xcrun", "simctl", "io", udid, "recordVideo", "--codec=h264", str(video)
    ])
    try:
        time.sleep(4)
        for index, tab in enumerate(TABS):
            marker = documents / f"tab-{index}.ready"
            wait_for(marker)
            if recorder.poll() is not None:
                raise RuntimeError("simctl recording stopped early")
            image = OUTPUT / f"{tab}.png"
            print(simctl("io", udid, "screenshot", str(image)))
            if not image.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"):
                raise RuntimeError(f"Invalid screenshot: {image}")
            marker.unlink()
        time.sleep(1)
    finally:
        if recorder.poll() is None:
            recorder.send_signal(signal.SIGINT)  # Finalize the MP4 container.
            try:
                recorder.wait(timeout=30)
            except subprocess.TimeoutExpired:
                recorder.kill()
                recorder.wait()
                raise
    with video.open("rb") as stream:
        if b"ftyp" not in stream.read(32) or video.stat().st_size < 1024:
            raise RuntimeError("Missing or incomplete video")


def boot():
    version, phone = choose_phone(json.loads(simctl("list", "devices", "available", "-j"))["devices"])
    udid = phone["udid"]
    description = f"{phone['name']} / iOS {'.'.join(map(str, version))}"
    print(description)
    simctl("boot", udid)
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as env:
        print(f"PREVIEW_UDID={udid}", file=env)
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
        print(f"\n{description} · Simulator only · {os.environ['GITHUB_SHA']}", file=summary)


def main():
    OUTPUT.mkdir(exist_ok=True)
    bundle = plistlib.loads((APP / "Info.plist").read_bytes())["CFBundleIdentifier"]
    udid = os.environ["PREVIEW_UDID"]
    try:
        subprocess.run(["xcrun", "simctl", "bootstatus", udid, "-b"], check=True, timeout=480)
        simctl("install", udid, str(APP.resolve()))
        capture(udid, bundle)
    finally:
        subprocess.run(["xcrun", "simctl", "shutdown", udid], timeout=60)


if __name__ == "__main__":
    if sys.argv[1:] == ["--boot"]:
        boot()
    else:
        main()
