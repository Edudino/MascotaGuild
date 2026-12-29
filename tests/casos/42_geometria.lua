print("42. Geometría de ventanas y navegación")
local function exercise(only)
  local h=dofile("harness.lua")
  local frames,named,metrics={},{},{}
  local function instrument(f,parent)
    local m={points={},parent=parent,scale=1}
    metrics[f]=m
    function f:SetPoint(point,relative,to,x,y) m.points[point]={relative,to,x,y} end
    function f:ClearAllPoints() m.points={} end
    function f:SetScale(s) m.scale=s end
    function f:SetFrameStrata(s) m.strata=s end
    function f:GetScale() return m.scale end
    function f:SetSize(w,hgt) m.w=w;m.h=hgt end
    function f:SetWidth(w) m.w=w end
    function f:SetHeight(hgt) m.h=hgt end
    function f:GetWidth() return m.w end
    function f:GetHeight() return m.h end
    return f
  end
  function h.setupUI(env)
    instrument(env.UIParent):SetSize(1366,768)
    local create=env.CreateFrame
    env.CreateFrame=function(kind,name,parent,...)
      local f=instrument(create(kind,name,parent,...),parent)
      local make=f.CreateTexture
      function f:CreateTexture(...) return instrument(make(self,...),self) end
      frames[#frames+1]=f
      if name then named[name]=f end
      return f
    end
  end
  local function find(test)
    for _,f in ipairs(frames) do if test(f,metrics[f]) then return f end end
    error("Falta un marco de la prueba")
  end
  local cl=h.Client("Prueba Luz",0)
  cl.saved={ui={onlyGuild=only}}
  h.Login(cl); h.Settle(45,.25)
  local n,e=cl.ns,cl.env
  local ui=n.UI
  ui.OpenTab("midia")
  local win=n.UIK.state.win
  local spec=ui.odyn.spec
  spec:GetScript("OnClick")(spec)
  local picker=named.MascotaGuildPicker
  for _,s in ipairs({.6,1,1.6}) do
    ui.SetWinScale(s)
    check(picker:IsShown() and picker:GetScale()==win:GetScale() and picker:GetWidth()==spec:GetWidth(),"El selector conserva el ancho y la escala")
  end
  e.SlashCmdList.GUILDHELPER("ajustes")
  check(not picker:IsShown(),"Cambiar por comando cierra el selector")
  local prof=next(n.RECIPE_PROFS)
  local who=n.Me()
  n.S.rcp=n.S.rcp or {}
  n.S.rcp[who]={[prof]={s="12345",t=100}}
  ui.ShowRecipes(0,{c=who,code=prof})
  local recipes=find(function(f,m) return m.parent==win.child and rawget(f,"list") and rawget(f,"slots") end)
  local edge=metrics[recipes].points.RIGHT
  check(edge[1]==win.child and edge[3]==0,"Recetas llega justo al borde de la lista")
  ui.HideRecipes()
  if not only then
    ui.OpenTab("cluewow")
    local board=find(function(f) return rawget(f,"seats") end)
    board:SetWidth(491);ui.ShowClue(0)
    local last=board.seats[5]
    check(metrics[last].points.TOPLEFT[3]+last:GetWidth()<=491-12,"ClueWoW deja margen al último sospechoso")
    ui.OpenTab("huida")
    local run=find(function(f) return rawget(f,"cv") and rawget(f,"bl") end)
    check(metrics[run].parent==win.child and metrics[win.scroll].points.TOPLEFT[4]==0 and win.child:GetHeight()>run:GetHeight(),"El tablero y la clasificación comparten el desplazamiento")
    local cv=run.cv
    cv:SetSize(1190,240)
    local game=n.RunGame
    n.RunGame=function() return {tick=0,key=1,score=0,coins=0,lane=2,alive=true,vstate="jump"} end
    ui.PaintRunCanvas(cv)
    check(metrics[cv.player].points.BOTTOM[4]+cv.player:GetHeight()<=240,"El salto cabe en una ventana ancha")
    n.RunGame=game
    ui.SetPetCompact(true)
    local pet=ui.PetFrameForTests()
    local bubble=find(function(f,m) return m.parent==pet and m.w==264 and m.h==40 end)
    function pet:GetTop() return 768 end
    function pet:GetLeft() return 0 end
    n.Notif().bubble=true
    ui.Say("Hola")
    local point=metrics[bubble].points.TOP
    check(point and point[2]=="BOTTOM" and point[3]==40,"Bocadillo bajo la mascota en la esquina superior izquierda")
    function pet:GetTop() return 100 end
    function pet:GetLeft() return 1366-184 end
    ui.Say("Hola")
    point=metrics[bubble].points.BOTTOM
    check(point and point[2]=="TOP" and point[3]==-40,"Bocadillo dentro del borde derecho")
  end
  n.RCShow()
  local panel=n.RCFrame()
  ui.OpenTab("prep")
  check(win:IsShown() and panel:IsShown() and metrics[win].strata=="DIALOG" and metrics[panel].strata=="FULLSCREEN",
    "Repasar banda permanece encima de Guild al volver a Preparación")
  n.RCDetailPanel(panel,{guid=cl.guid,name=cl.name,class="MAGE"})
  check(metrics[panel.detail].strata=="FULLSCREEN_DIALOG" and metrics[panel.preview].strata=="FULLSCREEN_DIALOG",
    "Los detalles y la vista previa quedan encima de Repasar banda")
  panel.detail:Hide()
  local row=panel.rows[1]
  local hit=metrics[row.hit].points.TOPLEFT
  check(hit[1]==row.stripe and hit[4]==0 and row.hit:GetHeight()==row.stripe:GetHeight(),"La fila de banda coincide con su zona de clic")
  e.GetLootRollItemInfo=function() return 134400,"Prueba",1,4,false,true,true end
  e.GetLootRollItemLink=function() return "|cffa335ee|Hitem:16597|h[Prueba]|h|r" end
  for i=1,3 do h.Fire(cl,"START_LOOT_ROLL",i,60000) end
  local rolls=n.RollsActive()
  for _,r in ipairs(rolls) do
    for i=1,6 do
      local name="Player"..i
      r.order[i]=name
      r.players[name]={c="need",n=87-i}
    end
  end
  ui.RollsPaint(rolls)
  local rp=ui.RollsPanelForTests()
  local anchor=n.GroupLootAnchor()
  for _,sw in ipairs({800,1366,1920}) do
    e.UIParent:SetWidth(sw)
    for _,left in ipairs({0,(sw-300)/2,sw-300}) do
      function anchor:GetLeft() return left end
      ui.PositionRolls()
      local pos=metrics[rp].points.TOPLEFT
      local x=pos[3]*rp:GetScale()
      local right=x+rp:GetWidth()*rp:GetScale()
      check(x>=0 and right<=sw and (right<=left or x>=left+300),"Resultados y tarjetas separados con ancho "..sw)
    end
  end
  n.GLToggle(1)
  local card=find(function(f,m) return m.parent==anchor and rawget(f,"card") and f.card.id==1 end)
  local bar=metrics[card.barBg].points.BOTTOMLEFT
  check(bar[1]==card.stripe and bar[2]=="BOTTOMRIGHT" and bar[3]==0 and bar[4]==0,"Esquina de la tirada compacta alineada")
  n.db.ui.rollsStyle="clasico"
  ui.RollsPaint(rolls)
  local scroll=rp:GetScript("OnMouseWheel")
  scroll(rp,-1)
  check(rolls[1].uiScroll==1 and rolls[3].uiScroll==1,"La rueda muestra al sexto jugador")
  scroll(rp,1)
  check(rolls[1].uiScroll==0,"La rueda vuelve al primero")
end
exercise(false)
exercise(true)
