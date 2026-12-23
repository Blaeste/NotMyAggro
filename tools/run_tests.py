"""Not My Aggro : lance tests/test_*.lua hors du jeu, chacun avec Lua 5.1 et LuaJIT, en parallèle.
Usage : python tools/run_tests.py [motif]        (il faut « pip install lupa »)
Dans un test : New(options) donne une session de jeu neuve (tools/sim.lua) ; eq(obtenu, attendu, message).
"""
import glob, importlib, os, subprocess, sys, time
from concurrent.futures import ProcessPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/")
PRELUDE = r'''
local root = ...
ROOT = root
local realType, base = type, {}
for k, v in pairs(_G) do base[k] = v end
function New(opt)
    for k in pairs(_G) do if base[k] == nil and k ~= "New" and k ~= "eq" and k ~= "CASES" then _G[k] = nil end end
    for k, v in pairs(base) do _G[k] = v end
    return assert(loadfile(root .. "/tools/sim.lua"))(root, opt)
end
CASES = 0
function eq(a, b, m) CASES = CASES + 1 if a ~= b then error((m or "") .. " : obtenu " .. tostring(a) .. ", attendu " .. tostring(b), 2) end end
base.New, base.eq, base.ROOT = New, eq, root
'''


def run(job):
    path, vm = job
    t = time.time()
    try:
        L = importlib.import_module("lupa." + vm).LuaRuntime(unpack_returned_tuples=True)
        L.execute(PRELUDE, ROOT)
        L.eval("function(p) local f, e = loadfile(p) if not f then error(e, 0) end local ok, m = xpcall(f, debug.traceback)"
               " if not ok then error(m, 0) end end")(path)
        return path, vm, int(L.eval("CASES")), time.time() - t, None
    except Exception as e:
        return path, vm, 0, time.time() - t, str(e)


if __name__ == "__main__":
    pat = sys.argv[1] if len(sys.argv) > 1 else ""
    files = [f for f in sorted(glob.glob(ROOT + "/tests/test_*.lua")) if pat in os.path.basename(f)]
    jobs = [(f, vm) for f in files for vm in ("lua51", "luajit21")]
    t0, bad, cases = time.time(), 0, 0
    with ProcessPoolExecutor(min(8, os.cpu_count() or 2)) as ex:
        for path, vm, n, dt, err in ex.map(run, jobs):
            cases += n
            bad += err is not None
            print(f"{'ECHEC' if err else 'OK   '} {os.path.basename(path):24} {vm:9} {n:6} controles {dt:5.1f} s" + (f"\n{err}" if err else ""))
    texts = subprocess.run([sys.executable, ROOT + "/tools/check_texts.py"], capture_output=True, text=True, encoding="utf-8")
    print(texts.stdout.strip() + texts.stderr)
    bad += texts.returncode != 0
    print(f"\n{len(jobs)} lots, {cases} controles, {bad} echec(s), {time.time() - t0:.1f} s")
    sys.exit(1 if bad else 0)
