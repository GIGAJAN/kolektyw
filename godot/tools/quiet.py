#!/usr/bin/env python3
"""Runs Godot so that the person at the computer does not notice it (#733).

  python godot/tools/quiet.py --headless -s res://test/smoke.gd
  python godot/tools/quiet.py -s res://tools/shot.gd -- cellar out.png

Same arguments as Godot itself; `--path godot` is added when missing.

Why: a screenshot tool needs a real window. Started the plain way, that window jumps in
front of whatever the person is doing, takes the keyboard, grabs the mouse and plays the
place's sounds. Here, on Windows, Godot gets its own invisible desktop (the same mechanism
the lock screen uses): the window exists and renders, but it is never on the screen, cannot
take focus or the mouse. Sound goes to the Dummy driver and the process runs below normal
priority, so a long test run does not make the PC stutter.

Because nobody can see a hung invisible window, there is a time limit (QUIET_TIMEOUT seconds,
default 600) and Godot dies with this script (a Windows job object), never left behind.

Godot is found in: $GODOT, C:/Godot/Godot_v4.8-stable_win64.exe, then `godot` on PATH.
QUIET_SHOW=1 runs it the plain, visible way (to watch what a tool does).

In the cloud there is no graphics card, and Godot would silently fall back to OpenGL, where light and fog look different from the
game. When the software Vulkan driver is there and nobody chose a driver, it is used, so a picture shows Forward+ as the game does
(#1189). QUIET_NO_LAVAPIPE=1 leaves the choice to Godot.
"""
import os
import shutil
import subprocess
import sys
import time

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WIN_EXE = "C:/Godot/Godot_v4.8-stable_win64.exe"
LAVAPIPE = "/opt/lavapipe/lvp_icd.json"  # Vulkan in software (cloud only)
TIMEOUT = float(os.environ.get("QUIET_TIMEOUT", "600"))


def find_godot() -> str:
    exe = os.environ.get("GODOT")
    if exe:
        return exe
    if os.name == "nt" and os.path.exists(WIN_EXE):
        return WIN_EXE
    exe = shutil.which("godot")
    if not exe:
        sys.exit("quiet.py: Godot not found (set GODOT to the executable)")
    return exe


def build_args(argv: list[str]) -> list[str]:
    # Engine arguments end at "--" (everything after it belongs to the script being run).
    cut = argv.index("--") if "--" in argv else len(argv)
    engine, user = argv[:cut], argv[cut:]
    if "--path" not in engine:
        # The project of the folder we are called from (a worker's own worktree), else the one this file sits in.
        here = os.path.join(os.getcwd(), "godot")
        engine = ["--path", here if os.path.exists(os.path.join(here, "project.godot")) else os.path.join(REPO, "godot")] + engine
    if "--headless" not in engine and "--audio-driver" not in engine:
        engine = ["--audio-driver", "Dummy"] + engine  # --headless is already silent
    return engine + user


def run_plain(cmd: list[str]) -> int:
    flags = 0
    if os.name == "nt":
        flags = subprocess.BELOW_NORMAL_PRIORITY_CLASS
    elif "--headless" not in cmd and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a"] + cmd  # no screen at all (cloud, CI): a virtual one
    sys.stdout.flush()
    try:
        # Output handles are named on purpose: the Windows Godot .exe is a window program and prints
        # nothing unless it is handed them (a plain subprocess.run() loses every line).
        return subprocess.run(cmd, creationflags=flags, timeout=TIMEOUT, stdin=subprocess.DEVNULL,
                              stdout=sys.stdout, stderr=sys.stderr).returncode
    except subprocess.TimeoutExpired:
        print("quiet.py: TIMEOUT after %.0f s, Godot was stopped" % TIMEOUT, file=sys.stderr)
        return 124


def run_hidden_desktop(cmd: list[str]) -> int:
    """Windows: start Godot on a desktop of its own, wait, pass its output and exit code on."""
    import ctypes
    import msvcrt
    from ctypes import wintypes as wt

    k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    u32 = ctypes.WinDLL("user32", use_last_error=True)

    class STARTUPINFOW(ctypes.Structure):
        _fields_ = [("cb", wt.DWORD), ("lpReserved", wt.LPWSTR), ("lpDesktop", wt.LPWSTR), ("lpTitle", wt.LPWSTR),
                    ("dwX", wt.DWORD), ("dwY", wt.DWORD), ("dwXSize", wt.DWORD), ("dwYSize", wt.DWORD),
                    ("dwXCountChars", wt.DWORD), ("dwYCountChars", wt.DWORD), ("dwFillAttribute", wt.DWORD),
                    ("dwFlags", wt.DWORD), ("wShowWindow", wt.WORD), ("cbReserved2", wt.WORD),
                    ("lpReserved2", ctypes.c_void_p), ("hStdInput", wt.HANDLE), ("hStdOutput", wt.HANDLE),
                    ("hStdError", wt.HANDLE)]

    class PROCESS_INFORMATION(ctypes.Structure):
        _fields_ = [("hProcess", wt.HANDLE), ("hThread", wt.HANDLE), ("dwProcessId", wt.DWORD), ("dwThreadId", wt.DWORD)]

    class IO_COUNTERS(ctypes.Structure):
        _fields_ = [(n, ctypes.c_ulonglong) for n in ("r", "w", "o", "rb", "wb", "ob")]

    class JOB_BASIC(ctypes.Structure):
        _fields_ = [("PerProcessUserTimeLimit", ctypes.c_longlong), ("PerJobUserTimeLimit", ctypes.c_longlong),
                    ("LimitFlags", wt.DWORD), ("MinimumWorkingSetSize", ctypes.c_size_t),
                    ("MaximumWorkingSetSize", ctypes.c_size_t), ("ActiveProcessLimit", wt.DWORD),
                    ("Affinity", ctypes.c_size_t), ("PriorityClass", wt.DWORD), ("SchedulingClass", wt.DWORD)]

    class JOB_EXTENDED(ctypes.Structure):
        _fields_ = [("Basic", JOB_BASIC), ("IoInfo", IO_COUNTERS), ("ProcessMemoryLimit", ctypes.c_size_t),
                    ("JobMemoryLimit", ctypes.c_size_t), ("PeakProcessMemoryUsed", ctypes.c_size_t),
                    ("PeakJobMemoryUsed", ctypes.c_size_t)]

    u32.CreateDesktopW.restype = wt.HANDLE
    u32.CreateDesktopW.argtypes = [wt.LPCWSTR, wt.LPCWSTR, ctypes.c_void_p, wt.DWORD, wt.DWORD, ctypes.c_void_p]
    k32.CreateJobObjectW.restype = wt.HANDLE
    k32.CreateJobObjectW.argtypes = [ctypes.c_void_p, wt.LPCWSTR]
    k32.SetInformationJobObject.argtypes = [wt.HANDLE, ctypes.c_int, ctypes.c_void_p, wt.DWORD]
    k32.AssignProcessToJobObject.argtypes = [wt.HANDLE, wt.HANDLE]
    k32.SetHandleInformation.argtypes = [wt.HANDLE, wt.DWORD, wt.DWORD]
    k32.CreateProcessW.argtypes = [wt.LPCWSTR, wt.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, wt.BOOL, wt.DWORD,
                                   ctypes.c_void_p, wt.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p]
    k32.WaitForSingleObject.argtypes = [wt.HANDLE, wt.DWORD]
    k32.TerminateProcess.argtypes = [wt.HANDLE, wt.UINT]
    k32.GetExitCodeProcess.argtypes = [wt.HANDLE, ctypes.POINTER(wt.DWORD)]
    k32.ResumeThread.argtypes = [wt.HANDLE]
    k32.CloseHandle.argtypes = [wt.HANDLE]
    u32.CloseDesktop.argtypes = [wt.HANDLE]

    name = "zlomiarz_quiet_%d" % os.getpid()
    desk = u32.CreateDesktopW(name, None, None, 0, 0x10000000, None)  # GENERIC_ALL
    if not desk:
        print("quiet.py: no hidden desktop (error %d), running the plain way" % ctypes.get_last_error(), file=sys.stderr)
        return run_plain(cmd)

    # Godot's prints go straight to our own output (a pipe or a file), so `| tee`, `| grep` work as before.
    sys.stdout.flush()
    sys.stderr.flush()
    si = STARTUPINFOW()
    si.cb = ctypes.sizeof(si)
    si.lpDesktop = name
    inherit = False
    try:
        out = msvcrt.get_osfhandle(sys.stdout.fileno())
        err = msvcrt.get_osfhandle(sys.stderr.fileno())
        for h in (out, err):
            k32.SetHandleInformation(h, 1, 1)  # HANDLE_FLAG_INHERIT
        si.dwFlags = 0x100  # STARTF_USESTDHANDLES
        si.hStdOutput, si.hStdError = out, err
        inherit = True
    except (OSError, ValueError):
        pass  # no usable output of our own: Godot runs without one

    job = k32.CreateJobObjectW(None, None)
    info = JOB_EXTENDED()
    info.Basic.LimitFlags = 0x2000  # KILL_ON_JOB_CLOSE: Godot never outlives this script
    k32.SetInformationJobObject(job, 9, ctypes.byref(info), ctypes.sizeof(info))

    pi = PROCESS_INFORMATION()
    line = ctypes.create_unicode_buffer(subprocess.list2cmdline(cmd))
    # CREATE_SUSPENDED (so it is in the job before it runs) | BELOW_NORMAL_PRIORITY_CLASS
    if not k32.CreateProcessW(None, line, None, None, inherit, 0x4 | 0x4000, None, None, ctypes.byref(si), ctypes.byref(pi)):
        code = ctypes.get_last_error()
        u32.CloseDesktop(desk)
        sys.exit("quiet.py: could not start Godot (error %d): %s" % (code, cmd[0]))
    k32.AssignProcessToJobObject(job, pi.hProcess)
    k32.ResumeThread(pi.hThread)

    code = wt.DWORD(1)
    try:
        end = time.monotonic() + TIMEOUT
        # Short waits, so Ctrl+C reaches Python and the job object takes Godot down with us.
        while k32.WaitForSingleObject(pi.hProcess, 10) == 0x102:  # WAIT_TIMEOUT
            # A game that captures the mouse confines the cursor for the whole session, even from a hidden
            # desktop (measured, #733): hand the cursor back at once, every 10 ms.
            u32.ClipCursor(None)
            if time.monotonic() > end:
                k32.TerminateProcess(pi.hProcess, 124)
                print("quiet.py: TIMEOUT after %.0f s, Godot was stopped" % TIMEOUT, file=sys.stderr)
                break
        k32.WaitForSingleObject(pi.hProcess, 5000)
        k32.GetExitCodeProcess(pi.hProcess, ctypes.byref(code))
    finally:
        k32.CloseHandle(job)
        k32.CloseHandle(pi.hThread)
        k32.CloseHandle(pi.hProcess)
        u32.CloseDesktop(desk)
    return ctypes.c_int32(code.value).value


def main() -> int:
    chosen = any(os.environ.get(k) for k in ("VK_ICD_FILENAMES", "VK_DRIVER_FILES", "QUIET_NO_LAVAPIPE"))
    if os.path.exists(LAVAPIPE) and not os.path.exists("/dev/dri") and not chosen:
        os.environ["VK_ICD_FILENAMES"] = LAVAPIPE
    cmd = [find_godot()] + build_args(sys.argv[1:])
    if os.name == "nt" and "--headless" not in cmd and not os.environ.get("QUIET_SHOW"):
        return run_hidden_desktop(cmd)
    return run_plain(cmd)


if __name__ == "__main__":
    sys.exit(main())
