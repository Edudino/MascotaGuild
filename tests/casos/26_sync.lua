print("Sincronización escalonada, avance privado y estados de espera")
local function run(mode)
  local h=dofile("harness.lua")
  local a,b=h.Client("Fuente Sol",0),h.Client("Nueva Luz",3)
  a.raid,b.raid=true,true
  h.Login(a)
  h.Settle(45,.25)
  local n,e=a.ns,a.env
  if mode=="legacy" then n.VERSION="1.90.1" end
  -- Suma de pendientes importante aunque ningún autor llegue a 40.
  local count=mode=="legacy" and 800 or 1280
  local t=e.GetServerTime()-9000
  for i=1,count do
    local id=string.format("Player-4184-%08X",1000+(i-1)%40).."#"..math.ceil(i/40)
    assert(n.StoreRecord(id,"SR;"..(t+i)..";16597;"..n.Sim.LootWeek(t+i)..";"..(90000+i)..";0",false))
  end
  n.Recompute()
  h.Settle(15,.1)
  local sent, lost, markers, bad = {}, false, 0, false
  local send=e.C_ChatInfo.SendAddonMessage
  e.C_ChatInfo.SendAddonMessage=function(p,m,ch,to)
    if m:sub(1,2)=="Y;" then
      markers=markers+1
      if ch~="WHISPER" or to~=b.full then bad=true end
      if mode=="loss" and not lost then lost=true;return true end
    end
    return send(p,m,ch,to)
  end
  h.Login(b)
  local c=b.ns.Comm
  local sendB=b.env.C_ChatInfo.SendAddonMessage
  b.env.C_ChatInfo.SendAddonMessage=function(p,m,ch,to)
    if m:sub(1,2)=="K;" then
      sent[#sent+1]=h.world.gt
      if b.combat or ch~="WHISPER" or to~=a.full then bad=true end
    end
    return sendB(p,m,ch,to)
  end
  if mode=="normal" then
    b.combat=true
    h.Fire(b,"PLAYER_REGEN_DISABLED")
    h.Settle(5,.25)
    check(#sent==0 and c.SyncText(20,100,false)=="80% · En pausa por combate","el motivo y el porcentaje reflejan la pausa de combate")
    b.combat=false
    h.Fire(b,"PLAYER_REGEN_ENABLED")
    c.LootPriority()
    check(c.SyncText(20,100,false,true)=="80% · Botín","motivo breve de botín")
    h.Settle(6,.1)
  end
  local done=false
  for _=1,1300 do
    h.Settle(.1,.05)
    if c.gotSummary and not c.Syncing() and c.SyncMissing(true)==0 and c.RecCount()>=count then
      done=true
      for k,v in pairs(n.G().recs) do if b.ns.G().recs[k]~=v then done=false;break end end
      if done then break end
    end
  end
  check(done and not bad and not c.whisperBad and h.world.maxLen<=255,"todos los registros y mensajes acotados · "..mode)
  if mode=="normal" then
    check(markers>=2 and #sent>=3 and sent[2]-sent[1]<15,"la confirmación avanza sin agotar el reintento de 15 s")
  elseif mode=="loss" then
    check(lost and #sent>=2 and sent[2]-sent[1]>=15,"si se pierde el fin de bloque, se conserva el reintento")
  else
    check(markers==0 and #sent>=2,"el ayudante anterior no necesita entender el fin de bloque")
  end
end
run("normal")
run("loss")
run("legacy")
