-- Sample the loaded population, retaining only handles and scalar observations
-- between frames. Re-resolve each character before touching native objects.
local O = require('Core.NPC.OriginTown')
local Live = require('Core.NPC.LiveState')
local Log = require('Diagnostics')
local M = {}
local last, pending, cursor, previousMinute, lastError
local BATCH = 24

function M.reset()
 last, pending, cursor, previousMinute, lastError = {}, nil, 1, nil, nil
end
M.reset()

local function dataID(obj)
 return O.field(O.call(obj, 'getData'), 'stringID')
end

local function bedDetails(handle)
 local id = O.handleID(handle)
 if not id then return end
 local building = O.call(handle, 'getBuilding')
 local kind = O.call(building, 'getSpecialFunction')
 if kind ~= 6 and kind ~= 25 then return end
 return id, dataID(O.call(building, 'getFaction')),
  O.handleID(O.call(O.call(building, 'getUseableStuff'), 'getOccupant'))
end

local function sample(c, id)
 local platoon = O.call(c, 'getPlatoon')
 local squad = O.field(platoon, 'me')
 local template = O.field(squad, 'squadTemplate')
 local bb = O.call(c, 'getBlackboard')
 local goal = O.call(O.call(c, 'getOrdersReciever'), 'getCurrentGoal')
 local subject = O.field(goal, 'subject')
 local person, position = O.call(c, 'getHandle'), O.call(c, 'getPosition')
 local inBed = O.call(O.call(c, 'getAI'), 'isInBed', person, position)
 local targetBed, targetOwner, targetOccupant = bedDetails(subject)
 local bed, owner
 if inBed then
  bed, owner = bedDetails(O.field(c, 'inWhat'))
  if not bed and targetOccupant == id then bed, owner = targetBed, targetOwner end
 end
 return {
  npc=id, faction=dataID(O.call(c, 'getFaction')), squad=O.call(squad, 'getPlatoonStringID'),
  template=O.field(template, 'stringID'), squadName=O.field(template, 'name'),
  leader=O.id(O.call(platoon, 'getSquadLeader')), package=O.call(bb, 'getCurrentAIPackageName'),
  town=O.id(O.call(bb, 'getCurrentTownLocation')), inside=O.handleID(O.field(c, 'isInsideBuilding')),
  goal=O.call(goal, 'key'), target=O.handleID(subject),
  fullyRested=O.call(O.call(c, 'getMedical'), 'isFullyRested'), inBed=inBed,
  targetBed=targetBed, targetBedOwner=targetOwner, bed=bed, bedOwner=owner,
 }
end

local fields = {'npc','faction','squad','template','squadName','leader','package','town','inside',
 'goal','target','fullyRested','inBed','targetBed','targetBedOwner','bed','bedOwner'}
local function value(v)
 if v == nil then return '?' end
 return tostring(v):gsub('[\r\n]', ' ')
end
local function observe(handle, now)
 local c = O.call(handle, 'getCharacter')
 if O.call(c, 'isValid') ~= true or O.call(c, 'isPlayerCharacter') ~= false then return end
 local id = O.handleID(handle)
 if not id or O.id(c) ~= id then return end
 local row = sample(c, id)
 local before = last[id]
 local changed = not before
 for _, key in ipairs(fields) do
  if before and row[key] ~= before[key] then changed = true; break end
 end
 if changed then
  local parts = {('NPC_ACTIVITY minute=%.2f event=%s previousGoal=%s previousTarget=%s')
   :format(now, before and 'CHANGE' or 'FIRST', value(before and before.goal), value(before and before.target))}
  for _, key in ipairs(fields) do parts[#parts+1] = key..'='..value(row[key]) end
  Log.console(table.concat(parts, ' '))
 end
 last[id] = row
end

local function snapshot(world)
 local characters = O.field(world, 'charUpdateListMain')
 if not characters then return end
 local handles, seen = {}, {}
 for c in pairs(characters) do
  local handle = O.call(c, 'getHandle')
  local id = O.handleID(handle)
  if id and not seen[id] then
   seen[id] = true
   handles[#handles+1] = handle
  end
 end
 for id in pairs(last) do if not seen[id] then last[id] = nil end end
 pending, cursor = handles, 1
end

local function tick()
 local world = Live.readyWorld()
 if not world then return end
 local now = Live.clock()
 if previousMinute and now < previousMinute then M.reset() end
 if not pending then
  if previousMinute and now < previousMinute + 1 then return end
  previousMinute = now
  snapshot(world)
 end
 if not pending then return end
 local stop = math.min(cursor + BATCH - 1, #pending)
 while cursor <= stop do
  local handle = pending[cursor]
  cursor = cursor + 1
  observe(handle, now)
 end
 if cursor > #pending then pending = nil end
end

function M.tick()
 local ok, why = pcall(tick)
 if not ok and lastError ~= tostring(why) then
  lastError = tostring(why)
  Log.error('NPC_ACTIVITY_ERROR '..lastError)
 end
end
return M
