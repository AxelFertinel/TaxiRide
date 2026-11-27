import lupa, sys, os
lua = lupa.LuaRuntime()
d = sys.argv[1]
lua.execute(r'''
local any = setmetatable({}, {__index=function() return function() end end})
function CreateFrame() return setmetatable({}, {__index=function() return function() return any end end}) end
GetLocale=function() return "frFR" end
TaxiServiceLLDB = {}
C_Timer = {After=function() end, NewTicker=function() return any end}
SlashCmdList = {}
UnitFactionGroup=function() return "Horde" end
UnitClass=function() return "Mage","MAGE" end
ns = {}
''')
for f in ["Locales.lua","Core.lua","Detect.lua"]:
    src = open(os.path.join(d,f),encoding='utf-8').read()
    lua.execute("local chunk = assert(load(...)); chunk('TaxiRide', ns)", src)
lua.execute("ns.SetupFaction()")
import os as _o
FACTION=_o.environ.get("FAC","Horde")
tests = [
 ("WTB port Thunder Bluff","TB"),("wtb port thunderbluf","TB"),("LF port tunder bluff","TB"),("wtb port thunder bluf","TB"),
 ("LF port thunderblufff","TB"),("wtb portal thunderbuff","TB"),("LF port TB pls","TB"),("wtb port bluff","TB"),
 ("WTB port Orgrimmar","OG"),("wtb port orgimmar","OG"),("LF port org rimmar","OG"),("LF port orgrimar","OG"),("wtb port ogrimmar","OG"),("LF port OG","OG"),
 ("WTB port Undercity","UC"),("wtb port undercty","UC"),("lf port under cty","UC"),("lf port undercit","UC"),("lf port fossoyeuse","UC"),

 ("WTB PORTAL Under city", "UC"), ("LF port UC", "UC"), ("wtb port to undercity", "UC"),
 ("LF mage to TB", "TB"), ("WTB mage UC pls", "UC"), ("need portal thunder bluff", "TB"),
 ("LF tp orgrimar", "OG"), ("wtb port TB - UC", "UC"), ("LF portal", "?"), ("anyone port to org?", "OG"),
 ("WTB prt UC", "UC"), ("LF mage for dungeon", None), ("WTB mana pot", None), ("WTS portals UC TB", None),
 ("LFM deadmines need tank", None), ("LF mage", None), ("wtb port under city", "UC"), ("LF port thunder", "TB"),
]
parse = lua.eval("function(m) local d, f = ns.ParseRequest(m, false); return d, f end")
bad = 0
for m, exp in tests:
    d, f = parse(m)
    ok = d == exp
    bad += not ok
    print(("OK " if ok else "KO ") + f"{m!r:35} -> {d} from {f}  (attendu {exp})")
print("echecs:", bad)
