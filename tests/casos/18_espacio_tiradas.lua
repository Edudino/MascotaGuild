local H=dofile('harness.lua')
local a=H.Client("Zoe Luz",0)
H.Login(a)
local n,e=a.ns,a.env
-- El contenedor simulado solo pertenece a este cliente.
local _G=setmetatable({}, {__index=_G})
e._G=_G
local function frame()
 local f={shown=false}
 function f:HookScript(k,fn) assert(not self[k],"duplicate hook");self[k]=fn end
 function f:Show() if not self.shown then self.shown=true; if self.OnShow then self:OnShow() end end end
 function f:Hide() self.shown=false end
 function f:IsShown() return self.shown end
 return f
end
local box=frame()
box.rollFrames={}
function box:EnableMouse(v) self.mouse=v end
_G.GroupLootContainer=box
local f=frame()
_G.GroupLootFrame1=f
local function layout()
 local max=0
 for i in pairs(box.rollFrames) do if i>max then max=i end end
 box.height=max*100
 if max>0 then box:Show() else box:Hide() end
end
local function native(id)
 f.rollID=id
 local i=1
 while box.rollFrames[i] do i=i+1 end
 box.rollFrames[i]=f
 layout()
 f:Show()
end
local function remove(b,which)
 assert(b==box)
 for i,v in pairs(b.rollFrames) do if v==which then b.rollFrames[i]=nil;break end end
 which:Hide();layout()
end
_G.GroupLootContainer_RemoveFrame=remove
local function start(id) H.Fire(a,'START_LOOT_ROLL',id,60000) end
local function cancel(id) H.Fire(a,'CANCEL_LOOT_ROLL',id) end
local function clear()
 assert(not f:IsShown())
 check(not box:IsShown(),"La tirada propia libera el espacio de la barra de lanzamiento")
 assert(not next(box.rollFrames),"stale slot")
end
native(111); start(111); clear()
start(112);native(112);clear()
for id=113,118 do native(id);start(id);clear() end
assert(#n.GLState()==8)
H.Advance(0.1);clear()
n.GLToggle(111);n.GLDismiss(112);assert(#n.GLState()==7)
print("8 simultaneous rolls, both event orders, no residual space")
local bonus=frame()
box.rollFrames[1]=bonus;bonus:Show();layout()
start(119);native(119)
assert(box:IsShown() and box.height==100 and box.rollFrames[1]==bonus and bonus:IsShown())
remove(box,bonus);clear()
print("Bonus alert retained and normal slot removed")
n.db.ui.groupLoot=false
native(120);start(120);H.Advance(0.1)
assert(f:IsShown() and box:IsShown() and #n.GLState()==8)
cancel(111);assert(#n.GLState()==7)
remove(box,f);n.db.ui.groupLoot=true
local saved=n.GLAdd
n.GLAdd=function() error("simulated failure") end
native(121);start(121);H.Advance(0.1)
assert(f:IsShown() and box:IsShown())
n.GLAdd=saved;remove(box,f)
print("Disabled mode, cancel after switch and failed custom UI keep native controls")
_G.GroupLootContainer_RemoveFrame=nil
start(122);native(122);H.Advance(0.1)
assert(not f:IsShown() and not box:IsShown())
remove(box,f)
box.rollFrames[1]=bonus;bonus:Show();layout()
native(123);start(123)
assert(box:IsShown() and bonus:IsShown())
remove(box,f);remove(box,bonus)
print("Fallback with and without a shared alert OK")
local calls={}
e.RollOnLoot=function(id,kind) calls[#calls+1]={id,kind} end
n.GLRoll(122,1);n.GLRoll(123,2);n.GLRoll(119,0)
assert(#calls==3 and calls[1][1]==122 and calls[1][2]==1 and calls[2][2]==2 and calls[3][2]==0)
print("Need, greed and pass each dispatched once")
