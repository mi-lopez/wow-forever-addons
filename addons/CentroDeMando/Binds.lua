-- /cm binds: el mismo mapa de teclas en todos los personajes ("cada tecla significa lo mismo").
-- Coloca hechizos y macros en las barras inferiores y derecha (no cambian con las formas del druida) y asigna
-- las teclas solo para ESTE personaje. Lo que no conoce todavia se salta: al aprender algo nuevo, /cm binds otra vez.
--   /cm binds        aplica (el main/pally solo con /cm binds force)
--   /cm binds undo   vuelve a como estaban barras y teclas antes del primer /cm binds
-- Macros: el dano lleva /assist al lider del grupo (se actualiza solo si cambia el grupo); control y curaciones
-- se lanzan sobre lo que haya bajo el raton, sin cambiar de objetivo.

local function msg(text) print("|cff33ccffCommand Center:|r " .. text) end
local function db() CentroDeMandoDB = CentroDeMandoDB or {}; return CentroDeMandoDB end
local function charKey()
  local first, surname = UnitName("player")
  return (surname and surname ~= "") and (first .. "-" .. surname) or first or "?"
end

-- tecla -> boton de barra. BR = barra inferior derecha (acciones 49-60), BL = inferior izquierda (61-72),
-- RB = derecha (25-36). Ninguna cambia con formas/estancias.
local SLOTS = {
  { key = "E", cmd = "MULTIACTIONBAR2BUTTON1", slot = 49 },
  { key = "R", cmd = "MULTIACTIONBAR2BUTTON2", slot = 50 },
  { key = "Q", cmd = "MULTIACTIONBAR2BUTTON3", slot = 51 },
  { key = "F", cmd = "MULTIACTIONBAR2BUTTON4", slot = 52 },
  { key = "1", cmd = "MULTIACTIONBAR2BUTTON5", slot = 53 },
  { key = "2", cmd = "MULTIACTIONBAR2BUTTON6", slot = 54 },
  { key = "3", cmd = "MULTIACTIONBAR2BUTTON7", slot = 55 },
  { key = "4", cmd = "MULTIACTIONBAR2BUTTON8", slot = 56 },
  { key = "5", cmd = "MULTIACTIONBAR2BUTTON9", slot = 57 },
  { key = "T", cmd = "MULTIACTIONBAR2BUTTON10", slot = 58 },
  { key = "G", cmd = "MULTIACTIONBAR2BUTTON11", slot = 59 },
  { key = "V", cmd = "MULTIACTIONBAR2BUTTON12", slot = 60 },
  { key = "C", cmd = "MULTIACTIONBAR1BUTTON1", slot = 61 },
  { key = "X", cmd = "MULTIACTIONBAR1BUTTON2", slot = 62 },
  { key = "Z", cmd = "MULTIACTIONBAR1BUTTON3", slot = 63 },
  { key = "S", cmd = "MULTIACTIONBAR1BUTTON4", slot = 64 },
  { key = "SHIFT-E", cmd = "MULTIACTIONBAR1BUTTON5", slot = 65 },
  { key = "SHIFT-R", cmd = "MULTIACTIONBAR1BUTTON6", slot = 66 },
  { key = "SHIFT-F", cmd = "MULTIACTIONBAR1BUTTON7", slot = 67 },
  { key = "SHIFT-Q", cmd = "MULTIACTIONBAR1BUTTON8", slot = 68 },
  { key = "SHIFT-G", cmd = "MULTIACTIONBAR1BUTTON9", slot = 69 },
  { key = "SHIFT-T", cmd = "MULTIACTIONBAR1BUTTON10", slot = 70 },
  { key = "SHIFT-V", cmd = "MULTIACTIONBAR1BUTTON11", slot = 71 },
  { key = "SHIFT-C", cmd = "MULTIACTIONBAR1BUTTON12", slot = 72 },
  { key = "SHIFT-X", cmd = "MULTIACTIONBAR3BUTTON1", slot = 25 },
  { key = "SHIFT-Z", cmd = "MULTIACTIONBAR3BUTTON2", slot = 26 },
  { key = "SHIFT-5", cmd = "MULTIACTIONBAR3BUTTON3", slot = 27 },
  { key = "`", cmd = "MULTIACTIONBAR3BUTTON4", slot = 28 },
  { key = "SHIFT-S", cmd = "MULTIACTIONBAR3BUTTON5", slot = 29 },
  { key = "SHIFT-1", cmd = "MULTIACTIONBAR3BUTTON6", slot = 30 },
  { key = "SHIFT-4", cmd = "MULTIACTIONBAR3BUTTON7", slot = 31 },
}

-- Tipos: dmg = /assist al lider + /cast (objetivo del tanque) | harm = sobre el enemigo bajo el raton |
-- help = sobre el amigo bajo el raton (o tu objetivo / tu) | dead = resucitar al amigo bajo el raton |
-- spell = hechizo directo | burst = hechizo + trinkets | pom = Presence of Mind + hechizo | pet = hechizo de mascota |
-- drink = comer/beber | potion = healthstone o pocion | follow = seguir al lider. "s" = lista por prioridad: se usa el primero que conozcas.
local LAYOUT = {
  MAGE = {
    ["SHIFT-T"] = { "spell", "Will of the Forsaken", "War Stomp", "Berserking", "Blood Fury", "Shadowmeld", "Stoneform", "Escape Artist", "Perception" },
    ["SHIFT-1"] = { "spell", "Cannibalize" },
    ["`"] = { "follow" },
    E = { "dmg", "Arcane Blast", "Fireball", "Frostbolt" },
    R = { "dmg", "Arcane Wrath", "Fire Blast" },
    Q = { "dmg", "Fire Blast" },
    F = { "dmg", "Arcane Missiles" },
    ["1"] = { "dmg", "Counterspell" },
    ["2"] = { "dmg", "Frostbolt" },
    ["3"] = { "spell", "Arcane Explosion" },
    ["4"] = { "spell", "Blizzard" },
    ["5"] = { "burst", "Arcane Power", "Combustion", "Icy Veins" },
    T = { "harm", "Polymorph" },
    G = { "help", "Remove Lesser Curse", "Remove Curse" },
    C = { "spell", "Ice Barrier", "Mana Shield" },
    X = { "spell", "Frost Nova" },
    Z = { "spell", "Evocation" },
    ["SHIFT-E"] = { "help", "Arcane Brilliance", "Arcane Intellect" },
    ["SHIFT-R"] = { "spell", "Mage Armor", "Ice Armor", "Frost Armor" },
    ["SHIFT-F"] = { "drink" },
    ["SHIFT-Q"] = { "potion" },
    ["SHIFT-4"] = { "spell", "Flamestrike" },
    ["SHIFT-X"] = { "spell", "Blink" },
    ["SHIFT-5"] = { "pom", "Presence of Mind", "Arcane Wrath" },
  },
  -- brujo de FUEGO (demonologia con sacrificio para potenciar el fuego): sin Corruption; Immolate es el DoT principal
  WARLOCK = {
    ["SHIFT-T"] = { "spell", "Will of the Forsaken", "War Stomp", "Berserking", "Blood Fury", "Shadowmeld", "Stoneform", "Escape Artist", "Perception" },
    ["SHIFT-1"] = { "spell", "Cannibalize" },
    ["`"] = { "follow" },
    E = { "dmg", "Incinerate", "Searing Pain" },
    R = { "dmg", "Shadow Bolt" },
    Q = { "dmg", "Immolate" },
    F = { "dmg", "Conflagrate" },
    ["1"] = { "pet", "Spell Lock" },
    ["2"] = { "dmg", "Bane of Agony", "Curse of Agony" },
    ["3"] = { "spell", "Hellfire" },
    ["4"] = { "spell", "Rain of Fire" },
    T = { "harm", "Fear" },
    S = { "dmg", "Soul Fire" }, -- remate: enemigo bajo el 35% (talento demonologia)
    ["SHIFT-S"] = { "harm", "Banish" },
    G = { "pet", "Devour Magic" },
    V = { "dmg", "Curse of the Elements" },
    C = { "dmg", "Death Coil" },
    X = { "spell", "Howl of Terror" },
    Z = { "spell", "Life Tap" },
    ["SHIFT-E"] = { "spell", "Demon Armor", "Demon Skin" },
    ["SHIFT-R"] = { "spell", "Summon Imp" },
    ["SHIFT-F"] = { "drink" },
    ["SHIFT-Q"] = { "potion" },
    ["SHIFT-4"] = { "spell", "Inferno" },
    ["SHIFT-V"] = { "dmg", "Curse of Weakness", "Curse of Tongues", "Curse of Recklessness" },
    ["SHIFT-C"] = { "dmg", "Drain Life" },
    ["SHIFT-Z"] = { "spell", "Create Healthstone" },
    ["SHIFT-5"] = { "spell", "Demonic Sacrifice" },
  },
  DRUID = {
    ["SHIFT-T"] = { "spell", "Will of the Forsaken", "War Stomp", "Berserking", "Blood Fury", "Shadowmeld", "Stoneform", "Escape Artist", "Perception" },
    ["SHIFT-1"] = { "spell", "Cannibalize" },
    ["`"] = { "follow" },
    E = { "dmg", "Wrath" },
    R = { "dmg", "Starfire" },
    Q = { "dmg", "Moonfire" },
    F = { "dmg", "Insect Swarm" },
    ["2"] = { "dmg", "Faerie Fire" },
    ["4"] = { "spell", "Hurricane" },
    T = { "harm", "Entangling Roots" },
    ["SHIFT-S"] = { "harm", "Hibernate" },
    G = { "help", "Remove Curse" },
    C = { "spell", "Barkskin" },
    X = { "spell", "Nature's Grasp" },
    Z = { "help", "Innervate" },
    ["SHIFT-E"] = { "help", "Gift of the Wild", "Mark of the Wild" },
    ["SHIFT-R"] = { "help", "Thorns" },
    ["SHIFT-F"] = { "drink" },
    ["SHIFT-Q"] = { "help", "Rejuvenation" },
    ["SHIFT-G"] = { "help", "Abolish Poison", "Cure Poison" },
    ["SHIFT-C"] = { "help", "Regrowth", "Healing Touch" },
    ["SHIFT-Z"] = { "dead", "Rebirth", "Revive" },
  },
  PRIEST = {
    ["SHIFT-T"] = { "spell", "Will of the Forsaken", "War Stomp", "Berserking", "Blood Fury", "Shadowmeld", "Stoneform", "Escape Artist", "Perception" },
    ["SHIFT-1"] = { "spell", "Cannibalize" },
    ["`"] = { "follow" },
    E = { "help", "Greater Heal", "Heal", "Lesser Heal" },
    R = { "help", "Flash Heal" },
    Q = { "help", "Renew" },
    F = { "help", "Power Word: Shield" },
    ["1"] = { "dmg", "Smite" },
    ["2"] = { "dmg", "Mind Blast" },
    ["3"] = { "spell", "Holy Nova" },
    ["4"] = { "spell", "Prayer of Healing" },
    ["5"] = { "spell", "Inner Focus" },
    T = { "spell", "Psychic Scream" },
    S = { "dmg", "Shadow Word: Death" },
    ["SHIFT-S"] = { "harm", "Shackle Undead" },
    G = { "help", "Dispel Magic" },
    V = { "dmg", "Shadow Word: Pain" },
    C = { "spell", "Desperate Prayer" },
    X = { "spell", "Fade" },
    ["SHIFT-E"] = { "help", "Prayer of Fortitude", "Power Word: Fortitude" },
    ["SHIFT-R"] = { "spell", "Inner Fire" },
    ["SHIFT-F"] = { "drink" },
    ["SHIFT-Q"] = { "potion" },
    ["SHIFT-G"] = { "help", "Abolish Disease", "Cure Disease" },
    ["SHIFT-V"] = { "help", "Fear Ward" },
    ["SHIFT-C"] = { "help", "Penance", "Prayer of Mending", "Lesser Heal" },
    ["SHIFT-Z"] = { "dead", "Resurrection" },
    ["SHIFT-5"] = { "help", "Power Infusion" },
  },
  PALADIN = {
    ["SHIFT-T"] = { "spell", "Will of the Forsaken", "War Stomp", "Berserking", "Blood Fury", "Shadowmeld", "Stoneform", "Escape Artist", "Perception" },
    ["SHIFT-1"] = { "spell", "Cannibalize" },
    E = { "spell", "Holy Strike" },
    R = { "spell", "Judgement" },
    Q = { "spell", "Seal of Fury", "Seal of Righteousness" },
    F = { "spell", "Holy Shield" },
    ["1"] = { "spell", "Hammer of Justice" },
    ["2"] = { "spell", "Exorcism" },
    ["3"] = { "spell", "Consecration" },
    ["5"] = { "spell", "Swift Judgement" },
    S = { "spell", "Hammer of Wrath" },
    T = { "harm", "Repentance", "Turn Undead" },
    G = { "help", "Cleanse", "Purify" },
    C = { "spell", "Templar's Bulwark", "Divine Protection" },
    X = { "help", "Blessing of Protection" },
    Z = { "spell", "Lay on Hands" },
    ["SHIFT-E"] = { "help", "Blessing of Kings", "Blessing of Might", "Blessing of Wisdom" },
    ["SHIFT-R"] = { "spell", "Righteous Fury" },
    ["SHIFT-F"] = { "drink" },
    ["SHIFT-Q"] = { "potion" },
    ["SHIFT-V"] = { "spell", "Devotion Aura" },
    ["SHIFT-C"] = { "help", "Flash of Light", "Holy Light" },
    ["SHIFT-X"] = { "help", "Blessing of Freedom" },
    ["SHIFT-Z"] = { "dead", "Redemption" },
    ["SHIFT-5"] = { "spell", "Divine Shield" },
  },
}

-- ---------------------------------------------------------------------------
-- Hechizos conocidos (libro del personaje y de la mascota), por nombre sin rango
-- ---------------------------------------------------------------------------
local function knownSpells(petBook)
  local set = {}
  local SB = C_SpellBook
  local bank = Enum and Enum.SpellBookSpellBank and (petBook and Enum.SpellBookSpellBank.Pet or Enum.SpellBookSpellBank.Player)
  if SB and SB.GetSpellBookItemName and bank ~= nil then
    if petBook then
      local n = SB.HasPetSpells and SB.HasPetSpells() or 0
      for i = 1, (tonumber(n) or 0) do
        local name = SB.GetSpellBookItemName(i, bank)
        if name then set[name] = true end
      end
    elseif SB.GetNumSpellBookSkillLines then
      for line = 1, SB.GetNumSpellBookSkillLines() do
        local info = SB.GetSpellBookSkillLineInfo(line)
        if info then
          for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            local name = SB.GetSpellBookItemName(i, bank)
            if name then set[name] = true end
          end
        end
      end
    end
  elseif GetSpellBookItemName then
    local bookType = petBook and (BOOKTYPE_PET or "pet") or (BOOKTYPE_SPELL or "spell")
    local i = 1
    while true do
      local name = GetSpellBookItemName(i, bookType)
      if not name then break end
      set[name] = true; i = i + 1
    end
  end
  return set
end

-- ---------------------------------------------------------------------------
-- Bolsas: comida/bebida y healthstone/pocion para las macros de Shift+F y Shift+Q
-- ---------------------------------------------------------------------------
local function bagItems()
  local out = {}
  local C = C_Container
  local numSlots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
  local itemID = (C and C.GetContainerItemID) or GetContainerItemID
  if not (numSlots and itemID) then return out end
  for bag = 0, 4 do
    for slot = 1, (numSlots(bag) or 0) do
      local id = itemID(bag, slot)
      if id then
        local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id))
        local spell = (C_Item and C_Item.GetItemSpell and C_Item.GetItemSpell(id)) or (GetItemSpell and GetItemSpell(id))
        if name then out[#out + 1] = { id = id, name = name, spell = spell } end
      end
    end
  end
  return out
end

-- Shift+F: el pescado del +5% XP (Brilliant Smallfish -> Well Fed). Si no queda, comida/bebida normal.
local XP_FOOD = "Brilliant Smallfish"
local function drinkBody()
  local food, drink
  for _, it in ipairs(bagItems()) do
    if it.name == XP_FOOD then return "#showtooltip\n/use [nocombat] " .. XP_FOOD end
  end
  for _, it in ipairs(bagItems()) do
    local s = it.spell
    local conj = it.name:find("^Conjured") ~= nil
    if s == "Drink" or s == "Refreshment" then
      if not drink or (conj and not drink.conj) then drink = { name = it.name, conj = conj } end
    end
    if s == "Food" or s == "Refreshment" then
      if not food or (conj and not food.conj) then food = { name = it.name, conj = conj } end
    end
  end
  local lines = { "#showtooltip" }
  if drink then lines[#lines + 1] = "/use [nocombat] " .. drink.name end
  if food and (not drink or food.name ~= drink.name) then lines[#lines + 1] = "/use [nocombat] " .. food.name end
  if #lines == 1 then lines[#lines + 1] = "/run print('Command Center: no Brilliant Smallfish, food or drink in your bags')" end
  return table.concat(lines, "\n")
end

local function potionBody()
  local stone, potion
  for _, it in ipairs(bagItems()) do
    if it.name:find("Healthstone") then stone = stone or it.name end
    if it.name:find("Healing Potion") then potion = potion or it.name end
  end
  local lines = { "#showtooltip" }
  if stone then lines[#lines + 1] = "/use " .. stone end
  if potion then lines[#lines + 1] = "/use " .. potion end
  if #lines == 1 then lines[#lines + 1] = "/run print('Command Center: no healthstone or healing potion in your bags')" end
  return table.concat(lines, "\n")
end

-- ---------------------------------------------------------------------------
-- Lider del grupo para el /assist (nada si estas solo o si el lider eres tu)
-- ---------------------------------------------------------------------------
local function leaderName()
  if not (IsInGroup and IsInGroup()) then return nil end
  if UnitIsGroupLeader("player") then return nil end
  local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
  local n = (IsInRaid and IsInRaid()) and 40 or 4
  for i = 1, n do
    local u = prefix .. i
    if UnitExists(u) and UnitIsGroupLeader(u) then
      local first, surname = UnitName(u)
      if issecretvalue and (issecretvalue(first) or issecretvalue(surname)) then return nil end
      if first then return (surname and surname ~= "") and (first .. " " .. surname) or first end
    end
  end
end

-- ---------------------------------------------------------------------------
-- Texto de cada macro
-- ---------------------------------------------------------------------------
local function macroBody(kind, spell, extra, class)
  local leader = leaderName()
  local assist = leader and ("/assist " .. leader .. "\n") or ""
  if kind == "dmg" then
    local pet = (class == "WARLOCK") and "\n/petattack" or ""
    return "#showtooltip\n" .. assist .. "/cast " .. spell .. pet
  elseif kind == "harm" then
    return "#showtooltip\n/cast [@mouseover,harm,nodead][] " .. spell
  elseif kind == "help" then
    return "#showtooltip\n/cast [@mouseover,help,nodead][] " .. spell
  elseif kind == "dead" then
    return "#showtooltip\n/cast [@mouseover,help,dead][] " .. spell
  elseif kind == "burst" then
    return "#showtooltip " .. spell .. "\n/cast " .. spell .. "\n/use 13\n/use 14"
  elseif kind == "pom" then
    return "#showtooltip " .. extra .. "\n" .. assist .. "/cast " .. spell .. "\n/cast " .. extra
  elseif kind == "pet" then
    return "#showtooltip\n" .. assist .. "/cast " .. spell
  elseif kind == "follow" then
    -- seguir al lider por nombre (party1 no siempre es el main)
    return "/follow " .. (leader or "party1")
  elseif kind == "drink" then
    return drinkBody()
  elseif kind == "potion" then
    return potionBody()
  end
end

local function macroName(key) return "CM " .. key end

-- crea o actualiza una macro de personaje; devuelve false si no queda sitio
local function setMacro(name, body)
  if GetMacroIndexByName(name) > 0 then
    local _, _, old = GetMacroInfo(name)
    if old ~= body then EditMacro(name, nil, nil, body) end
    return true
  end
  local _, nChar = GetNumMacros()
  if nChar >= (MAX_CHARACTER_MACROS or 18) then return false end
  local ok = pcall(CreateMacro, name, "INV_MISC_QUESTIONMARK", body, true)
  return ok and GetMacroIndexByName(name) > 0
end

-- ---------------------------------------------------------------------------
-- Barras
-- ---------------------------------------------------------------------------
local function actionInfo(slot)
  local kind, id = GetActionInfo(slot)
  if not kind then return nil end
  local e = { kind = kind, id = id }
  if kind == "macro" then e.name = GetMacroInfo(id) end
  return e
end

local function placeOnCursor(e)
  ClearCursor()
  if not e then return false end
  if e.kind == "spell" then
    local what = e.id or e.label -- sin ID conocido, por nombre
    if not what then return false end
    if C_Spell and C_Spell.PickupSpell then pcall(C_Spell.PickupSpell, what) else pcall(PickupSpell, what) end
  elseif e.kind == "macro" then
    PickupMacro(e.name or e.id)
  elseif e.kind == "item" then
    if C_Item and C_Item.PickupItem then C_Item.PickupItem(e.id) else PickupItem(e.id) end
  else
    return false
  end
  return CursorHasSpell and (CursorHasSpell() or CursorHasMacro() or CursorHasItem()) or GetCursorInfo() ~= nil
end

local function putInSlot(slot, e)
  if placeOnCursor(e) then
    PlaceAction(slot)
  else
    -- vaciar el hueco
    PickupAction(slot)
  end
  ClearCursor()
end

local function sameAction(a, b)
  if not a or not b then return false end
  if a.kind ~= b.kind then return false end
  if a.kind == "macro" then return a.name == b.name end
  return a.id == b.id
end

-- Las barras que usamos tienen que estar activadas en Opciones > Barras de accion. NO se activan desde aqui:
-- tocar la configuracion de las barras de Blizzard desde un addon las "contamina" (taint) y en combate fallan
-- ("Interface action failed because of an AddOn"). Solo se avisa.
local function showBars()
  local missing = {}
  if MultiBarBottomLeft and not MultiBarBottomLeft:IsShown() then missing[#missing + 1] = "Bottom Left" end
  if MultiBarBottomRight and not MultiBarBottomRight:IsShown() then missing[#missing + 1] = "Bottom Right" end
  if MultiBarRight and not MultiBarRight:IsShown() then missing[#missing + 1] = "Right" end
  if #missing > 0 then
    msg("|cffffd040turn on these action bars|r in Options > Action Bars (the keys only work when they are on): "
      .. table.concat(missing, ", ") .. ".")
  end
end

-- ---------------------------------------------------------------------------
-- Aplicar / deshacer
-- ---------------------------------------------------------------------------
local function spellID(name)
  if C_Spell and C_Spell.GetSpellIDForSpellIdentifier then
    local ok, id = pcall(C_Spell.GetSpellIDForSpellIdentifier, name)
    if ok and id then return id end
  end
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, name)
    if ok and type(info) == "table" then return info.spellID end
  end
  if GetSpellInfo then return select(7, GetSpellInfo(name)) end
end

local function apply(force)
  if InCombatLockdown() then msg("not in combat."); return end
  local _, class = UnitClass("player")
  local layout = LAYOUT[class]
  if not layout then msg("no key layout for " .. tostring(class) .. " yet."); return end
  if class == "PALADIN" and not force then
    msg("this is your main (paladin): nothing changed. Use |cffffd040/cm binds force|r if you really want the layout here.")
    return
  end

  local known, petKnown = knownSpells(false), knownSpells(true)
  local key = charKey()
  db().binds = db().binds or {}
  local saved = db().binds[key]

  -- copia de seguridad la primera vez (barras 1-120 y teclas)
  if not saved or not saved.backup then
    local backup = { actions = {}, keys = {} }
    for slot = 1, 120 do backup.actions[slot] = actionInfo(slot) or false end
    for _, s in ipairs(SLOTS) do
      backup.keys[s.key] = GetBindingAction(s.key) or ""
      local k1, k2 = GetBindingKey(s.cmd)
      for _, k in ipairs({ k1, k2 }) do if k then backup.keys[k] = backup.keys[k] or s.cmd end end
    end
    saved = { backup = backup }
    db().binds[key] = saved
  end

  showBars()

  -- que va en cada hueco
  local wanted, skipped, macroFull = {}, {}, false
  for _, s in ipairs(SLOTS) do
    local def = layout[s.key]
    if def then
      local kind = def[1]
      local spell, extra
      if kind == "drink" or kind == "potion" or kind == "follow" then
        spell = kind
      elseif kind == "pom" then
        if known[def[2]] and known[def[3]] then spell, extra = def[2], def[3] end
      else
        for i = 2, #def do
          local n = def[i]
          if (kind == "pet" and petKnown[n]) or (kind ~= "pet" and known[n]) then spell = n; break end
        end
      end
      if not spell then
        skipped[#skipped + 1] = s.key .. "=" .. (kind == "pom" and (def[2] .. "+" .. def[3]) or def[2])
      elseif kind == "spell" then
        wanted[s.slot] = { kind = "spell", id = spellID(spell), label = spell }
      else
        local name = macroName(s.key)
        if setMacro(name, macroBody(kind, spell, extra, class)) then
          wanted[s.slot] = { kind = "macro", name = name, label = spell }
          saved.macros = saved.macros or {}
          saved.macros[s.key] = { kind = kind, spell = spell, extra = extra }
        else
          macroFull = true
        end
      end
    end
  end

  -- lo que habia en nuestros huecos y no vuelve a ponerse: se aparta a huecos libres (barra derecha 2 y principal)
  local displaced = {}
  for _, s in ipairs(SLOTS) do
    local cur = actionInfo(s.slot)
    if cur and not (cur.kind == "macro" and cur.name and cur.name:find("^CM ")) then
      local keep = false
      for _, w in pairs(wanted) do
        if sameAction(cur, w) or (cur.kind == "spell" and w.kind == "spell" and w.id and cur.id == w.id) then keep = true end
      end
      if not keep then displaced[#displaced + 1] = cur end
    end
  end

  for _, s in ipairs(SLOTS) do putInSlot(s.slot, wanted[s.slot]) end

  local free = {}
  for slot = 37, 48 do if not GetActionInfo(slot) then free[#free + 1] = slot end end
  for slot = 28, 36 do if not GetActionInfo(slot) then free[#free + 1] = slot end end
  for slot = 1, 12 do if not GetActionInfo(slot) then free[#free + 1] = slot end end
  local lost = 0
  for _, e in ipairs(displaced) do
    local slot = table.remove(free, 1)
    if slot then putInSlot(slot, e) else lost = lost + 1 end
  end

  -- teclas: solo para este personaje
  for _, s in ipairs(SLOTS) do
    local k1, k2 = GetBindingKey(s.cmd)
    for _, k in ipairs({ k1, k2 }) do if k and k ~= s.key then SetBinding(k) end end
    -- todas las teclas del mapa van a su boton aunque esta clase aun no tenga nada ahi: asi no hacen cosas
    -- viejas (V mostraba placas de nombre, Z envainaba...) y en cuanto aprendas el hechizo ya funciona
    SetBinding(s.key, s.cmd)
  end
  SaveBindings(2) -- 2 = teclas de este personaje

  saved.applied = true
  local placed = 0
  for _ in pairs(wanted) do placed = placed + 1 end
  msg(("|cff40ff40key layout applied|r for %s: %d actions placed, %d moved to free slots."):format(class, placed, #displaced - lost))
  if #skipped > 0 then msg("|cff888888not known yet (run /cm binds again when you learn them):|r " .. table.concat(skipped, ", ")) end
  if lost > 0 then msg("|cffffd040" .. lost .. " old action(s) did not fit anywhere and were removed from the bars (|cffffd040/cm binds undo|r restores them).") end
  if macroFull then msg("|cffff4040character macro list is full|r: delete some character macros and run /cm binds again.") end
  local leader = leaderName()
  msg(leader and ("damage keys assist |cffffd040" .. leader .. "|r (updated automatically when the group changes).")
    or "not in a group (or you are the leader): damage keys cast on your own target.")
end

local function undo()
  if InCombatLockdown() then msg("not in combat."); return end
  local saved = db().binds and db().binds[charKey()]
  if not saved or not saved.backup then msg("nothing to undo for this character."); return end
  local b = saved.backup
  for slot = 1, 120 do
    local e = b.actions[slot]
    local cur = actionInfo(slot)
    if not sameAction(cur, e or nil) then putInSlot(slot, e or nil) end
  end
  for k, cmd in pairs(b.keys) do
    if cmd == "" then SetBinding(k) else SetBinding(k, cmd) end
  end
  SaveBindings(2)
  for _, s in ipairs(SLOTS) do
    local name = macroName(s.key)
    if GetMacroIndexByName(name) > 0 then DeleteMacro(name) end
  end
  db().binds[charKey()] = nil
  msg("bars, keys and macros restored to how they were before /cm binds.")
end

-- ---------------------------------------------------------------------------
-- Mantener las macros al dia: lider del grupo (/assist) y comida/pociones de las bolsas
-- ---------------------------------------------------------------------------
local pending = false
local function refreshMacros()
  local saved = db().binds and db().binds[charKey()]
  if not saved or not saved.applied or not saved.macros then return end
  if InCombatLockdown() then pending = true; return end
  pending = false
  local _, class = UnitClass("player")
  for k, m in pairs(saved.macros) do
    local name = macroName(k)
    if GetMacroIndexByName(name) > 0 then
      local body = macroBody(m.kind, m.spell, m.extra, class)
      local _, _, old = GetMacroInfo(name)
      if body and body ~= old then EditMacro(name, nil, nil, body) end
    end
  end
end

local bagTimer
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("PARTY_LEADER_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_ENABLED" then
    if pending then refreshMacros() end
  elseif event == "BAG_UPDATE_DELAYED" then
    if bagTimer then return end
    bagTimer = true
    C_Timer.After(2, function() bagTimer = nil; refreshMacros() end)
  elseif event == "PLAYER_LOGIN" then
    C_Timer.After(3, refreshMacros)
  else
    C_Timer.After(1, refreshMacros)
  end
end)

function CentroDeMando_Binds(arg)
  if arg == "undo" then undo() else apply(arg == "force") end
end

-- ---------------------------------------------------------------------------
-- /cm ui: interfaz limpia en los alts. Todo invisible (transparente y sin raton) salvo los retratos (tu, objetivo,
-- objetivo del objetivo, grupo, mascota), las barras de lanzamiento, los buffs y el Cooldown Manager (y el minimapa en el main). Nada se oculta de verdad
-- (Hide): asi las teclas siguen funcionando y no se "contaminan" las barras de Blizzard. El chat reaparece mientras
-- escribes. Activo por defecto en todas las cuentas menos la del main (donde se ve el panel); /cm ui alterna.
-- ---------------------------------------------------------------------------
local HIDE = {
  -- barras de accion y su decorado
  "MainMenuBar", "MainActionBar", "MainMenuBarArtFrame", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
  "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "StanceBarFrame", "PetActionBar",
  "PetActionBarFrame", "PossessBar", "PossessBarFrame", "MainMenuBarVehicleLeaveButton",
  -- menu, bolsas, experiencia
  "MicroMenu", "MicroMenuContainer", "MicroButtonAndBagsBar", "BagsBar", "MainMenuBarBackpackButton",
  "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "KeyRingButton",
  "StatusTrackingBarManager", "MainMenuExpBar", "MainMenuBarMaxLevelBar", "ReputationWatchBar",
  -- quests y avisos (el minimapa, los buffs/debuffs y los encantamientos temporales se ven siempre)
  "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame",
  "DurabilityFrame", "GameTimeFrame", "TimeManagerClockButton",
  -- chat
  "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton",
}
-- tu retrato y el de la mascota: ocultos en los alts (en el main se ven siempre); el objetivo y el objetivo del
-- objetivo se ven en todos
local ALT_ONLY = { PlayerFrame = true, PetFrame = true }
for name in pairs(ALT_ONLY) do HIDE[#HIDE + 1] = name end
for i = 1, 10 do
  HIDE[#HIDE + 1] = "ChatFrame" .. i; HIDE[#HIDE + 1] = "ChatFrame" .. i .. "Tab"
  HIDE[#HIDE + 1] = "ChatFrame" .. i .. "EditBox"
end

-- el minimapa se dibuja aparte y no respeta la transparencia: como no es protegido, se oculta de verdad.
-- Solo en los alts: en el main se ve siempre, aunque tenga la interfaz limpia.
local HARD_HIDE = { "MinimapCluster", "Minimap" }

local uiHidden = false
local hooked = {}
local mouseOff = {}   -- [frame] = true: le quitamos el raton (se le devuelve al mostrar)
local typing = false  -- escribiendo en el chat: el chat se ve

-- el main es el que juega con OneForAll (los alts en modo multi no lo cargan; en modo solo si, y entonces tampoco
-- se limpia la interfaz). No se usa "panel visible": al ocultar el panel con /cm el main pasaria a tratarse como alt.
local function isMainAccount()
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return (loaded and loaded("OneForAll")) and true or false
end
local function wantHidden()
  local v = db().cleanUI
  if v == nil then return not isMainAccount() end
  return v
end

local function alphaFor(name)
  if not uiHidden then return 1 end
  if ALT_ONLY[name] and isMainAccount() then return 1 end
  if typing and name:find("^ChatFrame") then return 1 end
  return 0
end

local function setMouse(frame, off)
  if InCombatLockdown() then return end
  local function walk(f)
    if off then
      if f.IsMouseEnabled and f:IsMouseEnabled() then
        if pcall(f.EnableMouse, f, false) then mouseOff[f] = true end
      end
    elseif mouseOff[f] then
      pcall(f.EnableMouse, f, true); mouseOff[f] = nil
    end
    for _, child in ipairs({ f:GetChildren() }) do walk(child) end
  end
  walk(frame)
end

-- marcos de grupo: pequenos en los DPS (para ver maldiciones y vida de un vistazo), grandes en el healer
local PARTY = { "PartyFrame", "CompactPartyFrame" }
for i = 1, 4 do PARTY[#PARTY + 1] = "PartyMemberFrame" .. i end
-- tamano de los marcos de grupo: /cm party N lo fija para esta cuenta; si no, 100% en el main y, con la interfaz
-- limpia, 120% en el healer y 80% en los DPS. nil = no tocar (asi no se pisa lo que ajustes a mano)
local partyScaled = false
local function partyScale()
  if db().partyScale then return db().partyScale end
  if isMainAccount() then return 1 end
  if not uiHidden then return partyScaled and 1 or nil end
  local _, class = UnitClass("player")
  return class == "PRIEST" and 1.2 or 0.8
end
local function scaleParty()
  if InCombatLockdown() then return end -- la escala de los marcos solo se puede cambiar fuera de combate
  local s = partyScale()
  if not s then return end
  partyScaled = (s ~= 1)
  for _, name in ipairs(PARTY) do
    local f = _G[name]
    -- PartyMemberFrameN se escala solo si no esta dentro del contenedor PartyFrame (si no, se escalaria dos veces)
    if f and f.SetScale and not (name:find("^PartyMemberFrame") and _G.PartyFrame) then pcall(f.SetScale, f, s) end
  end
end

local function applyUI()
  scaleParty()
  for _, name in ipairs(HARD_HIDE) do
    local f = _G[name]
    if f and not (f.IsProtected and f:IsProtected()) then
      if not hooked[f] then
        hooked[f] = true
        f:HookScript("OnShow", function(self) if uiHidden and not isMainAccount() then self:Hide() end end)
      end
      if uiHidden and not isMainAccount() then f:Hide() else f:Show() end
    end
  end
  for _, name in ipairs(HIDE) do
    local f = _G[name]
    if f and f.SetAlpha then
      if not hooked[f] then
        hooked[f] = true
        -- si Blizzard le vuelve a subir la opacidad (al mostrarse, al cambiar de barra...), se baja otra vez
        hooksecurefunc(f, "SetAlpha", function(self, a)
          local want = alphaFor(name)
          if a ~= want then self:SetAlpha(want) end
        end)
        if f.HookScript then f:HookScript("OnShow", function(self) self:SetAlpha(alphaFor(name)) end) end
      end
      f:SetAlpha(alphaFor(name))
      if not name:find("^ChatFrame%d+$") then setMouse(f, uiHidden) end
    end
  end
end

local placeCastBarRef, placeTargetRef -- se definen mas abajo (barra de lanzamiento, retrato del objetivo)
local function setUI(hidden, quiet)
  uiHidden = hidden
  applyUI()
  if placeCastBarRef then placeCastBarRef() end
  if placeTargetRef then placeTargetRef() end
  if InCombatLockdown() then
    msg("in combat: the mouse on hidden bars changes after combat.")
  end
  if not quiet then
    msg(hidden and "clean UI |cff40ff40ON|r: only target portraits, party frames, cast bars, buffs and the Cooldown Manager are shown (your portrait and minimap stay on your main). |cffffd040/cm ui|r to show everything."
      or "clean UI |cffff8040OFF|r: everything shown. |cffffd040/cm ui|r to hide it again.")
  end
end

-- el chat se ve mientras escribes (si no, escribirias a ciegas)
local function hookEditBox()
  for i = 1, 10 do
    local eb = _G["ChatFrame" .. i .. "EditBox"]
    if eb and not hooked[eb] then
      hooked[eb] = true
      eb:HookScript("OnEditFocusGained", function() typing = true; if uiHidden then applyUI() end end)
      eb:HookScript("OnEditFocusLost", function() typing = false; if uiHidden then applyUI() end end)
    end
  end
end

local uiFrame = CreateFrame("Frame")
uiFrame:RegisterEvent("PLAYER_LOGIN")
uiFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
uiFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
uiFrame:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    hookEditBox()
    -- retratos con el icono de clase (opcion de Forever "Replace My / Other Frame Portrait"): se marcan una vez por
    -- cuenta; si luego los desmarcas en Opciones, se respeta
    if not db().portraitsSet then
      pcall(SetCVar, "ReplaceMyPlayerPortrait", "1")
      pcall(SetCVar, "ReplaceOtherPlayerPortraits", "1")
      db().portraitsSet = true
    end
    C_Timer.After(2, function() setUI(wantHidden(), true) end)
  elseif uiHidden then
    -- tras combate (raton) o al cambiar de zona (Blizzard recoloca cosas)
    C_Timer.After(1, applyUI)
  end
end)

function CentroDeMando_PartyScale(v)
  if v and v >= 0.5 and v <= 2 then
    db().partyScale = v
    msg(("party frames at %d%% on this account."):format(v * 100 + 0.5))
  elseif v == 0 then
    db().partyScale = nil
    msg("party frames back to the automatic size (100% main, 120% healer / 80% DPS with clean UI).")
  else
    msg("usage: /cm party 1.25  (0.5 to 2; /cm party 0 = automatic)")
    return
  end
  scaleParty()
end

function CentroDeMando_UI()
  db().cleanUI = not uiHidden
  setUI(db().cleanUI)
end

-- ---------------------------------------------------------------------------
-- Barra de lanzamiento: del color de la clase en todos los personajes; en los alts con la interfaz limpia,
-- ademas, mas abajo y mas grande.
-- No es un marco protegido: se puede mover sin riesgo. Blizzard la recoloca a veces (al cambiar barras, al
-- entrar en el mundo...), asi que se vuelve a colocar despues y al empezar cada lanzamiento.
-- ---------------------------------------------------------------------------
local CASTBAR_SCALE, CASTBAR_Y = 1.4, 70
local castOrig -- { scale, points } originales, para devolverla a su sitio al mostrar la interfaz
local function castBar() return _G.PlayerCastingBarFrame or _G.CastingBarFrame end

local function castBarActive() return uiHidden and not isMainAccount() end

local placing = false
local function placeCastBar()
  local bar = castBar()
  if not bar or placing then return end
  placing = true
  if castBarActive() then
    if not castOrig then
      castOrig = { scale = bar:GetScale(), points = {} }
      for i = 1, bar:GetNumPoints() do castOrig.points[i] = { bar:GetPoint(i) } end
    end
    bar:SetScale(CASTBAR_SCALE)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, CASTBAR_Y / CASTBAR_SCALE)
  elseif castOrig then
    bar:SetScale(castOrig.scale or 1)
    bar:ClearAllPoints()
    for _, pt in ipairs(castOrig.points) do bar:SetPoint(unpack(pt)) end
    castOrig = nil
  end
  placing = false
end

local coloring = false
local function classColorBar(bar)
  if coloring then return end
  local _, class = UnitClass("player")
  local c = class and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
  if c then
    coloring = true
    -- textura lisa: la de Blizzard ya viene amarilla y al tenirla el color de clase saldria apagado
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(c.r, c.g, c.b)
    coloring = false
  end
end

local castHooked = false
local function hookCastBar()
  local bar = castBar()
  if not bar or castHooked then return end
  castHooked = true
  bar:HookScript("OnEvent", function(self, event, unit)
    if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START"
      or event == "UNIT_SPELLCAST_DELAYED" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
      classColorBar(self) -- el color de clase se aplica siempre (main, alts, solo o multi)
      if not castBarActive() then return end
      local p, rel, rp, x, y = self:GetPoint(1)
      if rel ~= UIParent or p ~= "BOTTOM" or math.abs((y or 0) - CASTBAR_Y / CASTBAR_SCALE) > 1 then placeCastBar() end
    end
  end)
  -- si Blizzard la mueve (barras de accion, modo edicion), se vuelve a poner en su sitio
  if UIParent_ManageFramePositions then hooksecurefunc("UIParent_ManageFramePositions", function() if castBarActive() then placeCastBar() end end) end
  -- en el mismo instante (no al fotograma siguiente): si no, al spamear se ve un parpadeo de la barra en su sitio original
  hooksecurefunc(bar, "SetPoint", function() if castBarActive() and not placing then placeCastBar() end end)
  -- si Blizzard le vuelve a poner su textura/color mientras lanzas (pasa al spamear), se reaplica el color de clase;
  -- cuando falla o te interrumpen (ya no esta lanzando) se respeta su rojo
  local function recolor(self)
    if coloring then return end
    if self.casting or self.channeling then classColorBar(self) end
  end
  hooksecurefunc(bar, "SetStatusBarColor", recolor)
  hooksecurefunc(bar, "SetStatusBarTexture", recolor)
end

placeCastBarRef = placeCastBar
local castFrame = CreateFrame("Frame")
castFrame:RegisterEvent("PLAYER_LOGIN")
castFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
castFrame:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then hookCastBar() end
  C_Timer.After(3, placeCastBar) -- despues de que la interfaz limpia se aplique (2 s) y Blizzard coloque lo suyo
end)

-- ---------------------------------------------------------------------------
-- Retrato del objetivo de los alts con la interfaz limpia: arriba al centro (es lo unico que queda arriba).
-- El objetivo del objetivo y la barra de lanzamiento del objetivo van pegados a el y se mueven solos.
-- Es un marco protegido: solo se mueve fuera de combate (si hace falta en combate, se hace al terminar).
-- ---------------------------------------------------------------------------
local TARGET_Y = -30
local targetOrig
local targetPending, placingTarget = false, false

local function placeTarget()
  local f = _G.TargetFrame
  if not f or placingTarget then return end
  if InCombatLockdown() then targetPending = true; return end
  targetPending = false
  placingTarget = true
  if uiHidden and not isMainAccount() then
    if not targetOrig then
      targetOrig = {}
      for i = 1, f:GetNumPoints() do targetOrig[i] = { f:GetPoint(i) } end
    end
    pcall(function()
      f:ClearAllPoints()
      f:SetPoint("TOP", UIParent, "TOP", 0, TARGET_Y)
    end)
  elseif targetOrig then
    pcall(function()
      f:ClearAllPoints()
      for _, pt in ipairs(targetOrig) do f:SetPoint(unpack(pt)) end
    end)
    targetOrig = nil
  end
  placingTarget = false
end

placeTargetRef = placeTarget
local targetFrame = CreateFrame("Frame")
targetFrame:RegisterEvent("PLAYER_LOGIN")
targetFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
targetFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
targetFrame:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" and _G.TargetFrame then
    -- si Blizzard lo recoloca (modo edicion, cambio de interfaz), se vuelve a poner arriba
    hooksecurefunc(_G.TargetFrame, "SetPoint", function()
      if uiHidden and not isMainAccount() and not placingTarget then C_Timer.After(0, placeTarget) end
    end)
  end
  if event == "PLAYER_REGEN_ENABLED" then
    if targetPending then placeTarget() end
  else
    C_Timer.After(3, placeTarget)
  end
end)

-- ---------------------------------------------------------------------------
-- Borde del color de la clase alrededor de la pantalla (y el nombre de la clase en una esquina), para saber de un
-- vistazo que ventana es cada personaje. 4 texturas, sin raton: no molesta ni cuesta rendimiento. /cm border alterna.
-- ---------------------------------------------------------------------------
local BORDER = 4
local borderFrame
local function updateBorder()
  local on = db().classBorder ~= false
  if not on then if borderFrame then borderFrame:Hide() end return end
  local _, class = UnitClass("player")
  local c = class and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
  if not c then return end
  if not borderFrame then
    borderFrame = CreateFrame("Frame", nil, UIParent)
    borderFrame:SetAllPoints(UIParent)
    borderFrame:SetFrameStrata("TOOLTIP")
    borderFrame:EnableMouse(false)
    local function edge(p1, p2, w, h)
      local t = borderFrame:CreateTexture(nil, "OVERLAY")
      t:SetPoint(p1); t:SetPoint(p2)
      if w then t:SetWidth(w) else t:SetHeight(h) end
      return t
    end
    borderFrame.edges = {
      edge("TOPLEFT", "TOPRIGHT", nil, BORDER), edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, BORDER),
      edge("TOPLEFT", "BOTTOMLEFT", BORDER), edge("TOPRIGHT", "BOTTOMRIGHT", BORDER),
    }
    borderFrame.label = borderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    borderFrame.label:SetPoint("TOPLEFT", BORDER + 4, -(BORDER + 3))
  end
  for _, t in ipairs(borderFrame.edges) do t:SetColorTexture(c.r, c.g, c.b, 0.9) end
  local className = UnitClass("player")
  borderFrame.label:SetText(className or class)
  borderFrame.label:SetTextColor(c.r, c.g, c.b)
  borderFrame:Show()
end

local borderEv = CreateFrame("Frame")
borderEv:RegisterEvent("PLAYER_LOGIN")
borderEv:SetScript("OnEvent", function() updateBorder() end)

function CentroDeMando_Border()
  db().classBorder = (db().classBorder == false)
  updateBorder()
  msg(db().classBorder ~= false and "class border ON." or "class border OFF.")
end
