-- Engine API contracts. Medical thresholds, pathfinding, animations and the
-- planner's scoring are implemented in Kenshi, not simulated by these tests.
package.path = assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local logs = {}
package.loaded.Diagnostics = {console = function(line) logs[#logs+1] = line end}
local Duty = require('Core.NPC.PostDuty')
local count = 0
local function test(name, run)
 run()
 count = count + 1
 print('PASS '..name)
end
local function hand(id, building)
 return {isNull = function() return id == nil end, toString = function() return id end,
  getBuilding = function() return building end}
end
local function furniture(id, kind)
 local b = {valid = true, free = true}
 function b:isValid() return self.valid end
 function b:getSpecialFunction() return kind or 6 end
 function b:getUseableStuff() return self end
 function b:isFreeSlot(person) return self.free and not self.occupant or self.occupant == person:toString() end
 function b:getOccupant() return hand(self.occupant) end
 return hand(id, b), b
end
local world = {gamedata = {getData = function(_, id, kind)
 assert(id == '12105-KenshiShop.mod' and kind == 72)
 return {stringID = id}
end}}
function getGameWorld() return world end
local faction = {getData = function() return {stringID = '400-KenshiShop.mod'} end}
local function member(id)
 local c = {rested = true, inBed = false, active = 214, additions = 0, clears = 0, plans = 0, finds = 0}
 local h = hand(id)
 local orders = {goals = {{},{},{},{},{}}}
 function orders:hasOrders() return c.ordered == true end
 function orders:getCurrentGoal() return {key = function() return c.active end, subject = c.currentTarget} end
 function orders:removeGoal(task)
  assert(task == 258 and #self.goals[3] == 1)
  table.remove(self.goals[3]); c.clears = c.clears + 1
 end
 function orders:clearCurrentGoal() c.active = 14 end
 function orders:setNeedGOAP() c.plans = c.plans + 1 end
 function c:getHandle() return h end
 function c:getFaction() return faction end
 function c:isPlayerCharacter() return self.player == true end
 function c:getOrdersReciever() return orders end
 function c:getMedical() return self end
 function c:isFullyRested() return self.rested end
 function c:getPosition() return {x = 0, y = 0, z = 0} end
 function c:getCarryingObject() return hand(self.patient) end
 function c:reThinkCurrentAIAction() end
 for _, method in ipairs({'isDead','isDown','isUnconcious','isCrippled','isBeingCarried','isInCombatMode','isFleeing'}) do
  c[method] = function() return c.busy == true end
 end
 local ai = {resultsCache = {resetAllCaches = function() end}}
 function c:getAI() return ai end
 function ai:isInBed(who, where) assert(who == h and where.x == 0); return c.inBed end
 function ai:findOwnedFreeBed(who, asking)
  assert(who == h and asking == true)
  c.finds = c.finds + 1
  return c.bed and 1 or 0, c.bed or hand(nil)
 end
 function ai:addAIGoalsFrom(pkg, category)
  assert(pkg.stringID == '12105-KenshiShop.mod' and category == 'Leader AI Goals')
  c.additions = c.additions + 1
  table.insert(orders.goals[3], {key = function() return 258 end, priority = 2, weight = 0})
 end
 return {key = id, char = c}, orders
end
local function patrol(night)
 return {cfg = {role = 'patrol', shop = 'police', patrolNight = night}, building = {}, work = {done = true}}
end
local function tick(state, members, time)
 state.now = time
 Duty.tick(state, members)
 for _, line in ipairs(logs) do assert(not line:find('status=ERROR', 1, true), line) end
end

test('injured and healthy squadmates choose individually; no duplicate while travelling or lying down', function()
 local s, a, b = patrol(false), member('a'), member('b')
 local group = {a,b}
 local bed = furniture('bed')
 a.char.rested, a.char.bed, b.char.bed = false, bed, bed
 tick(s, group, 1379); assert(a.char.finds == 0)
 tick(s, group, 1380); assert(a.char.additions == 1 and b.char.additions == 0)
 assert(a.char:getOrdersReciever().goals[3][1].subject == bed)
 tick(s, group, 1380.3); tick(s, group, 1382); assert(a.char.additions == 1 and a.char.clears == 0)
 a.char.inBed, a.char.active = true, 258
 tick(s, group, 1800); assert(a.char.clears == 0) -- injured at shift change
 a.char.rested = true
 tick(s, group, 1802); assert(a.char.clears == 1 and a.char.active == 258)
 -- The actual stand-up comes from native conditional goal 257.
 a.char.inBed, a.char.active = false, 36
 tick(s, group, 1804); assert(a.char.additions == 1 and b.char.finds == 0)
end)
test('two wounded patrolmen wait for separate free beds and retain native reservations', function()
 local s, a, b = patrol(true), member('a'), member('b')
 local bed1, use1 = furniture('first')
 local bed2 = furniture('second', 25)
 a.char.rested, b.char.rested = false, false
 a.char.bed, b.char.bed = bed1, bed1
 tick(s, {a,b}, 360)
 assert(a.char.additions == 1 and b.char.additions == 0)
 use1.occupant, a.char.bed, b.char.bed = 'a', nil, bed2
 tick(s, {b,a}, 362); assert(a.char.clears == 0 and b.char.additions == 1)
 local resumed = patrol(true)
 tick(resumed, {b,a}, 364); assert(a.char.additions == 1 and b.char.additions == 1)
 a.char.currentTarget, a.char.active = bed1, 258
 tick(resumed, {b,a}, 1380); assert(a.char.clears == 1 and a.char.active == 14 and b.char.clears == 1)
end)
test('no usable bed leaves bar leisure available; gain, loss and healing en route are reversible', function()
 local s, a = patrol(false), member('a')
 a.char.rested = false
 tick(s, {a}, 120); assert(a.char.additions == 0)
 a.char.bed = furniture('chair', 17); tick(s, {a}, 122); assert(a.char.additions == 0)
 local bed, use = furniture('bed'); a.char.bed = bed; use.free = false
 tick(s, {a}, 124); assert(a.char.additions == 0)
 use.free = true; tick(s, {a}, 126); assert(a.char.additions == 1)
 use.occupant, a.char.active, a.char.currentTarget = 'another', 258, bed
 tick(s, {a}, 128); assert(a.char.clears == 1 and a.char.active == 14)
 use.occupant = nil; tick(s, {a}, 130); assert(a.char.additions == 2)
 a.char.rested = true; tick(s, {a}, 132); assert(a.char.clears == 2)
end)
test('foreign jobs, explicit orders, player characters, patients and active medical work are respected', function()
 local s, a, orders = patrol(false), member('a')
 a.char.rested, a.char.bed = false, furniture('bed')
 orders.goals[3][1] = {key = function() return 258 end, priority = 2, weight = 1}
 tick(s,{a},120); assert(a.char.clears == 0)
 orders.goals[3] = {}; a.char.ordered = true; tick(s,{a},122)
 a.char.ordered, a.char.player = false, true; tick(s,{a},124)
 a.char.player, a.char.patient = false, 'patient'; tick(s,{a},126)
 a.char.patient, a.char.active = nil, 58; tick(s,{a},128)
 a.char.active, a.char.rested = 118, nil; tick(s,{a},130)
 assert(a.char.additions == 0 and a.char.finds == 0)
end)
test('loaded visitor journal records goals, actual beds, unload and reset', function()
 local log={}
 package.loaded.Diagnostics={console=function(line)log[#log+1]=line end,error=error}
 local J=require('Core.NPC.ActivityJournal')
 local w={initialized=true,gameResetting=false,charUpdateListMain={}}
 local minute=0
 function getGameWorld()return w end
 function w:getTimeStamp_inGameHours()return {getTotalHours=function()return minute/60 end}end
 local function hand(id,member,building)
  return {isNull=function()return false end,toString=function()return id end,
   getCharacter=function()return member end,getBuilding=function()return building end}
 end
 local function faction(id)return {getData=function()return {stringID=id}end}end
 local visitor={};local h=hand('visitor',visitor)
 function visitor:getHandle()return h end
 function visitor:isValid()return true end
 function visitor:isPlayerCharacter()return false end
 function visitor:getFaction()return faction('nomads')end
 function visitor:getPlatoon()return {me={getPlatoonStringID=function()return 'squad1'end,
  squadTemplate={stringID='merchant-nomads',name='Merchant Nomads'}},getSquadLeader=function()return visitor end}end
 local goal={key=function()return 141 end}
 function visitor:getOrdersReciever()return {getCurrentGoal=function()return goal end}end
 function visitor:getPosition()return {x=0,y=0,z=0}end
 function visitor:getMedical()return {isFullyRested=function()return true end}end
 local sleeping=false
 function visitor:getAI()return {isInBed=function()return sleeping end}end
 w.charUpdateListMain[visitor]=true
 J.tick();assert(#log==1 and log[1]:find('event=FIRST') and log[1]:find('leader=visitor'))
 minute=1;J.tick();assert(#log==1)
 local bed={getSpecialFunction=function()return 6 end,getFaction=function()return faction('player')end,
  getUseableStuff=function()return {getOccupant=function()return h end}end}
 goal={key=function()return 258 end,subject=hand('bed-81',nil,bed)}
 sleeping=true;minute=2;J.tick()
 assert(#log==2 and log[2]:find('previousGoal=141') and log[2]:find('goal=258') and log[2]:find('inBed=true'))
 assert(log[2]:find('bedOwner=player') and log[2]:find('bed=bed%-81'))
 visitor.inWhat=goal.subject
 goal={key=function()return 0 end};minute=3;J.tick()
 assert(log[3]:find('targetBed=%?') and log[3]:find('bed=bed%-81') and log[3]:find('bedOwner=player'))
 minute=4;w.charUpdateListMain={};J.tick()
 minute=5;w.charUpdateListMain[visitor]=true;J.tick();assert(log[4]:find('event=FIRST'))
 J.reset();J.tick();assert(#log==5 and log[5]:find('previousGoal=%?'))
end)
print('Patrol rest API tests passed: '..count)
