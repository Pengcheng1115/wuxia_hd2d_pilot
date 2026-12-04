import os, subprocess, sys
only = os.environ.get("WUXIA_ONLY", "").strip()
cmd = [sys.executable, "-u", "/content/run_wuxia_colab_hy3d.py"]
if only:
    cmd.extend(["--only", only])
p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
assert p.stdout is not None
for line in p.stdout:
    print(line, end="", flush=True)
rc = p.wait()
print(f"EXIT_CODE={rc}", flush=True)
raise SystemExit(rc)
