-- Independent queue and NPC state for the Waystation (1.1.4); one trader squad and one guard squad, as Armour.
local queue=require('Core.NPC.Scheduler')
return queue.new('waystation',{

 {name='trader',driver=require('Core.Waystation.NPC.Trader')},
 {name='guard',driver=require('Core.Waystation.NPC.Guard')},
})
