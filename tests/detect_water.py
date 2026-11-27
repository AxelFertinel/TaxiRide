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
for f in ["Locales.lua","Core.lua","Detect.lua","Water.lua"]:
    src = open(os.path.join(d,f),encoding='utf-8').read()
    lua.execute("local chunk = assert(load(...)); chunk('TaxiRide', ns)", src)
lua.execute("ns.SetupFaction()")
import os as _o
FACTION=_o.environ.get("FAC","Horde")
tests = [
 ("wtb mage water",(True,None)),("WTB water lvl 55",(True,None)),("wtb 55 water",(True,None)),("LF mage water 3 stacks",(True,3)),
 ("wtb water x6",(True,6)),("need water pls",(True,None)),("wtb crystal water",(True,None)),("WTB conjured water 120",(True,6)),
 ("anyone selling water?",(True,None)),("wtb water 45",(None,None)),("wtb water lvl 35",(None,None)),("WTS water 55",(None,None)),
 ("LF healer need water",(None,None)),("wtb drinks lvl 60",(True,None)),("cherche eau mage",(True,None)),("wtb watter",(True,None)),
 ("wtb mage water 60x",(True,3)),("wtb water 6 stacks pls",(True,6)),("qqn vend de l eau ?",(True,None)),("WTS water lvl 55 1g/6 stacks",(None,None)),("wtb water 2 stack",(True,2)),("free water anyone",(None,None)),("mage water?",(True,None)),
 ("water",(None,None)),("lf 55 water mage",(True,None)),("wtb h2o",(True,None)),("WTB Mage Water/Food lvl 55",(True,None)),
]
parse = lua.eval("function(m) local a, b = ns.ParseWater(m, false); return a, b end")
bad = 0
for m, exp in tests:
    d, f = parse(m)
    ok = (d, f) == exp
    bad += not ok
    print(("OK " if ok else "KO ") + f"{m!r:35} -> {d} from {f}  (attendu {exp})")
print("echecs:", bad)
