-- Native chief services. All paid allocations occur once on the owner thread;
-- save data contains identities and receipts, never live engine pointers.
local Config=require('Core.Police.Services.Config')
local Store=require('Core.Police.Services.Store')
local Roster=require('Core.Police.Services.Roster')
local Orders=require('Core.Police.Services.Orders')
local Dialogue=require('Core.Police.Services.Dialogue')
local Recruit=require('Core.Police.Services.Recruit')
local Evacuation=require('Core.Police.Services.Evacuation')
local PropertyReturn=require('Core.Police.Services.PropertyReturn')
local Despawn=require('Core.Police.Services.Despawn')
local Transport=require('Core.NPC.Transport')
local Work=require('Core.NPC.RoleAI')
local Retirement=require('Core.Ownership.Retirement')
local Live=require('Core.NPC.LiveState')
local Log=require('Diagnostics')
local M={}
-- 1.1.3: the pets (Mars, Bim) and the paid extra patrols were removed; their
-- code is kept in Development/Archive/Pets_and_Hire. Losses replacement and
-- the town departure are unchanged.
local queue,dialogueStatus={},{}
local chiefs={}
local started,hooksReady,hooksInstalled,loadedSeen=false,false,false,false
local frames,nextScan,epoch,sequence=0,0,0,0
local indexed,recoverOrders,recoveryQueue=false,{},{}
local pausedRecovery={}
local RECOVER_MINUTES=10
local RECOVERY_CHECKS=6
local function field(o,k)local ok,v=pcall(function()return o[k]end);if ok then return v end end
local function sid(o)return field(Live.call(o,'getGameData'),'stringID')end
local function id(o)return Live.call(Live.call(o,'getHandle'),'toString')end
local function report(event,detail)Log.console('NPC_CHIEF_'..event..' '..tostring(detail or ''))end
local function notify(text)
 report('MESSAGE',text)
 local w=getGameWorld()
 if w and type(field(w,'showPlayerAMessage_withLog'))=='function' then
  pcall(w.showPlayerAMessage_withLog,w,'Начальник охраны: '..text,true)
 end
end
local function failed(kind,why,order)
 report('ORDER_FAILED','kind='..kind..' status='..tostring(order and order.status)..' reason='..tostring(why))
 if why=='INSUFFICIENT_FUNDS' then
  notify('Недостаточно кат. Требуется 10 000.')
 elseif order and order.status=='refunded' then notify('Заказ не выполнен. Оплата полностью возвращена.')
 elseif order and (order.status=='pending_payment' or order.status=='refund_pending') then
  notify('Результат расчёта требует проверки. Повторное списание по этому заказу отключено.')
 else notify('Заказ пока недоступен. Деньги не списаны.')end
end
local function context(chief,player)
 if sid(chief)~='7310-KenshiShop.mod' or Live.call(chief,'isDead')~=false then return nil,'SERVICE_SPEAKER_UNAVAILABLE'end
 local faction=Live.call(chief,'getFaction')
 if field(Live.call(faction,'getData'),'stringID')~=Config.faction then return nil,'CHIEF_FACTION_MISMATCH'end
 if Live.call(player,'isPlayerCharacter')~=true or Live.call(Live.call(player,'getFaction'),'isThePlayer')~=true then return nil,'PLAYER_UNAVAILABLE'end
 local own=Live.call(chief,'getOwnerships')
 local building=Live.call(field(own,'_homeBuilding'),'getBuilding')
 local town=Live.call(building,'getTown')
 if not building or Live.call(building,'isValid')~=true or sid(building)~=Config.tower
  or Live.call(Live.call(town,'getFaction'),'isThePlayer')~=true then return nil,'CHIEF_TOWER_UNAVAILABLE'end
 local key,townID=id(building),id(town)
 if type(key)~='string' or key=='' or type(townID)~='string' or townID=='' then return nil,'CHIEF_TOWN_UNAVAILABLE'end
 chiefs[key]=Live.call(chief,'getHandle')
 return {chief=chief,player=player,building=building,key=key,town=townID,townObject=town}
end
local function playerWallet(player)
 local wallet=field(Live.call(player,'getFaction'),'factionOwnerships')
 local balance=Live.call(wallet,'getMoney')
 if type(balance)=='number' and balance==Live.call(player,'getMoney') then return wallet end
end
-- READ-ONLY departure preview for KS.evacPlan(): same tower checks as the
-- dialogue context, without a player speaker, then scope and squad selection.
-- Nothing is queued, saved, paid or changed.
-- Console helpers. The town is the one where the selected player character
-- stands; it must be a player-owned town.
local function selectedTown()
 local c=Live.call(field(getPlayerInterface(),'selectedCharacter'),'getCharacter')
 if not c then return nil,'SELECT_CHARACTER: select one of your characters inside the outpost' end
 if Live.call(c,'isPlayerCharacter')~=true then return nil,'SELECTED_NOT_PLAYER_CHARACTER' end
 local town=Live.call(c,'getCurrentTownLocation')
 local townID=id(town)
 if type(townID)~='string' or townID=='' then return nil,'SELECTED_CHARACTER_NOT_IN_TOWN' end
 if Live.call(Live.call(town,'getFaction'),'isThePlayer')~=true then return nil,'TOWN_NOT_PLAYER_OWNED '..townID end
 return town,townID,c
end
-- Observed chief of the tower in townID, with the same checks as the dialogue.
local function towerChief(key)
 local chief=Live.call(chiefs[key],'getCharacter')
 local building=Live.call(field(Live.call(chief,'getOwnerships'),'_homeBuilding'),'getBuilding')
 local town=Live.call(building,'getTown')
 local townID=id(town)
 if not chief or Live.call(chief,'isDead')~=false or sid(chief)~='7310-KenshiShop.mod' then return nil,'CHIEF_UNAVAILABLE' end
 if not building or id(building)~=key or sid(building)~=Config.tower or type(townID)~='string' then return nil,'CHIEF_TOWER_UNAVAILABLE' end
 return {chief=chief,building=building,key=key,town=townID,townObject=town}
end

-- READ-ONLY departure preview for KS.evacPlan() / KS.leaveTown(): same tower
-- checks as the dialogue context, then scope and squad selection. Nothing is
-- queued, saved, paid or changed. onlyTown limits it to one town.
function M.evacuationPreview(onlyTown)
 local Evacuees=require('Core.Police.Services.Evacuees')
 local out={}
 local function add(text)out[#out+1]=text;report('EVAC_PREVIEW',text)end
 add('store_ready='..tostring(Store.evacuationReady())..' hooks='..tostring(hooksInstalled))
 local keys={}
 for key in pairs(chiefs)do keys[#keys+1]=key end
 table.sort(keys)
 local shown=0
 for _,key in ipairs(keys)do
  local ctx,why=towerChief(key)
  if not ctx then
   if not onlyTown then add('tower='..key..' '..why) end
  elseif not onlyTown or ctx.town==onlyTown then
   shown=shown+1
   add('tower='..key..' town='..ctx.town..' town_player='..tostring(Live.call(Live.call(ctx.townObject,'getFaction'),'isThePlayer'))
    ..' already_evacuating='..tostring(Store.evacuation(ctx.town)~=nil))
   local property,scopeWhy=PropertyReturn.prepare(ctx)
   add('property_scope='..(property and 'OK' or ('FAIL '..tostring(scopeWhy))))
   local ok,lines=pcall(Evacuees.inspect,ctx,property and property.buildings or {})
   if ok then for _,line in ipairs(lines)do add(line)end
   else add('INSPECT_ERROR '..tostring(lines))end
  end
 end
 if shown==0 then add('NO_CHIEF_OBSERVED: wait until the police tower and its chief are loaded, then retry') end
 return out
end

-- KS.leaveTown(): preview; KS.leaveTown(true): queue the same request as the
-- chief's "leave town" dialogue line, with the selected character as player.
function M.leaveTown(confirm)
 local town,townID,player=selectedTown()
 if not town then return {tostring(townID)} end
 if Store.evacuation(townID) then return {'DEPARTURE_ALREADY_RUNNING town='..townID..'; stragglers later: KS.expel()'} end
 local chief
 for key in pairs(chiefs)do
  local ctx=towerChief(key)
  if ctx and ctx.town==townID then chief=ctx.chief end
 end
 if not chief then
  return {'NO_CHIEF_IN_TOWN town='..townID..': the tower is not loaded yet or the town was already left (stragglers: KS.expel())'}
 end
 if not confirm then
  local lines=M.evacuationPreview(townID)
  lines[#lines+1]='PREVIEW only. Start the departure: KS.leaveTown(true)'
  return lines
 end
 local ok,why=M.request('evacuate',chief,player)
 report('CONSOLE_LEAVE_TOWN','town='..townID..' queued='..tostring(ok)..' reason='..tostring(why or 'NONE'))
 if not ok then return {'LEAVE_TOWN_NOT_QUEUED '..tostring(why)} end
 return {'LEAVE_TOWN_QUEUED town='..townID..': the chief message confirms the start; progress is in the log (NPC_CHIEF_EVACUATION_*)'}
end

-- KS.expel(): list stragglers; KS.expel(true): send them away.
function M.expel(confirm)
 local Evacuees=require('Core.Police.Services.Evacuees')
 local town,townID=selectedTown()
 if not town then return {tostring(townID)} end
 if Store.evacuation(townID) then
  return {'DEPARTURE_RUNNING town='..townID..': wait until it completes, then use KS.expel() for anyone left'}
 end
 local ok,lines=pcall(Evacuees.expel,town,townID,confirm==true)
 if not ok then lines={'EXPEL_ERROR '..tostring(lines)} end
 for _,line in ipairs(lines)do report('EXPEL',line)end
 if not confirm then lines[#lines+1]='PREVIEW only. Send them: KS.expel(true)' end
 return lines
end
function M.newLedgerOffered()
 return hooksInstalled and Store.canStartNewOrders()
end
local roleNames={trader='Торговец',guard='Охранник',chief='Начальник охраны',patrol='Патрульный',undertaker='Могильщик'}
local businessNames={bar='Бар',engineering='Мастерская',armour='Магазин брони',weapons='Оружейная',robotics='Магазин робототехники',
 police='Охрана города',crematorium='Крематорий'}
local function replacementClaimed(selectedID)
 for _,order in pairs(Store.get().orders)do
  if type(order)=='table' and order.kind=='replace' and order.subject=='replace:'..selectedID
   and order.status~='cancelled' and order.status~='refunded' then return true end
 end
 return false
end
local function selectedLoss(ctx,selectedID)
 if type(selectedID)~='string' or selectedID=='' then return nil,'LOSS_SELECTION_REQUIRED'end
 local record=Store.get().roster[selectedID]
 if type(record)~='table' or record.id~=selectedID then return nil,'LOSS_UNAVAILABLE'end
 if record.town~=ctx.town then return nil,'LOSS_TOWN_MISMATCH'end
 if record.dead~=true or record.order or record.replacedBy or replacementClaimed(selectedID) then return nil,'LOSS_ALREADY_CLAIMED_OR_UNCONFIRMED'end
 local cfg=Config.copy(record.squadTemplate)
 if not cfg then return nil,'LOSS_TEMPLATE_UNKNOWN'end
 return record,cfg
end
local function lossSnapshots(ctx)
 local ids={}
 for key in pairs(Store.get().roster)do
  if type(key)=='string' and selectedLoss(ctx,key) then ids[#ids+1]=key end
 end
 table.sort(ids)
 local rows={}
 for number,key in ipairs(ids)do
  local record,cfg=selectedLoss(ctx,key)
  local role=roleNames[cfg.role] or 'Сотрудник'
  local name=type(record.name)=='string' and record.name~='' and record.name~=key and record.name or role
  local business=businessNames[cfg.shop] or 'Место службы'
  local floor
  if cfg.role=='guard' then
   if type(record.floor)=='number' and record.floor>=0 and record.floor%1==0 then floor=record.floor+1
   elseif type(record.slot)=='number' and record.slot>=1 and record.slot%1==0 then floor=record.slot
   else floor=tonumber(name:match('%((%d+) этаж%)'))end
  end
  local label=tostring(number)..'. '..name..' — '..business..', '..role
  if floor then label=label..', '..floor..' этаж'end
  -- Every value is a scalar snapshot. The numbered label is presentation;
  -- only the persistent string ID is used to claim a later replacement.
  rows[#rows+1]={id=key,name=name,label=label,role=cfg.role,shop=cfg.shop,business=business,floor=floor,replaceable=true}
 end
 return rows
end
function M.listLosses(chief,player)
 local ctx,why=context(chief,player)
 if not ctx then return nil,why end
 if Store.evacuation(ctx.town) then return nil,'TOWN_EVACUATING' end
 if not Store.evacuationReady() then return nil,'SERVICE_STORE_NOT_READY' end
 local rosterIncomplete=not Store.ready() or Store.get().partialRoster
 local expectedShops,coverageWhy
 if rosterIncomplete then expectedShops,coverageWhy=PropertyReturn.staffedShopKeys(ctx) end
 local scanned,scanWhy=Roster.scan(true,ctx.town,expectedShops)
 if coverageWhy then scanned=false;scanWhy=coverageWhy end
 local rows=lossSnapshots(ctx)
 if not scanned then
  report('SCAN_UNAVAILABLE',scanWhy)
  if #rows==0 then
   return nil,rosterIncomplete and 'ROSTER_HISTORY_INCOMPLETE' or (scanWhy or 'SCAN_UNAVAILABLE')
  end
 end
 if #rows>0 and (not Store.ready() or not hooksReady) and not M.newLedgerOffered() then
  return rows,'SERVICE_STORE_NOT_READY'
 end
 return rows,not scanned and (scanWhy or 'SCAN_UNAVAILABLE') or nil
end
local function actorCount(p,cfg)
 -- Paid allocation/readback must see the newly created actor immediately.
 local ms=Transport.members(getGameWorld(),p,cfg.count,true)
 if not ms then return nil end
 local alive={}
 for _,mate in ipairs(ms)do if Live.call(mate.char,'isDead')==false then alive[#alive+1]=mate end end
 return alive
end
local function finishReplacement(order,plan,receipt)
 local ok,why=Recruit.finish(plan,receipt)
 order.metadata.recruitStages=receipt.stages or {}
 -- Readback may discover the allocated actor before a later setup stage is
 -- ready. Persist that identity even on a deferred finish so reload can resume.
 order.pid=receipt.pid or order.pid;order.member=receipt.member or order.member
 if not ok then return false,why end
 local cfg=Config.copy(plan.record.squadTemplate)
 local ms=actorCount(receipt.platoon,cfg)
 if not ms or #ms<1 then return false,'REPLACEMENT_MEMBERS_LOADING'end
 -- A recreated one-member merchant/guard squad has no surviving AI to reuse.
 -- Install its role before saved delivery recovery; no survivor is reset.
 if #ms==1 then
  if cfg.role=='trader' then
   local resident=Live.call(field(plan.building,'residentSquad'),'getPlatoon')
   if resident and Live.call(resident,'getPlatoonStringID')~=receipt.pid then
    local oldID=Live.call(resident,'getPlatoonStringID')
    if oldID~=plan.record.pid then return false,'FOREIGN_RESIDENT_PRESERVED'end
   end
   plan.building:setResidentSquad(receipt.platoon)
  end
  local state=receipt.state or {cfg=cfg,key=id(plan.building),building=plan.building,platoon=receipt.platoon}
  state.cfg=cfg;state.now=Live.clock();receipt.state=state
  if not Work.ensure(state,ms) then return false,'REPLACEMENT_ROLE_WAIT_SAFE'end
 end
 local driver=require(cfg.driver)
 local adopted,reason=driver.adopt(plan.building,receipt.platoon,{work=receipt.state and receipt.state.work,initializedMember=receipt.member})
 if not adopted then return false,reason end
 local old=Store.get().roster[plan.record.id]
 if old then old.replacedBy=receipt.member;old.order=nil end
 -- If the old persistent platoon is extinct, its remaining confirmed vacancies
 -- now belong to the new native platoon; no survivor is transferred.
 if receipt.pid~=plan.record.pid then
  for _,record in pairs(Store.get().roster)do
   if record.pid==plan.record.pid and record.dead and not record.replacedBy then record.pid=receipt.pid end
  end
 end
 Roster.observe({cfg=cfg,platoon=receipt.platoon,building=plan.building,key=id(plan.building),now=Live.clock()},ms)
 order.status='complete';receipt.pending=false
 recoverOrders[order.id]=nil
 report('REPLACEMENT_READY','order='..order.id..' old='..plan.record.id..' new='..receipt.member..' pid='..receipt.pid)
 return true
end
local function pendingUnknown(town)
 -- Only replacement receipts can still progress; receipts of the removed
 -- pet/hire services in older saves must not block replacements forever.
 for _,order in pairs(Store.get().orders)do
  if order.kind=='replace' and order.metadata and order.metadata.town==town
   and (order.status=='pending_payment' or order.status=='refund_pending'
    or (order.status=='pending' and (not order.pid or (order.kind=='replace' and not order.member)))) then return true end
 end
 return false
end
local function track(order)
 if not order then return end
 if order.kind=='replace' then
  recoverOrders[order.id]=order.status=='pending' and order.pid and order.member and true or nil
 end
end
local function indexWork()
 -- Rebuild transient work sets once per native load. Keep all historical
 -- receipts in Store, including uncertain payments, to prevent double debit.
 if indexed or not Store.ready() then return end
 for _,record in pairs(Store.get().roster)do
  if record.order then
   local order=Store.get().orders[record.order]
   if order and (order.status=='cancelled' or order.status=='refunded') then record.order=nil end
  end
 end
 for _,order in pairs(Store.get().orders)do track(order)end
 indexed=true
end
local function openOrderLedger(ctx)
 if ctx.openNewLedger then
  local ok,why=Store.startNewOrders()
  if not ok then
   report('NEW_ORDERS_UNAVAILABLE',why)
   notify('Открыть реестр новых заказов пока не удалось. Деньги не списаны.')
   return false
  end
  hooksReady=hooksInstalled
  report('NEW_ORDERS_STARTED','town='..ctx.town)
 end
 return true
end
local function replace(ctx,selectedID)
 local record,cfg=selectedLoss(ctx,selectedID)
 if not record then
  report('REPLACEMENT_SELECTION_UNAVAILABLE',cfg)
  notify('Выбранный погибший больше недоступен для замены. Деньги не списаны.');return
 end
 local b=Roster.building(record.building)
 local p,lookup=Roster.findPlatoon(record.pid)
 if not p and lookup~='TRUE_NOT_FOUND' then notify('Прежний отряд пока недоступен для проверки. Оплата не списана.');return end
 local plan,why=Recruit.prepare(record,b,p)
 if not plan then report('REPLACEMENT_PREFLIGHT',why);notify('Прежний отряд или место службы пока недоступны для замены. Деньги не списаны.');return end
 if not openOrderLedger(ctx) then return end
 local order,receipt,reason=Orders.pay('replace','replace:'..record.id,10000,ctx.wallet,
  {building=record.building,town=ctx.town,deadID=record.id},function(tx)
   record.order=tx.id
   local result,err,uncertain=Recruit.spawn(plan)
   if result then
    tx.pid=result.pid;tx.member=result.member or id(result.root);tx.metadata.recruitStages=result.stages or {}
    if not err and finishReplacement(tx,plan,result) then return result,nil,false end
    result.pending=true;return result,err or 'REPLACEMENT_INITIALIZING',true
   end
   return nil,err,uncertain
  end)
 track(order)
 if order and (order.status=='refunded' or order.status=='cancelled') then record.order=nil end
 if order and order.status=='complete' then
  notify('Замена нанята за 10 000 кат. Новый NPC направляется на службу.')
 elseif order and order.status=='pending' then notify('Заказ замены оплачен. Ожидается завершение нативного создания и назначения; повторной оплаты не будет.')
 else failed('replace',reason,order)end
end
local function process(request)
 local chief=Live.call(request.chiefHand,'getCharacter')
 local player=Live.call(request.playerHand,'getCharacter')
 if id(chief)~=request.chiefKey or id(player)~=request.playerKey then return end
 local ctx,why=context(chief,player)
 if not ctx then report('CONTEXT_UNAVAILABLE',why);notify('Начальник, игрок или башня сейчас недоступны для оформления заказа.');return end
 if request.action=='evacuate' then
  if not hooksInstalled then notify('Уход недоступен до подключения сохранения услуг.');return end
  local begun,reason=Evacuation.begin(ctx)
  if begun then report('EVACUATION_STARTED','town='..ctx.town);notify('Начинаем уход из города.')
  else report('EVACUATION_NOT_STARTED',reason);notify('Уход пока недоступен. Проверьте, что город загружен и отряды на месте.')end
  return
 end
 if Store.evacuation(ctx.town) then notify('Город покидают. Найм закрыт.');return end
 ctx.openNewLedger=request.newLedger and M.newLedgerOffered()
 if not (hooksReady and Store.ready()) and not ctx.openNewLedger then
  notify('Данные найма сейчас недоступны. Деньги не списаны.');return
 end
 ctx.wallet=playerWallet(player)
 if not ctx.wallet then report('PLAYER_WALLET_UNVERIFIED');notify('Кошелёк игрока недоступен. Деньги не списаны.');return end
 local price=10000
 local balance=Live.call(ctx.wallet,'getMoney')
 if type(balance)~='number' then failed(request.action,'BALANCE_UNAVAILABLE');return end
 if balance<price then failed(request.action,'INSUFFICIENT_FUNDS');return end
 if pendingUnknown(ctx.town) then notify('Сначала требуется завершить проверку предыдущего оплаченного заказа. Повторной оплаты не будет.');return end
 if request.action=='replace' then
  replace(ctx,request.selectedID)
 end
end
function M.observe(s,ms)
 if Store.retiredBuilding(s.key) then return end
 -- The chief can report current native observations while past payments are
 -- quarantined. Confirmed current deaths may be visible as read-only rows.
 if s.cfg.role=='chief' then
  for _,m in ipairs(ms)do if Live.call(m.char,'isDead')==false then
   local ready,reason=Dialogue.attach(m.char)
   local status=ready and 'READY' or tostring(reason)
   if dialogueStatus[m.key]~=status then report('DIALOGUE_STATUS','member='..m.key..' status='..status);dialogueStatus[m.key]=status end
   if s.key then chiefs[s.key]=Live.call(m.char,'getHandle') end
  end end
 end
 if not Store.evacuationReady() then return end
 local ok,why=pcall(Roster.observe,s,ms)
 if not ok then report('ROSTER_ERROR',why)end
end
local function recover(task)
 local key=task.key;local order=Store.get().orders[key]
 if not order or order.status~='pending' or Store.evacuation(order.metadata.town) then
  recoverOrders[key]=nil;return
 end
 if order.kind~='replace' then recoverOrders[key]=nil;return end
 -- Resolve the saved actor and platoon again on this frame. A native
 -- replacement receipt is borrowed only for the original allocation call.
 if not order.pid or not order.member then return end
 local record=Store.get().roster[order.metadata.deadID]
 local b=Roster.building(order.metadata.building)
 if not record or not b then return end
 local p=Roster.findPlatoon(order.pid)
 if not p then return end
 local plan,receipt=Recruit.restore(record,b,p,order.member,order.metadata.recruitStages)
 if plan and receipt and finishReplacement(order,plan,receipt) then notify('Оплаченная замена готова к службе.')end
end
local function scheduleRecovery(now)
 if #recoveryQueue>0 then return end
 nextScan=now+RECOVER_MINUTES
 -- Only pending replacement receipts enter this queue.
 -- One task is consumed per frame; completed history is never walked here.
 local function add(kind,keys)
  local sorted={};for key in pairs(keys)do sorted[#sorted+1]=key end;table.sort(sorted)
  for _,key in ipairs(sorted)do recoveryQueue[#recoveryQueue+1]={kind=kind,key=key}end
 end
 add('order',recoverOrders)
end
function M.request(action,chief,player,selectedID,newLedger)
 if action~='replace' and action~='evacuate' then return false,'UNKNOWN_SERVICE'end
 if action=='replace' and (type(selectedID)~='string' or selectedID=='') then return false,'LOSS_SELECTION_REQUIRED'end
 if #queue>=8 then return false,'SERVICE_QUEUE_FULL'end
 local chiefHand,playerHand=Live.call(chief,'getHandle'),Live.call(player,'getHandle')
 local chiefKey,playerKey=Live.call(chiefHand,'toString'),Live.call(playerHand,'toString')
 if not chiefKey or not playerKey then return false,'SERVICE_PARTICIPANT_UNAVAILABLE' end
 sequence=sequence+1
 queue[#queue+1]={action=action,chiefHand=chiefHand,playerHand=playerHand,chiefKey=chiefKey,playerKey=playerKey,
  selectedID=selectedID,newLedger=newLedger==true,nonce=tostring(epoch)..':'..sequence}
 return true
end
local function stopTownServices(town,plan)
 for _,row in pairs(plan.squads)do
  chiefs[row.building]=nil
  local cfg=Config.templates[row.template]
  if cfg and cfg.driver then
   local base=require(cfg.driver)
   if base.stopBuilding then base.stopBuilding(row.building) end
  end
  pausedRecovery[row.building]=nil
 end
 for key,order in pairs(Store.get().orders)do
  if order.metadata and order.metadata.town==town then recoverOrders[key]=nil end
 end
end
local function recoveryStep(task)
 local pending=recoverOrders
 local saved=Store.get().orders
 local checks=pending[task.key]
 if not checks then return end
 local ok,err=pcall(recover,task)
 if not ok then report('RECOVER_ERROR',err) end
 if not pending[task.key] then return end
 checks=(type(checks)=='number' and checks or 0)+1
 if checks<RECOVERY_CHECKS then pending[task.key]=checks;return end
 pending[task.key]=nil
 local row=saved[task.key]
 local data=row and row.metadata
 if data and data.building then
  local paused=pausedRecovery[data.building] or {}
  paused[#paused+1]=task;pausedRecovery[data.building]=paused
  report('RECOVER_PAUSED','kind='..task.kind..' key='..task.key..' building='..data.building)
 end
end
function M.tick()
 -- Removes departed NPC outside player towns; cheap unless squads departed.
 require('Core.Perf').call('Services.Despawn',Despawn.tick)
 local restoring=Store.ready() and (not indexed or next(recoverOrders))
 local leaving=hooksInstalled and next(Store.get().evacuations)
 if #queue==0 and not restoring and not leaving then return end
 if not Live.readyWorld() then return end
 frames=frames+1
 indexWork()
 local processed=false
 if #queue>0 then
  processed=true
  local request=table.remove(queue,1);local ok,err=pcall(process,request)
  if not ok then report('REQUEST_ERROR',err);notify('Заказ требует проверки. Повторный призыв автоматически не выполняется.')end
 end
 if leaving and (frames==1 or frames%60==0) then
  Evacuation.tick(Live.clock(),report,notify,stopTownServices)
 end
 if not Store.ready() or not next(recoverOrders) then return end
 if frames==1 or frames%60==0 then
  local now=Live.clock()
  if now<nextScan-RECOVER_MINUTES then nextScan=now;recoveryQueue={}end
  if now>=nextScan then scheduleRecovery(now)end
 end
 if not processed and #recoveryQueue>0 then
  recoveryStep(table.remove(recoveryQueue,1))
 end
end
function M.resetSession()
 queue={};dialogueStatus={};frames=0;nextScan=0;epoch=epoch+1;sequence=0;loadedSeen=false
 indexed=false;recoverOrders={};recoveryQueue={};pausedRecovery={}
 chiefs={}
 Evacuation.reset();Roster.reset();Dialogue.resetSession();Store.reset();Despawn.reset()
end
function M.buildingLoaded(key)
 -- An unloaded or still-settling district gets a fresh bounded retry budget
 -- at the next native load.
 local paused=pausedRecovery[key]
 if not paused then return end
 pausedRecovery[key]=nil
 for _,task in ipairs(paused)do recoverOrders[task.key]=true end
 nextScan=0
end
function M.start()
 if started then return true end
 _G.KenshiShopPoliceServices=M
 Retirement.setPredicate(Store.retiredBuilding)
 local required={
  {'PlayerInterface::serialise',function(_,data)
   -- A brand-new campaign has no load callback. Its first ordinary save is
   -- the native save-scope handshake; corrupt loaded state is never replaced.
   if not loadedSeen and not Store.ready() then
    loadedSeen=true;local ok,why=Store.load(data);hooksReady=hooksInstalled and ok
    report(ok and 'STATE_INITIALIZED' or 'LOAD_ERROR',(why or 'save_scoped=true')..' '..Store.diagnostics())
   end
   local ok,why=Store.save(data)
   if ok then hooksReady=hooksInstalled
   elseif why=='STORE_HELD' then hooksReady=false;report('STATE_HELD',Store.diagnostics())
   elseif why~='STORE_NOT_READY' then hooksReady=false;report('SAVE_ERROR',why..' '..Store.diagnostics())end
  end},
  {'PlayerInterface::loadFromSerialise',function(_,data)
   M.resetSession();loadedSeen=true;local ok,why=Store.load(data);hooksReady=hooksInstalled and ok
   report(ok and 'STATE_LOADED' or 'LOAD_ERROR',(why or 'save_scoped=true')..' '..Store.diagnostics())
  end},
  {'Character::declareDead',function(c)if Store.evacuationReady() then local ok,why=pcall(Roster.death,c);if not ok then report('DEATH_ERROR',why)end end end},
  {'GameWorld::resetGame',M.resetSession},
  {'MyGUI::Gui::eventFrameStart',require('Core.Perf').wrap('frame.Services',M.tick)},
 }
 hooksReady=true
 for _,entry in ipairs(required)do
  local ok,token=pcall(Events.on,entry[1],entry[2])
  if not ok or not token then hooksReady=false;report('HOOK_UNAVAILABLE',entry[1]..' '..tostring(token))end
 end
 local ok,why=pcall(Dialogue.start,M)
 if not ok or not why then hooksReady=false;report('DIALOGUE_ERROR',why)end
 hooksInstalled=hooksReady
 started=true
 report('STARTED','native_dialogue=true replacement=10000 save_hooks='..tostring(hooksReady))
 return hooksReady
end
return M
