"""Run a command while asking Windows not to sleep (ES_CONTINUOUS | ES_SYSTEM_REQUIRED); released when it exits.
No power settings are changed.   python keepawake.py CMD [ARGS...]"""
import ctypes, subprocess, sys
ctypes.windll.kernel32.SetThreadExecutionState(0x80000000 | 0x00000001)
try:
    sys.exit(subprocess.call(sys.argv[1:]))
finally:
    ctypes.windll.kernel32.SetThreadExecutionState(0x80000000)
