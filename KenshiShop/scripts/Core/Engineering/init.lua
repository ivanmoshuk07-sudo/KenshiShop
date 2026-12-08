-- KenshiShop 0.3.0-alpha.22-skeleton-squads: independent shop interior plus scheduled NPC squads.
local SID='101-KenshiShop.mod'
local Log=require('Diagnostics')
local Retirement=require('Core.Ownership.Retirement')
local Interior=require('Core.Engineering.Building.Interior')
local NPC=require('Core.Engineering.NPC.init')
local M={sid=SID,npcStart=NPC.start,npcResume=NPC.resume,npcStatus=NPC.status,npcCheck=NPC.check,name='engineering',manifest=require('Core.Engineering.Manifest'),interior=Interior}
local pending={}
local frameHook=nil
function M.enqueue(building)
 local d=building and building:getGameData()
 if not d or tostring(d.stringID)~=SID then return false end
 local h=building:getHandle()
 pending[h:toString()]=h
 if frameHook then return true end
 frameHook=require('Core.Perf').on('Engineering.build',function()
  local previous=frameHook;frameHook=nil
  if previous then Events.off(previous) end
  local work=pending;pending={}
  for key,handle in pairs(work) do
   local ok,problem=pcall(function()
    if Retirement.retired(key) then return end
    local b=handle:getBuilding()
    if not b or not b:isValid() then return end
    local result
    -- 1.1.3: any existing furniture means furnished. A partly furnished shop
    -- (player removed pieces) was treated as empty and re-furnishing was blocked
    -- with a false INTERIOR_STOP error on every load.
    if b:getNumInternalBuildings()>0 then
      result={status='INTERIOR_ALREADY_FURNISHED'}
      Log.info('INTERIOR_REUSED shop=engineering: existing furniture untouched')
    else
      result=Interior.complete(b)
    end
    if result and result.status=='INTERIOR_ALREADY_FURNISHED' then
      Log.console('NPC_SPAWN_SKIP shop=engineering building='..key..' reason=EXISTING_INTERIOR_ALREADY_FURNISHED; spawn_suppressed_on_load')
    elseif result and result.status=='INTERIOR_DONE' then
      Log.info('INTERIOR_ENGINEERING_RESULT '..tostring(result.status)..'; scheduling skeleton squads in game clock')
      local okRestore,whyRestore=require('Core.Ownership.NPCFurnitureRestore').request(b,'POST_CREATE')
      Log.console('NPC_FURN_POST_CREATE shop=engineering building='..key
       ..' status='..tostring(okRestore)..' reason='..tostring(whyRestore))
      Log.console('NPC_AUTO_START shop=engineering building='..key..' after_interior_ready; first_after_1_game_minute; next_after_5_more_minutes')
      NPC.start(b)
    else
      Log.error('INTERIOR_ENGINEERING_NOT_READY '..tostring(result and result.status))
    end
   end)
   if not ok then Log.error('CONSTRUCTION_ENGINEERING_ERROR '..key..' '..tostring(problem)) end
  end
 end)
 return true
end
function M.resetSession()
 if frameHook then Events.off(frameHook);frameHook=nil end
 pending={}
 NPC.resetSession()
 Interior.resetSession()
end
return M
