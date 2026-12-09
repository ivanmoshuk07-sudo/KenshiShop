-- Departed-NPC watcher: removes members of departed squads outside player towns
-- with GameWorld:destroy, re-resolving each handle, and releases empty identities.
package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local retired,retiredBuildings,released={},{},{}
package.loaded['Core.Police.Services.Store']={
 evacuationReady=function()return true end,
 hasRetiredPlatoons=function()return next(retired)~=nil end,
 retiredPlatoon=function(id)return retired[id]==true end,
 retiredBuilding=function(k)return retiredBuildings[k]==true end,
 releasePlatoon=function(id)if retired[id] then retired[id]=nil;released[#released+1]=id;return true end return false end}
local groups={{},{}}
package.loaded['Core.Police.Services.Roster']={platoons=function()
 local copy={{},{}}
 for i=1,2 do for _,p in ipairs(groups[i])do copy[i][#copy[i]+1]=p end end
 return copy,true
end}
package.loaded['Core.NPC.Transport']={members=function(_,p)
 local out={}
 for _,c in ipairs(p.chars)do if not c.gone then out[#out+1]={key=c.key,char=c}end end
 return out
end}
local playerTown={getFaction=function()return {isThePlayer=function()return true end}end}
local npcTown={getFaction=function()return {isThePlayer=function()return false end}end}
local destroyed,throw={},nil
local hours=100
local world={initialized=true,gameResetting=false,
 getTimeStamp_inGameHours=function()return {getTotalHours=function()return hours end}end,
 destroy=function(_,c,justUnloaded,reason)
  if throw then error(throw) end
  assert(justUnloaded==false and reason=='KenshiShop: left town')
  assert(not c.gone,'a removed character must never be destroyed twice')
  c.gone=true;destroyed[#destroyed+1]=c.key;return true
 end}
function getGameWorld()return world end
local function hand(id)return {toString=function(self)return self.id end,isNull=function(self)return self.id==nil end,id=id}end
local function char(key,town)
 local c={key=key,town=town}
 c.getHandle=function()return {toString=function()return key end,isNull=function()return false end,
  getCharacter=function()if not c.gone then return c end end}end
 c.getCurrentTownLocation=function(self)return self.town end
 return c
end
local function squad(id,home,members)
 return {id=id,chars=members,squadTemplate={stringID='7800-KenshiShop.mod'},
  getPlatoonStringID=function(self)return self.id end,
  getFaction=function()return {getData=function()return {stringID='400-KenshiShop.mod'}end}end,
  getOwnerships=function()return {_homeBuilding=hand(home)}end}
end
local Despawn=require('Core.Police.Services.Despawn')
local function pass()for _=1,120 do Despawn.tick()end end

-- A departed squad: one member still inside the player town, one outside.
local inside,out=char('a1',playerTown),char('a2',nil)
local gone=squad('gone',nil,{inside,out})
-- The same string ID reused by an active squad homed in a working building.
local busy=squad('busy','shop',{char('b1',nil)})
-- A squad that never left town is never touched, even outside.
local serving=squad('serving',nil,{char('s1',nil)})
local far=squad('far',nil,{char('f1',nil)})
retired.gone=true;retired.busy=true;retired.far=true
groups={{gone,busy,serving},{far}}
pass()
assert(#destroyed==1 and destroyed[1]=='a2','only the departed member outside the town is removed')
assert(Despawn.touched('gone') and not Despawn.touched('busy') and not Despawn.touched('serving'))
assert(#released==0,'a squad with a member left is not released')
inside.town=npcTown -- walked out past the borders, near an NPC town
pass()
assert(#destroyed==2 and destroyed[2]=='a1')
assert(released[1]=='gone' and not retired.gone,'an emptied identity is released')
pass()
assert(#destroyed==2,'nothing more to do; busy, serving and unloaded squads untouched')
assert(retired.busy and retired.far)

-- A member that cannot leave (blocked path) is removed in place after 60
-- game minutes inside; a moving squad is not.
local stuckCat=char('m1',playerTown)
local mars=squad('mars',nil,{stuckCat})
retired.mars=true;groups={{mars},{}}
pass();assert(#destroyed==2,'just started: waits')
hours=hours+0.5;pass();assert(#destroyed==2,'30 game minutes: still waits')
hours=hours+0.6;pass()
assert(destroyed[3]=='m1' and released[#released]=='mars','stuck member removed after 60 game minutes and released')
assert(table.concat(require('Diagnostics').history(10),'\n'):find('member=m1 result=DESTROYED why=STUCK',1,true))
-- A binding failure stops the watcher instead of repeating every pass.
throw='bad overload'
local lost=squad('lost',nil,{char('l1',nil)})
retired.lost=true;groups={{lost},{}}
pass()
assert(not Despawn.touched('lost') and Despawn.status():find('DISABLED',1,true))
throw=nil;pass()
assert(#destroyed==3,'disabled until reset')
Despawn.reset();pass()
assert(destroyed[4]=='l1' and Despawn.status():find('watcher=ON',1,true))
-- KS.purge(true): purged squads go at once, even inside the player town and
-- even when homed in a working shop; unpurged departed squads keep the rules.
local barman=char('p1',playerTown)
local bar=squad('bar',  'shop',{barman,char('p2',playerTown)})
local waiting=squad('waiting',nil,{char('w1',playerTown)})
retired.bar=true;retired.waiting=true;groups={{bar,waiting},{}}
Despawn.purge({'bar'})
local before=#destroyed
pass()
assert(#destroyed==before+2,'both purged members removed in place')
assert(released[#released]=='bar' and not retired.bar,'purged identity released once empty')
assert(retired.waiting and not Despawn.touched('waiting'),'a departed squad inside the town still waits')
assert(table.concat(require('Diagnostics').history(20),'\n'):find('member=p1 result=DESTROYED why=PURGE',1,true))
-- The purge mark does not survive a session reset (the saved departed flag does).
local again=squad('again','shop',{char('g1',playerTown)})
retired.again=true;groups={{again},{}}
Despawn.purge({'again'});Despawn.reset();pass()
assert(not Despawn.touched('again'),'after reset only the normal departed rules apply')
print('Departed NPC watcher: outside-only removal, stuck timeout, handle re-resolve, active-home guard, release, disable and purge OK')
