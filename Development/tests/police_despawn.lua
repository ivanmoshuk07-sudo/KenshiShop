-- TEST despawn of departed chief squads: preview, unload wait, engine destroy and census.
package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local function hand(id)
 return {toString=function(self)return self.id end,isNull=function(self)return self.id==nil end,id=id}
end
local retired={}
package.loaded['Core.Police.Services.Store']={
 evacuationReady=function()return true end,
 retiredPlatoon=function(id)return retired[id]==true end}
local groups={{},{}}
package.loaded['Core.Police.Services.Roster']={platoons=function()
 local copy={{},{}}
 for i=1,2 do for _,p in ipairs(groups[i])do copy[i][#copy[i]+1]=p end end
 return copy,true
end}
local destroyed,removes={},true
local faction={destroyPlatoon=function(_,p)
 destroyed[#destroyed+1]=p.id
 if removes then
  for i=1,2 do for k=#groups[i],1,-1 do if groups[i][k]==p then table.remove(groups[i],k)end end end
 end
end}
function getGameWorld()
 return {factionMgr={getFactionByStringID=function(_,id)assert(id=='400-KenshiShop.mod');return faction end}}
end
local handlers,nextToken={},0
Events={on=function(name,fn)assert(name=='MyGUI::Gui::eventFrameStart');nextToken=nextToken+1;handlers[nextToken]=fn;return nextToken end,
 off=function(t)handlers[t]=nil end}
local function frames(n)for _=1,n do for _,fn in pairs(handlers)do fn()end end end
local function watching()return next(handlers)~=nil end
local function chief(id,loaded)
 local bb={targetTown={getHandle=function()return hand('origin')end},
  getCurrentPackage=function()return {packageData={stringID='11303-KenshiShop.mod'}}end}
 return {id=id,squadTemplate={stringID='310-KenshiShop.mod'},getPlatoonStringID=function(self)return self.id end,
  getBlackboard=function()return bb end,getOwnerships=function()return {_homeBuilding=hand(nil)}end,
  getActivePlatoon=function(self)return self.loaded and {} or nil end,loaded=loaded}
end
local Despawn=require('Core.Police.Services.Despawn')

local gone=chief('gone',true)
local serving=chief('serving',true)
groups={{gone,serving},{}}
retired.gone=true
local preview=table.concat(Despawn.chief(false),'\n')
assert(preview:find('DEPARTED pid=gone state=LOADED departed=true',1,true),preview)
assert(preview:find('ACTIVE_CHIEF_SKIPPED pid=serving',1,true),preview)
assert(not watching() and #destroyed==0,'preview must not queue or destroy')

local queued=table.concat(Despawn.chief(true),'\n')
assert(queued:find('QUEUED pid=gone',1,true) and queued:find('WATCHING',1,true) and watching(),queued)
frames(180)
assert(#destroyed==0,'a loaded squad is never destroyed')
-- The player walks away: the engine moves the squad to the unloaded list.
gone.loaded=false
groups={{serving},{gone}}
frames(60)
assert(#destroyed==1 and destroyed[1]=='gone' and not watching())
assert(#groups[2]==0 and groups[1][1]==serving,'only the departed chief is removed')
do
 local history=table.concat(require('Diagnostics').history(30),'\n')
 assert(history:find('pid=gone check=LOADED',1,true) and history:find('pid=gone check=UNLOADED',1,true))
 assert(history:find('pid=gone ABOUT_TO_DESTROY',1,true) and history:find('pid=gone result=DESTROYED_VERIFIED',1,true),history)
end
local after=table.concat(Despawn.chief(false),'\n')
assert(not after:find('pid=gone',1,true) and after:find('NO_DEPARTED_CHIEF',1,true),after)

-- An engine call that leaves the squad in place is reported, not hidden.
removes=false
local stuck=chief('stuck',false)
groups={{serving},{stuck}}
retired.stuck=true
Despawn.chief(true)
frames(60)
assert(destroyed[#destroyed]=='stuck' and not watching())
local Log=require('Diagnostics')
assert(table.concat(Log.history(10),'\n'):find('pid=stuck result=STILL_PRESENT_AFTER_DESTROY state=UNLOADED',1,true))

-- A reset drops the session queue and the watcher.
retired.again=true;groups={{chief('again',true)},{}}
Despawn.chief(true);assert(watching())
Despawn.reset();assert(not watching())
print('Departed chief despawn: preview, unload wait, engine destroy, census verification and reset OK')
