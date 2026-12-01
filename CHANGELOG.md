# Taxi Ride - LindaLuna – Changelog

## v0.1.6 – November 26, 2026

### Warning message only from the History
- No whisper is sent by itself any more about a warning: not when a rider leaves without paying, not when a warned player comes back. The warning itself still comes by itself (orange "!", red line in the cash box, alert in your chat).
- "Warn" in the History sends the whisper, with what he owes (his unpaid rides, or the portal price when none is recorded): "hey, you took my portal without paying (1g) - pls trade or mail it, or I'll have to blacklist you".

### Guilds, "Who?" and free guilds
- The guild of a rider is read when he joins the group, or before the invite with the new "Who?" button on his card (a /who: one click each; it also gives his level and class, so a level 40+ mage is spotted before the invite). Shown on his card ("<WaR LegenD> free", level), in the History tooltip.
- Free guilds (Prices tab, default "WaR LegenD"): portals and water are free. His ride is settled at once (no lock on the portal button, no reminder, no warning), the cash box says "Free (guild)", and he is told by whisper ("WaR LegenD rides free, no need to pay :)", "water is free for WaR LegenD"), in his language.

### Raid instead of a queue
- The party is full (5) and a new call comes: you lead it, so it becomes a raid (40 places) and the call is invited at once; no queue. When the raid you made is down to 4, it goes back to a party (when the game allows it). Option in the settings ("Group full: turn it into a raid").

### Mage tab redesigned
- Header: a big ON DUTY / OFF DUTY button, a "Settings" button (all the options, the new ones included, in a panel instead of always on screen), and a status line (city · spot · water stock · unpaid riders).
- The calls are cards: a coloured bar for the state (yellow new, purple price offered, blue invited, orange in the group not paid, red warned, green paid), the portal icon of the city, the name in the colour of the player's class. 10 calls fit instead of 8.
- Bigger portal button with the portal icon; a "Conjure water (240)" button when water is sold.

### Riders who never come
- An invite not accepted within 90 s is withdrawn: the call is dropped ("did not come" in the History) and the next call gets the place. A rider told to leave his other group gets 90 s more.

### Answers in the rider's language
- The player's language is guessed from his messages (French, German, Spanish, Russian; English otherwise) and the whispers to him are in it, with the amounts written his way (50pa / 1po in French). Option in the settings.

### Stats: days
- New "Days" view: gold per day over the last 14 days (portals and water in the tooltip), the 3 best days, totals for 7 and 14 days.

### Shared reports, water stock, speed
- A rider who leaves without paying (or a ban from the History) is reported to the other mages with the addon; reports show from the first one ("reported by 1 mages").
- Water stock under 240 while on duty: a line and a sound every 10 minutes.
- The History "Clients" view keeps its totals in memory (one pass over the history, recomputed after a change).
- Me or not me: the GUID of the message is used, so "Elra" and "Elra Nova" are both recognised as you.

### Tests
- The off-game tests are now in `tests/` (ignored by the game, see tests/README.md).

### A call for the city I am in
- "WTB to OG" while you stand in OG (same for UC, TB): the call is dropped, nobody is invited. A whisper gets "I'm in OG atm, from here I can only do UC/TB" (once every 5 minutes).

### Mages are not invited
- A mage (his class comes with his chat message) is never invited automatically: his call stays in the list with a "mage" tag, Accept by hand if you want; an "inv" whisper from a mage is not invited either. A level 40+ mage who still joins as a rider taken by the addon is removed from the group and forgotten as a client.

### City names in capitals
- UC, OG, TB everywhere: messages to the riders ("UC up, click it :)", "where to? OG/UC/TB"), the cash box ("UC 2 · TB 1") and the routes in the Mage tab ("OG » UC").

### History: what each player took
- New "Clients" filter: one line per player with the portals he took, the waters he bought, what he paid in all and his unpaid rides (best customers first; search works too).
- Hover any line of the History: that player's totals (portals, waters, paid, unpaid, warning, first and last time).
- Water sales now record the number of waters; older sales are estimated from the price (6 stacks = 120, shown with "~").

### Less "bot", more seller
- Everything the riders read is now short, casual English, with 2 to 4 ways of saying each thing (never the same line twice in a row), sent after a human delay (1.5 to 6 s, longer for a longer line; group lines 0.4 to 1.2 s). Examples: "inv sent :) 50s to Undercity, I'm top of OG bank", "uc up, click it :)", "ty Kro! where to? org/uc/tb", "Thrall 50s pls :)".
- Fewer messages per ride: the long thank-you in the group chat after each portal is gone; a first-time rider gets one short thank-you whisper ("ty! add me if you need a port again, I also come to innkeepers :)"). Regulars get nothing more.
- New file Voice.lua (all the lines in one place). A message written by hand in the Prices tab is still used as is.

### Group cleaned by itself
- 25 s after the portal, a rider who paid and went through is removed from the group, so the next call gets his place (option autoKick).

### Portal order
- The cash box shows who waits for which city ("uc 3 · tb 1"); when nobody waits any more for the city of the portal button, it switches to the city with the most (paid) riders.

### Queue told
- Group full: a waiting rider gets one whisper with his place ("full atm, you're #2 - inv soon :)").

### Session summary
- Going off duty prints the session: time on duty, portals, gold received (and per hour), paid and unpaid riders.

### Money received settles the debts and removes the warning
- Payments stay by trade; the mail is for the one who forgot. Any money from someone who owes a ride (trade, even out of the group, or the gold of a letter when you take it at the mailbox) pays his oldest unpaid rides first, then the current one. When nothing is owed any more, his "did not pay" warning is removed by itself ("Zed paid 1g by mail: 2 unpaid ride(s) settled."). A player warned by hand without a recorded ride: his mailed gold removes the warning. The History shows "(mail)" on rides paid by mail.

### Stonard (and other places without a portal)
- A call naming Stonard (stonard, stonnard, stonar...) or a city of a later expansion (Theramore, Shattrath, Dalaran, Silvermoon, Exodar) is ignored: no invite, no "which city?". A whisper gets: "Sorry, there is no portal to Stonard on this server. I can open portals to Orgrimmar / Undercity / Thunder Bluff."

### Warned player told what he owes
- When a warned player comes back (call, "inv", or joins the group), he gets one whisper: "Hi! Last time you took my portal without paying. Please trade 1g (last ride + this one) before the portal. If it happens again, you will be blacklisted from my portals." The amount adds his unpaid rides and this one.

### Cash box: warned player in the group
- A player with a "did not pay" warning who joins the group: a red line in the chat and a sound, the cash box opens with a red line at the top ("! Zed did not pay last time (x1): get paid first") and his row in red, until he pays.

### Cash box: cities kept right
- A portal no longer changes the city of everyone in the group: a rider who asked for another city keeps it (and is not counted as "portal taken"); the cast city only fills the riders going there or whose city is unknown.
- The double lines saved before the "Kael Voss" fix are merged at login (the city of the call, the payment of the group line).

### Gone without paying: payment asked by whisper
- A rider who takes the portal and leaves without paying gets, once, a whisper: "Hi! You took my portal without paying (50s). Please send the payment by trade or mail, otherwise you will be blacklisted from my portals." (on top of the automatic warning).

### Names "First Last" (Kael Voss)
- On this server the chat writes "Kael Voss" but the group and the trade window give "Kael" + "Voss" (the last name in the realm field). Both are now one player: no more double line in the cash box ("Kael Voss" with the city + "Kael" with the payment and "?"), the payment is matched to his call, "is he in my group?" works for everyone. A real other realm (with spaces) is still dropped. Older entries are renamed at login.

### History: warn, ban, search, pages
- Every line has "Warn" and "Ban" (and "Unwarn" / "Unban"). A warning "did not pay" is not a ban: the player is still invited, but shows an orange "!" in the Mage tab, the cash box and the history, and you are told when he comes back. A rider who leaves without paying gets a warning by himself.
- Search by name (first name, last name or a part of it), pages of 24 lines with < > (or the mouse wheel).
- The "Banned / warned" filter lists both, with since when, the number of times and the reports.

### Cash box fixes
- Opens as soon as a group forms while on duty (even if it had been closed), and stays while you are grouped on duty.
- Destination: a call without a city ("?") no longer blocks it; the city said later (whisper, group chat, "which city?" answer) fills it, and the portal you cast for him wins over everything.
- A payment (trade) or "OK" in the cash box also closes his call in the Mage tab, so the list clears itself.

### New features
- **Water sale on/off in the Mage tab**: a "Sell water (level 55)" box, the same as `/taxi water on | off`.
- **Free water stays free**: water traded while the sale is off, off duty or paused in a dungeon is a gift: no "Thank you! Whisper me next time…" whisper, nothing counted as sold.
- **Portal messages only on duty**: "Portal to … on the way", the thank-you after the portal and "Where do you want to go?" are said only while on duty (not off duty, not paused in a dungeon).
- Mage tab: today's line and the gold per hour line stay shown while paused in a dungeon (they were blank).
- **Loyal customers**: a returning rider is announced ("Grom is back: ride #3 with you") and shows "x3" next to his name in the Mage tab and the cash box.
- **No portal without payment**: while someone in the group has not paid, the portal button turns red ("2 not paid"); left click does nothing and says who, right click casts anyway.
- **Automatic answers**: on duty, whispers like "how much?" / "price?" get the portal and water prices, "where are you?" gets your spot (once a minute per player).
- **Trade ad**: a button in the Mage tab posts your ad in Trade (one click; editable in the Prices tab), shows the wait, and reminds you every 10 minutes.
- **Group full**: 5 in the group and everybody paid, a line and a sound tell you to open the portal.
- **Compact mode**: the "_" button turns the closed window into a small bar (on duty, calls, unpaid, gold/h); click to open, right click for on / off duty.
- **Sounds**: a different sound for a payment, a rider gone without paying, a full group and the ad reminder.
- **Export**: the History tab exports everything as text (date;name;destination;paid;status) to copy.

### Bigger, black window
- The window is bigger (640×660): 8 calls shown instead of 6, wider texts, wider chart and history, tabs at full width.
- Plain black, opaque background (no longer see-through). The gear's transparency setting still exists if wanted.

### History tab
- New "History" tab (`/taxi historique`): every rider with date, name, destination and what he paid (or "Not paid", "Left before", "In progress"). Filters: All / Paid / Unpaid / Banned. "Ban" on an unpaid rider, "Unban" in the ban list (with the number of reports). Mouse wheel to scroll; totals at the bottom. The last 500 riders are kept.

### Payment received: destination asked
- When a rider pays a portal by trade and his city is not known yet (invited by "inv" or by hand), the group chat asks him "Thanks Grom! Where do you want to go: Orgrimmar, Undercity or Thunder Bluff?". His answer (group chat or whisper) fills the cash box and sets the portal button to his city (when no other ride is under way).

### Cash box: destination column
- Each line shows where the rider goes (full city name): the city of his call, or else the portal you cast while he was in the group ("?" until then, "water" for a water buyer).

### Pickup offer removed
- Calls from another capital no longer get the automatic "I can come and get you from X for 1g" whisper. The option, its price and its message are gone from the Mage and Prices tabs (and `/taxi pickup`). Those calls still show in the list; you can accept one by hand.

### Water: thank-you whisper
- After each water sale, the buyer gets a whisper "Thank you! Whisper me next time you need water, add me as a friend!" (once every 10 minutes per buyer).

### Portal announced in the group chat
- When a portal starts (addon button or action bar), the group chat says "Portal to Thunder Bluff on the way, click on it!" (/raid in a raid). Once the portal is up: "Thank you for your trust, add me as a friend for next time! I can also port you to the capitals from any innkeeper.". `/taxi dire` (say / dici) turns it off and on.

### Portal price
- New "Portal" price in the Prices tab (default 50s). It is said in the "on my way" whisper ("portal to Thunder Bluff (50pa)", `{prix}` in a custom message) and used by the cash box reminder. A rider who offered a bigger tip (or agreed a pickup price) keeps his amount.

### Cash box: who paid, who did not
- A small window (shows by itself when you have riders in your group, `/taxi caisse` to open or close it) lists everyone in the group with a clear status: yellow "To pay", green "Paid 1g" (trade), red "Not paid!" once the portal is cast.
- A rider who takes the portal and leaves without paying: red line in the chat, and he stays 2 hours under "Gone without paying" with a "Remind" button (polite message with the price: in the group chat while he is in the group, by whisper once he has left). If he pays later by trade, he turns green.
- "OK" marks a rider as settled by hand (a friend, a free portal, paid another way).
- Bottom line: today's paid riders, gold received and unpaid riders. New file Ledger.lua.

### Whisper "inv": instant invite
- A whisper that only asks for an invite ("inv", "invite", "inv pls", "inv me svp", "can i get an inv"...) invites the player at once, when on duty with auto-invite on. Skull reminder as for calls; no double invite within 10 s; held (with a notice) if the group is full or you are not leader.

### Stats tab: rush hours
- New **Stats** tab (or `/taxi stats`): a chart of the 24 hours of the day, all days added up. Choose **Calls**, **Portals**, **Water**, **Gold** or **Gold/h** (gold received / time on duty at that hour).
- The 3 best hours are in gold and written below the chart; hover a bar for the detail of that hour. Shift + click on Reset starts again.

### Water sold: counted for real
- The water sold is read from the trade window itself: water put by the addon **or by hand**, to a buyer found by the addon or not. Before, only the water put by the addon for a detected buyer counted (often 0).
- The gold of that trade counts as water (shown next to the water sold), no longer as a portal tip.

### Rider already in a group
- *"X is already in a group"* after an invite: the rider (or water buyer) gets *"You are already in a group: leave it and whisper me, I'll invite you right away."* His next whisper invites him again.

### Sellers are not riders
- A message from another **mage** is never taken as a call (portal or water): mages sell, they don't buy. The class comes with the chat message.
- Sellers' ads are left alone too: *"55 Mage Water and Portals for a tip"*, *"porting to all cities, pst"*, *"/w me"*, *"water & portals"*… unless a clear *WTB / LF / need* says otherwise.

### Gold per hour
- Mage tab, bottom line: **On duty 1h23: 45g received · 32g/h**. Only time on duty counts, and the gold received meanwhile (trades, tips, water, mail, loot); spending does not lower it. Off duty (or paused in an instance) the line turns grey and nothing is counted.
- The session goes on across /reload and short relogs; 30 minutes away starts a new one. Right click on the line (or `/taxi session`) starts again. The tooltip also shows today's portals and water.

### Prices tab
- New **Prices** tab (or `/taxi prices`): the water price (6 stacks), the pickup price and the meeting spot, typed by hand (`1`, `1.5`, `1g 50s`).
- The three whispers (water, pickup, portal accepted) can be rewritten, with `{prix}`, `{lieu}`, `{ville}`; a preview shows what is sent. Empty = default message.

### Skull mark
- The skull button now also shows when a water buyer joins the group (it already did for portal riders). Marks stay one click: this client forbids addons to place them alone.
- New key binding (*Key Bindings > AddOns > Taxi Ride*): **Skull on me**. One key press, no need to aim at the button.

### Meeting spot
- `/taxi spot on the bank roof in Org` (FR: `/taxi lieu sur le toit de la banque à OG`): whispers say *"I'm on the bank roof in Org"* instead of the zone, while you are in the zone where you set it. `/taxi spot` alone removes it.

### Water sale, level 55 (mage)
- *"wtb mage water"*, *"WTB water lvl 55"*, *"LF mage water 3 stacks"*, *"anyone selling water?"*, *"cherche eau mage"*… get, at once, a whisper *"I have level 55 water: 1g for 6 stacks (120). I'm in Orgrimmar (Valley of Strength)."* and a group invite. 6 stacks by default, or the amount in the message; a later whisper ("3", "2 stacks") changes it, "no" withdraws the invite.
- Requests for lower water (*"water 45"*), sellers (*WTS*, *free*) and group searches are left alone. The same buyer gets the offer at most every 10 minutes.
- When he opens the trade, the water is put in it and the expected price is shown; once paid, the sale is counted and he leaves the group.
- `/taxi water on | off | 1.5` (price for 6 stacks, 1g by default). Water sold and water in bags show on the Mage tab.

### Better detection in chat
- City names written in two words or with typos: *Under city*, *undercty*, *thunder bluf*, *thunderbuff*, *tunder bluff*, *orgrimar*, *orgimmar*, *ogrimmar*…
- *"LF mage UC"*, *"WTB mage to TB"*: asking for a mage counts when a city is said (or by whisper).
- Short forms: *prt*, *portl*, *protal*, *tele*, *tps*.

### Pickup from another capital (mage)
- New option **Other capitals: offer to come and get the rider** (on by default): a call from a rider in another capital (or another zone) gets a whisper *"I can come and get you in TB for 1g."* "Yes" (or Accept in the addon) invites him.
- These calls stay in view even with *From: here*. No answer within a minute: the call is dropped.
- Price: `/taxi pickup 1.5` (in gold, 1g by default). A rider offering more keeps his tip.
- Auto invite no longer invites riders who are elsewhere.

### Auto invite (mage)
- New option **Invite the rider automatically when a call arrives** (on by default, Mage tab): a new call is accepted at once — group invite, whisper and portal picked — with no click.
- Riders keep being invited while you are already in a group (one portal for several riders); the portal already chosen stays. Only a full group, or not being the leader, holds new calls in the list, with a message; they are invited, oldest first, as soon as a place frees up.
- **Cancel** button on a ride whose rider has not joined the group yet: the invite is withdrawn, the rider is muted for 10 minutes (no auto re-invite) and, with the addon, his call goes back to the other mages.

## v0.1.5 – November 15, 2026

### Trade calls: the right starting city (thanks again Chris!)
- **Trade is shared by every capital**, so a call heard in Trade can come from any city. v0.1.4 put it in the mage's city: a rider in Thunder Bluff writing *"wtb port TB - UC"* showed as **Org » UC** to a mage in Orgrimmar. Now it shows **TB » UC**.
- The start is read from the message: *"TB - UC"*, *"TB > UC"*, *"from TB to UC"*, *"in TB need UC"*, *"UC pls @TB"*, also in French and Italian (*depuis*, *da … a …*). The destination is the city the rider goes **to**, no longer the first one found.
- When the message does not say where the rider is, the call shows **? » UC** and *Trade, any city*. A **Where?** button whispers *"Which city are you in right now?"*; the answer completes the route.
- *From: here* keeps the **? » UC** calls in view (the rider may be right next to you) and hides the ones that say another city.
- Say, Yell and General are heard where you stand: their start is still your city or zone.

### Thank-you note
- Tips go to **Priestael LindaLuna** again.

## v0.1.4 – November 14, 2026

### Mage client: where each call starts (thanks Chris!)
- **Every call shows its route**, the way sellers write it in Trade: **Org » TB**, **SW » Darn**. The start is the capital the rider is standing in, found from the map, so it works whatever the language of either client. A rider outside the capitals keeps *» Thunder Bluff*, with his zone on the second line.
- **"From: all / From: here"** button, next to **Map**. *From: here* shows only the riders in your city (or your zone, outside the capitals) and the players who whisper you. The other calls stay **hidden and silent**: no sound, no blinking, not counted on the minimap button, not on the world map. When the list is empty, it tells you how many calls are waiting elsewhere.
- Made for portal sellers: stand in Orgrimmar, press *From: here*, and you only get Orgrimmar's riders.

## v0.1.3 – November 3, 2026

### Thank-you at the mailbox
- Tips now go to **Luna LindaLuna**.
- **Choose the amount in the note**: a gold / silver / copper box with 1% filled in; type any other amount (or 0, just the message) and it goes into the mail.
- The **"Never ask again"** button is gone: the note stays optional (*Prepare the mail* or *Not today*) and still shows at most once a day, only after real earnings.
- **Horde mages**: mail cannot cross factions, so instead of the tip note they get the Alliance's answer, with a page of Azeroth's history: the Dark Portal, Stormwind in flames, King Llane, the Second War. *Long live the King! For the Alliance!* Button: **Lok'tar ogar!**

## v0.1.2 – November 3, 2026

### The mage can name his price
- **"No" now asks why**: *Busy / AFK*, *Tip too low* or *No, thanks*.
- **Tip too low** = a counter-offer: the mage sets his price with **– / +** and sends it. The rider sees *"Magelda asks 13s for Darnassus"* with **Accept** and **Refuse**. Accept: the ride is the mage's at once, at that price, without a second click. Refuse: the call is cancelled. No answer within a minute: the offer expires. Riders without the addon get the price by whisper and answer "yes".
- After a refused or expired price, the same rider at the same tip no longer reaches that mage; a **higher tip** comes through at once.
- **Busy / AFK**: the mage goes off duty for 10 minutes and comes back by himself; the rider is told and his call goes on to the other mages.
- **No, thanks**: the rider is told; with the option on, he is muted for 10 minutes, as before.

### Rider
- **Tip with – / +** (1 silver, 10 with Shift); the number can still be typed.
- The **city menu of the Taxi map shows the tip** and lets you change it before asking: no more calls sent with an old tip by surprise.

### Window
- **Size and transparency** (gear at the top left): 70–130 %, default 85 %; background **80 % transparent** by default, full under the mouse.
- *Taxi nearby* stays 3 seconds, with the same size and transparency.

## v0.1.1 – November 3, 2026

### World map
- **Mages on duty are small purple dots**, like the party dots: 12 px, a little bigger under the mouse. Right click a dot to ask that mage for a ride.
- Dots and caller icons **keep the same size at every zoom** and on the small or maximized map. Before, they grew when you zoomed in.
- Callers (mage client) show the **icon of the portal they want**.
- The map is followed when it opens, changes zone or zooms.

### Fixes
- **Portals found by name** if WoW Forever uses spell IDs other than Classic's: the Mage client works in any client language.
- Texts that were too long for their button (French and Italian) now use the small font instead of spilling out.
- Mage client: the size buttons of Luna's floating button no longer overlap the Map button; options 22 px apart.
- Calls list: the second line stops before the buttons; a paid ride shows the amount right after the zone.
- Taxi map: rows start under the two-line hint; portals shown as icons, names in the tooltip.
- City menu: the title no longer runs under the close button, and the menu stays on screen.
- *Taxi nearby*: the text no longer runs under the Call button.
- The window comes in front of the world map when opened from a dot.
- Minimap button placed on the edge of the minimap whatever its size.

## v0.1 – October 30, 2026

First version, for testing. **Alliance and Horde**, each on its own network: calls never cross factions.

### Rider client
- Choose your capital (Stormwind, Ironforge, Darnassus · Orgrimmar, Undercity, Thunder Bluff), offer a tip if you like, and press **Call a taxi**.
- Your call goes out on the Taxi Ride network with your zone and position, and is repeated every 30 seconds for up to 10 minutes.
- When a mage accepts, you see who is coming. Their group invite is accepted automatically (can be switched off).
- Shows how many mages are on duty, and how many are in your zone. In the first weeks, it tells you that no mage has portals yet.
- **Taxi nearby**: a small pop-up when a mage on duty is about one minute away on foot. Can be switched off.

### Taxi map (rider client)
- A new tab with **every mage on duty** of your faction who uses the addon: zone, how many seconds away on foot, and the portals they know. Mages off duty, in a dungeon or without portals are not listed, so you only see drivers who can answer.
- **Right click a mage** (or **Ask**), choose the city, and the call goes **to that mage only**. If they don't answer within a minute, every mage on duty is called.
- The same mages appear as **pins on the world map** (option). Right click a pin to ask for a ride.

### Minimap button and Luna's button (mage client)
- The **minimap button** (Luna with a TAXI sign) blinks, with the number of riders waiting, when someone calls. Left click opens the calls, **right click: on or off duty.** Off duty, nothing reaches you and riders stop counting you at once.
- **Luna's floating button**: the same, bigger and movable (Shift+drag). Off by default; size from 24 to 64.

### Mage client
- **Only for mages who know a portal.** A mage without portals is told at login and uses the Rider client; the Mage client switches on by itself when the first portal is learned (level 40). Calls only arrive for the portals you know.
- **On duty** switch. The calls arrive with a sound, riders in your zone first. On duty, your position is shared once a minute with riders of your faction who use the addon: that is how *Taxi nearby* works.
- **No** on a call. With the option on (default), that rider is muted for 10 minutes: no repeat every 30 seconds.
- **Pause in dungeons, raids and battlegrounds** (on by default): no calls reach you there, and riders cannot call from inside.
- **Also reads chat**: Trade, Say, Yell and whispers, so you find riders who don't have the addon. Only real ride requests count: sellers' adverts, group finding (tank, heal, dungeons), summons, "Dark Portal" and calls for the other faction's cities are ignored, and a player who repeats his request is still one call.
- **Accept** invites the rider, whispers them where you are, loads the right portal on the portal button and puts a waypoint on the rider.
- **World map**: every caller is a pin on the zone and continent maps. Hover for name, city and tip; click a pin to accept.
- **Portal button**: one click casts the loaded portal. You can also pick the city by hand.
- **Paid** is detected from the trade window. **Unpaid** blocks the rider for you and reports them to the network; a rider reported by 3 different mages gets a warning sign.
- Today's portals and earnings.

### Thank-you note
- Once a day, at the mailbox, a short thank-you to mages who earned something. It suggests 1% to LindaLuna, or any other amount, or even water and drinks. **Never required, never blocking**, with *Never ask again*. The mail is only prepared: you press Send yourself.

### Good to know
- The game does not let addons cast spells or accept trades on their own: the portal and the trade are always your click.
- Commands: `/taxi` (or `/ride`), `/taxi mage`, `/taxi rider`, `/taxi taximap`, `/taxi map`, `/taxi thanks`.
