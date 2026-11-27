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
 ("WTB Port UC -> ORG","OG"),("wtb port uc->org","OG"),("WTB port UC > ORG","OG"),("wtb port uc => og","OG"),("WTB Port UC - ORG","OG"),
 ("wtb port UC to ORG","OG"),("WTB Port ORG -> UC","UC"),("wtb port TB -> UC","UC"),("WTB port UC→ORG","OG"),("wtb port uc 2 org","OG"),
 ("WTB Port UC >> TB","TB"),("Rogue open u lockboxes",None),
]
parse = lua.eval("function(m) local d, f = ns.ParseRequest(m, false); return d, f end")
bad = 0
for m, exp in tests:
    d, f = parse(m)
    ok = d == exp
    bad += not ok
    print(("OK " if ok else "KO ") + f"{m!r:35} -> {d} from {f}  (attendu {exp})")
print("echecs:", bad)
