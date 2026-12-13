-- KenshiShop 1.1.4: KS: Путевая станция. Independent L-House interior (vanilla Waystation bar) plus scheduled NPC squads, cloned from Armour.
local SID='107-KenshiShop.mod'
local Log=require('Diagnostics')
local Retirement=require('Core.Ownership.Retirement')
local Interior=require('Core.Waystation.Building.Interior')
local NPC=require('Core.Waystation.NPC.init')
-- 1.1.5: second bar: same 50/50 seating split modules as the bar.
local LoadAudit=require('Core.Bar.Building.LoadAudit')
local LiveFurniture=require('Core.Bar.Building.LiveFurniture')
local Restore=require('Core.Bar.Building.FurnitureRestore')
local M={sid=SID,npcStart=NPC.start,npcResume=NPC.resume,npcStatus=NPC.status,npcCheck=NPC.check,name='waystation',manifest=require('Core.Waystation.Manifest'),interior=Interior,furnitureLoad=LoadAudit.loaded}
local pending={}
local frameHook=nil
function M.enqueue(building)
 local d=building and building:getGameData()
 if not d or tostring(d.stringID)~=SID then return false end
 local h=building:getHandle()
 pending[h:toString()]=h
 if frameHook then return true end
 frameHook=Events.on('MyGUI::Gui::eventFrameStart',function()
  local previous=frameHook;frameHook=nil
  if previous then Events.off(previous) end
  local work=pending;pending={}
  for key,handle in pairs(work) do
   local ok,problem=pcall(function()
    if Retirement.retired(key) then return end
    local b=handle:getBuilding()
    if not b or not b:isValid() then return end
    local result
    local existing=b:getNumInternalBuildings()
    local expected=Interior.expectedInternalCount()
    if existing==0 then
      result=Interior.complete(b)
    elseif existing==expected or existing==expected+3 then
      result={status='INTERIOR_ALREADY_FURNISHED'}
      Log.info('INTERIOR_REUSED shop=waystation verified_internal_count='..existing..' no_extra_furniture')
    else
      -- An old save contains the former store interior or partial alpha.56 output.
      -- Never silently reuse it or delete native saved objects without handles.
      result={status='LEGACY_INTERIOR_REBUILD_REQUIRED'}
      Log.error('LEGACY_INTERIOR_REBUILD_REQUIRED shop=waystation building='..key
       ..' expected_internal='..expected..' saved_internal='..existing
       ..' demolish_and_rebuild_in_backup_save')
    end
    if result and result.status=='INTERIOR_ALREADY_FURNISHED' then
      Log.console('NPC_SPAWN_SKIP shop=waystation building='..key..' reason=EXISTING_INTERIOR_ALREADY_FURNISHED; spawn_suppressed_on_load')
    elseif result and result.status=='INTERIOR_DONE' then
      Log.info('INTERIOR_WAYSTATION_RESULT '..tostring(result.status)..'; scheduling skeleton squads in game clock')
      local queued,detail=Restore.request(b,'POST_CREATE')
      Log.console('BAR_SPLIT_POST_CREATE shop=waystation status='..(queued and 'QUEUED' or 'ERROR')..' '..tostring(detail))
      Log.console('NPC_AUTO_START shop=waystation building='..key..' after_interior_ready; first_after_1_game_minute; next_after_5_more_minutes')
      NPC.start(b)
    else
      Log.error('INTERIOR_WAYSTATION_NOT_READY '..tostring(result and result.status))
    end
   end)
   if not ok then Log.error('CONSTRUCTION_WAYSTATION_ERROR '..key..' '..tostring(problem)) end
  end
 end)
 return true
end
function M.resetSession()
 if frameHook then Events.off(frameHook);frameHook=nil end
 pending={}
 NPC.resetSession()
 Interior.resetSession()
 LoadAudit.resetSession()
 LiveFurniture.resetSession()
 Restore.resetSession()
end
return M
