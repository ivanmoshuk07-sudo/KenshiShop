package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
package.loaded.Diagnostics={console=function()end}
local Care=require('Core.NPC.NativeCare')
local Role=require('Core.NPC.RoleAI')
local function list(...)
 local entries={...}
 function entries:removeAt(i)table.remove(self,i)end
 return entries
end
local bb={}
for _,key in ipairs({'leaderJobs','squadJobs','squadJobs2'})do
 bb[key]=list({key=106},{key=258},{key=106},{key=257},{key=275})
end
local active=106
local orders={goals={},squadAIPackage={},hasOrders=function()return false end,
 getCurrentGoal=function()return {key=function()return active end}end,
 clearCurrentGoal=function()active=nil end,setNeedGOAP=function()end}
local npc={isPlayerCharacter=function()return false end,getBlackboard=function()return bb end,
 getFaction=function()return {getData=function()return {stringID='400-KenshiShop.mod'}end}end,
 getOrdersReciever=function()return orders end}
local state,ms={},{{key='npc',char=npc}}
Care.migrate(state,ms);Care.migrate(state,ms)
assert(not active)
for _,jobs in pairs(bb)do assert(#jobs==3 and jobs[1].key==258 and jobs[2].key==257 and jobs[3].key==275)end
print('PASS load cleanup removes cached carry jobs and preserves personal recovery and sitting')
for _,version in ipairs({'KS82','KS83','KS84','KS85','KS86','KS87','KS90','KSB2'})do
 assert(Role.isWorkingPackage({role='guard'},version..' Indoor guards'))
end
assert(not Role.isWorkingPackage({role='guard'},'Foreign Indoor guards'))
print('PASS current and legacy guard packages remain recognized')
