-- KenshiShop 1.1.5: the security chief (7310) gets the appearance of the author's hero
-- "Горн" and his name. Appearance values live in KenshiShop.mod record 11920
-- (type 66 CHARACTER_APPEARANCE, copied from the save by Development/build_1_1_5_gorn.py).
-- Called only for NEW chiefs (Controller new setup, Recruit replacement), never for
-- NPCs already in a save. Never fails the caller: every step is logged (GORN_*, CONSOLE: not cut by the INFO cap).
local Log=require('Diagnostics')
local M={CHIEF='7310-KenshiShop.mod',LOOK='11920-KenshiShop.mod',NAME='Начальник охраны Горн'}
local APPEARANCE,HEAD,ATTACHMENT=66,89,6
local REFS={{'head',HEAD},{'hair style',ATTACHMENT},{'beard',ATTACHMENT}}
local function call(o,m,...)
 if not o then return nil,'NIL_OBJECT' end
 local ok,f=pcall(function()return o[m]end)
 if not ok or type(f)~='function' then return nil,'NO_METHOD '..m end
 local done,a=pcall(f,o,...)
 if not done then return nil,'ERROR '..m..' '..tostring(a) end
 return a,nil
end
local function read(d,kind,key)
 local ok,v=pcall(function()return d[kind][key]end)
 return ok and v or nil
end
local function get(o,key)
 local ok,v=pcall(function()return o[key]end)
 if ok then return v end
 return nil
end
local function sid(d)
 local ok,v=pcall(function()return d.stringID end)
 return ok and v or nil
end
local function step(name,detail) Log.console('GORN_STEP '..name..' '..tostring(detail or '')) end
local function fail(name,detail) Log.error('GORN_FAIL step='..name..' '..tostring(detail or '')); return false,'gorn_fail='..name end
function M.isChief(character)
 local data=call(character,'getGameData')
 return sid(data)==M.CHIEF
end
function M.apply(character,world)
 if not M.isChief(character) then return true,'not_chief' end
 step('START','chief='..M.CHIEF..' look='..M.LOOK)
 local gm=world and world.gamedata
 local look,err=call(gm,'getData',M.LOOK,APPEARANCE)
 if not look then return fail('LOOK_RECORD',err or 'missing') end
 step('LOOK_RECORD','name='..tostring(look.name))
 -- References that the current game does not have are reported and cleared.
 local missing={}
 for _,r in ipairs(REFS)do
  local ref=read(look,'sdata',r[1])
  local found=ref and ref~='' and call(gm,'getData',ref,r[2])
  step('REF',r[1]..'='..tostring(ref)..' found='..tostring(found~=nil and found~=false))
  if ref and ref~='' and not found then missing[#missing+1]=r[1] end
 end
 local ad,adErr=call(character,'getAppearanceData')
 if not ad then return fail('GET_APPEARANCE_DATA',adErr) end
 step('GET_APPEARANCE_DATA','before head='..tostring(read(ad,'sdata','head'))..' height='..tostring(read(ad,'fdata','Height')))
 local updated,upErr=call(ad,'updateFrom',look,false)
 if upErr then return fail('UPDATE_FROM',upErr) end
 step('UPDATE_FROM','result='..tostring(updated))
 for _,key in ipairs(missing)do
  local _,e=call(ad,'addString',key,'','',false)
  step('REF_CLEARED',key..' error='..tostring(e))
 end
 local race=call(character,'getRace')
 local raceData=race and get(race,'data')
 local am=AppearanceManager and call(AppearanceManager,'getInstance')
 step('APPEARANCE_MANAGER','available='..tostring(am~=nil))
 local headData=call(gm,'getData',read(look,'sdata','head') or '',HEAD)
 if am and raceData and headData then
  local valid,e=call(am,'getHeadIsValid',raceData,ad,headData)
  step('HEAD_VALID_FOR_RACE','race='..tostring(sid(raceData))..' valid='..tostring(valid)..' error='..tostring(e))
 end
 local _,setErr=call(character,'setAppearanceData',ad)
 if setErr then return fail('SET_APPEARANCE_DATA',setErr) end
 step('SET_APPEARANCE_DATA','ok')
 local app=call(character,'getAppearance')
 if not app then return fail('GET_APPEARANCE','nil') end
 local female=read(look,'bdata','sex female')
 local _,gErr=call(app,'setGender',female==true or female==1)
 step('SET_GENDER','female='..tostring(female)..' error='..tostring(gErr))
 local _,uErr=call(app,'updateAppearance')
 step('UPDATE_APPEARANCE','error='..tostring(uErr))
 local now=call(character,'getAppearanceData')
 local hair,beard;pcall(function()hair=sid(app.hairStyle)end);pcall(function()beard=sid(app.beard)end)
 step('VERIFY','head='..tostring(read(now,'sdata','head'))..' hair_data='..tostring(read(now,'sdata','hair style'))
  ..' beard_data='..tostring(read(now,'sdata','beard'))..' height='..tostring(read(now,'fdata','Height'))
  ..' hair_live='..tostring(hair)..' beard_live='..tostring(beard)..' female_live='..tostring(get(app,'female')))
 local _,nErr=call(character,'setName',M.NAME)
 local name=call(character,'getName')
 step('NAME','name='..tostring(name)..' error='..tostring(nErr))
 if name~=M.NAME then return fail('NAME','got='..tostring(name)) end
 Log.console('GORN_READY name='..M.NAME..' missing_refs='..#missing)
 return true,'gorn_look_applied'
end
return M
