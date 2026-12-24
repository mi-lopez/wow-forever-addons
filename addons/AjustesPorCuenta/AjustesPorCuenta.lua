-- AjustesPorCuenta: los 4 clientes comparten WTF\Config.wtf, asi que el ultimo cliente que se cierra
-- impone su sonido/graficos a todos. Este addon guarda esos ajustes en las SavedVariables de cada
-- CUENTA (que si son independientes) al salir, y los vuelve a aplicar al entrar.
--
-- Uso: cambia lo que quieras en el menu de opciones (o con /console) en cada cliente; al salir o
-- hacer /reload se guarda para esa cuenta. Comandos: /apc (ver estado), /apc guardar, /apc aplicar.

-- Ajustes que se gestionan por cuenta. Solo los que se aplican en caliente (sin reiniciar el juego).
local CVARS = {
  -- Sonido
  "Sound_EnableAllSound", "Sound_MasterVolume",
  -- FPS
  "maxFPS", "useMaxFPS", "maxFPSBk", "useMaxFPSBk",
  -- Graficos (los mismos controles del menu Opciones > Graficos)
  "renderScale",
  "graphicsTextureResolution", "graphicsShadowQuality", "graphicsLiquidDetail", "graphicsParticleDensity",
  "graphicsSSAO", "graphicsDepthEffects", "graphicsComputeEffects", "graphicsOutlineMode",
  "graphicsViewDistance", "graphicsEnvironmentDetail", "graphicsGroundClutter", "graphicsSpellDensity",
  "graphicsProjectedTextures",
}

-- Graficos en "low" de los alts (el sonido y los FPS no se tocan: cada cuenta conserva los suyos)
local LOW = {
  renderScale = "0.75",
  graphicsTextureResolution = "0", graphicsShadowQuality = "0", graphicsLiquidDetail = "0",
  graphicsParticleDensity = "0", graphicsSSAO = "0", graphicsDepthEffects = "0", graphicsComputeEffects = "0",
  graphicsOutlineMode = "1", graphicsViewDistance = "1", graphicsEnvironmentDetail = "1",
  graphicsGroundClutter = "0", graphicsSpellDensity = "0", graphicsProjectedTextures = "0",
}

local function msg(text) print("|cff33ccffAccount Settings:|r " .. text) end

local function get(name)
  local ok, v = pcall(GetCVar, name)
  if ok then return v end
end

local function apply()
  local db = AjustesPorCuentaDB
  if not db or not db.cvars then return 0 end
  local changed = 0
  for _, name in ipairs(CVARS) do
    local want = db.cvars[name]
    local cur = get(name)
    if want ~= nil and cur ~= nil and tostring(cur) ~= tostring(want) then
      if pcall(SetCVar, name, want) then changed = changed + 1 end
    end
  end
  return changed
end

-- Modo FPS de alt: con los 5 personajes jugando, los alts bajan sus FPS para que el PC vaya mas fluido.
-- Los FPS no influyen en lo que hace el personaje (hechizos, seguir, asistir): solo en lo fluida que se ve su ventana.
--   auto (por defecto): activo si estoy en un grupo de 5 y NO soy el lider (el main lidera)
--   on / off: siempre / nunca en esta cuenta
local ALT_FPS = { maxFPS = "60", useMaxFPS = "1", maxFPSBk = "30", useMaxFPSBk = "1" }
local perfActive = false

local function save()
  AjustesPorCuentaDB = AjustesPorCuentaDB or {}
  local db = AjustesPorCuentaDB
  db.cvars = db.cvars or {}
  for _, name in ipairs(CVARS) do
    -- con el modo FPS de alt activo no se guardan sus FPS bajos: se conservan los normales de la cuenta
    local v = get(name)
    if v ~= nil and not (perfActive and ALT_FPS[name]) then db.cvars[name] = tostring(v) end
  end
end

local function perfMode()
  return AjustesPorCuentaDB and AjustesPorCuentaDB.perf or "auto"
end

-- devuelve si debe estar activo y el motivo (para los mensajes)
local function perfWanted()
  local mode = perfMode()
  if mode == "on" then return true, "forced on with /apc fps on" end
  if mode == "off" then return false, "forced off with /apc fps off" end
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  local leader = UnitIsGroupLeader and UnitIsGroupLeader("player")
  if n < 5 then return false, ("auto: group of %d, needs 5"):format(n) end
  if leader then return false, "auto: you are the group leader (main)" end
  return true, "auto: group of 5 and you are not the leader"
end

local function updatePerf(always)
  local want, why = perfWanted()
  local db = AjustesPorCuentaDB and AjustesPorCuentaDB.cvars or {}
  if want ~= perfActive then
    if want then
      for name, v in pairs(ALT_FPS) do pcall(SetCVar, name, v) end
    else
      for name in pairs(ALT_FPS) do
        if db[name] then pcall(SetCVar, name, db[name]) end
      end
    end
    perfActive = want
  elseif not always then
    return
  end
  if perfActive then
    msg(("alt FPS mode |cff40ff40ON|r: 60 FPS focused / 30 in background (%s)."):format(why))
  else
    msg(("alt FPS mode |cffff8040OFF|r: %s FPS / %s in background (%s)."):format(db.maxFPS or "?", db.maxFPSBk or "?", why))
  end
end

-- Perfiles por cuenta: "multi" (jugando con los 5: graficos low, sin sonido) y "solo" (jugando con un solo cliente).
-- db.cvars siempre tiene los ajustes del perfil activo; al cambiar, se guardan en db.profiles[perfil] y se carga el otro.
-- La primera vez que se entra en "solo" se parte de los ajustes actuales con sonido y escala de render al 100%;
-- lo que cambies despues en el menu de opciones queda guardado en ese perfil.
local function copy(t) local c = {} for k, v in pairs(t or {}) do c[k] = v end return c end

local function profileName()
  return AjustesPorCuentaDB and AjustesPorCuentaDB.profile or "multi"
end

local function switchProfile(target)
  local current = profileName()
  if target == current then
    msg(("already on the %s profile."):format(target)); return
  end
  save()
  local db = AjustesPorCuentaDB
  db.profiles = db.profiles or {}
  db.profiles[current] = copy(db.cvars)
  local p = db.profiles[target]
  if not p then
    p = copy(db.cvars)
    if target == "solo" then
      p.Sound_EnableAllSound = "1"; p.renderScale = "1"
    else
      for name, v in pairs(LOW) do p[name] = v end
      p.Sound_EnableAllSound = "0"
    end
  end
  db.cvars = copy(p)
  db.profile = target
  apply()
  -- si el modo FPS de alt esta activo, sus FPS siguen mandando
  if perfActive then for name, v in pairs(ALT_FPS) do pcall(SetCVar, name, v) end end
  if target == "solo" then
    msg("|cff40ff40SOLO|r profile: sound and the graphics you set for playing alone. Change options freely, they are kept in this profile. |cffffd040/apc multi|r to go back.")
  else
    msg("|cff40a0ffMULTI|r profile: low graphics and the multibox settings of this account. |cffffd040/apc solo|r to play alone.")
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LOGOUT")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("PARTY_LEADER_CHANGED")
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    if AjustesPorCuentaDB and AjustesPorCuentaDB.cvars then
      local n = apply()
      if n > 0 then msg(n .. " setting(s) for this account applied.") end
    else
      save()
      msg("first time on this account: current settings saved.")
    end
    updatePerf() -- se aplica ya, sin mensaje
    -- los mensajes, unos segundos despues: justo al entrar el chat aun no esta listo y se pierden
    C_Timer.After(5, function()
      -- en solo se recuerda al entrar, para no volver a jugar con los 5 con graficos altos y sonido sin darse cuenta
      if profileName() == "solo" then msg("profile |cff40ff40SOLO|r (|cffffd040/apc multi|r or |cffffd040/cm multi|r when you play with all your clients again).") end
      updatePerf(true) -- al entrar siempre se dice en que estado queda
    end)
  elseif event == "PLAYER_LOGOUT" then
    save()
  else
    updatePerf()
  end
end)

SLASH_AJUSTESPORCUENTA1 = "/apc"
SlashCmdList.AJUSTESPORCUENTA = function(arg)
  arg = (arg or ""):lower():match("^%s*(.-)%s*$")
  if arg == "save" or arg == "guardar" then
    save(); msg("settings saved for this account.")
  elseif arg == "apply" or arg == "aplicar" then
    msg(apply() .. " setting(s) applied.")
  elseif arg == "low" then
    for name, v in pairs(LOW) do pcall(SetCVar, name, v) end
    save(); msg("low graphics applied and saved for this account (sound and FPS unchanged).")
  elseif arg == "dump" or arg == "report" then
    AjustesPorCuenta_Report(true)
  elseif arg == "solo" or arg == "multi" then
    switchProfile(arg)
  elseif arg == "fps" or arg:match("^fps ") then
    local mode = arg:match("^fps%s+(%a+)$")
    if mode == "auto" or mode == "on" or mode == "off" then
      AjustesPorCuentaDB = AjustesPorCuentaDB or {}
      AjustesPorCuentaDB.perf = (mode ~= "auto") and mode or nil
    elseif mode then
      msg("usage: /apc fps auto | on | off"); return
    end
    updatePerf(true)
  else
    local db = AjustesPorCuentaDB and AjustesPorCuentaDB.cvars or {}
    local snd = db.Sound_EnableAllSound == "1" and "ON" or "OFF"
    msg(("profile %s: sound %s, FPS %s / background %s, render scale %s, shadows %s, view distance %s"):format(
      profileName():upper(), snd, db.maxFPS or "?", db.maxFPSBk or "?", db.renderScale or "?",
      db.graphicsShadowQuality or "?", db.graphicsViewDistance or "?"))
    msg("/apc save  - saves the current settings for this account (also done on logout)")
    msg("/apc apply  - applies the saved settings again")
    msg("/apc low  - low graphics like the alts (sound and FPS unchanged)")
    msg("/apc solo | multi  - switch between your settings for playing alone / with all your clients")
    msg(("/apc fps auto|on|off  - alt FPS mode, 60 / 30 in background (now: %s, %s)"):format(
      perfMode(), perfActive and "active" or "not active"))
    msg("    auto = on when you are in a group of 5 and not the leader")
  end
end

-- para /cm solo | multi (Command Center cambia los addons y el perfil de una vez)
AjustesPorCuenta_SetProfile = switchProfile

-- ---------------------------------------------------------------------------
-- Informe para revisar fuera del juego: opciones cambiadas (CVars distintas del valor por defecto), barras de
-- acción y hechizos conocidos de cada personaje. Se guarda en AjustesPorCuentaDB.report[personaje] y el juego lo
-- escribe al disco al salir o con /reload (WTF\Account\<cuenta>\SavedVariables\AjustesPorCuenta.lua).
-- Se genera solo al entrar y con /apc dump.
-- ---------------------------------------------------------------------------
local function charKey()
  local first, surname = UnitName("player")
  return (surname and surname ~= "") and (first .. "-" .. surname) or first or "?"
end

-- opciones de interfaz/juego que interesan siempre (se guardan aunque esten en su valor por defecto)
local WATCH = {
  "enableMouseoverCast", "mouseoverCastModifier", "autoSelfCast", "ActionButtonUseKeyDown", "SpellQueueWindow",
  "autoLootDefault", "lootUnderMouse", "interactOnLeftClick", "autoInteract", "deselectOnClick", "assistAttack",
  "autoRangedCombat", "autoDismountFlying", "autoClearAFK", "autoQuestWatch", "instantQuestText",
  "SoftTargetEnemy", "SoftTargetFriend", "SoftTargetInteract", "SoftTargetNameplateEnemy", "SoftTargetIconEnemy",
  "showTargetOfTarget", "showTargetCastbar", "noBuffDebuffFilterOnTarget", "displaySpellActivationOverlays",
  "spellActivationOverlayOpacity", "countdownForCooldowns", "statusText", "statusTextDisplay",
  "lockActionBars", "alwaysShowActionBars", "nameplateShowEnemies", "nameplateShowFriends", "nameplateShowAll",
  "nameplateShowSelf", "ShowClassColorInNameplate", "useCompactPartyFrames", "raidFramesDisplayClassColor",
  "raidFramesDisplayAggroHighlight", "raidFramesHealthText", "raidOptionDisplayPets", "raidFramesDisplayOnlyDispellableDebuffs",
  "cameraDistanceMaxZoomFactor", "cameraSmoothStyle", "chatBubbles", "chatBubblesParty", "scriptErrors",
  "Sound_EnableErrorSpeech", "Sound_EnableAllSound", "maxFPS", "maxFPSBk", "renderScale", "combinedBags",
  "showTutorials", "profanityFilter", "UnitNameOwn", "UnitNameEnemyPlayerName", "UnitNameFriendlyPlayerName",
}

local function cvarReport()
  local out = {}
  local function add(name)
    local okV, v = pcall(GetCVar, name)
    if not okV or v == nil then return end
    local okD, d = pcall(GetCVarDefault, name)
    out[name] = tostring(v) .. ((okD and d ~= nil and tostring(d) ~= tostring(v)) and ("  (default " .. tostring(d) .. ")") or "")
  end
  for _, name in ipairs(WATCH) do add(name) end
  -- ademas, todas las que esten cambiadas, si el cliente permite listarlas
  local okAll, all = pcall(function() return C_Console and C_Console.GetAllCommands and C_Console.GetAllCommands() end)
  if okAll and type(all) == "table" then
    local cvarType = Enum and Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
    for _, c in ipairs(all) do
      local name = c.command
      if name and c.commandType == cvarType and not out[name] then
        local okV, v = pcall(GetCVar, name)
        local okD, d = pcall(GetCVarDefault, name)
        if okV and v ~= nil and okD and d ~= nil and tostring(v) ~= tostring(d) then
          out[name] = tostring(v) .. "  (default " .. tostring(d) .. ")"
        end
      end
    end
  else
    out["_note"] = "full CVar list not available on this client"
  end
  return out
end

local function actionReport()
  local out = {}
  for slot = 1, 120 do
    local kind, id = GetActionInfo(slot)
    if kind then
      local name
      if kind == "spell" then
        local getName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
        name = getName and getName(id)
      elseif kind == "macro" then
        name = GetMacroInfo(id)
      elseif kind == "item" then
        name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id))
      end
      out[slot] = ("%s: %s"):format(kind, tostring(name or id))
    end
  end
  return out
end

local function bindingReport()
  local out = {}
  for i = 1, (GetNumBindings and GetNumBindings() or 0) do
    local cmd, _, k1, k2 = GetBinding(i)
    if cmd and (k1 or k2) then out[cmd] = (k1 or "") .. (k2 and (" / " .. k2) or "") end
  end
  return out
end

-- libro de hechizos: API nueva (C_SpellBook) o la clasica, segun lo que tenga el cliente
local function spellReport()
  local out = {}
  local SB = C_SpellBook
  if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemName then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for line = 1, SB.GetNumSpellBookSkillLines() do
      local info = SB.GetSpellBookSkillLineInfo(line)
      if info then
        for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
          local name, sub = SB.GetSpellBookItemName(i, bank)
          if name then out[#out + 1] = ("%s: %s%s"):format(tostring(info.name), name, (sub and sub ~= "") and (" (" .. sub .. ")") or "") end
        end
      end
    end
  elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
    for tab = 1, GetNumSpellTabs() do
      local tabName, _, offset, num = GetSpellTabInfo(tab)
      for i = offset + 1, offset + num do
        local name, rank = GetSpellBookItemName(i, BOOKTYPE_SPELL or "spell")
        if name then out[#out + 1] = ("%s: %s%s"):format(tostring(tabName), name, (rank and rank ~= "") and (" (" .. rank .. ")") or "") end
      end
    end
  else
    out[1] = "no spellbook API found"
  end
  return out
end

local function macroReport()
  local out = {}
  if not GetNumMacros then return out end
  local nAcc, nChar = GetNumMacros()
  for i = 1, nAcc do local n, _, body = GetMacroInfo(i); if n then out["account: " .. n] = body end end
  for i = 121, 120 + (nChar or 0) do local n, _, body = GetMacroInfo(i); if n then out["char: " .. n] = body end end
  return out
end

function AjustesPorCuenta_Report(verbose)
  AjustesPorCuentaDB = AjustesPorCuentaDB or {}
  local db = AjustesPorCuentaDB
  db.report = db.report or {}
  local _, class = UnitClass("player")
  local r = {
    when = date("%Y-%m-%d %H:%M"),
    class = class, level = UnitLevel("player"),
  }
  local ok, res
  ok, res = pcall(cvarReport);    r.cvars    = ok and res or ("error: " .. tostring(res))
  ok, res = pcall(actionReport);  r.actions  = ok and res or ("error: " .. tostring(res))
  ok, res = pcall(bindingReport); r.bindings = ok and res or ("error: " .. tostring(res))
  ok, res = pcall(spellReport);   r.spells   = ok and res or ("error: " .. tostring(res))
  ok, res = pcall(macroReport);   r.macros   = ok and res or ("error: " .. tostring(res))
  db.report[charKey()] = r
  if verbose then msg("report saved for " .. charKey() .. " (written to disk on /reload or logout).") end
end

local reportFrame = CreateFrame("Frame")
reportFrame:RegisterEvent("PLAYER_LOGIN")
reportFrame:SetScript("OnEvent", function()
  C_Timer.After(10, function() pcall(AjustesPorCuenta_Report) end)
end)
