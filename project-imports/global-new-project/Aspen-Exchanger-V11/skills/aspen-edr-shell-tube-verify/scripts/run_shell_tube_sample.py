from __future__ import annotations

import argparse
import subprocess
import sys
import time
from pathlib import Path

import pyautogui
import win32con
import win32gui
from PIL import ImageGrab


INSTALL_ROOT = Path(r"C:\Program Files\AspenTech\Aspen Exchanger Design and Rating V11.0")
ASPEN_EXE = INSTALL_ROOT / "XEQ" / "AspenEDR.exe"
SAMPLE_DIR = INSTALL_ROOT / "Examples" / "Shell&Tube"
DEFAULT_SAMPLES = [
    "Liquid-Liquid_AEL.EDR",
    "Liquid-Liquid_AHS.EDR",
    "Liquid-Liquid_AMU.EDR",
]

# Coordinates are relative to a maximized Aspen EDR window in the default ribbon layout.
RUN_BUTTON = (512, 73)
WARNINGS_TAB = (505, 196)
RESULTS_EXPANDER = (33, 375)
OVERALL_SUMMARY_NODE = (135, 505)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Open and verify an Aspen EDR shell-and-tube sample."
    )
    parser.add_argument(
        "--output-dir",
        default=".",
        help="Directory for screenshots and logs. Defaults to the current directory.",
    )
    parser.add_argument(
        "--sample",
        default="",
        help="Optional full path to a sample .EDR file.",
    )
    parser.add_argument(
        "--wait-seconds",
        type=float,
        default=6.0,
        help="Seconds to wait after clicking Run. Defaults to 6.",
    )
    return parser.parse_args()


def find_sample(sample_arg: str) -> Path:
    if sample_arg:
        sample_path = Path(sample_arg)
        if not sample_path.exists():
            raise FileNotFoundError(f"Sample file not found: {sample_path}")
        return sample_path

    for name in DEFAULT_SAMPLES:
        candidate = SAMPLE_DIR / name
        if candidate.exists():
            return candidate

    raise FileNotFoundError(f"No preferred sample found under: {SAMPLE_DIR}")


def enum_aspen_windows() -> list[tuple[int, str]]:
    windows: list[tuple[int, str]] = []

    def callback(hwnd: int, _: object) -> None:
        if not win32gui.IsWindowVisible(hwnd):
            return
        title = win32gui.GetWindowText(hwnd)
        if "Aspen Exchanger Design & Rating V11" in title:
            windows.append((hwnd, title))

    win32gui.EnumWindows(callback, None)
    return windows


def find_window_for_sample(sample_name: str) -> tuple[int | None, str | None]:
    for hwnd, title in enum_aspen_windows():
        if sample_name in title:
            return hwnd, title
    return None, None


def focus_window(hwnd: int) -> tuple[int, int, int, int]:
    win32gui.ShowWindow(hwnd, win32con.SW_MAXIMIZE)
    try:
        win32gui.SetForegroundWindow(hwnd)
    except Exception:
        # Windows may reject foreground activation from a background process.
        # Continue anyway because direct clicks still bring the target window forward.
        pass
    time.sleep(0.8)
    return win32gui.GetWindowRect(hwnd)


def click_relative(hwnd: int, coords: tuple[int, int], pause: float = 0.8) -> None:
    left, top, _, _ = focus_window(hwnd)
    x, y = coords
    pyautogui.click(left + x, top + y)
    time.sleep(pause)


def double_click_relative(hwnd: int, coords: tuple[int, int], pause: float = 0.8) -> None:
    left, top, _, _ = focus_window(hwnd)
    x, y = coords
    pyautogui.doubleClick(left + x, top + y)
    time.sleep(pause)


def screenshot_window(hwnd: int, target: Path) -> None:
    rect = focus_window(hwnd)
    image = ImageGrab.grab(bbox=rect, all_screens=True)
    image.save(target)


def launch_sample(sample_path: Path) -> subprocess.Popen[bytes]:
    if not ASPEN_EXE.exists():
        raise FileNotFoundError(f"Aspen executable not found: {ASPEN_EXE}")
    return subprocess.Popen([str(ASPEN_EXE), str(sample_path)])


def wait_for_sample_window(sample_name: str, timeout: float = 30.0) -> tuple[int, str]:
    deadline = time.time() + timeout
    while time.time() < deadline:
        hwnd, title = find_window_for_sample(sample_name)
        if hwnd and title:
            return hwnd, title
        time.sleep(1.0)
    raise TimeoutError(f"Timed out waiting for Aspen sample window: {sample_name}")


def main() -> int:
    args = parse_args()
    output_dir = Path(args.output_dir).resolve()
    output_dir.mkdir(parents=True, exist_ok=True)

    sample_path = find_sample(args.sample)
    sample_name = sample_path.name

    hwnd, title = find_window_for_sample(sample_name)
    launched = False
    if hwnd is None:
        launch_sample(sample_path)
        launched = True
        hwnd, title = wait_for_sample_window(sample_name)

    assert hwnd is not None
    assert title is not None

    before_path = output_dir / "aspen-shell-tube-before-run.png"
    after_run_path = output_dir / "aspen-shell-tube-after-run.png"
    warnings_path = output_dir / "aspen-shell-tube-warnings.png"
    summary_path = output_dir / "aspen-shell-tube-overall-summary.png"

    screenshot_window(hwnd, before_path)
    click_relative(hwnd, RUN_BUTTON, pause=args.wait_seconds)
    screenshot_window(hwnd, after_run_path)
    click_relative(hwnd, WARNINGS_TAB)
    screenshot_window(hwnd, warnings_path)
    click_relative(hwnd, RESULTS_EXPANDER)
    pyautogui.press("right")
    time.sleep(0.6)
    click_relative(hwnd, OVERALL_SUMMARY_NODE, pause=1.2)
    screenshot_window(hwnd, summary_path)

    print(f"sample_path={sample_path}")
    print(f"window_title={title}")
    print(f"launched_new_window={launched}")
    print(f"before_run={before_path}")
    print(f"after_run={after_run_path}")
    print(f"warnings={warnings_path}")
    print(f"overall_summary={summary_path}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # pragma: no cover
        print(f"ERROR: {exc}", file=sys.stderr)
        raise
