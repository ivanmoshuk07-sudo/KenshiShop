-- Verify native day-follow/night-patrol behavior, not just delivery to the tower.
local Live=require('Core.NPC.LiveState')
local O=require('Core.NPC.OriginTown')
local T=require('Core.NPC.Transport')
local M={}
function M.check(s,c,chief,ready,changed,day,townID,report)
 if s.bimClock and s.now<s.bimClock then s.bimSample=nil;s.bimRetryAt=nil;s.bimWalkAt=nil;s.bimNextAudit=nil end
 s.bimClock=s.now
 local cp,dp=Live.call(chief,'getPosition'),Live.call(c,'getPosition')
 local valid=T.valid(cp) and T.valid(dp)
 local distance=valid and T.distance2D(cp,dp) or math.huge
 local height=valid and math.abs(cp.y-dp.y) or math.huge
 local orders=Live.call(c,'getOrdersReciever')
 local goal=Live.call(orders,'getCurrentGoal')
 local task=Live.call(goal,'key')
 local town=O.id(Live.call(c,'getCurrentTownLocation'))
 local target=O.id(chief)
 local subject=O.handleID(O.field(goal,'subject'))
 local following=ready and task==44 and (not subject or subject==target)
 local confirmed=ready and valid and (day and following and distance<=26 and height<=15
  or not day and town==townID and task==36)
 local stalled=false
 if valid and day and not confirmed and distance>26 then
  if not s.bimSample or T.distance2D(dp,s.bimSample.dog)>6 or T.distance2D(cp,s.bimSample.chief)>6 then
   s.bimSample={dog=Live.copy(dp),chief=Live.copy(cp),at=s.now}
  else stalled=s.now-s.bimSample.at>=10 end
 else s.bimSample=nil end
 if s.bimNextAudit==nil or s.now>=s.bimNextAudit or (confirmed and not s.bimConfirmed) then
  report('BIM_POSITION','pid='..s.pid..' member='..tostring(O.id(c))..' shift='..(day and 'DAY' or 'NIGHT')
   ..' dog='..(valid and T.fmt(dp) or 'UNAVAILABLE')..' chief='..(valid and T.fmt(cp) or 'UNAVAILABLE')
   ..' distance='..tostring(distance)..' height='..tostring(height)..' task='..tostring(task)
   ..' mission_target='..tostring(target)..' bound='..tostring(ready)..' goal_subject='..tostring(subject)
   ..' town='..tostring(town)..' verified='..tostring(confirmed==true))
  s.bimNextAudit=s.now+10
 end
 s.bimConfirmed=confirmed==true
 local priority=O.field(orders,'currentGoalPriority')
 local halted=Live.halted(c)
 local safe=not halted and Live.call(orders,'hasOrders')==false and type(priority)=='number' and priority<3
 if ready and (changed or not confirmed) and safe and (not s.bimRetryAt or s.now>=s.bimRetryAt) then
  Live.call(O.field(Live.call(c,'getAI'),'resultsCache'),'resetAllCaches')
  Live.call(c,'reThinkCurrentAIAction')
  Live.call(orders,'setNeedGOAP')
  s.bimRetryAt=s.now+5
 end
 -- A single bounded native pathfinding request if the real dog is stalled
 -- despite a bound daytime follow target. Never teleport or interrupt care.
 if ready and valid and stalled and safe and (task==44 or task==0)
  and (not s.bimWalkAt or s.now>=s.bimWalkAt) then
  local world=Live.readyWorld()
  if Live.call(O.field(world,'navmesh'),'getPositionValid',cp)==true then
   local ok,err=pcall(c.setDestination,c,cp,false)
   report('BIM_FOLLOW_RECOVERY','pid='..s.pid..' target='..T.fmt(cp)..' native_walk='..tostring(ok)..' error='..tostring(err))
   s.bimWalkAt=s.now+30;s.bimSample=nil
  end
 end
 return confirmed==true
end
return M
