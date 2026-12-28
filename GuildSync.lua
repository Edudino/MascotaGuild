-- Guild Helper. El historial de herramientas admite huecos en la serie 1.x.
-- El id original se conserva (también lo referencian LX y las entregas).
local ADDON, ns = ...
local C, G = ns.Comm, {}
ns.GuildSync = G
local kinds = { I=true,M=true,RO=true,RX=true,RL=true,PF=true,RC=true,BL=true,EQ=true,EE=true,
  LS=true,SR=true,SK=true,LA=true,LX=true,PA=true,PZ=true }
function G.Allowed(payload)
  return type(payload)=="string" and kinds[payload:match("^(%a+);")] == true
end

-- Sólo al cambiar de modo. La historia antigua permanece local y reversible.
-- No duplicamos los textos ni inventamos registros para los números omitidos.
local attached
function G.Attach(g)
  if attached==g then return end
  attached=g
  if ns.GuildOnly() then
    if not g.socialArchive then
      local tools,social={},{}
      for id,p in pairs(g.recs) do
        if G.Allowed(p) then tools[id]=p else social[id]=p end
      end
      g.recs,g.socialArchive=tools,social
    end
  elseif g.socialArchive then
    for id,p in pairs(g.socialArchive) do if not g.recs[id] then g.recs[id]=p end end
    g.socialArchive=nil
    for a in pairs(g.maxSeq) do ns.UpdateContig(g,a) end
  end
  if g.toolsSnap and g.snap and g.snap.day>=g.toolsSnap.day then g.toolsSnap=nil end
end
local keys = {"names","acct","alias","mainChar","nick","nickT","roster","raidLock","prof","rcp","rcbuf",
  "bis","gear","gearX","raidLoot","sr","srLock","awards","plus","raidPlus","plusPeriod","plusReset","deliveryKeys"}
local function project(S)
  local out={}
  for _,k in ipairs(keys) do out[k]=S[k] end
  return out
end
local function baseline(g)
  local s,guild=g.snap,g.toolsSnap
  if guild and (not s or guild.day>s.day) then return guild end
  return s
end

-- No se construye una generación, ni se avanza el reloj de juegos. No se
-- modifican las tablas compartidas con la copia de seguridad de la 1.x.
function G.Replay(g,list,now,tick,full,base,first)
  local snap=baseline(g)
  if full and snap==g.snap then return end
  local day=snap and snap.day or 0
  local state=base and ns.DeepCopy(base) or (snap and ns.DeepCopy(project(snap.state)) or {})
  state.guildView,state.t,state.seen=true,state.t or day,state.seen or {}
  ns.Sim.Upgrade(state)
  for i=first or 1,#list do
    local r=list[i]
    if r.t>=day and kinds[r.k] then
      state.t=r.t
      ns.Sim.Apply(state,r)
    end
    tick()
  end
  state.t=math.max(now,state.t)
  local oldest=ns.Sim.LootWeek(state.t)-1
  for _,t in ipairs({state.sr,state.srLock}) do
    for k in pairs(t) do if (tonumber(k:match(":(%d+)$")) or oldest)<oldest then t[k]=nil end end
  end
  if full then for _,k in ipairs(keys) do full[k]=state[k] end end
  return state
end

local cache,building,queue,session
local generation=0
function G.Changed() generation=generation+1 end
local function reset()
  cache,building,queue,session=nil,nil,{},{offers={},last={},peers={},members={},served={}}
end
G.Reset=reset
reset()
local function send(msg,target)
  C.Send(msg,target and "WHISPER" or "GUILD",target,true,nil,ns.PREFIX_GUILD)
end
local function index(fn)
  local g=ns.G()
  if not g then return end
  local snap,ver=baseline(g),generation
  if cache and cache.g==g and cache.snap==snap and cache.ver==ver then fn(cache);return end
  if #queue>=64 then return end
  queue[#queue+1]=fn
  if building then return end
  local token={}
  building=token
  C.Job(function(tick)
    local idx={g=g,snap=snap,ver=ver,n=0,day=0,hash=0,bins={},sums={}}
    if snap then
      idx.day=snap.day
      if cache and cache.snap==snap then
        idx.str,idx.hash=cache.str,cache.hash
      else
        idx.str=ns.Serialize({day=snap.day,state=project(snap.state),seqAt=snap.seqAt,count=snap.count})
        idx.hash=ns.HashSliced(idx.str)
      end
    end
    for i=1,16 do idx.sums[i]=0;idx.bins[i]={} end
    local ids={}
    for id in pairs(g.recs) do ids[#ids+1]=id end
    for _,id in ipairs(ids) do
      local p=g.recs[id]
      if G.Allowed(p) and (ns.RecTime(p) or 0)>=idx.day then
        local i=ns.Hash(id)%16+1
        local bin=idx.bins[i]
        bin[#bin+1]=id
        idx.n=idx.n+1
        idx.sums[i]=(idx.sums[i]+ns.Hash(id.."="..p))%2147483647
      end
      tick()
    end
    for _,bin in ipairs(idx.bins) do ns.SortList(bin,function(a,b) return a<b end) end
    idx.vector=table.concat(idx.sums,",")
    idx.digest=ns.Hash(idx.vector)
    return idx
  end,function(ok,idx)
    if building~=token then return end
    local callbacks=queue
    queue,building={},nil
    if not ok or ns.G()~=g or snap~=baseline(g) then return end
    cache=idx
    for _,cb in ipairs(callbacks) do cb(idx) end
  end,nil,"Guild.Index")
end

local function advertise(kind,idx,guid)
  send(table.concat({kind,ns.Me(),idx.day,idx.hash,idx.n,idx.digest,ns.VERSION,
    guid or "",guid and (idx.g.maxSeq[guid] or 0) or 0,ns.ToolsSync() and 1 or 0},";"))
end
function G.Hello()
  if not ns.ToolsSync() or not ns.G() then return end
  session.hello=GetTime()+0.1
end
function G.Verifying()
  return session.verify or session.checking or session.retryAt
end
function G.Status()
  local s=session
  local busy=s.hello or s.wait or s.verify or s.checking or s.retryAt or building or (not C.gotSummary and GetTime()-(C.startT or 0)<20)
  return not not busy,0,0,not not busy
end
function G.Legacy(kind,text,channel,sender)
  if kind=="R" then return G.Allowed(text:match("^R;[^;]+;%d+;(.+)$")) end
  if (kind=="S" or kind=="D") and channel=="GUILD" then
    local f=ns.Split(text,";",12)
    local who=kind=="S" and f[7] or f[4]
    if who and who~="" and who~=ns.Me() then
      ns.seen[who]=GetTime()
      C.peerName[who]=sender
      C.peers[who]={ver=f[3],proto=tonumber(f[2]),t=GetTime()}
      if kind=="S" then
        -- Incluso una copia antigua puede saber cuál fue mi último número.
        local g=ns.G()
        if g then
          for a,s in (f[12] or ""):gmatch("([^,=]+)=(%d+)") do
            if a==ns.Me() then g.maxSeq[a]=math.max(g.maxSeq[a] or 0,tonumber(s)) end
          end
        end
        if session.last[who]==nil then session.hello=GetTime()+2+math.random()*3 end
        session.last[who]=GetTime()
      end
    end
  end
  return kind=="B" or kind=="L" or kind=="C" or kind=="V"
end

-- Los resúmenes pequeños se anuncian por guild, las diferencias se sirven a
-- un solo solicitante por susurro, con los mismos presupuestos que la 1.x.
local function request(idx,peer,offset)
  session.wait={name=peer.name,t=GetTime(),peer=peer,offset=offset or 0,vector=idx.vector}
  send("Q;"..idx.day..";"..idx.hash..";"..(offset or 0)..";"..idx.vector,peer.name)
end
local function consider(idx,peer)
  if not ns.ToolsSync() and peer.day==idx.day and peer.hash==idx.hash and peer.n<idx.n then return end
  if peer.day<idx.day or (peer.day==idx.day and peer.hash==idx.hash and
      (peer.n==0 or (peer.n==idx.n and peer.digest==idx.digest))) then return end
  -- Una copia reducida nunca sustituye a la partida social.
  if peer.day==idx.day and peer.hash~=idx.hash and (not ns.GuildOnly() or peer.hash>idx.hash) then return end
  if session.wait or G.Verifying() or (session.last[peer.name] or -1000)>GetTime()-30 then return end
  session.last[peer.name]=GetTime()
  request(idx,peer)
end
local function serve(idx,f,sender)
  local day,hash,offset=tonumber(f[2]),tonumber(f[3]),tonumber(f[4])
  if not day or not hash or not offset or offset<0 or offset>idx.n or not f[5] then return end
  if idx.day>day or (idx.day==day and idx.hash~=hash) then
    if idx.str then C.SendSnapBundle(idx.str,idx.day,idx.hash,sender,true) end
    return
  end
  if day~=idx.day then return end
  local vector=ns.Split(f[5],",")
  if #vector~=16 then return end
  local ids,n,more={},0,false
  for i,bin in ipairs(idx.bins) do
    if tonumber(vector[i])~=idx.sums[i] then
      for _,id in ipairs(bin) do
        n=n+1
        if n>offset then
          if #ids==240 then more=true;break end
          ids[#ids+1]=id
        end
      end
      if more then break end
    end
  end
  local epoch=ns.guildEpoch
  local function done()
    if epoch==ns.guildEpoch then send("E;"..(more and offset+#ids or 0),sender) end
  end
  if #ids>0 then C.SendRecordBundles(ids,sender,"Guild.Records",done,true) else done() end
end
function G.Adopt(str,hash,sender)
  local waiting,g=session.wait,ns.G()
  if not waiting or sender~=waiting.name or not g or hash~=waiting.peer.hash then return end
  C.Job(function()
    local obj=ns.Deserialize(str)
    if type(obj)~="table" or obj.day~=waiting.peer.day or type(obj.state)~="table" or
        type(obj.seqAt)~="table" or type(obj.count)~="number" or obj.day>GetServerTime() then return end
    for a,v in pairs(obj.seqAt) do if type(a)~="string" or type(v)~="number" or v<0 then return end end
    local s=project(obj.state)
    for _,k in ipairs({"names","acct","roster","prof","gear","awards","sr","plus"}) do
      if type(s[k])~="table" then return end
    end
    return {day=obj.day,hash=hash,count=obj.count,state=s,seqAt=obj.seqAt}
  end,function(ok,snap)
    if not ok or not snap or session.wait~=waiting or ns.G()~=g then return end
    local old=baseline(g)
    if old and (snap.day<old.day or (old==g.snap and snap.day==old.day)) then session.wait=nil;return end
    g.toolsSnap=snap
    for a,v in pairs(snap.seqAt) do g.maxSeq[a]=math.max(g.maxSeq[a] or 0,v) end
    ns.ResetIncremental();ns.MarkDirty()
    session.wait=nil
    index(function(idx) request(idx,waiting.peer) end)
  end,nil,"Guild.Adopt")
end
function G.Receive(text,channel,sender)
  if type(text)~="string" or #text>255 or not sender or not ns.G() then return end
  local k=text:sub(1,1)
  local t=GetTime()
  if channel=="GUILD" and (k=="H" or k=="D") then
    local f=ns.Split(text,";")
    local who,day,hash,n,digest=f[2],tonumber(f[3]),tonumber(f[4]),tonumber(f[5]),tonumber(f[6])
    if not who or who=="" or who==ns.Me() or not day or not hash or not n or not digest or not f[7] then return end
    if not ns.ToolsSync() and f[10]~="1" then return end
    local member=ns.rosterInfo and ns.rosterInfo[who]
    if member and ns.StripRealm(sender)~=member.name then return end
    session.members[sender]=who
    ns.seen[who],C.peerName[who]=t,sender
    if f[10]=="1" then session.peers[who]=t else session.peers[who]=nil end
    if ns.ToolsSync() then C.gotSummary=true end
    if f[8]==ns.Me() and (f[9] or ""):match("^%d+$") and #f[9]<10 then
      local g=ns.G()
      g.maxSeq[ns.Me()]=math.max(g.maxSeq[ns.Me()] or 0,tonumber(f[9]))
    end
    local peer={name=sender,day=day,hash=hash,n=n,digest=digest}
    if k=="H" then
      session.offer=session.offer or t+0.4+math.random()*3
      session.offers[who]=peer
    elseif session.offer then
      for guid,o in pairs(session.offers) do
        if day>=o.day and n>=o.n and f[8]==guid then session.offers[guid]=nil end
      end
    end
    if not C.Paused() then
      index(function(idx)
        if k=="H" and idx.day==peer.day and idx.n>peer.n then return end
        consider(idx,peer)
      end)
    elseif ns.ToolsSync() then session.hello=t+2 end
  elseif channel=="WHISPER" then
    local w=session.wait
    if k=="Q" then
      local member=session.members[sender]
      if not member then
        for guid,info in pairs(ns.rosterInfo or {}) do
          if info.full==sender or info.name==sender then member=guid;break end
        end
      end
      if not member or C.Paused() or (session.served[sender] or -1000)+0.4>t or not C.ServeOK(5) then return end
      session.served[sender]=t
      local f=ns.Split(text,";",5)
      index(function(idx) serve(idx,f,sender) end)
    elseif w and w.name==sender then
      w.t=t
      if k=="Z" and text:match("^Z;[uv]%d") then ns.OnBundle(sender,ns.Split(text,";",5))
      elseif k=="E" then
        local nextPage=tonumber(text:match("^E;(%d+)$"))
        if nextPage and nextPage==w.offset+240 then
          w.offset=nextPage
          send("Q;"..w.peer.day..";"..w.peer.hash..";"..nextPage..";"..w.vector,sender)
        else
          session.wait=nil
          session.verify={peer=w.peer,at=t+4}
        end
      end
    end
  end
end

function G.Pump(t)
  local s=session
  if s.hello and t>=s.hello then
    s.hello=nil
    index(function(idx) advertise("H",idx) end)
  end
  if s.offer and t>=s.offer then
    local guid=next(s.offers)
    s.offer,s.offers=nil,{}
    if guid then index(function(idx) advertise("D",idx,guid) end) end
  end
  if s.retryAt and t>=s.retryAt then
    s.retryAt=nil
    G.Hello()
  end
  if s.verify and t>=s.verify.at then
    local p=s.verify.peer
    s.verify=nil
    s.checking=t
    index(function(idx)
      if session~=s or s.checking~=t then return end
      s.checking=nil
      if idx.day~=p.day or idx.hash~=p.hash or idx.n>p.n
        or (idx.n==p.n and idx.digest==p.digest) then return end
      -- Presupuesto de la transferencia, no de toda la sesión.
      p.retries=(p.retries or 0)+1
      if p.retries<=3 and not s.wait then
        s.last[p.name]=t
        request(idx,p)
      else
        s.retryAt=t+30
      end
    end)
  end
  if s.checking and t-s.checking>24 then s.checking=nil;G.Hello() end
  if s.wait and t-s.wait.t>24 then
    s.last[s.wait.name]=nil
    s.wait=nil
    if ns.ToolsSync() then G.Hello() end
  end
end
function G.Outgoing(text)
  local k=text:sub(1,1)
  if k=="R" then return G.Allowed(text:match("^R;[^;]+;%d+;(.+)$")) end
  return k=="V" or k=="L" or k=="C"
end
local wasPaused
function G.CheckMode()
  local paused=ns.ToolsSync()
  if paused==wasPaused then return end
  local switched=wasPaused~=nil
  wasPaused=paused
  if not switched then return end
  C.ResetSync()
  if paused then G.Hello() else C.ScheduleSummary(1,0) end
end
function G.FullPeer(guid) session.peers[guid]=nil end
function G.SocialPeer(guid)
  return not session.peers[guid] or GetTime()-session.peers[guid]>ns.C.SUMMARY_EVERY*2+60
end
