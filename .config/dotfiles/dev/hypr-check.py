"""Offline check of the Hyprland Lua config: runs hyprland.lua against a stub
`hl` API and fake sysfs, for a laptop (hybrid) and a desktop. Catches Lua
errors, shows what each host would configure. Does not validate that Hyprland
accepts the values."""
import sys
from lupa import LuaRuntime
cfg = sys.argv[1]
SYSFS = {
 "laptop":  {"/sys/class/dmi/id/chassis_type":"10",
             "/sys/class/drm/card1/device/vendor":"0x10de","/sys/class/drm/card2/device/vendor":"0x8086",
             "/sys/class/drm/renderD128/device/vendor":"0x10de","/sys/class/drm/renderD129/device/vendor":"0x8086"},
 "desktop": {"/sys/class/dmi/id/chassis_type":"3",
             "/sys/class/drm/card0/device/vendor":"0x1002","/sys/class/drm/card1/device/vendor":"0x10de"},
}
for host, files in SYSFS.items():
    lua = LuaRuntime(unpack_returned_tuples=True)
    calls = []
    def record(path, *args): calls.append((path, args))
    lua.globals().py_record = record
    lua.globals().py_files = lua.table_from(files)
    lua.execute(f'''
package.path = "{cfg}/?.lua;{cfg}/?/init.lua;" .. package.path
local real_open = io.open
io.open = function(p, m)
  if p:sub(1,5) == "/sys/" or p:sub(1,6) == "/proc/" then
    local v = py_files[p]; if not v then return nil end
    return {{ read = function() return v end, close = function() end, lines = function() return function() end end }}
  end
  return real_open(p, m)
end
local function proxy(path)
  return setmetatable({{}}, {{
    __index = function(_, k) return proxy(path .. "." .. tostring(k)) end,
    __call  = function(_, ...) py_record(path, ...); return proxy(path .. "()") end,
  }})
end
hl = proxy("hl")
hl_handlers = {{}}
rawset(hl, "on", function(ev, fn) hl_handlers[ev] = fn; py_record("hl.on", ev) end)
rawset(hl, "get_windows", function() return {{}} end)
dofile("{cfg}/hyprland.lua")
hl_handlers["hyprland.start"]()
hl_handlers["workspace.created"]({{ name = "special:ai" }})
hl_handlers["workspace.created"]({{ name = "special:other" }})
''')
    def tab(t):
        try: return {str(k): (tab(v) if hasattr(v,'items') else v) for k,v in t.items()}
        except Exception: return str(t)
    by = {}
    for p,a in calls: by.setdefault(p,[]).append(a)
    print(f"===== {host} =====")
    print("calls:", {k: len(v) for k,v in sorted(by.items()) if not k.startswith("hl.dsp")}, "| dsp calls:", sum(len(v) for k,v in by.items() if k.startswith("hl.dsp")))
    print("env:", {a[0]: a[1] for a in by.get("hl.env",[]) if a[0] in ("AQ_DRM_DEVICES","MOZ_DRM_DEVICE","DOTFILES_UWSM")})
    for a in by.get("hl.window_rule",[]):
        r = tab(a[0])
        if "size" in r or r["name"].startswith("scratchpad"): print("  rule", r["name"], "| match", r["match"], "| ws", r.get("workspace"), "| size", list(r["size"].values()) if isinstance(r.get("size"),dict) else r.get("size"))
    for a in by.get("hl.exec_cmd",[]): print("  exec:", " ".join(str(a[0]).split()))
    print("monitors:", [ (tab(a[0]).get("output"), tab(a[0]).get("mode"), tab(a[0]).get("scale")) for a in by.get("hl.monitor",[])])
