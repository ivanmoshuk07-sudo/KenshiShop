-- Real native dialogue choices, with a save-independent selection session.
-- Native DialogLineData text is shared, so only one active conversation owns
-- this dynamic pool. The paid backend receives the frozen death ID, never an
-- index or a request to choose some other vacancy.
local Log=require('Diagnostics')
local M={}
local PACKAGE='11100-KenshiShop.mod'
local ROOT='11101-KenshiShop.mod'
local GREETING='11102-KenshiShop.mod'
local CHECK='11103-KenshiShop.mod'
local HIRE='11105-KenshiShop.mod'
local LEAVE='11106-KenshiShop.mod'
local EVACUATE='11107-KenshiShop.mod'
local LIST='11200-KenshiShop.mod'
local PREV='11220-KenshiShop.mod'
local NEXT='11221-KenshiShop.mod'
local EXIT='11222-KenshiShop.mod'
local EVACUATION_PROMPT='11300-KenshiShop.mod'
local CONFIRM_EVACUATION='11301-KenshiShop.mod'
local CANCEL_EVACUATION='11302-KenshiShop.mod'
local HIRE_PROMPT='11400-KenshiShop.mod'
local CONFIRM_HIRE='11401-KenshiShop.mod'
local CANCEL_HIRE='11402-KenshiShop.mod'
local DOG='11705-KenshiShop.mod'
local DOG_PROMPT='11706-KenshiShop.mod'
local CONFIRM_DOG='11707-KenshiShop.mod'
local CANCEL_DOG='11708-KenshiShop.mod'
local BAR_PACKAGE='11804-KenshiShop.mod'
local BAR_ROOT='11805-KenshiShop.mod'
local BAR_GREETING='11806-KenshiShop.mod'
local CAT='11807-KenshiShop.mod'
local CAT_PROMPT='11808-KenshiShop.mod'
local CONFIRM_CAT='11809-KenshiShop.mod'
local CANCEL_CAT='11810-KenshiShop.mod'
local LEGACY_ORDER=' Старые записи об оплате повреждены. Этот заказ будет записан отдельно.'
local SIZE=6
local attached={}
local started=false
local active,queued
local serial=0
local function sid(number)return number..'-KenshiShop.mod'end
local function field(o,k)local ok,v=pcall(function()return o[k]end);if ok then return v end end
local function call(o,k,...)
 local fn=field(o,k);if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,o,...);if ok then return v end
end
local function invoke(o,k,...)
 local fn=field(o,k);assert(type(fn)=='function','CHIEF_SELECTION_API_MISSING '..k)
 return fn(o,...)
end
local function transitionError(message)
 Log.error(message)
 local ok,w=pcall(getGameWorld)
 if ok and w and type(field(w,'showPlayerAMessage_withLog'))=='function' then
  pcall(w.showPlayerAMessage_withLog,w,'Не удалось обновить диалог. Повторите разговор с начальником охраны.',true)
 end
end
local function handle(c)return call(call(c,'getHandle'),'toString')end
local function chiefValid(c)
 return field(call(c,'getGameData'),'stringID')=='7310-KenshiShop.mod'
  and field(call(call(c,'getFaction'),'getData'),'stringID')=='400-KenshiShop.mod'
end
local function bartenderValid(c)
 return field(call(c,'getGameData'),'stringID')=='7301-KenshiShop.mod'
  and field(call(call(c,'getFaction'),'getData'),'stringID')=='400-KenshiShop.mod'
end
local function playerValid(c)
 return call(c,'isPlayerCharacter')==true and call(call(c,'getFaction'),'isThePlayer')==true
end
local function containsRoot(dialogue,root)
 local choices=field(call(dialogue,'getConversationList',1),'conversationChoices')
 if choices then for i=1,#choices do if call(choices[i],'getStringID')==root then return true end end end
 return false
end
function M.attach(chief)
 local bartender=bartenderValid(chief)
 if not bartender and not chiefValid(chief) then return false,'SERVICE_IDENTITY_MISMATCH'end
 local root=bartender and BAR_ROOT or ROOT
 local package=bartender and BAR_PACKAGE or PACKAGE
 local key=handle(chief);local dialogue=field(chief,'dialogue')
 if not key or not dialogue then return false,'CHIEF_DIALOGUE_UNAVAILABLE'end
 if containsRoot(dialogue,root) then attached[key]={chief=chief,dialogue=dialogue};return true end
 local previous=attached[key]
 if previous and previous.chief==chief and previous.dialogue==dialogue then return false,'CHIEF_DIALOGUE_READBACK_PENDING'end
 local world=getGameWorld();local data=world and call(world.gamedata,'getData',package,73)
 if not data then return false,'CHIEF_DIALOGUE_PACKAGE_MISSING'end
 local fn=field(dialogue,'addDialoguePackage')
 if type(fn)~='function' then return false,'CHIEF_DIALOGUE_API_MISSING'end
 local ok,err=pcall(fn,dialogue,data)
 if not ok then return false,'CHIEF_DIALOGUE_ATTACH_FAILED '..tostring(err)end
 attached[key]={chief=chief,dialogue=dialogue}
 if not containsRoot(dialogue,root) then return false,'CHIEF_DIALOGUE_READBACK_PENDING'end
 Log.console('NPC_CHIEF_DIALOGUE_ATTACHED chief='..key..' package='..package)
 return true
end
local function invalidate()
 serial=serial+1;active=nil;queued=nil
end
function M.resetSession()attached={};invalidate()end
local function context(dialogue,bartender)
 local chief=call(dialogue,'getCharacter')
 local player=call(call(dialogue,'getConversationTarget'),'getCharacter')
 local valid=bartender and bartenderValid or chiefValid
 if not valid(chief) or not playerValid(player) then return nil end
 local chiefKey,playerKey=handle(chief),handle(player)
 if not chiefKey or not playerKey then return nil end
 return chief,player,chiefKey,playerKey
end
local function matches(s,dialogue,chiefKey,playerKey)
 return s and s.dialogue==dialogue and s.chiefKey==chiefKey and s.playerKey==playerKey
end
local function close(s)
 s.internalClose=true
 local ok,err=pcall(invoke,s.dialogue,'endDialogue',true)
 s.internalClose=false
 if not ok then error('CHIEF_DIALOGUE_END_FAILED '..tostring(err),0)end
end
local function collect(dialogue,rootID)
 rootID=rootID or ROOT
 local choices=field(invoke(dialogue,'getConversationList',1),'conversationChoices')
 assert(choices,'CHIEF_SELECTION_ROOT_UNAVAILABLE')
 local root
 for i=1,#choices do if call(choices[i],'getStringID')==rootID then root=choices[i];break end end
 assert(root,'CHIEF_SELECTION_ROOT_UNAVAILABLE')
 local nodes,seen,todo={}, {},{root}
 local scanned=0
 while #todo>0 do
  local node=table.remove(todo)
  if not seen[node] then
   seen[node]=true;scanned=scanned+1;assert(scanned<=256,'CHIEF_SELECTION_TREE_LIMIT')
   local key=invoke(node,'getStringID');nodes[key]=node
   local children=field(node,'children')
   if not children then
    invoke(node,'setupChildren');children=field(node,'children')
   end
   local list=field(children,'conversationChoices')
   if list then for i=1,#list do todo[#todo+1]=list[i]end end
  end
 end
 if rootID==BAR_ROOT then
  for _,key in ipairs({CAT_PROMPT,CONFIRM_CAT,CANCEL_CAT})do assert(nodes[key],'MARS_DIALOGUE_NODE_MISSING '..key)end
  return nodes
 end
 for _,key in ipairs({LIST,PREV,NEXT,EXIT,EVACUATION_PROMPT,CONFIRM_EVACUATION,CANCEL_EVACUATION,HIRE_PROMPT,CONFIRM_HIRE,CANCEL_HIRE})do
  assert(nodes[key],'CHIEF_SELECTION_NODE_MISSING '..key)
 end
 for n=0,SIZE-1 do
  for _,base in ipairs({11210,11230,11240,11250})do
   assert(nodes[sid(base+n)],'CHIEF_SELECTION_NODE_MISSING '..sid(base+n))
  end
 end
 return nodes
end
local function text(node,value)
 -- Native text setters consume C strings. Keep the original roster/identity
 -- bytes intact, but make presentation safe for that boundary as well.
 value=value:gsub('%z',' ')
 node.texts=value
 local read=field(node,'texts')
 assert(type(read)=='table' and read[1]==value,'CHIEF_SELECTION_TEXT_VERIFY_FAILED')
end
local function locked(s,node,on)
 invoke(s.dialogue,'setLineLocked',node,on)
 assert(invoke(s.dialogue,'isLocked',node)==on,'CHIEF_SELECTION_LOCK_VERIFY_FAILED')
end
local function rows(s,api)
 local result,why=api.listLosses(s.chief,s.player)
 s.notice=nil
 if why=='SERVICE_STORE_NOT_READY' then
  s.notice='Реестр найма недоступен.'
 elseif why=='ROSTER_HISTORY_INCOMPLETE' then
  s.notice='Состав ещё проверяется. Часть старых сведений о потерях недоступна.'
 elseif result==nil or why then
  s.notice='Состав города проверен не полностью. Список уточняется.'
 end
 if result==nil then
  Log.console('NPC_CHIEF_ROSTER_UNAVAILABLE reason='..tostring(why))
  s.rows={}
  return
 end
 assert(type(result)=='table',tostring(why or 'CHIEF_SELECTION_LIST_UNAVAILABLE'))
 assert(#result<=4096,'CHIEF_SELECTION_ROWS_LIMIT')
 local copy,seen={},{}
 for _,row in ipairs(result)do
  assert(type(row)=='table' and type(row.id)=='string' and row.id~='' and not seen[row.id],'CHIEF_SELECTION_ID_INVALID')
  local label=row.label or row.name
  assert(type(label)=='string' and label~='','CHIEF_SELECTION_LABEL_INVALID')
  copy[#copy+1]={id=row.id,label=label,replaceable=row.replaceable~=false and why~='SERVICE_STORE_NOT_READY'}
  seen[row.id]=true
 end
 s.rows=copy
end
local function prepareList(s)
 local total=#s.rows;local pages=math.max(1,math.ceil(total/SIZE))
 s.page=math.max(1,math.min(s.page or 1,pages));s.slots={};s.selected=nil
 local title=s.notice or 'Все на месте.'
 if total>0 then
  title='Пропавшие сотрудники: '..total..'.'
  if pages>1 then title=title..' Страница '..s.page..' из '..pages..'.' end
  if s.notice then title=title..' '..s.notice end
 end
 text(s.nodes[LIST],title)
 for n=0,SIZE-1 do
  local row=s.rows[(s.page-1)*SIZE+n+1]
  s.slots[n+1]=row
  text(s.nodes[sid(11210+n)],row and row.label or 'Нет подтверждённой вакансии')
  locked(s,s.nodes[sid(11210+n)],not row)
  locked(s,s.nodes[sid(11240+n)],true)
  locked(s,s.nodes[sid(11250+n)],true)
 end
 locked(s,s.nodes[PREV],s.page<=1)
 locked(s,s.nodes[NEXT],s.page>=pages)
 locked(s,s.nodes[EXIT],false)
end
local function advance(s,node,phase,nativeChild)
 assert(active==s,'CHIEF_SELECTION_SUPERSEDED')
 s.phase=nativeChild and phase or 'queued'
 -- A linked child usually advances inside the native reply handler. The
 -- fallback runs after the handler returns and only reopens a missing view.
 queued={session=s,token=s.token,node=node,phase=phase,nativeChild=nativeChild}
end
local function band(key,base)
 for n=0,SIZE-1 do if key==sid(base+n) then return n+1 end end
end
local function selectedLine(key)
 return key==LIST or key==PREV or key==NEXT or key==EXIT
  or key==EVACUATION_PROMPT or key==CONFIRM_EVACUATION or key==CANCEL_EVACUATION
  or key==HIRE_PROMPT or key==CONFIRM_HIRE or key==CANCEL_HIRE
  or key==DOG_PROMPT or key==CONFIRM_DOG or key==CANCEL_DOG
  or band(key,11210) or band(key,11230) or band(key,11240) or band(key,11250)
end
local function inView(dialogue,line,parentKey)
 local current=field(dialogue,'currentLine')
 return current==line or call(current,'getStringID')==parentKey
end
local function request(api,action,chief,player,key,selected,newLedger,hireSlot)
 local ok,why=api.request(action,chief,player,selected,newLedger,hireSlot)
 Log.console('NPC_CHIEF_DIALOGUE_REQUEST line='..key..' action='..action..' queued='..tostring(ok==true)
  ..' reason='..tostring(why or 'NONE'))
 if ok~=true then error('CHIEF_DIALOGUE_REQUEST_FAILED '..tostring(why),0)end
end
local function startSession(dialogue,chief,player,chiefKey,playerKey,bartender)
 invalidate()
 active={dialogue=dialogue,chief=chief,player=player,chiefHand=chief:getHandle(),playerHand=player:getHandle(),
  chiefKey=chiefKey,playerKey=playerKey,token=serial,phase='menu',bartender=bartender}
end
local function catDialogue(api,dialogue,line,key)
 local bartender,player,bartenderKey,playerKey=context(dialogue,true)
 if not bartender then return end
 if key==CAT and not inView(dialogue,line,BAR_GREETING) then return end
 if key==BAR_GREETING or (key==CAT and not active) then
  startSession(dialogue,bartender,player,bartenderKey,playerKey,true)
  if key==BAR_GREETING then return end
 end
 local s=active
 if not matches(s,dialogue,bartenderKey,playerKey) or not s.bartender then return end
 if key==CAT and s.phase=='menu' then
  s.nodes=collect(dialogue,BAR_ROOT)
  local offered,why,newLedger=api.catOffer(bartender,player)
  s.catOffered=offered;s.newLedger=newLedger
  local quote='За 100 кат могу завести кота. Его зовут Марс.'
  if not offered then
   quote=({MARS_ALREADY_HIRED='У нас уже живёт Марс.',
    MARS_PAYMENT_PENDING='Оплата Марса ещё проверяется. Повторно платить не нужно.'})[why]
    or 'Сейчас завести Марса не получится.'
  elseif newLedger then quote=quote..LEGACY_ORDER end
  text(s.nodes[CAT_PROMPT],quote)
  locked(s,s.nodes[CONFIRM_CAT],not offered)
  text(s.nodes[CANCEL_CAT],offered and 'Давай потом.' or 'Закончить разговор.')
  advance(s,s.nodes[CAT_PROMPT],'cat',true)
  return
 end
 if (key~=CONFIRM_CAT and key~=CANCEL_CAT) or s.phase~='cat' or s.nodes[key]~=line
  or not inView(dialogue,line,CAT_PROMPT) then return end
 if key==CONFIRM_CAT and (not s.catOffered or invoke(dialogue,'isLocked',line)) then return end
 s.phase='finished';queued=nil
 if key==CONFIRM_CAT then request(api,'cat',bartender,player,key,nil,s.newLedger) end
end
local function dispatch(api,dialogue,line)
 local key=call(line,'getStringID')
 if key==BAR_GREETING or key==CAT or key==CAT_PROMPT or key==CONFIRM_CAT or key==CANCEL_CAT then
  return catDialogue(api,dialogue,line,key)
 end
 local menuReply=key==CHECK or key==HIRE or key==LEAVE or key==EVACUATE or key==DOG
 if key~=GREETING and not menuReply and not selectedLine(key) then return end
 local chief,player,chiefKey,playerKey=context(dialogue)
 if not chief then
  if menuReply or key==CONFIRM_EVACUATION or key==CONFIRM_HIRE or key==CONFIRM_DOG or band(key,11240) then
   Log.console('NPC_CHIEF_DIALOGUE_CONTEXT_MISSING line='..key)
  end
  return
 end
 if menuReply and not inView(dialogue,line,GREETING) then return end
 if key==GREETING or (menuReply and not active) then
  startSession(dialogue,chief,player,chiefKey,playerKey,false)
  if key==GREETING then return end
 end
 local s=active
 if not matches(s,dialogue,chiefKey,playerKey) then return end
 if menuReply and s.phase~='menu' then return end
 if key==LEAVE then s.phase='finished';return end
 if key==DOG then
  s.nodes=collect(dialogue)
  local offer,why,newLedger=api.dogOffer(chief,player)
  s.dogOffered=offer;s.newLedger=newLedger
  local line='Да, скучно стоять одному. Может, купим щенка? Его зовут Бим. Стоит 100 кат.'
  if not offer then
   line=why=='BIM_ALREADY_HIRED' and 'Бим уже служит у нас.' or 'Сейчас оформить найм Бима не получится.'
  elseif newLedger then line=line..LEGACY_ORDER end
  text(s.nodes[DOG_PROMPT],line)
  locked(s,s.nodes[CONFIRM_DOG],not offer)
  text(s.nodes[CANCEL_DOG],offer and 'Фу, нет.' or 'Закончить разговор.')
  advance(s,s.nodes[DOG_PROMPT],'dog',true)
  return
 end
 if key==HIRE then
  s.nodes=collect(dialogue)
  local slot,why,newLedger=api.hireOffer(chief,player)
  s.hireSlot=slot;s.newLedger=newLedger
  local quotes={
   [1]='Три патрульных за 20 000 кат. С 23:00 до 06:00 обходят город. Днём раненые ищут кровать, остальные отдыхают в баре.',
   [2]='Три патрульных за 20 000 кат. С 06:00 до 23:00 обходят город. Ночью раненые ищут кровать, остальные отдыхают в баре.',
   HIRE_LIMIT='Оба дополнительных отряда уже наняты.',
   TOWN_EVACUATING='Мы покидаем город. Найм закрыт.',
   PAYMENT_PENDING='Сначала нужно проверить предыдущий заказ.',
   SERVICE_STORE_NOT_READY='Реестр найма недоступен.',
  }
  local quote=quotes[slot or why] or 'Нужно дождаться проверки состава города.'
  if slot then quote=quote..(newLedger and LEGACY_ORDER or '')..' Подтверждаешь?' end
  text(s.nodes[HIRE_PROMPT],quote)
  locked(s,s.nodes[CONFIRM_HIRE],slot==nil)
  text(s.nodes[CANCEL_HIRE],slot and 'Нет, передумал.' or 'Закончить разговор.')
  advance(s,s.nodes[HIRE_PROMPT],'hire',true)
  return
 end
 if key==EVACUATE then
  s.nodes=collect(dialogue)
  Log.console('NPC_CHIEF_DIALOGUE_EVACUATION_PROMPT line='..key)
  advance(s,s.nodes[EVACUATION_PROMPT],'evacuation',true)
  return
 end
 if key==CHECK then
  s.nodes=collect(dialogue);rows(s,api);s.page=1;prepareList(s)
  Log.console('NPC_CHIEF_DIALOGUE_ROSTER line='..key..' rows='..#s.rows..' complete='..tostring(not s.notice))
  advance(s,s.nodes[LIST],'list',true);return
 end
 if not s.nodes or s.nodes[key]~=line then return end
 if key==CONFIRM_DOG or key==CANCEL_DOG then
  if s.phase~='dog' or not inView(dialogue,line,DOG_PROMPT) then return end
  if key==CONFIRM_DOG and (not s.dogOffered or invoke(dialogue,'isLocked',line)) then return end
  s.phase='finished';queued=nil
  if key==CONFIRM_DOG then request(api,'dog',chief,player,key,nil,s.newLedger) end
  return
 end
 if key==LIST or key==EVACUATION_PROMPT or key==HIRE_PROMPT or key==DOG_PROMPT or band(key,11230) then return end
 if key==CONFIRM_HIRE or key==CANCEL_HIRE then
  if s.phase~='hire' or not inView(dialogue,line,HIRE_PROMPT) then return end
  if key==CONFIRM_HIRE and (not s.hireSlot or invoke(dialogue,'isLocked',line)) then return end
  s.phase='finished';queued=nil
  if key==CONFIRM_HIRE then request(api,'hire',chief,player,key,nil,s.newLedger,s.hireSlot) end
  return
 end
 if key==CONFIRM_EVACUATION or key==CANCEL_EVACUATION then
  if s.phase~='evacuation' or not inView(dialogue,line,EVACUATION_PROMPT) then return end
  s.phase='finished';queued=nil
  if key==CONFIRM_EVACUATION then
   request(api,'evacuate',chief,player,key)
  end
  return
 end
 if key==EXIT then
  if s.phase~='list' then return end
  s.phase='finished';queued=nil;return
 end
 if key==PREV or key==NEXT then
  if s.phase~='list' or invoke(dialogue,'isLocked',line) then return end
  s.page=s.page+(key==NEXT and 1 or -1);rows(s,api);prepareList(s)
  advance(s,s.nodes[LIST],'list');return
 end
 local slot=band(key,11210)
 if slot then
  if s.phase~='list' or invoke(dialogue,'isLocked',line) then return end
  local row=s.slots[slot];if not row then return end
  -- Copy strings, rather than retaining a mutable roster row or page index.
  s.selected={id=row.id,label=row.label,slot=slot,replaceable=row.replaceable,newLedger=row.replaceable and api.newLedgerOffered()}
  local question=row.replaceable and 'Нанять замену для «'..row.label..'» за 10 000 кат?'
   or '«'..row.label..'». Замена пока недоступна.'
  text(s.nodes[sid(11230+slot-1)],question..(s.selected.newLedger and LEGACY_ORDER or ''))
  text(s.nodes[sid(11240+slot-1)],'Да, нанять «'..row.label..'» за 10 000 кат.')
  locked(s,s.nodes[sid(11240+slot-1)],not row.replaceable)
  locked(s,s.nodes[sid(11250+slot-1)],false)
  advance(s,s.nodes[sid(11230+slot-1)],'confirm',true);return
 end
 local pay,cancel=band(key,11240),band(key,11250)
 if not pay and not cancel then return end
 local selected=s.selected;local chosen=pay or cancel
 if s.phase~='confirm' or not selected or chosen~=selected.slot or invoke(dialogue,'isLocked',line) then return end
 if not inView(dialogue,line,sid(11230+chosen-1)) then return end
 local frozen=s.slots[chosen]
 if not frozen or frozen.id~=selected.id then return end
 if cancel then
  rows(s,api);prepareList(s);advance(s,s.nodes[LIST],'list');return
 end
 if not selected.replaceable then return end
 local deathID=selected.id
 s.phase='finished';queued=nil
 request(api,'replace',chief,player,key,deathID,selected.newLedger)
end
local function openQueued()
 local job=queued;if not job then return end
 queued=nil
 local s=job.session
 if active~=s or s.token~=job.token then return end
 local chief=call(s.chiefHand,'getCharacter');local player=call(s.playerHand,'getCharacter')
 local valid=s.bartender and bartenderValid or chiefValid
 if not valid(chief) or not playerValid(player) or handle(chief)~=s.chiefKey or handle(player)~=s.playerKey
  or field(chief,'dialogue')~=s.dialogue then invalidate();return end
 local ended=call(s.dialogue,'conversationHasEnded')
 if ended==false then
  local target=handle(call(call(s.dialogue,'getConversationTarget'),'getCharacter'))
  if target and target~=s.playerKey then invalidate();return end
  if not job.closing then
   if job.nativeChild and target==s.playerKey and field(s.dialogue,'currentLine')==job.node then
    s.chief=chief;s.player=player;s.phase=job.phase;return
   end
   job.closing=true;s.phase='queued';close(s)
   ended=call(s.dialogue,'conversationHasEnded')
  end
  if ended==false then
   job.waits=(job.waits or 0)+1
   if job.waits>=5 then invalidate();error('CHIEF_SELECTION_CLOSE_TIMEOUT',0)end
   queued=job;return
  end
 end
 if ended~=true then
  invalidate();error('CHIEF_SELECTION_CLOSE_STATE_UNAVAILABLE',0)
 end
 s.chief=chief;s.player=player;s.phase=job.phase;s.reopening=true
 local ok,opened=pcall(invoke,s.dialogue,'startPlayerConversation',player,job.node)
 s.reopening=false
 if not ok or opened~=true or active~=s
  or handle(call(call(s.dialogue,'getConversationTarget'),'getCharacter'))~=s.playerKey then
  invalidate();pcall(close,s)
  error('CHIEF_SELECTION_OPEN_FAILED '..tostring(ok and opened or opened),0)
 end
end
function M.start(api)
 assert(type(api)=='table' and type(api.request)=='function' and type(api.listLosses)=='function'
  and type(api.newLedgerOffered)=='function' and type(api.hireOffer)=='function'
  and type(api.dogOffer)=='function' and type(api.catOffer)=='function','CHIEF_SERVICE_API_REQUIRED')
 if started then return true end
 local actionHook=Events.on('Dialogue::_doActions',function(dialogue,line)
  local ok,why=pcall(dispatch,api,dialogue,line)
  if not ok then
   invalidate()
   transitionError('NPC_CHIEF_SELECTION_ERROR '..tostring(why))
  end
 end)
 assert(actionHook,'CHIEF_DIALOGUE_HOOK_UNAVAILABLE')
 assert(require('Core.Perf').on('Dialogue',function()
  local ok,why=pcall(openQueued)
  if not ok then invalidate();transitionError('NPC_CHIEF_SELECTION_OPEN_ERROR '..tostring(why))end
 end),'CHIEF_SELECTION_FRAME_HOOK_UNAVAILABLE')
 assert(Events.on('Dialogue::endDialogue',function(dialogue)
  if active and active.dialogue==dialogue and not active.internalClose and not active.reopening then
   local pending=queued and queued.session==active
   -- Terminal replies used to change pages can naturally finish this
   -- conversation before the requested view is opened on the next frame.
   if not pending or queued.nativeChild then invalidate()end
  end
 end),'CHIEF_SELECTION_END_HOOK_UNAVAILABLE')
 assert(Events.on('Dialogue::startPlayerConversation',function(dialogue,_,line,default)
  -- 1.1.3-test6 diagnostic: which root the engine opened for the bartender.
  pcall(function()
   if containsRoot(dialogue,BAR_ROOT) then
    local ids={};local choices=field(call(dialogue,'getConversationList',1),'conversationChoices')
    if choices then for i=1,#choices do ids[#ids+1]=tostring(call(choices[i],'getStringID'))end end
    Log.info('DLG_BAR_START talk='..tostring(call(line,'getStringID'))..' choices='..table.concat(ids,','))
   end
  end)
  if active and not active.reopening then
   local key=call(line,'getStringID')
   -- A newly opened ordinary greeting can establish its session inside the
   -- original call. Every other external start supersedes any old selection.
   local greeting=active.bartender and (key==BAR_ROOT or key==BAR_GREETING)
    or (not active.bartender and (key==ROOT or key==GREETING))
   if active.dialogue~=dialogue or active.phase~='menu' or not greeting then invalidate()end
  end
  return default
 end),'CHIEF_SELECTION_START_HOOK_UNAVAILABLE')
 assert(Events.on('GameWorld::resetGame',M.resetSession),'CHIEF_DIALOGUE_RESET_HOOK_UNAVAILABLE')
 -- 1.1.3-test6 diagnostic: dialogue lines from either thread. KenshiLua may
 -- raise these events on a game worker thread, where only workerThread
 -- handlers run; this one only reads the line and logs (allowed there).
 local traced=0
 local function trace(kind,line)
  if traced>=300 then return end
  local key=call(line,'getStringID')
  if type(key)~='string' then return end
  if key:find('-KenshiShop.mod',1,true) or key=='161-gamedata.quack' or key=='181-gamedata.quack'
   or key=='182-gamedata.quack' or key=='184-gamedata.quack' then
   traced=traced+1;Log.info('DLG_TRACE '..kind..' line='..key)
  end
 end
 pcall(Events.on,'Dialogue::_doActions',function(_,line)pcall(trace,'action',line)end,{workerThread=true})
 pcall(Events.on,'Dialogue::startPlayerConversation',function(dialogue,_,line)
  pcall(trace,'start',line)
  -- Any start on a bartender whose package is attached, whatever line it is.
  pcall(function()
   local me=field(dialogue,'me')
   local who=field(call(me,'getGameData'),'stringID')
   if traced<300 and (who=='7301-KenshiShop.mod' or containsRoot(dialogue,BAR_ROOT)) then
    local ids={};local choices=field(call(dialogue,'getConversationList',1),'conversationChoices')
    if choices then for i=1,#choices do ids[#ids+1]=tostring(call(choices[i],'getStringID'))end end
    local key=handle(me);local a=key and attached[key]
    traced=traced+1
    Log.info('DLG_BAR_ANY_START who='..tostring(who)..' talk='..tostring(call(line,'getStringID'))
     ..' has_bar_root='..tostring(containsRoot(dialogue,BAR_ROOT))
     ..' same_dialogue_as_attached='..tostring(a and a.dialogue==dialogue)..' choices='..table.concat(ids,','))
   end
  end)
 end,{workerThread=true})
 started=true
 return true
end
return M
