import subprocess, sys
p = subprocess.Popen(
    [sys.executable, "-u", "/content/run_wuxia_colab_hy3d.py", "--only", "wuxia_bridge,wuxia_wuguan,wuxia_house_a,wuxia_shop"],
    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1
)
assert p.stdout is not None
for line in p.stdout:
    print(line, end="", flush=True)
rc = p.wait()
print(f"EXIT_CODE={rc}", flush=True)
raise SystemExit(rc)
