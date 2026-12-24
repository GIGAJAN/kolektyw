#!/usr/bin/env python3
"""Records the test videos of the game's mechanics (#1074).

  python godot/tools/mechanics_reel.py <output folder> [ruch|mechaniki] [--only id,id]

Every shot of tools/mechanics_reel.json is played by tools/mechanics_reel.gd in its own Godot, through quiet.py (no window on
screen), with its own empty user folder (never your save), recorded with Godot's movie writer (1280x720, 30 fps, with sound)
and then cut and joined with ffmpeg into <output>/ruch_przed_po.mp4 and <output>/mechaniki.mp4. A shot that fails twice
is left out and named at the end. Needs ffmpeg. On a Linux machine with no screen start it under xvfb-run.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))


def record(shot: str, profile: str, out: str, work: str) -> bool:
    avi = os.path.join(work, "shot.avi")
    clip = os.path.join(out, "clips", "%s_%s.mp4" % (shot, profile))
    home = os.path.join(work, "home")
    for attempt in (1, 2):
        shutil.rmtree(home, ignore_errors=True)
        os.makedirs(home)
        env = dict(os.environ, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, APPDATA=home, REEL_HOME=home,
                   QUIET_TIMEOUT="1500")
        cmd = [sys.executable, os.path.join(HERE, "quiet.py"), "--resolution", "1280x720", "--write-movie", avi,
               "--fixed-fps", "30", "-s", "res://tools/mechanics_reel.gd", "--", shot, profile]
        run = subprocess.run(cmd, env=env, capture_output=True, text=True, errors="replace")
        log = run.stdout + run.stderr
        with open(os.path.join(out, "clips", "%s_%s.log" % (shot, profile)), "w", encoding="utf-8") as f:
            f.write(log)
        cuts = list(zip(map(int, re.findall(r"REEL from (\d+)", log)), map(int, re.findall(r"REEL to (\d+)", log))))
        if ("REEL OK " + shot) in log and cuts and "SCRIPT ERROR" not in log:
            sel = "+".join("between(n,%d,%d)" % (a, b - 1) for a, b in cuts)
            asel = "+".join("between(t,%.4f,%.4f)" % (a / 30.0, b / 30.0) for a, b in cuts)
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", avi,
                            "-vf", "select='%s',setpts=N/30/TB" % sel, "-af", "aselect='%s',asetpts=N/SR/TB" % asel,
                            "-c:v", "libx264", "-preset", "medium", "-crf", "22", "-pix_fmt", "yuv420p", "-r", "30",
                            "-c:a", "aac", "-b:a", "96k", "-ar", "44100", "-ac", "2", clip], check=True)
            os.remove(avi)
            return True
        print("  %s (%s): try %d failed" % (shot, profile, attempt), flush=True)
    return False


def join(clips: list[str], target: str, work: str) -> None:
    listing = os.path.join(work, "list.txt")
    with open(listing, "w") as f:
        f.writelines("file '%s'\n" % c.replace("\\", "/") for c in clips)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", listing, "-c", "copy",
                    "-movflags", "+faststart", target], check=True)
    # Keep it small enough to send around (under 25 MB).
    seconds = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", target],
                                   capture_output=True, text=True).stdout)
    if os.path.getsize(target) > 24e6:
        rate = int(23e6 * 8 / seconds) - 80000
        big = target + ".big.mp4"
        os.replace(target, big)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", big, "-c:v", "libx264", "-b:v", str(rate), "-maxrate",
                        str(rate), "-bufsize", str(rate * 2), "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "64k",
                        "-movflags", "+faststart", target], check=True)
        os.remove(big)
    print("%s: %.0f s, %.1f MB" % (target, seconds, os.path.getsize(target) / 1e6))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("video", nargs="?", default="")
    ap.add_argument("--only", default="", help="record only these shot ids, then join what is there")
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    os.makedirs(os.path.join(out, "clips"), exist_ok=True)
    with open(os.path.join(HERE, "mechanics_reel.json"), encoding="utf-8") as f:
        videos = json.load(f)["videos"]
    only = [s for s in a.only.split(",") if s]
    left_out = []
    work = tempfile.mkdtemp(prefix="zlomiarz_reel_")
    for name, shots in videos.items():
        if a.video and not name.startswith(a.video):
            continue
        clips = []
        for s in shots:
            clip = os.path.join(out, "clips", "%s_%s.mp4" % (s["id"], s["profile"]))
            if not only or s["id"] in only:
                print("%s: %s (%s)" % (name, s["id"], s["profile"]), flush=True)
                if os.path.exists(clip):
                    os.remove(clip)
                if not record(s["id"], s["profile"], out, work):
                    left_out.append("%s (%s)" % (s["id"], s["profile"]))
            if os.path.exists(clip):
                clips.append(clip)
        if clips:
            join(clips, os.path.join(out, name + ".mp4"), work)
    shutil.rmtree(work, ignore_errors=True)
    print("left out: %s" % (", ".join(left_out) or "none"))
    return 1 if left_out else 0


if __name__ == "__main__":
    sys.exit(main())
