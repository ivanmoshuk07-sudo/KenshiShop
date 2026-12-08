local Live=require('Core.NPC.LiveState')
local Factions=require('Core.FactionRelations')
local Log=require('Diagnostics')
local M={}
local RESCUE={ [106]=true,[105]=true,[142]=true,[148]=true }
local function field(o,k)local ok,v=pcall(function()return o[k]end);if ok then return v end end
local function id(h)
 if not h or Live.call(h,'isNull')~=false then return nil end
 return Live.call(h,'toString')
end

function M.removeRescue(c)
 if not Factions.isModFaction(Live.call(c,'getFaction')) or Live.call(c,'isPlayerCharacter')~=false then return end
 local orders=assert(Live.call(c,'getOrdersReciever'),'RESCUE_ORDERS_UNAVAILABLE')
 local removed=0
 -- Loaded characters may retain personal and inherited Taskers from the save.
 for _,buckets in ipairs({assert(orders.goals),assert(orders.squadAIPackage)})do
  for i=1,#buckets do
   local tasks=buckets[i]
   for slot=#tasks,1,-1 do
    if RESCUE[Live.call(tasks[slot],'key')] then
     tasks:removeAt(slot)
     removed=removed+1
    end
   end
  end
 end
 local bb=Live.call(c,'getBlackboard')
 for _,name in ipairs({'leaderJobs','squadJobs','squadJobs2'})do
  local jobs=field(bb,name)
  if jobs then
   for i=#jobs,1,-1 do
    if RESCUE[jobs[i].key] then jobs:removeAt(i);removed=removed+1 end
   end
  end
 end
 local active=Live.call(Live.call(orders,'getCurrentGoal'),'key')
 local cancel=RESCUE[active] and Live.call(orders,'hasOrders')==false
 if cancel then orders:clearCurrentGoal(false) end
 if removed>0 or cancel then
  orders:setNeedGOAP()
  Log.console(('KS_RESCUE_REMOVED npc=%s goals=%d active=%s')
   :format(tostring(id(Live.call(c,'getHandle'))),removed,tostring(active)))
 end
end

function M.migrate(s,members)
 s.rescueMigration=s.rescueMigration or {}
 for _,member in ipairs(members)do
  local attempts=s.rescueMigration[member.key] or 0
  if attempts<3 then
   local ok,why=pcall(M.removeRescue,member.char)
   s.rescueMigration[member.key]=ok and 3 or attempts+1
   if not ok and attempts==2 then Log.error('KS_RESCUE_MIGRATION_ERROR '..tostring(why)) end
  end
 end
end
return M
