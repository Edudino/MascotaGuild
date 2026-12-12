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

local PIECE = 4096   -- bytes sin comprimir por pieza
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
local function sendChunks(id, data, target)
  local n = math.ceil(#data / CHUNK)
  if n < 1 then n = 1 end
  for i = 1, n do
    Comm.Send("Z;" .. id .. ";" .. i .. ";" .. n .. ";" .. string.sub(data, (i - 1) * CHUNK + 1, i * CHUNK), "WHISPER", target, true)
  end
end

-- registros por susurro, comprimidos: un paquete por pieza (si se pierde un mensaje, solo se pierde esa pieza)
function Comm.SendRecordBundles(ids, target, src)
  local g = ns.G()
  if not g or #ids == 0 then return end
  ns.RunSliced(function(tick)
    local items, size = {}, 0
    local function flush()
      if #items == 0 or ns.G() ~= g then return end
      local piece = zip(table.concat(items))
      bundleN = bundleN + 1
      Comm.curSrc = src
      sendChunks("r" .. bundleN, #piece .. ":" .. piece, target)
      Comm.curSrc = nil
      items, size = {}, 0
      tick(true)
    end
    for _, id in ipairs(ids) do
      local p = ns.RawPayload(g, id)
      if p then
        local it = id .. "=" .. p
        it = #it .. ":" .. it
        if size + #it > PIECE then flush() end
        items[#items + 1] = it; size = size + #it
      end
    end
    flush()
  end)
end

-- copia compactada (ya serializada) por susurro, comprimida
function Comm.SendSnapBundle(str, day, hash, target)
  local epoch = ns.guildEpoch
  ns.RunSliced(function(tick)
    local parts = {}
    for i = 1, #str, PIECE do
      local z = zip(string.sub(str, i, i + PIECE - 1))
      parts[#parts + 1] = #z .. ":" .. z
      tick(true)
    end
    bundleN = bundleN + 1
    if epoch ~= ns.guildEpoch then return end
    Comm.curSrc = "Q-zip"
    sendChunks("s" .. bundleN .. "." .. ns.Num(day) .. "." .. ns.Num(hash), table.concat(parts), target)
    Comm.curSrc = nil
  end)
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
  if kind == "r" then
    for _, z in ipairs(pieces) do
      local raw = unzip(z)
      local items = raw and splitLen(raw)
      if items then
        for _, it in ipairs(items) do
          local rid, payload = string.match(it, "^([^=]+#%d+)=(.*)$")
          if rid and payload ~= "" then
            if Comm.ForgetPush then Comm.ForgetPush(rid) end
            ns.StoreRecord(rid, payload, true)
          end
        end
      end
    end
  elseif kind == "s" then
    local hash = select(2, string.match(id, "^s%d+%.(%d+)%.(%d+)$"))
    hash = tonumber(hash)
    if not hash then return end
    local epoch = ns.guildEpoch
    ns.RunSliced(function(tick)
      local out = {}
      for _, z in ipairs(pieces) do
        local raw = unzip(z)
        if not raw then return nil end
        out[#out + 1] = raw
        tick(true)
      end
      local str = table.concat(out)
      return str, ns.HashSliced(str)
    end, function(ok, str, hv)
      if epoch == ns.guildEpoch and ok and str and hv == hash then Comm.AdoptSnapshot(str, hash, sender) end
    end)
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
