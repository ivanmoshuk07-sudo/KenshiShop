local M={faction='400-KenshiShop.mod',tower='105-KenshiShop.mod',hired='11000-KenshiShop.mod',hiredGuard='11500-KenshiShop.mod',
 crematorium='106-KenshiShop.mod',undertaker='11601-KenshiShop.mod',
 dog='11702-KenshiShop.mod',dogCharacter='11701-KenshiShop.mod',dogRace='11700-KenshiShop.mod',dogPrice=100,
 cat='11802-KenshiShop.mod',catCharacter='11801-KenshiShop.mod',catRace='11800-KenshiShop.mod',catPrice=100,
 bar='100-KenshiShop.mod',bartender='7301-KenshiShop.mod'}
M.pets={
 dog={template=M.dog,character=M.dogCharacter,race=M.dogRace,price=M.dogPrice},
 cat={template=M.cat,character=M.catCharacter,race=M.catRace,price=M.catPrice},
}
local definitions={
 {'300','bar','trader',1,'Core.Bar.NPC.Trader'},
 {'7800','bar','guard',2,'Core.Bar.NPC.Guard'},
 {'303','engineering','trader',1,'Core.Engineering.NPC.Trader'},
 {'7801','engineering','guard',2,'Core.Engineering.NPC.Guard'},
 {'305','armour','trader',1,'Core.Armour.NPC.Trader'},
 {'7802','armour','guard',2,'Core.Armour.NPC.Guard'},
 {'307','weapons','trader',1,'Core.Weapons.NPC.Trader'},
 {'7803','weapons','guard',2,'Core.Weapons.NPC.Guard'},
 {'309','robotics','trader',1,'Core.Robotics.NPC.Skeleton'},
 {'313','waystation','trader',1,'Core.Waystation.NPC.Trader'},
 {'7804','waystation','guard',2,'Core.Waystation.NPC.Guard'},
 {'310','police','chief',1,'Core.Police.NPC.Chief'},
 {'311','police','patrol',3,'Core.Police.NPC.Patrol'},
 {'11000','police','patrol',3},
 {'11500','police','patrol',3},
 {'11601','crematorium','undertaker',1,'Core.Crematorium.NPC'},
 {'11702','police','dog',1},
 {'11802','bar','cat',1},
}
M.templates={}
for _,v in ipairs(definitions)do
 M.templates[v[1]..'-KenshiShop.mod']={template=v[1]..'-KenshiShop.mod',shop=v[2],role=v[3],count=v[4],driver=v[5],faction=M.faction,
  patrolNight=v[1]=='11000',serviceHired=v[1]=='11000' or v[1]=='11500' or M.pets[v[3]]~=nil,
  pet=M.pets[v[3]]~=nil,
  towerPosts=false}
end
function M.copy(template)
 local row=M.templates[template];if not row then return nil end
 local out={};for k,v in pairs(row)do out[k]=v end;return out
end
function M.forHire(number,template)
 local cfg=M.copy(template or (number==2 and M.hiredGuard or M.hired))
 if not cfg or not cfg.serviceHired or cfg.pet then return nil end
 -- Hire number, rather than template, distinguishes older paid squads.
 cfg.patrolNight=number~=2
 cfg.streetSlotBase=number*3
 return cfg
end
return M
