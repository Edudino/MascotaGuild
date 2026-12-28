print("35. Especialización y equipo de Resumen")
local h=dofile("harness.lua")
local cl=h.Client("Prueba Equipo",3)
cl.class="WARRIOR"
cl.level=60
h.Login(cl);h.Settle(20,.25)
local n,e=cl.ns,cl.env
local ui=n.UI
local function panel()
  local out={}
  ui.TabMyDay(n.S,out)
  return out
end
local function has(out,id)
  for _,row in ipairs(out) do if row.item==id then return row end end
end
local active=2
e.GetSpecialization=function() return active end
local inventory,counts={},{}
e.GetInventoryItemID=function(_,slot) return inventory[slot] end
e.C_Item={GetItemCount=function(id) return counts[id] or 0 end}
n.cdb.prepSpec=1
n.cdb.bisSpec=1
n.BIS_BASE={WARRIOR={{[1]=1001},{[1]=101,[2]=102,[3]=103,[5]=105,[6]=106,[11]=111,[12]=112,[13]=113,[14]=113}}}
n.BIS_T1={WARRIOR={{[1]=2001},{[1]=201,[2]=202,[3]=203,[5]=205,[6]=106,[11]=211,[12]=212,[13]=213,[14]=214}}}
n.BIS_ALT={WARRIOR={[2]={[1]={101,301,302}}}}
n.BIS_T1_ALT={WARRIOR={[2]={[1]={201,301},[3]={203,303}}}}
n.RAID_SEED_ITEM={[303]={249,"Onyxia"},[305]={249,"Onyxia"}}
n.BIS_SRC={[101]="D|Scholomance|Boss",[1001]="Q|Quest",[106]="P|Costura",[112]="W",
  [113]="D|Stratholme: Living|Boss",[201]="Q|Quest",[301]="W",[302]="W"}
inventory[5]=305;inventory[12]=111
counts[202]=1;counts[303]=1;counts[113]=1;counts[302]=1
local list,total=n.DayFarm("WARRIOR",2,true)
check(total==9 and #list==4,"omite BiS en bolsas, alternativa de raid, pieza de raid equipada y cuenta los pares")
check(list[1].pre==101 and list[1].bis==201 and #list[1].options==1 and list[1].options[1]==301,"alternativas sin copias ni objetos propios")
check(list[3].pre==112 and list[4].pre==113,"una copia no cubre dos huecos, anillos intercambiables")
counts[113]=2;n.InvalidateEquipment()
check(#n.DayFarm("WARRIOR",2,true)==3,"dos abalorios iguales cubren dos huecos")
local sawSpec
local original=n.RCMyStatus
n.RCMyStatus=function(spec) sawSpec=spec;return original(spec) end
h.Slash(cl,"dia")
local out=panel()
local target=has(out,101)
check(target and target.btn=="Ver origen" and not has(out,201),"la lista compacta muestra un objetivo por hueco")
target.fn()
out=panel()
check(sawSpec==2 and has(out,101).text:find("Scholomance: Boss",1,true) and has(out,201),"la especialización activa prevalece sobre la guardada y muestra origen y BiS")
n.RAID_SEED_ITEM[201]={249,"Onyxia"}
local savedState=n.S
n.S={raidLoot={test={items={["301"]=true}}}}
n.BIS_ALT.WARRIOR[2][1]={101,301,302,303,304,306,307,308}
n.BIS_SRC[304]="D|Onyxia's Lair|Onyxia"
n.BIS_SRC[306]="Q|Darkmoon Beast Deck"
n.BIS_SRC[307]="J|PvP"
n.BIS_SRC[308]="P|Herrería"
ui.daySlot=1
out=panel()
check(has(out,101) and has(out,308) and not has(out,201) and not has(out,301) and not has(out,303)
  and not has(out,304) and not has(out,306) and not has(out,307),"ni bandas ni eventos ni JcJ entre objetivos y alternativas")
ui.daySlot=nil
n.BIS_SRC[101]=nil
check(has(panel(),308) and not has(panel(),101),"muestra la alternativa farmeable aunque falte el origen principal")
n.BIS_SRC[308]=nil
check(#n.DayFarm("WARRIOR",2,true)==2,"omite el hueco sin piezas farmeables")
n.BIS_SRC[101]="D|Scholomance|Boss"
n.S=savedState
local phase=n.BisPhase()
ui.dayPicker.choose(1)
check(has(panel(),1001) and sawSpec==1 and e.GetSpecialization()==2 and n.BisPhase()==phase,"la vista previa no cambia la spec ni la fase")
ui.dayPicker.choose(nil)
check(has(panel(),101) and sawSpec==2 and n.cdb.prepSpec==1 and n.cdb.bisSpec==1,"volver al modo automático conserva preferencias")
active=1
check(has(panel(),1001) and sawSpec==1,"cambio de spec con el panel abierto")
e.GetSpecialization=nil
e.GetTalentTabInfo=function(i) return "Test",nil,({1,7,3})[i] end
check(n.ActiveSpec("WARRIOR")==2,"puntos de ramas clásicas")
e.GetTalentTabInfo=function() return "Test",nil,2 end
check(not n.ActiveSpec("WARRIOR") and not has(panel(),101),"empate sin inventar una rama")
e.C_ClassTalents={GetActiveConfigID=function() return 1 end}
e.C_Traits={GetConfigInfo=function() return {treeIDs={1}} end,GetTreeNodes=function() return {1} end,
  GetNodeInfo=function() return {currentRank=3,activeEntry={entryID=1}} end,
  GetEntryInfo=function() return {definitionID=n.WOWSIMS_TALENT_IDS.WARRIOR[3][1]} end}
check(n.ActiveSpec("WARRIOR")==3,"talentos de Forever mediante C_Traits")
