-- KenshiShop 1.1.4: Waystation armour and headwear pool.
-- KenshiShop.mod list 11910 holds the matching VANILLA items. At load this module
-- appends, in memory only, every other matching ARMOUR record of the current game
-- data (other mods included), so no mod becomes a dependency. Same rule as
-- Development/build_1_1_4_waystation_pool.py: class 1 light / 2 medium in any slot
-- except devices (10, 11); class 0 only in head slots 3, 4; never class 3 heavy;
-- technical names skipped. Every step is logged (ARMOUR_POOL*).
local Live=require('Core.NPC.LiveState')
local Log=require('Diagnostics')
local M={POOL='11910-KenshiShop.mod',CATEGORY='clothing',ARMOUR=3}
local SCAN_CAP=600000
local DEVICE={[10]=true,[11]=true}
local HEAD={[3]=true,[4]=true}
local BAD={'placeholder','wip','attachment','haircut','кандал','shackle','оков','dont use','do not use'}
local done={}
local function field(d,kind,key)
 local ok,v=pcall(function()return d[kind][key]end)
 if ok and type(v)=='number' then return v end
 return nil
end
-- Returns true, or false and the skip reason.
function M.eligible(d)
 local cls,slot=field(d,'idata','class'),field(d,'idata','slot')
 if cls==nil or slot==nil then return false,'no_class' end
 if DEVICE[slot] then return false,'device' end
 if cls==3 then return false,'heavy' end
 if cls==0 and not HEAD[slot] then return false,'cloth' end
 local ok,name=pcall(function()return tostring(d.name or '')end)
 name=ok and name or ''
 local low=name:lower()
 if name:sub(1,1)=='!' then return false,'name' end
 for _,w in ipairs(BAD)do if low:find(w,1,true) then return false,'name' end end
 return true,cls==0 and 'hat_cloth' or (HEAD[slot] and 'hat' or (cls==1 and 'light' or 'medium'))
end
function M.ensure(gm)
 if not gm then return false,'DATABASE_UNAVAILABLE' end
 if done[gm] then return true,done[gm] end
 local pool=Live.call(gm,'getData',M.POOL,49)
 if not pool then
  Log.error('ARMOUR_POOL_FAIL reason=POOL_RECORD_MISSING pool='..M.POOL)
  return false,'POOL_RECORD_MISSING'
 end
 local present={};local before=Live.call(pool,'getListSize',M.CATEGORY)
 if type(before)~='number' then before=0 end
 for i=0,before-1 do local sid=Live.call(pool,'getFromList',M.CATEGORY,i);if sid then present[tostring(sid)]=true end end
 local s={scanned=0,armour=0,added=0,existing=0,skip={},kind={},before=before}
 local ok,err=pcall(function()
  for d in pairs(gm.mainList)do
   s.scanned=s.scanned+1
   if s.scanned>SCAN_CAP then error('SCAN_CAP '..SCAN_CAP) end
   if d and d.type==M.ARMOUR then
    s.armour=s.armour+1
    local yes,why=M.eligible(d)
    if yes then
     local sid=tostring(d.stringID)
     if present[sid] then s.existing=s.existing+1
     else
      pool:addToList(M.CATEGORY,sid,0,100,0);present[sid]=true;s.added=s.added+1
      s.kind[why]=(s.kind[why] or 0)+1
     end
    else s.skip[why]=(s.skip[why] or 0)+1 end
   end
  end
 end)
 local after=Live.call(pool,'getListSize',M.CATEGORY)
 local function fmt(t)local out={};for k,v in pairs(t)do out[#out+1]=k..'='..v end;table.sort(out);return table.concat(out,',')end
 local line='pool='..M.POOL..' scanned='..s.scanned..' armour='..s.armour..' before='..before..' existing='..s.existing
  ..' added='..s.added..' after='..tostring(after)..' added_by_kind='..fmt(s.kind)..' skipped='..fmt(s.skip)
 if not ok then
  -- The vanilla list from KenshiShop.mod stays usable; partial additions are kept.
  Log.error('ARMOUR_POOL_SCAN_FAIL '..line..' error='..tostring(err)..' vanilla_list_kept')
  return false,'SCAN_FAILED'
 end
 done[gm]=s
 Log.console('ARMOUR_POOL_READY '..line)
 return true,s
end
function M.resetSession()done={}end
return M
