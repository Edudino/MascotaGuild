-- Guild Helper - paquetes comprimidos por susurro (LibDeflate)
--
-- Las puestas al dia (K), los huecos pequenos (N) y las copias compactadas (Q) que pide alguien con una version que
-- los entiende (lo dice con una "z" al final de la peticion) se mandan comprimidos: ocupan unas 5 veces menos, asi
-- que llegan 5 veces antes. Las versiones viejas no piden con "z" y les sigue llegando todo como siempre.
--
--   Z;id;i;n;trozo     trozo i de n de un paquete. id = "r<num>" (registros) o "s<num>.<dia>.<hash>" (copia)
--
-- El paquete entero son piezas "<longitud>:<texto comprimido>" seguidas; cada pieza se comprime por separado (como
-- mucho 4 KB sin comprimir) para que comprimir no tarde de golpe (WoW corta "script ran too long"). Una pieza de
-- registros son elementos "<longitud>:<id>=<texto>".
local ADDON, ns = ...
local Comm = ns.Comm

-- LibDeflate no puede ceder el turno dentro de una pieza.
local PIECE = 2048   -- bytes sin comprimir por pieza
local CHUNK = 200    -- bytes por mensaje
local LEVEL = { level = 5 }

local bundleN = 0
local bufs = {}
function ns.ResetBundles() bufs = {} end

function ns.CanZip() return ns.LibDeflate ~= nil end

local function zip(s)
  local LD = ns.LibDeflate
  return LD:EncodeForWoWAddonChannel(LD:CompressDeflate(s, LEVEL))
end
local function unzip(s)
  local LD = ns.LibDeflate
  local d = LD:DecodeForWoWAddonChannel(s)
  return d and LD:DecompressDeflate(d) or nil
end

-- manda la cadena data (ya con sus piezas) como paquete id por susurro
local function sendChunks(id, data, target, src, tick, epoch)
  local n = math.ceil(#data / CHUNK)
  if n < 1 then n = 1 end
  for i = 1, n do
    if i % 16 == 0 then tick(true) end
    if epoch ~= ns.guildEpoch then return end
    Comm.curSrc = src
    Comm.Send("Z;" .. id .. ";" .. i .. ";" .. n .. ";" .. string.sub(data, (i - 1) * CHUNK + 1, i * CHUNK), "WHISPER", target, true, nil,
      (id:sub(1,1)=="u" or id:sub(1,1)=="v") and ns.PREFIX_GUILD or nil)
    Comm.curSrc = nil
  end
end

-- registros por susurro, comprimidos: un paquete por pieza (si se pierde un mensaje, solo se pierde esa pieza)
function Comm.SendRecordBundles(ids, target, src, done, tools)
  local g, epoch = ns.G(), ns.guildEpoch
  if not g or #ids == 0 then return end
  Comm.Job(function(tick)
    local items, size = {}, 0
    local function flush()
      if #items == 0 then return end
      tick(true, 1)
      if ns.guildEpoch ~= epoch or ns.G() ~= g then return end
      local piece = zip(table.concat(items))
      bundleN = bundleN + 1
      sendChunks((tools and "u" or "r") .. bundleN, #piece .. ":" .. piece, target, src, tick, epoch)
      items, size = {}, 0
      tick(true)
    end
    for _, id in ipairs(ids) do
      if epoch ~= ns.guildEpoch then return end
      local p = ns.RawPayload(g, id)
      if p then
        local it = id .. "=" .. p
        it = #it .. ":" .. it
        if size + #it > PIECE then flush() end
        items[#items + 1] = it; size = size + #it
      end
    end
    flush()
  end, done, nil, "Sync.CompressRecords")
end

-- copia compactada (ya serializada) por susurro, comprimida
function Comm.SendSnapBundle(str, day, hash, target, tools)
  local epoch = ns.guildEpoch
  Comm.Job(function(tick)
    local parts = {}
    for i = 1, #str, PIECE do
      tick(true, 1)
      if epoch ~= ns.guildEpoch then return end
      local z = zip(string.sub(str, i, i + PIECE - 1))
      parts[#parts + 1] = #z .. ":" .. z
      tick(true)
    end
    bundleN = bundleN + 1
    if epoch ~= ns.guildEpoch then return end
    sendChunks((tools and "v" or "s") .. bundleN .. "." .. ns.Num(day) .. "." .. ns.Num(hash), table.concat(parts), target, "Q-zip", tick, epoch)
  end, nil, nil, "Sync.CompressSnapshot")
end

-- piezas "<len>:<texto>" seguidas -> lista
local function splitLen(s)
  local out, pos = {}, 1
  while pos <= #s do
    local c = string.find(s, ":", pos, true)
    if not c then return nil end
    local len = tonumber(string.sub(s, pos, c - 1))
    if not len or len < 0 or c + len > #s then return nil end
    out[#out + 1] = string.sub(s, c + 1, c + len)
    pos = c + 1 + len
  end
  return out
end

local function onComplete(sender, id, data)
  local pieces = splitLen(data)
  if not pieces then return end
  local kind = string.sub(id, 1, 1)
  if kind == "r" or kind == "u" then
    local epoch = ns.guildEpoch
    Comm.Job(function(tick)
      for _, z in ipairs(pieces) do
        tick(true, 1)
        if epoch ~= ns.guildEpoch then return end
        local raw = unzip(z)
        local items = raw and splitLen(raw)
        if items then
          for i, it in ipairs(items) do
            if i % 8 == 0 then tick(true) end
            if epoch ~= ns.guildEpoch then return end
            local rid, payload = string.match(it, "^([^=]+#%d+)=(.*)$")
            if rid and payload ~= "" and (kind ~= "u" or ns.GuildSync.Allowed(payload)) then
              Comm.ForgetPush(rid)
              if ns.StoreRecord(rid, payload, true) then Comm.NoteProgress(sender) end
            end
          end
        end
      end
    end, nil, nil, "Sync.DecompressRecords")
  elseif kind == "s" or kind == "v" then
    local hash = select(2, string.match(id, "^[sv]%d+%.(%d+)%.(%d+)$"))
    hash = tonumber(hash)
    if not hash then return end
    local epoch = ns.guildEpoch
    Comm.Job(function(tick)
      local out = {}
      for _, z in ipairs(pieces) do
        tick(true, 1)
        local raw = unzip(z)
        if not raw then return nil end
        out[#out + 1] = raw
        tick(true)
      end
      local str = table.concat(out)
      return str, ns.HashSliced(str)
    end, function(ok, str, hv)
      if epoch == ns.guildEpoch and ok and str and hv == hash then
        if kind == "v" then ns.GuildSync.Adopt(str,hash,sender)
        else Comm.AdoptSnapshot(str, hash, sender) end
      end
    end, nil, "Sync.DecompressSnapshot")
  end
end

function ns.OnBundle(sender, f)
  if not ns.LibDeflate then return end
  local id, i, n, chunk = f[2], tonumber(f[3]), tonumber(f[4]), f[5]
  if not id or not i or not n or not chunk or n < 1 or n > 3000 or i < 1 or i > n then return end
  local t = GetTime()
  -- paquetes a medias de hace mas de 2 minutos: se olvidan (el que pidio lo vuelve a pedir)
  for k, b in pairs(bufs) do if t - b.t > 120 then bufs[k] = nil end end
  local key = sender .. ":" .. id
  local b = bufs[key]
  if not b then b = { n = n, parts = {}, got = 0 }; bufs[key] = b end
  b.t = t
  if b.n ~= n then return end
  if not b.parts[i] then b.parts[i] = chunk; b.got = b.got + 1 end
  if b.got == b.n then
    bufs[key] = nil
    onComplete(sender, id, table.concat(b.parts))
  end
end
