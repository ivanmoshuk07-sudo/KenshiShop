-- KenshiShop alpha.41: one original Watchtower Police interior (Kenshi 1.0.65).
-- Original 83 internal objects: 54 kept as physical furniture; 16 inventory objects, 4 loot nodes and 9 AI helper nodes excluded.
-- 1.1.5: interior updated from the author's save: -5 (top-floor stool and table, 2 carpets, 1 torch post), +9
-- (5 beds as vanilla Кровать II instead of GenMod, 2 camp beds, moved carpet and torch post) = 58 interior.
-- 1.1.5-test10: the 2 camp beds are skeleton repair beds (64614-rebirth.mod, as in the robotics shop), same place.
-- Core.NPC.PostData retains all nine AI positions for native navigation nodes.
-- Original 7 exterior Police objects: all retained. Original position/quaternion unchanged.
-- No objects from other shops are altered.
return {name='police',objects={
  -- interior
  {id="3461-otto.mod",p={52.3575516,4.25274611,36.5572433},q={-0.336540073,-1.07279448e-08,0.941669285,6.14090823e-08},outside=false}, -- 67316-rebirth-INGAME / Bench
  {id="3460-otto.mod",p={-26.3507614,4.25266457,-94.9703522},q={0.978546441,1.81462383e-08,0.20602645,2.53203325e-09},outside=false}, -- 67318-rebirth-INGAME / Bed
  {id="3460-otto.mod",p={6.92224884,4.25294542,-99.3158875},q={-0.0377956405,3.63797881e-11,-0.999285936,-1.67783583e-08},outside=false}, -- 67320-rebirth-INGAME / Bed
  {id="3460-otto.mod",p={38.6090469,4.25271463,-87.9542236},q={0.2594648,7.82456482e-08,0.965753019,-6.70333975e-08},outside=false}, -- 67322-rebirth-INGAME / Bed
  {id="3461-otto.mod",p={-26.9142799,4.25272703,35.8921738},q={-0.29638049,1.20306595e-07,0.955070078,1.071312e-07},outside=false}, -- 67324-rebirth-INGAME / Bench
  {id="3461-otto.mod",p={28.6474762,4.25277042,36.101223},q={0.248522192,2.55458872e-08,0.96862638,5.68797986e-08},outside=false}, -- 67340-rebirth-INGAME / Bench
  {id="3472-otto.mod",p={2.18731308,4.25280905,-13.0705309},q={0.069924213,3.73256626e-09,0.997552872,1.95796019e-08},outside=false}, -- 67344-rebirth-INGAME / Table
  {id="3468-otto.mod",p={4.95456696,4.25299358,-22.5057335},q={0.069924213,3.73256626e-09,0.997552872,1.95796019e-08},outside=false}, -- 67346-rebirth-INGAME / Stool
  {id="3468-otto.mod",p={0.156928062,4.25287104,-3.864151},q={0.069924213,3.73256626e-09,0.997552872,1.95796019e-08},outside=false}, -- 67348-rebirth-INGAME / Stool
  {id="3468-otto.mod",p={-10.0269089,4.25310278,-47.7960396},q={-0.0763854757,5.24414645e-08,0.997078478,9.35397111e-08},outside=false}, -- 67350-rebirth-INGAME / Stool
  {id="1896-gamedata.base",p={4.95617294,131.886292,-44.9839554},q={0.989827991,2.23662937e-08,-0.14227064,-3.75439413e-09},outside=false}, -- 67352-rebirth-INGAME / Training Dummy MkIII
  {id="1896-gamedata.base",p={2.31316519,131.87088,2.39935303},q={-0.0833441392,-3.75439413e-09,-0.996521235,-2.42289389e-08},outside=false}, -- 67354-rebirth-INGAME / Training Dummy MkIII
  {id="1896-gamedata.base",p={-1.00178432,131.872421,-17.0319538},q={-0.994968951,-1.81462383e-08,-0.100189909,-1.45519152e-10},outside=false}, -- 67356-rebirth-INGAME / Training Dummy MkIII
  {id="1896-gamedata.base",p={29.2121277,132.480026,-16.6213894},q={-0.747704327,-2.6084308e-08,0.664032578,-3.90864443e-08},outside=false}, -- 67358-rebirth-INGAME / Training Dummy MkIII
  {id="1783-gamedata.base",p={25.0552979,189.790497,-84.5385895},q={-0.981073081,0.00190818461,0.193609297,0.00284629827},outside=false}, -- 67378-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={42.3671875,190.529358,-75.6652985},q={-0.95145309,0.00588002848,0.307524592,0.0114943702},outside=false}, -- 67380-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={55.6688614,190.354111,-62.3379478},q={0.902988255,-0.00938783493,-0.428755581,-0.0263311192},outside=false}, -- 67382-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={6.65462494,189.872482,-89.1669922},q={-0.0324032269,-2.54658516e-11,0.99947536,1.77096808e-08},outside=false}, -- 67384-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={64.7437057,190.395569,-42.1772957},q={0.787677586,2.23299139e-08,-0.616088033,4.28699423e-08},outside=false}, -- 67386-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={66.9539032,190.177277,-20.4861298},q={0.68895328,0.0055124131,-0.724778712,0.0030880929},outside=false}, -- 67388-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={61.7079163,190.226471,-0.787242889},q={0.604696751,-0.0156568941,-0.796208203,0.0122325802},outside=false}, -- 67390-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={39.8525963,190.30722,27.0317612},q={0.140786946,3.76348908e-09,-0.990040183,-1.86410034e-08},outside=false}, -- 67392-rebirth-INGAME / Prisoner Cage
  {id="1783-gamedata.base",p={21.2745991,189.785721,34.4496078},q={0.141026974,0.00602887105,-0.989870071,0.0152651565},outside=false}, -- 67394-rebirth-INGAME / Prisoner Cage
  {id="18913-small_changes_otto.mod",p={15.2856102,188.074875,-48.3904877},q={0.140786946,4.65715857e-08,-0.990040064,1.58324838e-08},outside=false}, -- 67396-rebirth-INGAME / Prisoner Pole
  {id="18913-small_changes_otto.mod",p={32.109375,188.080566,-29.7493286},q={-0.248861969,5.02768671e-08,-0.968539119,-6.51562004e-09},outside=false}, -- 67398-rebirth-INGAME / Prisoner Pole
  {id="18913-small_changes_otto.mod",p={24.8227921,188.081528,-3.93417549},q={-0.525371969,4.29063221e-08,-0.850872993,-1.85827957e-08},outside=false}, -- 67400-rebirth-INGAME / Prisoner Pole
  {id="3470-otto.mod",p={-24.1241875,187.938156,-0.258972168},q={-0.918115258,-1.77387847e-08,-0.396313995,-8.38190317e-09},outside=false}, -- 67402-rebirth-INGAME / Shelf
  {id="12855-nodes_otto.mod",p={24.5869064,288.908478,11.8633652},q={-0.825961232,-2.04890966e-08,0.563726902,-4.28408384e-08},outside=false}, -- 67404-rebirth-INGAME / Market Tent Long
  {id="50606-Newwworld.mod",p={-1.69953251,4.25302696,12.0007076},q={0.710345268,1.05254003e-07,0.703853488,2.06200639e-08},outside=false}, -- 67414-rebirth-INGAME / Carpet: Rusty Rug
  {id="3461-otto.mod",p={-51.2205849,4.25276423,35.1441612},q={0.286150575,1.59619958e-07,0.958184779,2.18976197e-08},outside=false}, -- 67416-rebirth-INGAME / Bench
  {id="50645-Newwworld.mod",p={-7.11896706,188.075897,11.8182774},q={0.380113304,-0.000167305087,0.924940228,-7.40733958e-06},outside=false}, -- 67418-rebirth-INGAME / Rusty Sink
  {id="665-gamedata.base",p={-46.6140099,4.25282097,-54.3008423},q={0.380113304,8.89704097e-08,0.924940228,6.00048224e-08},outside=false}, -- 67420-rebirth-INGAME / Old Stool
  {id="3472-otto.mod",p={-3.9657135,4.2530098,-60.3966446},q={-0.0763854757,5.24414645e-08,0.997078478,9.35397111e-08},outside=false}, -- 67422-rebirth-INGAME / Table
  {id="3468-otto.mod",p={1.06293488,4.25309896,-48.9484177},q={-0.0763854757,5.24414645e-08,0.997078478,9.35397111e-08},outside=false}, -- 67424-rebirth-INGAME / Stool
  {id="3468-otto.mod",p={-11.9183731,4.25310183,-72.4093552},q={-0.0763854757,5.24414645e-08,0.997078478,9.35397111e-08},outside=false}, -- 67426-rebirth-INGAME / Stool
  {id="3468-otto.mod",p={-0.318130493,4.25310755,-73.6801376},q={-0.0763854757,5.24414645e-08,0.997078478,9.35397111e-08},outside=false}, -- 67428-rebirth-INGAME / Stool
  {id="3468-otto.mod",p={-45.9471397,4.25275421,-74.8277817},q={0.742807806,1.06112566e-07,0.669504881,1.56433089e-08},outside=false}, -- 67430-rebirth-INGAME / Stool
  {id="5362-furniture_otto.mod",p={34.2329788,3.91447377,-10.0391998},q={0.0393014625,1.30239641e-08,0.999227583,6.09798008e-08},outside=false}, -- 67432-rebirth-INGAME / Support Beam 2
  {id="5362-furniture_otto.mod",p={-13.9122734,4.24320602,-13.5566006},q={0.998895645,8.63801688e-08,-0.0469847135,-6.35045581e-08},outside=false}, -- 67434-rebirth-INGAME / Support Beam 2
  {id="5431-new_furniture_otto.mod",p={-66.831131,4.25303745,-18.8942871},q={0.999617279,8.75879778e-08,-0.0276665147,-6.18747436e-08},outside=false}, -- 67436-rebirth-INGAME / Interior Wall
  {id="5431-new_furniture_otto.mod",p={-32.6985321,4.25272322,-15.2656822},q={0.999617279,8.75879778e-08,-0.0276665147,-6.18165359e-08},outside=false}, -- 67438-rebirth-INGAME / Interior Wall
  {id="3471-otto.mod",p={-50.7886391,4.25272655,-81.1559067},q={0.937042654,1.04380888e-07,0.349215627,-2.44763214e-08},outside=false}, -- 67513-rebirth-INGAME / Small Table
  {id="3471-otto.mod",p={-74.5123291,4.25302792,-33.5652237},q={0.742807806,1.06112566e-07,0.669504881,1.56433089e-08},outside=false}, -- 67515-rebirth-INGAME / Small Table
  {id="3468-otto.mod",p={-67.838562,4.25304508,-32.9935913},q={0.742807806,1.06112566e-07,0.669504881,1.56433089e-08},outside=false}, -- 67517-rebirth-INGAME / Stool
  {id="45551-changes_otto.mod",p={21.2917709,67.8794479,-36.4959335},q={0.742807746,-0.000326903973,0.669504881,0.000362682535},outside=false}, -- 67521-rebirth-INGAME / Ceiling Fan Lamp
  {id="45551-changes_otto.mod",p={-21.3964119,69.1605835,-39.8612366},q={0.742807746,-0.000326903973,0.669504881,0.000362682535},outside=false}, -- 67523-rebirth-INGAME / Ceiling Fan Lamp
  {id="5438-new_furniture_otto.mod",p={1.38892937,188.134521,18.6836281},q={0.822546542,-0.0244189426,-0.567808926,0.0203525685},outside=false}, -- 67604-rebirth-INGAME / Electrical Torch Post
  {id="5438-new_furniture_otto.mod",p={40.3401375,131.980881,-17.9662495},q={0.742604256,0.0185678359,0.669324398,-0.0141313504},outside=false}, -- 67606-rebirth-INGAME / Electrical Torch Post
  {id="5438-new_furniture_otto.mod",p={-5.63201523,188.045212,-55.4904785},q={0.331910014,-0.0102208257,0.943227589,-0.00729259243},outside=false}, -- 67610-rebirth-INGAME / Electrical Torch Post
  -- 1.1.5: furniture changed by the author in game (save quicksave 2026-12-13 01:57);
  -- GenMod "Кровать" (1542350-GenMod.mod) replaced by vanilla Кровать II 3460-otto.mod, same transform.
  {id="5357-furniture_otto.mod",p={-22.9921875,131.906128,-46.4472656},q={-0.966505706,2.39365043e-08,-0.256646425,7.8376722e-08},outside=false}, -- 1966-zone24.35-INGAME / Ковёр
  {id="5438-new_furniture_otto.mod",p={-22.6484375,131.957031,-44.7285156},q={0.331931442,-0.000880265667,0.943303108,-6.46516783e-05},outside=false}, -- 2038-zone24.35-INGAME / Electrical Torch Post (Cold)
  {id="3460-otto.mod",p={-56.2890625,131.882019,4.8984375},q={-0.856827497,-0.000540182926,0.515602708,0.000321439176},outside=false}, -- 34772-zone24.35-INGAME / Кровать (was GenMod Кровать)
  {id="3460-otto.mod",p={-65.0273438,131.887756,-34.6933594},q={-0.664703429,-0.000582181616,0.747106612,-0.000959271099},outside=false}, -- 34774-zone24.35-INGAME / Кровать (was GenMod Кровать)
  {id="64614-rebirth.mod",p={10.8710938,288.888123,13.3886719},q={-0.565641701,0.000107859843,-0.824650764,-0.000813030754},outside=false}, -- 35392-zone24.35-INGAME / Skeleton Repair Bed (test10: was camp bed 16845)
  {id="3460-otto.mod",p={-35.6015625,4.25274658,-27.1347656},q={-0.999931574,-0,0.0117001897,-0},outside=false}, -- 35423-zone24.35-INGAME / Кровать (was GenMod Кровать)
  {id="3460-otto.mod",p={-50.4921875,131.895691,-67.4882812},q={-0.416803628,-0.000588099356,0.908996224,-0.000658288365},outside=false}, -- 36222-zone24.35-INGAME / Кровать (was GenMod Кровать)
  {id="64614-rebirth.mod",p={50.2734375,289.101624,-0.3984375},q={-0.565635026,0.00402590772,-0.824640989,-0.00285419216},outside=false}, -- 36224-zone24.35-INGAME / Skeleton Repair Bed (test10: was camp bed 16845)
  {id="3460-otto.mod",p={-15.2929688,131.934998,-85.5507812},q={0.992539406,-0.000653192401,0.121921264,-0.000706464052},outside=false}, -- 37672-zone24.35-INGAME / Кровать (was GenMod Кровать)
  -- exterior
  {id="43323-changes_otto.mod",p={-24.0569649,33.962616,71.9225464},q={0.703215182,-0.0103979008,-0.710882843,-0.00508018769},outside=true}, -- 67281-rebirth-INGAME / banner_bone
  {id="43323-changes_otto.mod",p={22.2592964,34.4190521,71.008049},q={0.704850912,-0.0110611189,-0.70919013,0.0105973957},outside=true}, -- 67283-rebirth-INGAME / banner_bone
  {id="43323-changes_otto.mod",p={112.824623,281.930969,-22.4471207},q={-0.999938071,0.00124539505,-0.0063376911,0.00903600268},outside=true}, -- 67285-rebirth-INGAME / banner_bone
  {id="43323-changes_otto.mod",p={-81.4516907,170.448425,3.54937744},q={0.193168849,-0.00894821063,-0.981124341,-0.000606562826},outside=true}, -- 67287-rebirth-INGAME / banner_bone
  {id="43323-changes_otto.mod",p={-37.126503,169.856567,-104.451187},q={-0.565857768,-0.00749310013,-0.824456155,0.00450860802},outside=true}, -- 67289-rebirth-INGAME / banner_bone
  {id="43323-changes_otto.mod",p={85.6358948,179.778046,-38.1039505},q={-0.998880386,-0.000645399326,-0.0468703806,0.00634405389},outside=true}, -- 67291-rebirth-INGAME / banner_bone
  {id="3440-otto.mod",p={-1.15752506,49.9597168,64.0306168},q={-0.704403996,-0.0542883277,-0.705744445,-0.0528435335},outside=true}, -- 67293-rebirth-INGAME / sign3_police
}}
