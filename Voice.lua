-- Taxi Ride: what the riders read. Short, casual English (the riders come from everywhere), several
-- ways to say each thing (never the same line twice in a row), and sent after a human delay:
-- nobody types an answer in 0.1 second.
local _, ns = ...

local CITY = { OG = "Orgrimmar", UC = "Undercity", TB = "Thunder Bluff", SW = "Stormwind", IF = "Ironforge", DN = "Darnassus" }
local TAG = { OG = "OG", UC = "UC", TB = "TB", SW = "SW", IF = "IF", DN = "DN" }
function ns.CityEN(k) return k and CITY[k] or "" end
function ns.TagEN(k) return k and TAG[k] or "" end
-- "org/uc/tb": the cities I can open
function ns.TagList(except)
  local t = {}
  for _, k in ipairs(ns.ORDER) do if ns.CanPortal(k) and k ~= except then t[#t + 1] = TAG[k] end end
  if #t == 0 then for _, k in ipairs(ns.ORDER) do if k ~= except then t[#t + 1] = TAG[k] end end end
  return table.concat(t, "/")
end

local LINES = {
  -- invited for a city
  accept = {
    "inv sent :) {price} to {city}, I'm {place}",
    "sure! {price} for {tag} - I'm {place}",
    "invited, {price} to {city}. I'm {place}",
    "{tag} np :) {price}, I'm {place}",
  },
  -- invited, city not said
  ask = {
    "inv sent! where to? {list}",
    "sure :) which city? {list}",
    "invited - where do you need to go? {list}",
  },
  -- paid, city still unknown (group chat)
  askPaid = {
    "ty {name}! where to? {list}",
    "thx {name} :) which city? {list}",
    "ty {name}, {list}?",
  },
  -- the portal is being cast (group chat)
  castStart = {
    "{city} portal up",
    "{tag} up, click it :)",
    "portal to {city} up",
    "{city} up",
  },
  -- first ride with me: a thank-you, once (whisper)
  thanks = {
    "ty! add me :) I can come take u from any inn to {list}",
    "thx :) add me for next time - I can pick u up at any inn and port u to {list}",
    "ty and safe travels! add me, I can come get u at any inn for {list}",
  },
  -- riders for the same portal, some have not paid (group chat)
  waitPay = {
    "waiting for {names} to pay before I open {tag} :)",
    "{tag} opens as soon as {names} pay ({price})",
    "{names}: {price} pls, {tag} right after :)",
  },
  -- a free guild
  acceptFree = {
    "inv sent :) free for {guild} - {tag}, I'm {place}",
    "{tag} on the house for {guild} :) I'm {place}",
  },
  free = {
    "{guild} rides free, no need to pay :)",
    "free for {guild} :) enjoy",
  },
  waterFree = {
    "water is free for {guild} :) I'm {place}",
    "free water for {guild}, I'm {place} :)",
  },
  -- reminder clicked in the cash box (group chat)
  remind = {
    "{name} {price} pls :)",
    "{name} dont forget the {price} for the port ;)",
    "{name} {price} for the port pls",
  },
  -- water offer
  water = {
    "got lvl 55 water: {price} for 6 stacks, I'm {place}",
    "sure, {price} for 6 stacks of lvl 55 water - I'm {place}",
    "lvl 55 water {price} / 6 stacks, I'm {place}",
  },
  waterThanks = {
    "ty! /w me anytime you need water",
    "enjoy :) /w me next time you need water",
    "thx! add me for water next time",
  },
  -- answers to questions
  faqPrice = {
    "{price} per port ({list}), water {water} for 6 stacks - /w inv",
    "portals {price}, water {water} for 6 stacks. /w inv :)",
  },
  faqWhere = {
    "I'm {place} - /w inv and I invite you",
    "{place} :) /w inv",
  },
  -- group full, he waits
  queue = {
    "group full rn, you're next - inv in a min",
    "full atm, you're #{pos} - inv soon :)",
    "one sec, group is full - you're #{pos}",
  },
  -- already in another group
  inGroup = {
    "you're in a group - leave it and /w me, I'll reinvite",
    "can't inv you, you're in a group - leave it and /w me :)",
  },
  -- Stonard & co
  noPortal = {
    "sry, no {where} portal on this server - only {list}",
    "no portal to {where} here sadly, only {list}",
  },
  -- he asks for the city I am in
  sameCity = {
    "I'm in {here} atm, from here I can only do {list}",
    "sry I'm in {here} rn - I can port you to {list} only",
  },
  -- which city are you in (button in the Mage tab)
  where = {
    "hey, which city are you in?",
    "hi :) which city are you in rn?",
  },
  -- took the portal and left without paying
  unpaid = {
    "hey, you took my portal without paying ({price}) - pls trade or mail it, or I'll have to blacklist you",
    "you left without paying the portal ({price}) - pls send it by trade or mail, otherwise you're blacklisted",
  },
  -- a warned player comes back
  warn = {
    "hey, last time you didn't pay the portal - {price} for both rides pls before I open. next time it's a blacklist",
    "you still owe me the last portal - {price} with this one pls, or it's a blacklist next time",
  },
  warnNow = {
    "hey, last time you didn't pay - {price} before the portal pls, next time it's a blacklist",
  },
}


-- the same lines in the rider's language (when he wrote in it); missing ones fall back to English
local LOCAL = {
  fr = {
    accept = { "inv envoyée :) {price} pour {tag}, je suis {place}", "ok ! {price} pour {tag} - je suis {place}", "invité, {price} pour {tag}. je suis {place}" },
    ask = { "inv envoyée ! tu vas où ? {list}", "ok :) quelle ville ? {list}" },
    askPaid = { "merci {name} ! tu vas où ? {list}", "merci {name} :) quelle ville ? {list}" },
    acceptFree = { "inv envoyée :) gratuit pour {guild} - {tag}, je suis {place}" },
    free = { "{guild} c'est gratuit, pas besoin de payer :)" },
    waterFree = { "l'eau est gratuite pour {guild} :) je suis {place}" },
    thanks = { "merci ! ajoute-moi :) je peux venir te chercher à n'importe quelle auberge pour {list}", "merci et bon voyage ! ajoute-moi, je viens te chercher à n'importe quelle auberge pour {list}" },
    remind = { "{name} {price} stp :)", "{name} n'oublie pas les {price} du portail ;)" },
    water = { "j'ai de l'eau niv 55 : {price} les 6 stacks, je suis {place}", "ok, {price} les 6 stacks d'eau 55 - je suis {place}" },
    waterThanks = { "merci ! /w moi quand tu as besoin d'eau", "bon appétit :) /w moi pour l'eau la prochaine fois" },
    faqPrice = { "{price} le portail ({list}), eau {water} les 6 stacks - /w inv" },
    faqWhere = { "je suis {place} - /w inv et je t'invite" },
    queue = { "groupe plein, tu es le prochain - inv dans une minute", "groupe plein, tu es #{pos} - inv bientôt :)" },
    inGroup = { "tu es déjà dans un groupe - quitte-le et /w moi, je te réinvite" },
    noPortal = { "désolé, pas de portail pour {where} sur ce serveur - seulement {list}" },
    sameCity = { "je suis à {here}, d'ici je peux faire {list} seulement" },
    unpaid = { "salut, tu as pris mon portail sans payer ({price}) - envoie-le par échange ou courrier stp, sinon blacklist" },
    warn = { "salut, tu n'as pas payé le dernier portail - {price} pour les deux stp avant que j'ouvre. la prochaine fois c'est la blacklist" },
    warnNow = { "salut, tu n'as pas payé la dernière fois - {price} avant le portail stp, la prochaine fois c'est la blacklist" },
  },
  de = {
    accept = { "inv raus :) {price} nach {tag}, ich bin {place}", "klar! {price} nach {tag} - ich bin {place}" },
    ask = { "inv raus! wohin? {list}", "klar :) welche stadt? {list}" },
    askPaid = { "danke {name}! wohin? {list}" },
    acceptFree = { "inv raus :) gratis für {guild} - {tag}, ich bin {place}" },
    free = { "{guild} fährt gratis, nicht zahlen :)" },
    waterFree = { "wasser ist gratis für {guild} :) ich bin {place}" },
    thanks = { "danke! adde mich :) ich hol dich in jedem gasthaus ab, portal nach {list}", "danke und gute reise! adde mich, ich hol dich in jedem gasthaus ab für {list}" },
    remind = { "{name} {price} bitte :)" },
    water = { "hab lvl 55 wasser: {price} für 6 stacks, ich bin {place}" },
    waterThanks = { "danke! /w mich, wenn du wasser brauchst" },
    faqPrice = { "{price} pro portal ({list}), wasser {water} für 6 stacks - /w inv" },
    faqWhere = { "ich bin {place} - /w inv und ich lade dich ein" },
    queue = { "gruppe voll, du bist als nächstes dran - inv gleich", "gruppe voll, du bist #{pos} - inv gleich :)" },
    inGroup = { "du bist in einer gruppe - verlass sie und /w mich, dann lade ich dich ein" },
    noPortal = { "sorry, kein portal nach {where} auf diesem server - nur {list}" },
    sameCity = { "ich bin in {here}, von hier kann ich nur {list}" },
    unpaid = { "hey, du hast mein portal ohne zu zahlen genommen ({price}) - bitte per handel oder post schicken, sonst blacklist" },
    warn = { "hey, das letzte portal ist noch offen - {price} für beide bitte, bevor ich öffne. nächstes mal blacklist" },
    warnNow = { "hey, letztes mal nicht bezahlt - {price} vor dem portal bitte, nächstes mal blacklist" },
  },
  es = {
    accept = { "inv enviada :) {price} a {tag}, estoy {place}", "claro! {price} a {tag} - estoy {place}" },
    ask = { "inv enviada! a dónde? {list}", "claro :) qué ciudad? {list}" },
    askPaid = { "gracias {name}! a dónde? {list}" },
    acceptFree = { "inv enviada :) gratis para {guild} - {tag}, estoy {place}" },
    free = { "{guild} viaja gratis, no hace falta pagar :)" },
    waterFree = { "el agua es gratis para {guild} :) estoy {place}" },
    thanks = { "gracias! agrégame :) puedo buscarte en cualquier posada y llevarte a {list}", "gracias y buen viaje! agrégame, te busco en cualquier posada para {list}" },
    remind = { "{name} {price} porfa :)" },
    water = { "tengo agua nivel 55: {price} por 6 stacks, estoy {place}" },
    waterThanks = { "gracias! /w cuando necesites agua" },
    faqPrice = { "{price} el portal ({list}), agua {water} por 6 stacks - /w inv" },
    faqWhere = { "estoy {place} - /w inv y te invito" },
    queue = { "grupo lleno, eres el siguiente - inv en un minuto", "grupo lleno, eres el #{pos} - inv pronto :)" },
    inGroup = { "estás en un grupo - sal y /w, te invito de nuevo" },
    noPortal = { "lo siento, no hay portal a {where} en este servidor - solo {list}" },
    sameCity = { "estoy en {here}, desde aquí solo puedo {list}" },
    unpaid = { "hola, tomaste mi portal sin pagar ({price}) - mándalo por comercio o correo porfa, si no, lista negra" },
    warn = { "hola, el último portal sigue sin pagar - {price} por los dos antes de abrir porfa. la próxima, lista negra" },
    warnNow = { "hola, la última vez no pagaste - {price} antes del portal porfa, la próxima, lista negra" },
  },
  ru = {
    accept = { "инвайт отправил :) {price} в {tag}, я {place}", "конечно! {price} в {tag} - я {place}" },
    ask = { "инвайт отправил! куда? {list}" },
    askPaid = { "спасибо {name}! куда? {list}" },
    acceptFree = { "инвайт отправил :) для {guild} бесплатно - {tag}, я {place}" },
    free = { "{guild} - бесплатно, платить не нужно :)" },
    waterFree = { "вода для {guild} бесплатно :) я {place}" },
    thanks = { "спасибо! добавь в друзья :) могу забрать тебя из любой таверны и отправить в {list}" },
    remind = { "{name} {price} пожалуйста :)" },
    water = { "есть вода 55 уровня: {price} за 6 стаков, я {place}" },
    waterThanks = { "спасибо! пиши, если нужна вода" },
    faqPrice = { "портал {price} ({list}), вода {water} за 6 стаков - пиши inv" },
    faqWhere = { "я {place} - пиши inv и я приглашу" },
    queue = { "группа полная, ты следующий - инвайт через минуту", "группа полная, ты #{pos} - скоро инвайт :)" },
    inGroup = { "ты в группе - выйди и напиши мне, я приглашу" },
    noPortal = { "извини, портала в {where} на этом сервере нет - только {list}" },
    sameCity = { "я в {here}, отсюда могу только {list}" },
    unpaid = { "привет, ты взял мой портал и не заплатил ({price}) - пришли через обмен или почту, иначе чёрный список" },
    warn = { "привет, прошлый портал не оплачен - {price} за оба перед порталом, в следующий раз чёрный список" },
    warnNow = { "привет, в прошлый раз не заплатил - {price} перед порталом, в следующий раз чёрный список" },
  },
}
-- amounts as the rider writes them: "50pa / 1po" in French, "50s / 1g" otherwise
local function priceFor(lang, silver)
  if lang ~= "fr" then return ns.PriceEN(silver) end
  local g, s = math.floor(silver / 100), silver % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. "po" end
  if s > 0 or g == 0 then t[#t + 1] = s .. "pa" end
  return table.concat(t, " ")
end

local last = {}
-- one line of that kind, with its {words} filled (never the same as the previous one)
-- v.to = the player it is for (his language), v.silver / v.waterSilver = amounts to write his way
function ns.Line(kind, v)
  v = v or {}
  local lang = v.lang or (v.to and ns.LangOf and ns.LangOf(v.to))
  if ns.db and ns.db.answerLang == false then lang = nil end
  local list = (lang and LOCAL[lang] and LOCAL[lang][kind]) or LINES[kind]
  if not list then return "" end
  if v.silver then v.price = priceFor(lang, v.silver) end
  if v.waterSilver then v.water = priceFor(lang, v.waterSilver) end
  kind = kind .. (lang or "")
  local i = 1
  -- the Prices tab preview stays on the first line (no flicker); a real message picks one
  if not v.preview then
    i = math.random(#list)
    if #list > 1 and i == last[kind] then i = i % #list + 1 end
    last[kind] = i
  end
  return (list[i]:gsub("{(%a+)}", function(k) return tostring(v[k] or "") end))
end

-- sent after a human delay: a short look, then typing (fast = a quick group line)
function ns.SayLater(text, chan, target, fast)
  if not text or text == "" then return end
  local delay = fast and (0.4 + math.random() * 0.8) or math.min(6, 1.5 + math.random() * 1.5 + #text * 0.03)
  C_Timer.After(delay, function() pcall(SendChatMessage, text, chan, nil, target) end)
end
function ns.GroupChan() return IsInRaid() and "RAID" or "PARTY" end
