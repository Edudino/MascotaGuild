local H=dofile('harness.lua')
local a,b,c=H.Client("Ana Ruiz",0),H.Client("Beto Gil",1),H.Client("Caro Paz",3)
for _,x in ipairs({a,b,c}) do H.Login(x) end
H.Settle(45)
assert(a.ns.SetMinVer("1.79.7"));assert(b.ns.SetMinVer("1.80.1"))
H.Settle(600,1)
for _,x in ipairs({a,b,c}) do print(x.name,x.ns.MinVerActive()) end
local n=a.ns
local total,missing=0,0
local keys={}
for _,file in ipairs({"UI","UI_TabsGuild","UI_TabsJuegos","UI_TabsMascota","UI_TabsTu","UI_TabsBotin","UI_LootPanel","UI_RollPopup","Botin","Commands","Events","MinVer","Rolls","Comm","Core","Tareas","Prep","Trinkets"}) do
 local f=assert(io.open("../"..file..".lua","rb"))
 for line in f:lines() do
 if not line:match("^%s*%-%-") then
 for k in line:gmatch('L%("([^"\\]+)"') do
 if not keys[k] then
 keys[k]=true;total=total+1
 if not n.EN[k] and not n.EN_DATA[k] and k:match("%a%a%a") then missing=missing+1; if missing<=20 then print(file,k) end end
 end
 end
 end
 end
 f:close()
end
print("literal keys",total,missing)
