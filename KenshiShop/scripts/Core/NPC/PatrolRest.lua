-- Patrol, bar leisure and getting up are scheduled by the FCS package. Only the
-- decision to offer a specific free bed depends on an individual patrolman.
local Live = require('Core.NPC.LiveState')
local Origin = require('Core.NPC.OriginTown')
local Factions = require('Core.FactionRelations')
local Log = require('Diagnostics')
local M = {}
local USE_BED = 258
local BED_HELPER = '12105-KenshiShop.mod'
local MARK = 1.118
local INTERVAL = 2 -- game minutes

local function bedGoal(orders)
 local buckets = orders.goals
 local found
 for i = 1, #buckets do
  for j = 1, #buckets[i] do
   local goal = buckets[i][j]
   if goal:key() == USE_BED then
    if found then return nil, 'conflict' end
    found = goal
   end
  end
 end
 if found and math.abs(found.weight - MARK) < 0.00001 then return found, 'ours' end
 return found, found and 'foreign' or 'empty'
end

local function bedUse(handle)
 local bed = Live.call(handle, 'getBuilding')
 if Live.call(bed, 'isValid') ~= true then return end
 local kind = Live.call(bed, 'getSpecialFunction')
 if kind ~= 6 and kind ~= 25 then return end -- bed or skeleton repair bed
 return Live.call(bed, 'getUseableStuff')
end

local function freeBed(ai, person)
 local score, handle = ai:findOwnedFreeBed(person, true)
 if type(score) ~= 'number' or not (score > 0) or not Origin.handleID(handle) then return end
 local use = bedUse(handle)
 if Live.call(use, 'isFreeSlot', person) == true then return handle end
end

local function offerBed(c, ai, orders, target)
 local _, before = bedGoal(orders)
 if before ~= 'empty' then return 'BED_GOAL_ALREADY_PRESENT' end
 local package = getGameWorld().gamedata:getData(BED_HELPER, 72)
 if not package then return 'BED_PACKAGE_MISSING' end
 -- The helper has exactly one personal goal at priority 2. The caller has
 -- verified that this member did not already have a personal USE_BED_ORDER.
 local inserted
 local ok, why = pcall(function()
  ai:addAIGoalsFrom(package, 'Leader AI Goals')
  inserted = assert(bedGoal(orders), 'missing personal bed goal')
  assert(inserted.priority == 2, 'unexpected bed priority')
  inserted.weight = MARK
  inserted.subject = target
  assert(Origin.handleID(inserted.subject) == Origin.handleID(target), 'bed target rejected')
  ai.resultsCache:resetAllCaches()
  c:reThinkCurrentAIAction()
  orders:setNeedGOAP()
 end)
 if not ok then
  local goal, kind = bedGoal(orders)
  if goal and (kind == 'ours' or goal == inserted) then orders:removeGoal(USE_BED); orders:setNeedGOAP() end
  error(why)
 end
 return 'BED_ASSIGNED'
end

local function refreshShift(c, orders, changed, onDuty, active)
 if changed and ((onDuty and (active == 214 or active == 118 or active == 275)) or (not onDuty and (active == 36 or active == 141))) then
  c:reThinkCurrentAIAction()
  orders:setNeedGOAP()
 end
end

local function release(orders, goal, inBed)
 local current = orders:getCurrentGoal()
 local travelling = not inBed and current and current:key() == USE_BED
  and Origin.handleID(current.subject) == Origin.handleID(goal.subject)
 orders:removeGoal(USE_BED)
 if travelling then orders:clearCurrentGoal(false) end
 orders:setNeedGOAP()
end

local function update(c, orders, goal, onDuty, claimed, member, shiftChanged)
 if orders:hasOrders() ~= false then return 'ORDER_ACTIVE' end
 if onDuty and not goal and not shiftChanged then return 'ON_DUTY' end
 local person, ai = c:getHandle(), c:getAI()
 local rested = Live.call(c:getMedical(), 'isFullyRested')
 local inBed = Live.call(ai, 'isInBed', person, c:getPosition())
 if type(rested) ~= 'boolean' or type(inBed) ~= 'boolean' then return 'STATE_UNAVAILABLE' end
 if inBed then
  if rested and goal then release(orders, goal, true) end
  return rested and 'AWAIT_NATIVE_WAKE' or 'RECOVERING'
 end
 if Live.halted(c) then return 'BUSY' end
 local active = Live.call(orders:getCurrentGoal(), 'key')
 -- An active native medical/defence job may have no explicit player order.
 -- Only idle, post, patrol, follow and leisure actions can accept a bed.
 -- 1.1.5-test11: 38 (static guard at the tower) is the rest-shift post.
 local routine = active == 0 or active == 14 or active == 19 or active == 36 or active == 38
  or active == 43 or active == 51 or active == 54 or active == 141 or active == 214 or active == 118 or active == 275
  or (active == USE_BED and goal ~= nil)
 if not routine then return 'BUSY' end
 if onDuty or rested then
  if goal then release(orders, goal, false) else refreshShift(c, orders, shiftChanged, onDuty, active) end
  return onDuty and 'ON_DUTY' or 'BAR_LEISURE'
 end
 -- The native finder can exclude a bed once the approaching NPC has claimed
 -- its operator slot. Keep that reservation unless the owner loses the slot.
 local previous = goal and Origin.handleID(goal.subject)
 if previous and claimed[previous] == member then
  local occupant = Live.call(bedUse(goal.subject), 'getOccupant')
  if Origin.handleID(occupant) == member then return 'GOING_TO_BED', previous end
 end
 local target = freeBed(ai, person)
 local id = Origin.handleID(target)
 if id and claimed[id] and claimed[id] ~= member then id = nil end
 if goal then
  if id and id == previous then return 'GOING_TO_BED', id end
  release(orders, goal, false)
  if previous and claimed[previous] == member then claimed[previous] = nil end
 end
 if not id then
  if not goal then refreshShift(c, orders, shiftChanged, onDuty, active) end
  return 'WAIT_FOR_BED'
 end
 local result = offerBed(c, ai, orders, target)
 if result == 'BED_ASSIGNED' then claimed[id] = member end
 return result, id
end

function M.tick(s, members, onDuty)
 local state = s.patrolRest
 if not state then state = {last = {}}; s.patrolRest = state end
 if state.time and s.now >= state.time and s.now < state.time + INTERVAL
  and state.onDuty == onDuty then return end
 local shiftChanged = state.onDuty ~= nil and state.onDuty ~= onDuty
 state.time, state.onDuty = s.now, onDuty

 -- Rebuild claims from the live personal goals, including saved journeys.
 -- Do not retain pointers into a character or a bed across unloads.
 local rows, claimed, last = {}, {}, {}
 for _, member in ipairs(members) do
  local orders = Live.call(member.char, 'getOrdersReciever')
  local ok, goal, kind = pcall(bedGoal, orders)
  if ok and (kind == 'empty' or kind == 'ours') and Live.call(member.char, 'isPlayerCharacter') == false
   and Factions.isModFaction(Live.call(member.char, 'getFaction')) then
   rows[#rows+1] = {member = member, orders = orders, goal = goal}
   local id = goal and Origin.handleID(goal.subject)
   if id then claimed[id] = claimed[id] or member.key end
  end
 end
 for _, row in ipairs(rows) do
  local m = row.member
  local ok, status, target = pcall(update, m.char, row.orders, row.goal, onDuty, claimed, m.key, shiftChanged)
  local current = Live.call(row.orders, 'getCurrentGoal')
  local active = Live.call(current, 'key')
  local subject = Origin.handleID(Origin.field(current, 'subject'))
  local summary = (ok and status or 'ERROR '..tostring(status))..' target='..tostring(target)
   ..' active='..tostring(active)..' subject='..tostring(subject)
  last[m.key] = summary
  if state.last[m.key] ~= summary then
   Log.console('KS_PATROL_REST member='..m.key..' status='..summary)
  end
 end
 state.last = last
end
return M
