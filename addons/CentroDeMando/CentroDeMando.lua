-- CentroDeMando: panel de multibox.
-- Todos los clientes envian su estado (nivel, XP, oro, bolsas, durabilidad, talentos y lista de quests)
-- al grupo con un mensaje de addon oculto. El cliente donde el panel esta activado (el main) lo muestra:
--   * una fila por personaje del grupo con su estado y alertas
--   * las quests del main que le faltan a algun alt, con boton "Compartir"
--   * las quests que el main ya completo y algun alt todavia no ("atrasado")
-- El juego solo deja compartir una quest desde un clic o una tecla, por eso compartir es un boton
-- (o la tecla de "Compartir siguiente quest" en Opciones > Atajos > CentroDeMando), nunca automatico.
--
-- Comandos: /cm (mostrar/ocultar el panel en esta cuenta), /cm compartir, /cm reset (posicion).

local PREFIX = "CMando"
local MAX_QUEST_ROWS = 10

BINDING_HEADER_CENTRODEMANDO = "Command Center"
BINDING_NAME_CENTRODEMANDO_SHARE = "Share next quest an alt is missing"
BINDING_NAME_CENTRODEMANDO_TOGGLE = "Show / hide the panel"

local members = {}       -- [nombre] = { lvl, xp, rested, money, free, total, dur, talents, quests = {[id]=completa}, hasQuests, seen }
local incoming = {}      -- [nombre] = { gen, n, parts = {} }  (lista de quests que llega en trozos)
local blocked = {}       -- [questID][nombre] = true  (el alt no puede tomarla: ya hecha / no elegible)
local recentShare = {}   -- [questID] = GetTime() del ultimo intento
local lastShared
local me
local panel
local questGen = 0

local function msg(text) print("|cff33ccffCommand Center:|r " .. text) end

-- Valores "secretos": este cliente oculta algunos nombres/textos (en combate o en instancias). No se pueden leer.
local function plain(v)
  if v == nil then return nil end
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function shortName(n)
  n = plain(n)
  if type(n) ~= "string" then return nil end
  return (n:gsub("%-.*$", ""))
end

-- En WoW Forever los personajes tienen nombre y apellido ("Cassia Mordaine"): UnitName da "Cassia" y el apellido
-- como segundo valor, y el remitente de un mensaje puede venir como "Cassia-Mordaine" o "Cassia Mordaine".
-- Para emparejar usamos el GUID (va dentro de cada mensaje) y, si no hay, solo el nombre de pila en minusculas.
local function firstKey(n)
  n = plain(n)
  if type(n) ~= "string" then return nil end
  local first = n:match("^[^%s%-]+")
  return first and first:lower()
end

local function myGUID()
  return plain(UnitGUID("player"))
end

local function db()
  CentroDeMandoDB = CentroDeMandoDB or {}
  return CentroDeMandoDB
end

-- ---------------------------------------------------------------------------
-- Datos del propio personaje
-- ---------------------------------------------------------------------------
-- quest de mazmorra/banda (para marcar su grupo en la tabla de avance)
local function isDungeonQuest(qid)
  if C_QuestLog and C_QuestLog.GetQuestTagInfo then
    local ok, t = pcall(C_QuestLog.GetQuestTagInfo, qid)
    if ok and type(t) == "table" and type(t.tagName) == "string" then
      return t.tagName:find("Dungeon") or t.tagName:find("Raid") and true or false
    end
  end
  if GetQuestTagInfo then
    local ok, _, name = pcall(GetQuestTagInfo, qid)
    if ok and type(name) == "string" then return (name:find("Dungeon") or name:find("Raid")) and true or false end
  end
  return false
end

-- Registro de quests: cada quest con su titulo, nivel y encabezado (zona / mazmorra / clase), como el registro de WoW
local function questLog()
  local list, order = {}, {}
  local header = "Other"
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
    for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
      local info = C_QuestLog.GetInfo(i)
      if info and info.isHeader then
        header = info.title or header
      elseif info and info.questID then
        local done = C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)
        if done == nil then done = info.isComplete end
        list[info.questID] = { index = i, title = info.title, level = info.level, header = header,
          complete = (done == true or done == 1) }
        order[#order + 1] = info.questID
      end
    end
  elseif GetNumQuestLogEntries and GetQuestLogTitle then
    for i = 1, GetNumQuestLogEntries() or 0 do
      local title, level, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
      if isHeader then
        header = title or header
      elseif questID then
        list[questID] = { index = i, title = title, level = level, header = header,
          complete = (isComplete == 1 or isComplete == true) }
        order[#order + 1] = questID
      end
    end
  end
  return list, order
end

-- Objetivos con contador ("Kobold Vermin slain: 3/8", "Gold Dust: 1/4") de las quests del registro.
-- Los objetivos sin contador ("habla con X") no interesan. Devuelve { {qid, idx, have, need, label}, ... }
local function objectiveLabel(text)
  local l = text:gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%s*%d+%s*/%s*%d+%s*", "")
  return (l:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function myObjectives()
  local out = {}
  local log, order = questLog()
  for _, qid in ipairs(order) do
    local list = {}
    local ok, objs = pcall(function() return C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(qid) end)
    if ok and type(objs) == "table" and #objs > 0 then
      for idx, o in ipairs(objs) do list[idx] = { text = o.text, have = o.numFulfilled, need = o.numRequired } end
    elseif GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
      local index = log[qid].index
      for idx = 1, GetNumQuestLeaderBoards(index) or 0 do list[idx] = { text = GetQuestLogLeaderBoard(idx, index) } end
    end
    for idx, o in pairs(list) do
      local text = plain(o.text)
      if type(text) == "string" and text:find("%d+%s*/%s*%d+") then
        local a, b = text:match("(%d+)%s*/%s*(%d+)")
        local have, need = tonumber(o.have) or tonumber(a), tonumber(o.need) or tonumber(b)
        if have and need and need > 0 then
          out[#out + 1] = { qid = qid, idx = idx, have = have, need = need, label = objectiveLabel(text) }
        end
      end
    end
  end
  return out
end

local function bagSpace()
  local freeFn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
  local numFn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not freeFn or not numFn then return 0, 0 end
  local free, total = 0, 0
  for bag = 0, 4 do
    local f, bagType = freeFn(bag)
    if (bagType or 0) == 0 then -- solo bolsas normales (no carcaj, bolsa de hierbas, ...)
      free = free + (f or 0)
      total = total + (numFn(bag) or 0)
    end
  end
  return free, total
end

local function durability()
  if not GetInventoryItemDurability then return 100 end
  local low
  for slot = 1, 18 do
    local cur, max = GetInventoryItemDurability(slot)
    if cur and max and max > 0 then
      local p = cur / max * 100
      if not low or p < low then low = p end
    end
  end
  return low and math.floor(low + 0.5) or 100
end

local function unspentTalents()
  if GetUnspentTalentPoints then
    local ok, v = pcall(GetUnspentTalentPoints)
    if ok and type(v) == "number" then return v end
  end
  if UnitCharacterPoints then
    local ok, v = pcall(UnitCharacterPoints, "player")
    if ok and type(v) == "number" then return v end
  end
  return 0
end

-- Buffs de grupo: solo se exigen si en el grupo hay alguien de la clase que los da.
-- Se reconocen por spellID o por nombre (todos los rangos comparten nombre; el paladin cuenta con cualquier bendicion).
local BUFFS = {
  { bit = 1, class = "PRIEST", label = "Fortitude",
    ids = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 },
    names = { "Power Word: Fortitude", "Prayer of Fortitude" } },
  { bit = 2, class = "MAGE", label = "Intellect",
    ids = { 1459, 1460, 1461, 10156, 10157, 23028 },
    names = { "Arcane Intellect", "Arcane Brilliance" } },
  { bit = 4, class = "PALADIN", label = "Blessing",
    ids = { 19740, 19742, 20217, 1038, 19977, 20911, 25782, 25894, 25898, 25895, 25890, 25899 },
    patterns = { "^Blessing of ", "^Greater Blessing of " } },
}
local SOON = 120 -- segundos: aviso de que el buff se acaba
-- Buff de comida (Brilliant Smallfish -> Well Fed, +5% XP): se exige a todos mientras no sean nivel 60
local WELL_FED = "Well Fed"

local buffLookup -- [spellID] = bit, [nombre] = bit
local function buildBuffLookup()
  buffLookup = {}
  local getName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  for _, b in ipairs(BUFFS) do
    for _, id in ipairs(b.ids) do
      buffLookup[id] = b.bit
      if getName then
        local ok, n = pcall(getName, id)
        if ok and type(n) == "string" then buffLookup[n] = b.bit end
      end
    end
    for _, n in ipairs(b.names or {}) do buffLookup[n] = b.bit end
  end
end

local function buffBit(name, spellID)
  if spellID and buffLookup[spellID] then return buffLookup[spellID] end
  if type(name) ~= "string" then return nil end
  if buffLookup[name] then return buffLookup[name] end
  for _, b in ipairs(BUFFS) do
    for _, p in ipairs(b.patterns or {}) do if name:find(p) then return b.bit end end
  end
end

-- has / soon como mascaras de bits; wf = segundos que le quedan a Well Fed (-1 = no lo tiene, 0 = sin duracion).
-- En combate el juego puede ocultar los nombres: se repite el ultimo resultado.
local lastBuffs, lastSoon, lastWF = 0, 0, -1
local function myBuffs()
  if not buffLookup then buildBuffLookup() end
  local has, soon, wf = 0, 0, -1
  local now = GetTime()
  -- (mascaras con aritmetica simple: se suma el bit si no estaba)
  local function add(name, spellID, exp)
    if name == WELL_FED then
      exp = tonumber(exp)
      wf = (exp and exp > 0) and math.max(1, math.floor(exp - now)) or 0
      return
    end
    local bit = buffBit(name, spellID)
    if not bit then return end
    if has % (bit * 2) < bit then has = has + bit end
    exp = tonumber(exp)
    if exp and exp > 0 and exp - now < SOON and soon % (bit * 2) < bit then soon = soon + bit end
  end
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  for i = 1, 40 do
    local name, spellID, exp
    if get then
      local ok, a = pcall(get, "player", i, "HELPFUL")
      if not ok then return lastBuffs, lastSoon, lastWF end
      if not a then break end
      name, spellID, exp = a.name, a.spellId, a.expirationTime
    elseif UnitBuff then
      local n, _, _, _, _, e, _, _, _, id = UnitBuff("player", i)
      if not n then break end
      name, spellID, exp = n, id, e
    else
      return lastBuffs, lastSoon, lastWF
    end
    if issecretvalue and (issecretvalue(name) or issecretvalue(spellID)) then return lastBuffs, lastSoon, lastWF end
    add(name, spellID, plain(exp))
  end
  lastBuffs, lastSoon, lastWF = has, soon, wf
  return has, soon, wf
end

local function hasBit(mask, bit) return mask and (mask % (bit * 2)) >= bit end

local function myStatus()
  local xp, xpMax = UnitXP("player") or 0, UnitXPMax("player") or 0
  local rested = (GetXPExhaustion and GetXPExhaustion()) or 0
  local free, total = bagSpace()
  return {
    lvl = UnitLevel("player") or 0,
    xp = xpMax > 0 and math.floor(xp / xpMax * 100) or 0,
    rested = xpMax > 0 and math.floor(rested / xpMax * 100) or 0,
    money = GetMoney() or 0,
    free = free, total = total,
    dur = durability(),
    talents = unspentTalents(),
  }
end

-- ---------------------------------------------------------------------------
-- Envio
-- ---------------------------------------------------------------------------
local lastS, lastQ, lastP, lastH, lastSendAt = nil, nil, nil, nil, 0

local function channel()
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

-- Cola de envio: el juego deja mandar unos 10 mensajes de addon seguidos y luego ~1 por segundo; lo que se pasa
-- se pierde. Se manda de uno en uno y, si el juego avisa de que va demasiado rapido, se reintenta un poco despues.
local outQueue, queueBusy, retries = {}, false, 0
local function pump()
  local ch = channel()
  if not ch or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then outQueue = {}; queueBusy = false; return end
  local text = outQueue[1]
  if not text then queueBusy = false; return end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, ch)
  local throttled = ok and type(res) == "number" and res ~= 0
    and (not (Enum and Enum.SendAddonMessageResult) or res == Enum.SendAddonMessageResult.AddonMessageThrottle
      or res == Enum.SendAddonMessageResult.ChannelThrottle or res == Enum.SendAddonMessageResult.GeneralError)
  if throttled then
    retries = retries + 1
    if retries <= 5 then
      C_Timer.After(1, pump) -- se queda en la cola y se reintenta
      return
    end
  end
  retries = 0
  table.remove(outQueue, 1)
  if #outQueue > 0 then C_Timer.After(0.15, pump) else queueBusy = false end
end

local function send(text)
  if not channel() then return end
  if #outQueue > 40 then table.remove(outQueue, 1) end -- nunca crece sin limite
  outQueue[#outQueue + 1] = text
  if not queueBusy then queueBusy = true; pump() end
end

local function sendStatus(force)
  if not channel() then return end
  local s = myStatus()
  local guid = myGUID() or ""
  local buffs, soon, wf = myBuffs()
  -- Well Fed en segundos; por encima de 2 min se redondea al minuto (asi el mensaje no cambia en cada envio)
  local wfSec = (wf > SOON) and math.ceil(wf / 60) * 60 or wf
  local _, class = UnitClass("player")
  local sText = ("S:%s:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%s:%d"):format(guid, s.lvl, s.xp, s.rested, s.money, s.free, s.total,
    s.dur, s.talents, buffs, soon, plain(class) or "", wfSec)
  local log, order = questLog()
  local entries = {}
  for _, id in ipairs(order) do entries[#entries + 1] = log[id].complete and (id .. "*") or tostring(id) end
  local qText = table.concat(entries, ",")
  -- contadores de objetivos: "questID.objetivo.llevo.necesito"
  local pEntries = {}
  for _, o in ipairs(myObjectives()) do pEntries[#pEntries + 1] = ("%d.%d.%d.%d"):format(o.qid, o.idx, o.have, o.need) end
  local pText = table.concat(pEntries, ",")
  -- datos de cada quest con contador (titulo, nivel, zona): asi el main sabe de quests que el no tiene
  local hEntries, objLabels = {}, {}
  local function clean(s) return (tostring(s or ""):gsub("[,;:|~=]", " ")) end
  for _, o in ipairs(myObjectives()) do
    objLabels[o.qid] = objLabels[o.qid] or {}
    objLabels[o.qid][#objLabels[o.qid] + 1] = o.idx .. "=" .. clean(o.label)
  end
  for _, id in ipairs(order) do
    if objLabels[id] then
      local q = log[id]
      -- quest;nivel;D(mazmorra);zona;titulo;1=texto objetivo~2=texto objetivo
      local e = ("%d;%d;%s;%s;%s;%s"):format(id, q.level or 0, isDungeonQuest(id) and "D" or "",
        clean(q.header), clean(q.title), table.concat(objLabels[id], "~"))
      hEntries[#hEntries + 1] = e
    end
  end
  local hText = table.concat(hEntries, ",")
  local now = GetTime()
  local heartbeat = now - lastSendAt >= 60 -- reenvio de vez en cuando por si se perdio algun mensaje
  if not force and not heartbeat and sText == lastS and qText == lastQ and pText == lastP and hText == lastH then return end
  lastSendAt = now
  if force or heartbeat or sText ~= lastS then send(sText) end
  lastS = sText
  -- las listas van en trozos: un mensaje de addon admite 255 caracteres EN TOTAL, cabecera incluida
  -- ("H:<guid>:<gen>:<i>:<n>:"), asi que el espacio para datos se calcula con el largo real del GUID
  local room = 255 - (#guid + 24)
  local function sendChunks(tag, list)
    local chunks, cur = {}, ""
    for _, e in ipairs(list) do
      e = e:sub(1, room)
      if #cur + #e + 1 > room then chunks[#chunks + 1] = cur; cur = e
      else cur = (cur == "") and e or (cur .. "," .. e) end
    end
    chunks[#chunks + 1] = cur
    questGen = (questGen % 999) + 1
    for i, c in ipairs(chunks) do send(("%s:%s:%d:%d:%d:%s"):format(tag, guid, questGen, i, #chunks, c)) end
  end
  if force or heartbeat or qText ~= lastQ then sendChunks("Q", entries); lastQ = qText end
  if force or heartbeat or hText ~= lastH then sendChunks("H", hEntries); lastH = hText end
  if force or heartbeat or pText ~= lastP then sendChunks("P", pEntries); lastP = pText end
end

local sendPending, sendForce = false, false
local function scheduleSend(delay, force)
  sendForce = sendForce or force or false
  if sendPending then return end
  sendPending = true
  C_Timer.After(delay or 1.5, function()
    local f = sendForce
    sendPending, sendForce = false, false
    sendStatus(f)
  end)
end

-- ---------------------------------------------------------------------------
-- Recepcion
-- ---------------------------------------------------------------------------
local refresh -- se define con el panel

local debugLog = {} -- ultimos mensajes recibidos (/cm debug)

-- members guarda cada personaje dos veces: por GUID y por nombre de pila (la misma tabla)
local function memberFor(guid, sender)
  local key = firstKey(sender)
  local m = (guid and guid ~= "" and members[guid]) or (key and members[key])
  if not m then m = { quests = {} } end
  if guid and guid ~= "" then members[guid] = m end
  if key then members[key] = m end
  return m
end

local function onAddonMessage(prefix, text, _, sender)
  if prefix ~= PREFIX then return end
  text = plain(text)
  if type(text) ~= "string" then return end
  local rawSender = plain(sender)
  local guid = text:match("^[SQPH]:([^:]*):")
  if #debugLog >= 8 then table.remove(debugLog, 1) end
  debugLog[#debugLog + 1] = ("%s | %s"):format(tostring(rawSender), text:sub(1, 60))
  if guid and guid ~= "" and guid == myGUID() then return end
  if not guid and firstKey(rawSender) and firstKey(rawSender) == firstKey(me) then return end

  if text == "R" then
    lastS, lastQ, lastP, lastH = nil, nil, nil, nil
    scheduleSend(0.5, true)
    return
  end
  local m = memberFor(guid, rawSender)
  m.seen = GetTime()
  if text:sub(1, 2) == "S:" then
    local f = { strsplit(":", text:sub(3)) }
    m.lvl, m.xp, m.rested = tonumber(f[2]), tonumber(f[3]), tonumber(f[4])
    m.money, m.free, m.total = tonumber(f[5]), tonumber(f[6]), tonumber(f[7])
    m.dur, m.talents = tonumber(f[8]), tonumber(f[9])
    m.buffs, m.soon = tonumber(f[10]), tonumber(f[11])
    if f[12] and f[12] ~= "" then m.class = f[12] end
    -- Well Fed: se guarda como hora local de fin para que la cuenta atras avance entre mensajes
    local wfSec = tonumber(f[13])
    if not wfSec then m.wfEnd = nil
    elseif wfSec < 0 then m.wfEnd = false
    elseif wfSec == 0 then m.wfEnd = 0
    else m.wfEnd = GetTime() + wfSec end
    m.hasStatus = true
  elseif text:sub(1, 2) == "Q:" then
    local gen, i, n, list = text:match("^Q:[^:]*:(%d+):(%d+):(%d+):(.*)$")
    if not gen then return end
    i, n = tonumber(i), tonumber(n)
    local inc = incoming[m]
    if not inc or inc.gen ~= gen then inc = { gen = gen, n = n, parts = {}, got = 0 }; incoming[m] = inc end
    if not inc.parts[i] then inc.parts[i] = list; inc.got = inc.got + 1 end
    if inc.got >= inc.n then
      local quests = {}
      for k = 1, inc.n do
        for entry in (inc.parts[k] or ""):gmatch("[^,]+") do
          local id, star = entry:match("^(%d+)(%*?)$")
          if id then quests[tonumber(id)] = (star == "*") end
        end
      end
      m.quests, m.hasQuests = quests, true
      incoming[m] = nil
    end
  elseif text:sub(1, 2) == "H:" then
    -- titulo / nivel / zona de las quests con contador del alt
    local gen, i, n, list = text:match("^H:[^:]*:(%d+):(%d+):(%d+):(.*)$")
    if not gen then return end
    i, n = tonumber(i), tonumber(n)
    m.hIncoming = (m.hIncoming and m.hIncoming.gen == gen) and m.hIncoming or { gen = gen, n = n, parts = {}, got = 0 }
    local inc = m.hIncoming
    if not inc.parts[i] then inc.parts[i] = list; inc.got = inc.got + 1 end
    if inc.got >= inc.n then
      local meta = {}
      for k = 1, inc.n do
        for entry in (inc.parts[k] or ""):gmatch("[^,]+") do
          local qid, lvl, dng, header, title, objs = entry:match("^(%d+);(%d*);(%a*);([^;]*);([^;]*);?(.*)$")
          if qid then
            local labels = {}
            for idx, label in (objs or ""):gmatch("(%d+)=([^~]*)") do labels[tonumber(idx)] = label end
            meta[tonumber(qid)] = { level = tonumber(lvl), dungeon = (dng == "D"), header = header, title = title,
              labels = labels }
          end
        end
      end
      m.qmeta, m.hIncoming = meta, nil
    end
  elseif text:sub(1, 2) == "P:" then
    -- contadores de objetivos, tambien en trozos (se juntan aparte de la lista de quests)
    local gen, i, n, list = text:match("^P:[^:]*:(%d+):(%d+):(%d+):(.*)$")
    if not gen then return end
    i, n = tonumber(i), tonumber(n)
    m.pIncoming = (m.pIncoming and m.pIncoming.gen == gen) and m.pIncoming or { gen = gen, n = n, parts = {}, got = 0 }
    local inc = m.pIncoming
    if not inc.parts[i] then inc.parts[i] = list; inc.got = inc.got + 1 end
    if inc.got >= inc.n then
      local objs = {}
      for k = 1, inc.n do
        for qid, idx, have, need in (inc.parts[k] or ""):gmatch("(%d+)%.(%d+)%.(%d+)%.(%d+)") do
          qid = tonumber(qid)
          objs[qid] = objs[qid] or {}
          objs[qid][tonumber(idx)] = { have = tonumber(have), need = tonumber(need) }
        end
      end
      m.objs, m.pIncoming = objs, nil
    end
  end
  -- el panel se refresca solo cada segundo (OnUpdate)
end

-- Respuestas del juego al compartir: "X has completed that quest", "X is not eligible for that quest".
local blockPatterns = {}
local function buildBlockPatterns()
  for _, key in ipairs({ "ERR_QUEST_PUSH_ALREADY_DONE_S", "ERR_QUEST_PUSH_INVALID_S", "ERR_QUEST_PUSH_INVALID_TO_RECIPIENT_S" }) do
    local fmt = _G[key]
    if type(fmt) == "string" then
      local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)")
      blockPatterns[#blockPatterns + 1] = "^" .. p .. "$"
    end
  end
end

local function onSystemMessage(text)
  text = plain(text)
  if type(text) ~= "string" or not lastShared then return end
  for _, p in ipairs(blockPatterns) do
    local who = text:match(p)
    if who then
      who = firstKey(who)
      if who then
        blocked[lastShared] = blocked[lastShared] or {}
        blocked[lastShared][who] = true
      end
      return
    end
  end
end

-- ---------------------------------------------------------------------------
-- Grupo y quests que faltan
-- ---------------------------------------------------------------------------
-- Apellidos de mis personajes (familias): Mordaine (Alianza) y Morthevan (Horda), o los de /cm surname,
-- mas siempre el del personaje actual (UnitName da el apellido como segundo valor en WoW Forever).
-- Solo se muestran los del grupo con uno de esos apellidos.
local DEFAULT_SURNAMES = "Mordaine, Morthevan"

local function surnameList()
  local text = db().surname
  if not text or text == "" then text = DEFAULT_SURNAMES end
  local list, seen = {}, {}
  local function add(s)
    s = s and s:match("^%s*(.-)%s*$")
    if s and s ~= "" and not seen[s:lower()] then seen[s:lower()] = true; list[#list + 1] = s end
  end
  for s in text:gmatch("[^,]+") do add(s) end
  local _, own = UnitName("player")
  own = plain(own)
  if type(own) == "string" then add(own) end
  return list, seen -- seen: [apellido en minusculas] = true
end

local function partyList()
  local list = {}
  if not (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return list end
  local _, wantedSet = surnameList()
  local wanted = next(wantedSet) ~= nil
  for i = 1, 4 do
    local unit = "party" .. i
    if UnitExists(unit) then
      local first, sur = UnitName(unit)
      local name = shortName(first)
      sur = plain(sur)
      local guid = plain(UnitGUID(unit))
      if name then
        local key = firstKey(name)
        local m = (guid and members[guid]) or (key and members[key])
        -- otro apellido = no es mio; si el apellido no se puede leer, cuenta si tiene el addon
        local mine = not wanted
          or (type(sur) == "string" and wantedSet[sur:lower()])
          or (type(sur) ~= "string" and m ~= nil)
        if mine then list[#list + 1] = { unit = unit, name = name, key = key, m = m } end
      end
    end
  end
  return list
end

local function isPushable(id, index)
  if C_QuestLog and C_QuestLog.IsPushableQuest then
    local ok, v = pcall(C_QuestLog.IsPushableQuest, id)
    if ok then return v and true or false end
  end
  if GetQuestLogPushable and SelectQuestLogEntry and index then
    local prev = GetQuestLogSelection and GetQuestLogSelection()
    SelectQuestLogEntry(index)
    local v = GetQuestLogPushable()
    if prev and prev > 0 then SelectQuestLogEntry(prev) end
    return v and true or false
  end
  return true
end

local function unitOnQuest(unit, id, index)
  if C_QuestLog and C_QuestLog.IsUnitOnQuest then
    local ok, v = pcall(C_QuestLog.IsUnitOnQuest, unit, id)
    if ok then return plain(v) and true or false end
  end
  if IsUnitOnQuest and index then
    local ok, v = pcall(IsUnitOnQuest, index, unit)
    if ok then return plain(v) and true or false end
  end
  return true -- sin datos: no lo marcamos como que falta
end

-- Devuelve { {id, title, level, missing={nombres}, behind={nombres}, pushable} ... }
local function questRows(party)
  local log, order = questLog()
  local rows = {}
  for _, id in ipairs(order) do
    local q = log[id]
    local missing, behind = {}, {}
    for _, p in ipairs(party) do
      local m = p.m
      local has, theirComplete
      if m and m.hasQuests then
        theirComplete = m.quests[id]
        has = theirComplete ~= nil
      else
        has = unitOnQuest(p.unit, id, q.index)
      end
      if not has then
        if not (blocked[id] and p.key and blocked[id][p.key]) then missing[#missing + 1] = p.name end
      elseif q.complete and theirComplete == false then
        behind[#behind + 1] = p.name
      end
    end
    if #missing > 0 or #behind > 0 then
      local pushable = #missing > 0 and isPushable(id, q.index)
      if #behind > 0 or pushable then
        rows[#rows + 1] = { id = id, title = q.title or ("Quest " .. id), level = q.level,
          missing = pushable and missing or {}, behind = behind, pushable = pushable, index = q.index }
      end
    end
  end
  return rows
end

-- ---------------------------------------------------------------------------
-- Compartir (solo desde clic o tecla)
-- ---------------------------------------------------------------------------
local function share(id)
  if InCombatLockdown and InCombatLockdown() then msg("cannot share quests in combat."); return end
  if not QuestLogPushQuest then return end
  local log = questLog()
  local q = log[id]
  if not q then return end
  if C_QuestLog and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, id) end
  if SelectQuestLogEntry then pcall(SelectQuestLogEntry, q.index) end
  lastShared = id
  recentShare[id] = GetTime()
  QuestLogPushQuest()
end

function CentroDeMando_ShareNext()
  local now = GetTime()
  for _, r in ipairs(questRows(partyList())) do
    if r.pushable and #r.missing > 0 and now - (recentShare[r.id] or 0) > 6 then
      share(r.id)
      return
    end
  end
  msg("no quests left to share.")
end

-- ---------------------------------------------------------------------------
-- Panel
-- ---------------------------------------------------------------------------
local COLS = { name = 10, lvl = 118, money = 190, bags = 278, dur = 336, quests = 386, status = 456 }
local WIDTH = 640

local function money(c)
  c = c or 0
  local g, s = math.floor(c / 10000), math.floor((c % 10000) / 100)
  return ("|cffffd700%d|rg |cffc7c7cf%d|rs"):format(g, s)
end

local function classColor(unit)
  local _, class = UnitClass(unit)
  class = plain(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c then return ("|cff%02x%02x%02x"):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255)) end
  return "|cffffffff"
end

local function fs(parent, size)
  local f = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  if size then local font, _, flags = f:GetFont(); f:SetFont(font, size, flags) end
  f:SetJustifyH("LEFT")
  return f
end

local memberRows, questRowsUI = {}, {}

-- Tabla de avance de objetivos: filas = quest / objetivo, columnas = personajes (yo + alts)
local MAX_PROG_ROWS = 60
local PROG_LABEL_W, PROG_CELL_X, PROG_CELL_W = 300, 320, 62
local progRows = {}
local function progRow(i)
  local r = progRows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, panel)
  r:SetSize(WIDTH, 14)
  r.label = fs(r)
  r.label:SetPoint("LEFT", 10, 0)
  r.label:SetWidth(PROG_LABEL_W)
  r.label:SetWordWrap(false)
  r.label:SetJustifyH("LEFT")
  -- clic en un encabezado de zona: plegar / desplegar (como el registro de quests)
  r:SetScript("OnMouseUp", function(self)
    if not self.group then return end
    local c = db().progCollapsed or {}
    c[self.group] = not c[self.group] or nil
    db().progCollapsed = c
    refresh()
  end)
  r.cells = {}
  for j = 1, 5 do
    local c = fs(r)
    c:SetPoint("LEFT", PROG_CELL_X + (j - 1) * PROG_CELL_W, 0)
    c:SetWidth(PROG_CELL_W - 4)
    c:SetJustifyH("LEFT")
    c:SetWordWrap(false)
    r.cells[j] = c
  end
  progRows[i] = r
  return r
end

local function progCell(o)
  if not o then return "|cff555555-|r" end
  local color = (o.have >= o.need and "|cff40ff40") or (o.have == 0 and "|cffff6060") or "|cffffd040"
  return ("%s%d/%d|r"):format(color, o.have, o.need)
end

-- Filas de la tabla agrupadas como el registro de quests de WoW: zona / mazmorra -> quest -> objetivos.
-- { {group=nombre, count=n, dungeon=bool, collapsed=bool} | {title=...} | {label=..., cells={...}} }
local function progressTable(chars, myObjs)
  local labels, order, seen = {}, {}, {}
  local log, logOrder = questLog()
  local function addQuest(qid)
    if not seen[qid] then seen[qid] = true; order[#order + 1] = qid end
  end
  for _, o in ipairs(myObjs) do
    labels[o.qid] = labels[o.qid] or {}
    labels[o.qid][o.idx] = o.label
  end
  for _, qid in ipairs(logOrder) do addQuest(qid) end
  for _, c in ipairs(chars) do for qid in pairs(c.objs or {}) do addQuest(qid) end end

  -- datos de una quest: de mi registro o de lo que mando algun alt
  local function meta(qid)
    if log[qid] then
      return { title = log[qid].title, level = log[qid].level, header = log[qid].header, dungeon = isDungeonQuest(qid) }
    end
    for _, c in ipairs(chars) do
      local mt = c.meta and c.meta[qid]
      if mt then return mt end
    end
    local t = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid)
    return { title = t or ("Quest " .. qid), header = "Other" }
  end

  local groups, groupOrder = {}, {}
  for _, qid in ipairs(order) do
    -- objetivos de esta quest (union de lo que tienen todos)
    local idxs, idxSeen, pending = {}, {}, false
    for _, c in ipairs(chars) do
      for idx, o in pairs((c.objs or {})[qid] or {}) do
        if not idxSeen[idx] then idxSeen[idx] = true; idxs[#idxs + 1] = idx end
        if o.have < o.need then pending = true end
      end
    end
    -- solo quests con contador y que a alguien le falte algo
    if #idxs > 0 and pending then
      table.sort(idxs)
      local mt = meta(qid)
      local gname = mt.header or "Other"
      local g = groups[gname]
      if not g then g = { name = gname, quests = {}, dungeon = false }; groups[gname] = g; groupOrder[#groupOrder + 1] = g end
      if mt.dungeon then g.dungeon = true end
      local rows = { { title = ((mt.level and mt.level > 0) and ("[" .. mt.level .. "] ") or "") .. (mt.title or ("Quest " .. qid)) } }
      for _, idx in ipairs(idxs) do
        local cells = {}
        for j, c in ipairs(chars) do cells[j] = progCell(((c.objs or {})[qid] or {})[idx]) end
        local label = labels[qid] and labels[qid][idx]
        if not label then
          -- el texto del objetivo lo manda el alt que tiene la quest
          for _, c in ipairs(chars) do
            local mt = c.meta and c.meta[qid]
            if mt and mt.labels and mt.labels[idx] then label = mt.labels[idx]; break end
          end
        end
        rows[#rows + 1] = { label = label or ("objective " .. idx), cells = cells }
      end
      g.quests[#g.quests + 1] = rows
    end
  end

  local collapsedGroups = db().progCollapsed or {}
  local out = {}
  for _, g in ipairs(groupOrder) do
    local folded = collapsedGroups[g.name] and true or false
    out[#out + 1] = { group = g.name, count = #g.quests, dungeon = g.dungeon, collapsed = folded }
    if not folded then
      for _, rows in ipairs(g.quests) do for _, r in ipairs(rows) do out[#out + 1] = r end end
    end
  end
  return out
end

local function buildPanel()
  panel = CreateFrame("Frame", "CentroDeMandoFrame", UIParent, "BackdropTemplate")
  panel:SetSize(WIDTH, 100)
  panel:SetScale(db().scale or 1.25)
  panel:SetFrameStrata("MEDIUM")
  panel:SetClampedToScreen(true)
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    db().pos = { point, rel, x, y }
  end)
  panel:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  panel:SetBackdropColor(0, 0, 0, 0.75)
  panel:SetBackdropBorderColor(0.4, 0.6, 0.9, 0.9)
  local pos = db().pos
  if pos then panel:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 140, -140) end

  panel.title = fs(panel, 12)
  panel.title:SetPoint("TOPLEFT", 10, -8)
  panel.title:SetText("|cff33ccffCommand Center|r")
  panel.summary = fs(panel)
  panel.summary:SetPoint("LEFT", panel.title, "RIGHT", 10, 0)

  local collapse = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  collapse:SetSize(22, 18)
  collapse:SetPoint("TOPRIGHT", -6, -5)
  collapse:SetScript("OnClick", function()
    db().collapsed = not db().collapsed
    refresh()
  end)
  panel.collapseBtn = collapse

  -- cabecera de columnas
  panel.header = CreateFrame("Frame", nil, panel)
  panel.header:SetSize(WIDTH, 14)
  panel.header:SetPoint("TOPLEFT", 0, -26)
  for key, label in pairs({ name = "Character", lvl = "Level", money = "Gold", bags = "Bags",
      dur = "Dura.", quests = "Quests", status = "Alerts" }) do
    local t = fs(panel.header)
    t:SetPoint("LEFT", COLS[key], 0)
    t:SetText("|cff888888" .. label .. "|r")
  end

  for i = 1, 5 do
    local r = CreateFrame("Frame", nil, panel)
    r:SetSize(WIDTH, 16)
    r.cols = {}
    for key in pairs(COLS) do
      local t = fs(r)
      t:SetPoint("LEFT", COLS[key], 0)
      r.cols[key] = t
    end
    r.cols.status:SetWidth(WIDTH - COLS.status - 10)
    memberRows[i] = r
  end

  panel.questTitle = fs(panel, 11)
  for i = 1, MAX_QUEST_ROWS do
    local r = CreateFrame("Frame", nil, panel)
    r:SetSize(WIDTH, 20)
    r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.btn:SetSize(78, 18)
    r.btn:SetPoint("LEFT", 8, 0)
    r.btn:SetText("Share")
    r.btn:SetScript("OnClick", function(self) if self.questID then share(self.questID) end end)
    r.text = fs(r)
    r.text:SetPoint("LEFT", 92, 0)
    r.text:SetWidth(WIDTH - 100)
    r.text:SetWordWrap(false)
    questRowsUI[i] = r
  end
  panel.more = fs(panel)
  panel.progTitle = fs(panel, 11)
  panel.progMore = fs(panel)
  panel.footer = fs(panel)

  local elapsed = 0
  panel:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed > 1 then elapsed = 0; refresh() end
  end)
end

local function buffAlerts(alerts, m, required)
  if not m or m.buffs == nil or not required or required == 0 then return end
  for _, b in ipairs(BUFFS) do
    if hasBit(required, b.bit) then
      if not hasBit(m.buffs, b.bit) then
        alerts[#alerts + 1] = "|cffff4040no " .. b.label .. "|r"
      elseif hasBit(m.soon, b.bit) then
        alerts[#alerts + 1] = "|cffffd040" .. b.label .. " <2min|r"
      end
    end
  end
end

-- Well Fed (+5% XP de la comida): rojo si falta, amarillo con los segundos si queda menos de 1 min; si va bien, nada
local function wellFedAlert(alerts, m)
  if not m or m.wfEnd == nil or (m.lvl or 0) >= 60 then return end
  if m.wfEnd == false then
    alerts[#alerts + 1] = "|cffff4040no Well Fed|r"
  elseif m.wfEnd > 0 then
    local left = m.wfEnd - GetTime()
    if left <= 0 then
      alerts[#alerts + 1] = "|cffff4040no Well Fed|r"
    elseif left < 60 then
      alerts[#alerts + 1] = ("|cffffd040Well Fed %ds|r"):format(math.floor(left))
    end
  end
end

local function memberLine(r, unit, name, m, isMe, required)
  local c = r.cols
  c.name:SetText(classColor(unit) .. name .. "|r")
  local alerts = {}
  if not isMe then
    if UnitIsConnected and plain(UnitIsConnected(unit)) == false then alerts[#alerts + 1] = "|cffff4040offline|r" end
    if plain(UnitIsDeadOrGhost(unit)) then alerts[#alerts + 1] = "|cffff4040dead|r" end
    local inRange, checked = UnitInRange(unit)
    inRange, checked = plain(inRange), plain(checked)
    if checked and not inRange then alerts[#alerts + 1] = "|cffffa040far away|r" end
  end
  if not m or not m.hasStatus then
    c.lvl:SetText(tostring(plain(UnitLevel(unit)) or "?"))
    c.money:SetText("-"); c.bags:SetText("-"); c.dur:SetText("-"); c.quests:SetText("-")
    alerts[#alerts + 1] = "|cff888888no addon|r"
  else
    local lvl = m.lvl or 0
    local lvlText = (lvl >= 60) and "60" or ("%d |cff888888%d%%|r"):format(lvl, m.xp or 0)
    if (m.rested or 0) > 0 and lvl < 60 then lvlText = lvlText .. " |cff4080ff+" .. m.rested .. "%|r" end
    c.lvl:SetText(lvlText)
    c.money:SetText(money(m.money))
    local free = m.free or 0
    local bagColor = free <= 2 and "|cffff4040" or (free <= 6 and "|cffffd040" or "|cffffffff")
    -- usados / capacidad total (el color sigue avisando cuando quedan pocos huecos libres)
    c.bags:SetText(("%s%d|r/%d"):format(bagColor, (m.total or 0) - free, m.total or 0))
    local dur = m.dur or 100
    c.dur:SetText(((dur <= 25 and "|cffff4040") or (dur <= 50 and "|cffffd040") or "|cffffffff") .. dur .. "%|r")
    if free == 0 then alerts[#alerts + 1] = "|cffff4040bags full|r" end
    if dur <= 25 then alerts[#alerts + 1] = "|cffff4040repair|r" end
    if (m.talents or 0) > 0 then alerts[#alerts + 1] = "|cffffd040" .. m.talents .. " talent point(s)|r" end
    buffAlerts(alerts, m, required)
    wellFedAlert(alerts, m)
  end
  return alerts
end

refresh = function()
  if not panel or not panel:IsShown() then return end
  local party = partyList()
  local collapsed = db().collapsed
  panel.collapseBtn:SetText(collapsed and "+" or "-")

  local qrows = questRows(party)
  local toShare = 0
  for _, q in ipairs(qrows) do if #q.missing > 0 then toShare = toShare + 1 end end
  local totalMoney = GetMoney() or 0
  for _, p in ipairs(party) do
    local m = p.m
    if m and m.money then totalMoney = totalMoney + m.money end
  end

  -- filas de personajes (yo primero)
  local y = -42
  local alertCount = 0
  local entries = { { unit = "player", name = me, m = myStatus(), isMe = true } }
  entries[1].m.hasStatus = true
  local myWF
  entries[1].m.buffs, entries[1].m.soon, myWF = myBuffs()
  if myWF < 0 then entries[1].m.wfEnd = false
  elseif myWF == 0 then entries[1].m.wfEnd = 0
  else entries[1].m.wfEnd = GetTime() + myWF end
  for _, p in ipairs(party) do entries[#entries + 1] = { unit = p.unit, name = p.name, m = p.m } end
  -- buffs exigidos: los de las clases presentes en mi grupo (paladin -> bendicion, sacerdote -> fortaleza, mago -> intelecto)
  local required = 0
  for _, e in ipairs(entries) do
    local _, class = UnitClass(e.unit)
    class = plain(class) or (e.m and e.m.class)
    for _, b in ipairs(BUFFS) do
      if class == b.class and not hasBit(required, b.bit) then required = required + b.bit end
    end
  end
  for i, r in ipairs(memberRows) do
    local e = entries[i]
    if e and not collapsed then
      local alerts = memberLine(r, e.unit, e.name, e.m, e.isMe, required)
      local tagged = 0
      for _, a in ipairs(alerts) do if not a:find("888888") then tagged = tagged + 1 end end
      alertCount = alertCount + tagged
      if e.m and e.m.hasStatus and not e.isMe then
        local missing, behind = 0, 0
        for _, q in ipairs(qrows) do
          for _, n in ipairs(q.missing) do if n == e.name then missing = missing + 1 end end
          for _, n in ipairs(q.behind) do if n == e.name then behind = behind + 1 end end
        end
        local qt = {}
        if missing > 0 then qt[#qt + 1] = "|cffffa040missing " .. missing .. "|r" end
        if behind > 0 then qt[#qt + 1] = "|cffffd040behind " .. behind .. "|r" end
        r.cols.quests:SetText(#qt > 0 and table.concat(qt, " ") or "|cff40ff40ok|r")
      elseif e.isMe then
        r.cols.quests:SetText("")
      end
      r.cols.status:SetText(table.concat(alerts, ", "))
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); r:Show()
      y = y - 16
    elseif e then
      -- contar alertas aunque este plegado
      local alerts = memberLine(r, e.unit, e.name, e.m, e.isMe, required)
      for _, a in ipairs(alerts) do if not a:find("888888") then alertCount = alertCount + 1 end end
      r:Hide()
    else
      r:Hide()
    end
  end

  local sum = {}
  if #party == 0 then sum[#sum + 1] = "|cff888888no group|r" end
  if toShare > 0 then sum[#sum + 1] = "|cffffa040" .. toShare .. " to share|r" end
  if alertCount > 0 then sum[#sum + 1] = "|cffff4040" .. alertCount .. " alert(s)|r" end
  if #sum == 0 then sum[#sum + 1] = "|cff40ff40all good|r" end
  panel.summary:SetText(table.concat(sum, "  "))

  if collapsed then
    panel.header:Hide(); panel.questTitle:Hide(); panel.more:Hide(); panel.footer:Hide()
    panel.progTitle:Hide(); panel.progMore:Hide()
    for _, r in ipairs(questRowsUI) do r:Hide() end
    for _, r in ipairs(progRows) do r:Hide() end
    panel:SetHeight(28)
    return
  end
  panel.header:Show()

  -- quests
  y = y - 6
  panel.questTitle:ClearAllPoints()
  panel.questTitle:SetPoint("TOPLEFT", 10, y)
  panel.questTitle:SetText(#qrows > 0 and "|cff33ccffYour alts' quests|r" or "|cff40ff40Your alts have all your quests|r")
  panel.questTitle:Show()
  y = y - 16
  local inCombat = InCombatLockdown and InCombatLockdown()
  for i, r in ipairs(questRowsUI) do
    local q = qrows[i]
    if q then
      local parts = { ("|cffffd100[%s] %s|r"):format(q.level or "?", q.title) }
      if #q.missing > 0 then parts[#parts + 1] = "|cffffa040missing: " .. table.concat(q.missing, ", ") .. "|r" end
      if #q.behind > 0 then parts[#parts + 1] = "|cffffd040behind: " .. table.concat(q.behind, ", ") .. "|r" end
      r.text:SetText(table.concat(parts, "  "))
      r.btn.questID = q.id
      if #q.missing > 0 then r.btn:Show() else r.btn:Hide() end
      r.btn:SetEnabled(not inCombat)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); r:Show()
      y = y - 20
    else
      r:Hide()
    end
  end
  if #qrows > MAX_QUEST_ROWS then
    panel.more:ClearAllPoints(); panel.more:SetPoint("TOPLEFT", 10, y)
    panel.more:SetText("|cff888888+" .. (#qrows - MAX_QUEST_ROWS) .. " more|r"); panel.more:Show()
    y = y - 16
  else
    panel.more:Hide()
  end

  -- avance de objetivos con contador (lo que se ve al pasar el raton por un mob, para todos a la vez)
  local myObjs = myObjectives()
  local mine = {}
  for _, o in ipairs(myObjs) do
    mine[o.qid] = mine[o.qid] or {}
    mine[o.qid][o.idx] = { have = o.have, need = o.need }
  end
  local chars = {}
  for i, e in ipairs(entries) do
    if i > 5 then break end
    chars[i] = { name = e.name, objs = e.isMe and mine or (e.m and e.m.objs), meta = (not e.isMe) and e.m and e.m.qmeta or nil }
  end
  local prog = progressTable(chars, myObjs)
  y = y - 6
  panel.progTitle:ClearAllPoints(); panel.progTitle:SetPoint("TOPLEFT", 10, y)
  panel.progTitle:SetText(#prog > 0 and "|cff33ccffQuest progress|r" or "|cff888888Quest progress: nothing left to kill or loot|r")
  panel.progTitle:Show()
  y = y - 16
  local used = 0
  if #prog > 0 then
    -- cabecera con los nombres
    used = 1
    local h = progRow(1)
    h.group = nil; h:EnableMouse(false)
    h.label:SetText("|cff888888click a zone to fold it|r")
    for j = 1, 5 do h.cells[j]:SetText(chars[j] and ("|cff888888" .. shortName(chars[j].name) .. "|r") or "") end
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, y); h:Show()
    y = y - 14
    for k = 1, math.min(#prog, MAX_PROG_ROWS) do
      local p = prog[k]
      used = used + 1
      local r = progRow(used)
      r.group = p.group
      r:EnableMouse(p.group ~= nil)
      if p.group then
        r.label:SetText(("%s |cff99ccff%s|r%s |cff888888(%d)|r"):format(p.collapsed and "|cffffffff[+]|r" or "|cffffffff[-]|r",
          p.group, p.dungeon and " |cffff8040dungeon|r" or "", p.count))
        for j = 1, 5 do r.cells[j]:SetText("") end
        y = y - 4
      elseif p.title then
        r.label:SetText("  |cffffd100" .. p.title .. "|r")
        for j = 1, 5 do r.cells[j]:SetText("") end
      else
        r.label:SetText("      " .. p.label)
        for j = 1, 5 do r.cells[j]:SetText(chars[j] and p.cells[j] or "") end
      end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); r:Show()
      y = y - 14
    end
  end
  for k = used + 1, #progRows do progRows[k]:Hide() end
  if #prog > MAX_PROG_ROWS then
    panel.progMore:ClearAllPoints(); panel.progMore:SetPoint("TOPLEFT", 10, y)
    panel.progMore:SetText("|cff888888+" .. (#prog - MAX_PROG_ROWS) .. " more rows|r"); panel.progMore:Show()
    y = y - 14
  else
    panel.progMore:Hide()
  end

  panel.footer:ClearAllPoints(); panel.footer:SetPoint("TOPLEFT", 10, y - 2)
  panel.footer:SetText("|cff888888Group gold:|r " .. money(totalMoney))
  panel.footer:Show()
  panel:SetHeight(-y + 22)
end

local function setShown(show)
  db().show = show
  if show then
    if not panel then buildPanel() end
    panel:Show()
    send("R")
    refresh()
  elseif panel then
    panel:Hide()
  end
end

function CentroDeMando_Toggle() setShown(not db().show) end

-- ---------------------------------------------------------------------------
-- Marcas encima de tus personajes segun su clase (solo las pone el main, donde se ve el panel).
-- Estrella = main, luna = priest, rombo = brujo, cuadrado = mago, circulo = druida.
-- Ojo: SetRaidTarget con la marca que ya tiene la QUITA, por eso se mira antes.
-- ---------------------------------------------------------------------------
local CLASS_MARK = { PRIEST = 5, WARLOCK = 3, MAGE = 6, DRUID = 2, PALADIN = 1, SHAMAN = 4, ROGUE = 7, HUNTER = 4, WARRIOR = 7 }
local MAIN_MARK = 1
-- En Forever poner marcas (SetRaidTarget) esta PROTEGIDO: solo vale con una pulsacion tuya, no desde un addon.
-- Por eso se genera una macro "CM Marks" (/targetexact + /tm por personaje) que pulsas tu.
-- /tm 0 quita la marca antes de poner la buena (/tm con la misma marca que ya tiene la quitaria).
local MARKS_MACRO = "CM Marks"
local MARKS_KEY = "F1" -- antes las bendiciones del paladin; ahora van en Shift+E / X / Shift+X
local function buildMarksMacro()
  if InCombatLockdown() then return false, "not in combat" end
  local lines = { "/target player", "/tm 0", "/tm " .. MAIN_MARK }
  local count = 0
  for _, p in ipairs(partyList()) do
    local _, class = UnitClass(p.unit)
    class = plain(class) or (p.m and p.m.class)
    local want = class and CLASS_MARK[class]
    local first, surname = UnitName(p.unit)
    first, surname = plain(first), plain(surname)
    if want and first then
      local full = (surname and surname ~= "") and (first .. " " .. surname) or first
      lines[#lines + 1] = "/targetexact " .. full
      lines[#lines + 1] = "/tm 0"
      lines[#lines + 1] = "/tm " .. want
      count = count + 1
    end
  end
  lines[#lines + 1] = "/cleartarget"
  local body = table.concat(lines, "\n")
  if #body > 255 then body = body:gsub("\n/tm 0", "") end -- si no cabe, sin el paso de limpiar
  if GetMacroIndexByName(MARKS_MACRO) > 0 then
    EditMacro(MARKS_MACRO, nil, nil, body)
  else
    local nAcc, nChar = GetNumMacros()
    if nChar >= (MAX_CHARACTER_MACROS or 18) then return false, "character macro list is full" end
    local ok = pcall(CreateMacro, MARKS_MACRO, "Ability_Hunter_SniperShot", body, true)
    if not ok or GetMacroIndexByName(MARKS_MACRO) == 0 then return false, "could not create the macro" end
  end
  -- en la barra y con tecla (F1), como el resto de teclas de /cm binds
  local slot
  for sl = 25, 48 do
    local kind, id = GetActionInfo(sl)
    if kind == "macro" and GetMacroInfo(id) == MARKS_MACRO then slot = sl; break end
  end
  if not slot then
    -- un hueco libre de las barras derechas que no use /cm binds (25-31 son suyos)
    for _, sl in ipairs({ 48, 47, 46, 45, 44, 43, 42, 41, 40, 39, 38, 37, 36, 35, 34, 33 }) do
      if not GetActionInfo(sl) then slot = sl; break end
    end
  end
  if slot then
    if not GetActionInfo(slot) then ClearCursor(); PickupMacro(MARKS_MACRO); PlaceAction(slot); ClearCursor() end
    local cmd = (slot >= 37) and ("MULTIACTIONBAR4BUTTON" .. (slot - 36)) or ("MULTIACTIONBAR3BUTTON" .. (slot - 24))
    -- quitar otras teclas que apuntaran a este boton (p. ej. F6 de una version anterior)
    local k1, k2 = GetBindingKey(cmd)
    for _, k in ipairs({ k1, k2 }) do if k and k ~= MARKS_KEY then SetBinding(k) end end
    SetBinding(MARKS_KEY, cmd)
    SaveBindings(2) -- teclas de este personaje
  end
  return true, count, slot ~= nil
end

-- ---------------------------------------------------------------------------
-- /cm invite: invita a tus alts (lista segun el apellido del main) y los marca al entrar.
-- /cm invite set Nombre Apellido, Nombre Apellido, ...  cambia la lista de esta cuenta.
-- ---------------------------------------------------------------------------
local DEFAULT_TEAMS = {
  Morthevan = { "Lucien Morthevan", "Malachar Morthevan", "Mordain Morthevan", "Aureon Morthevan" },
  Mordaine = { "Cassia Mordaine", "Morrigan Mordaine", "Lucien Mordaine" },
}
local function inviteList()
  if db().inviteList then return db().inviteList end
  local _, surname = UnitName("player")
  return DEFAULT_TEAMS[plain(surname) or ""] or {}
end

local function inGroupByName(full)
  local first = full:match("^(%S+)")
  for i = 1, 4 do
    local u = "party" .. i
    if UnitExists(u) then
      local n = plain(UnitName(u))
      if n and first and n:lower() == first:lower() then return true end
    end
  end
  return false
end

local function inviteTeam()
  local list = inviteList()
  if #list == 0 then msg("no characters to invite. Use |cffffd040/cm invite set Name Surname, Name Surname|r"); return end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  local sent = {}
  for _, name in ipairs(list) do
    if not inGroupByName(name) then
      pcall(invite, name)
      sent[#sent + 1] = name:match("^(%S+)")
    end
  end
  if #sent > 0 then
    msg("invited: " .. table.concat(sent, ", ") .. ". When they join, run |cffffd040/cm invite|r again to update the marks macro.")
    return
  end
  local ok, res, bound = buildMarksMacro()
  if ok then
    msg(bound and ("everyone is in the group. Press |cffffd040" .. MARKS_KEY .. "|r to mark your %d character(s)."):format(res)
      or ("macro |cffffd040%s|r updated for %d character(s), but no free bar slot for " .. MARKS_KEY .. ": put it on a bar (Esc > Macros > Character)."):format(MARKS_MACRO, res))
  else
    msg("|cffff4040marks macro: " .. tostring(res) .. "|r")
  end
end

function CentroDeMando_Invite(raw)
  local list = raw and raw:match("^%s*set%s+(.+)$")
  if list then
    local t = {}
    for name in list:gmatch("[^,]+") do
      name = name:gsub("^%s+", ""):gsub("%s+$", "")
      if name ~= "" then t[#t + 1] = name end
    end
    db().inviteList = (#t > 0) and t or nil
    msg("invite list: " .. table.concat(inviteList(), ", "))
    return
  end
  inviteTeam()
end

-- ---------------------------------------------------------------------------
-- Eventos
-- ---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON", "CHAT_MSG_SYSTEM",
    "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
    "UPDATE_INVENTORY_DURABILITY", "CHARACTER_POINTS_CHANGED", "PLAYER_REGEN_ENABLED", "UNIT_AURA" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    me = shortName(UnitName("player"))
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    buildBlockPatterns()
    if db().show then setShown(true) end
    send("R")
    scheduleSend(3, true)
    C_Timer.NewTicker(20, function() sendStatus(false) end)
  elseif event == "CHAT_MSG_ADDON" then
    onAddonMessage(...)
  elseif event == "CHAT_MSG_SYSTEM" then
    onSystemMessage(...)
  elseif event == "UNIT_AURA" then
    if ... == "player" then scheduleSend(1.5) end
  elseif event == "GROUP_ROSTER_UPDATE" then
    send("R")
    scheduleSend(2, true)
  else
    scheduleSend(1.5)
  end
end)

-- ---------------------------------------------------------------------------
-- /cm solo | multi: jugar un alt solo (con OneForAll y la guia RXP) o volver al multibox (sin ellos, menos RAM).
-- Cambia los addons solo de ESTE personaje, el perfil de graficos/sonido (Account Settings) y recarga.
-- En la cuenta del main (donde se ve el panel) OneForAll no se toca nunca: solo cambia el perfil.
-- ---------------------------------------------------------------------------
local SOLO_ADDONS = { "OneForAll", "RXPGuides" }

local function addonState(name, who)
  local f = (C_AddOns and C_AddOns.GetAddOnEnableState) or GetAddOnEnableState
  if not f then return nil end
  local ok, s = pcall(f, name, who)
  return ok and tonumber(s) or nil
end

-- activa/desactiva un addon solo para este personaje. En Forever el nombre lleva apellido:
-- se prueban las formas posibles y se usa la primera que el juego acepta.
local function setAddonForMe(name, on)
  local fn = on and ((C_AddOns and C_AddOns.EnableAddOn) or EnableAddOn) or ((C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn)
  if not fn then return false end
  local first, surname = UnitName("player")
  local tries = { first }
  if surname and surname ~= "" then tries[#tries + 1] = first .. "-" .. surname; tries[#tries + 1] = first .. " " .. surname end
  for _, who in ipairs(tries) do
    pcall(fn, name, who)
    local s = addonState(name, who)
    if (on and s and s > 0) or (not on and s == 0) then return true end
  end
  return false
end

local function isLoaded(name)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return f and f(name) and true or false
end

local function soloMulti(mode)
  local isMainAccount = db().show
  if not isMainAccount then
    for _, a in ipairs(SOLO_ADDONS) do setAddonForMe(a, mode == "solo") end
  end
  if AjustesPorCuenta_SetProfile then AjustesPorCuenta_SetProfile(mode) end
  db().pendingMode = (not isMainAccount) and mode or nil
  msg(mode == "solo" and "SOLO mode: OneForAll + RXP guides on for this character, reloading..."
    or "MULTI mode: OneForAll + RXP guides off for this character, reloading...")
  C_Timer.After(1, ReloadUI)
end

-- despues de recargar: comprobar que los addons quedaron como se pidio
local checkFrame = CreateFrame("Frame")
checkFrame:RegisterEvent("PLAYER_LOGIN")
checkFrame:SetScript("OnEvent", function()
  local mode = CentroDeMandoDB and CentroDeMandoDB.pendingMode
  if not mode then return end
  CentroDeMandoDB.pendingMode = nil
  C_Timer.After(5, function() -- justo al entrar el chat aun no esta listo y el mensaje se pierde
  local wrong = {}
  for _, a in ipairs(SOLO_ADDONS) do
    if isLoaded(a) ~= (mode == "solo") then wrong[#wrong + 1] = a end
  end
  if #wrong == 0 then
    msg(mode == "solo" and "|cff40ff40SOLO mode ready|r: OneForAll and RXP guides loaded. |cffffd040/cm multi|r when you play with all your clients again."
      or "|cff40a0ffMULTI mode ready|r: OneForAll and RXP guides unloaded, quests are auto accepted / turned in by Command Center.")
  else
    msg("|cffff4040could not change|r " .. table.concat(wrong, ", ") ..
      " for this character. Use the AddOns button on the character select screen.")
  end
  end)
end)

SLASH_CENTRODEMANDO1 = "/cm"
SLASH_CENTRODEMANDO2 = "/centro"
SlashCmdList.CENTRODEMANDO = function(arg)
  local raw = arg -- conserva mayusculas para /cm apellido
  arg = (arg or ""):lower():match("^%s*(.-)%s*$")
  if arg == "share" or arg == "compartir" then
    CentroDeMando_ShareNext()
  elseif arg:match("^party") then
    if CentroDeMando_PartyScale then CentroDeMando_PartyScale(tonumber(arg:match("^party%s+([%d%.]+)$"))) end
  elseif arg == "invite" or arg:match("^invite ") then
    if CentroDeMando_Invite then CentroDeMando_Invite((raw or ""):match("^%s*%S+%s*(.*)$")) end
  elseif arg == "border" then
    if CentroDeMando_Border then CentroDeMando_Border() end
  elseif arg == "ui" then
    if CentroDeMando_UI then CentroDeMando_UI() end
  elseif arg == "binds" or arg:match("^binds ") then
    if CentroDeMando_Binds then CentroDeMando_Binds(arg:match("^binds%s+(%a+)$")) end
  elseif arg == "solo" or arg == "multi" then
    if InCombatLockdown and InCombatLockdown() then msg("not in combat."); return end
    soloMulti(arg)
  elseif arg == "auto" then
    db().autoQuests = (db().autoQuests == false)
    msg("auto accept / turn in quests: " .. CentroDeMando_AutoQuestStatus())
  elseif arg == "debug" then
    msg(("me: %s  guid: %s  channel: %s"):format(tostring(me), tostring(myGUID()), tostring(channel())))
    msg("auto quests: " .. CentroDeMando_AutoQuestStatus())
    for _, p in ipairs(partyList()) do
      local m = p.m
      msg(("  %s (%s) guid=%s -> %s"):format(p.name, p.unit, tostring(plain(UnitGUID(p.unit))),
        m and (m.hasStatus and "status OK" or "no status") .. (m.hasQuests and ", quests OK" or ", no quests") or "NO DATA"))
    end
    msg("last messages received (sender | text):")
    if #debugLog == 0 then msg("  (none)") end
    for _, l in ipairs(debugLog) do msg("  " .. l) end
  elseif arg:match("^surname") or arg:match("^apellido") then
    local s = (raw or ""):match("^%s*%S+%s+(.-)%s*$")
    if s and s ~= "" then
      db().surname = (s == "-") and nil or s
      msg("showing characters with surname: " .. table.concat(surnameList(), ", ") .. ".")
    else
      msg("showing characters with surname: " .. table.concat(surnameList(), ", ") .. ".")
      msg("usage: /cm surname Mordaine, Morthevan  (comma separated; /cm surname - for the default list)")
    end
  elseif arg:match("^scale") or arg:match("^escala") then
    local s = tonumber(arg:match("^%S+%s+([%d%.]+)$"))
    if s and s >= 0.5 and s <= 3 then
      db().scale = s
      if panel then panel:SetScale(s) end
      msg("scale " .. s)
    else
      msg("usage: /cm scale 1.25  (0.5 to 3; now " .. (db().scale or 1.25) .. ")")
    end
  elseif arg == "reset" then
    db().pos = nil
    if panel then panel:ClearAllPoints(); panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 140, -140) end
  else
    CentroDeMando_Toggle()
    msg(db().show and "panel shown on this account." or "panel hidden on this account.")
  end
end
