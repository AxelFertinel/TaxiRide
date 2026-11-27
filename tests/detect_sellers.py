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
 ("55 Mage Water and Portals for a tip",(None,None)),("Porting to all cities, pst",(None,None)),("Portals UC TB ORG /w me",(None,None)),
 ("selling mage water 55 pst",(None,None)),("water & portals for tips",(None,None)),("Free water and portals at the bank",(None,None)),
 ("wtb port UC will tip",("UC",None)),("LF port UC, tip",("UC",None)),("wtb mage water",(None,True)),("WTB Port UC -> ORG",("OG",None)),
 ("need water, will tip",(None,True)),("anyone selling water?",(None,True)),("LF portal TB pst",("TB",None)),("WTB portal to Org from UC",("OG",None)),("anyone available to port me to UC?",("UC",None)),
]
parse = lua.eval("function(m) local d = ns.ParseRequest(m, false); local w = ns.ParseWater(m, false); return d, w end")
bad = 0
for m, exp in tests:
    d, f = parse(m)
    ok = (d, f) == exp
    bad += not ok
    print(("OK " if ok else "KO ") + f"{m!r:35} -> {d} from {f}  (attendu {exp})")
print("echecs:", bad)
