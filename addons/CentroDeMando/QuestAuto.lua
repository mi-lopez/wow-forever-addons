-- Aceptar y entregar quests automaticamente (lo que los alts usaban de OneForAll, para poder quitarlo de ellos).
-- Solo actua si OneForAll NO esta cargado: en el main, que lo mantiene, no hace nada.
-- Mantener Shift pulsado al hablar con el NPC lo desactiva en ese momento. /cm auto activa/desactiva.
--  - acepta cualquier quest que se abra (las que comparte el main y las de los NPC), incluidas las de escolta
--  - al hablar con un NPC: primero entrega las completas, luego toma las disponibles (no grises ni repetibles)
--  - entrega sola si no hay que elegir recompensa; con varias recompensas la eleccion queda para ti

local function oneForAllLoaded()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return f and f("OneForAll") and true or false
end

local function active()
  if oneForAllLoaded() then return false end
  if CentroDeMandoDB and CentroDeMandoDB.autoQuests == false then return false end
  return not (IsShiftKeyDown and IsShiftKeyDown())
end

-- quest repetible o entregada hace un momento: no se vuelve a elegir (evita bucles con el mismo NPC)
local recentTurnIn = {} -- [titulo] = GetTime()
local function repeatable(id)
  return id and C_QuestLog and C_QuestLog.IsRepeatableQuest and C_QuestLog.IsRepeatableQuest(id) or false
end
local function justTurnedIn(title)
  local t = title and recentTurnIn[title]
  return t and GetTime() - t < 60 or false
end

local function choicesInLog(id)
  if not (id and id > 0 and GetNumQuestLogChoices) then return 0 end
  local ok, n = pcall(GetNumQuestLogChoices, id, true)
  return ok and tonumber(n) or 0
end

local function questDetail()
  if active() and AcceptQuest then AcceptQuest() end
end

local function questProgress()
  if active() and IsQuestCompletable and IsQuestCompletable() and CompleteQuest then CompleteQuest() end
end

local function questComplete()
  if not active() or not GetQuestReward then return end
  local n = GetNumQuestChoices and GetNumQuestChoices() or 0
  local id = GetQuestID and GetQuestID() or 0
  if n > 1 or choicesInLog(id) > 1 then return end -- hay que elegir recompensa: manual
  local title = GetTitleText and GetTitleText()
  -- un instante despues: el numero de recompensas puede leerse a 0 demasiado pronto
  C_Timer.After(0.3, function()
    if not active() or not (QuestFrame and QuestFrame:IsShown()) then return end
    if (GetTitleText and GetTitleText()) ~= title or (GetQuestID and GetQuestID() or 0) ~= id then return end
    local now = GetNumQuestChoices and GetNumQuestChoices() or 0
    if now ~= n or now > 1 or choicesInLog(id) > 1 then return end
    if title then recentTurnIn[title] = GetTime() end
    GetQuestReward(now)
  end)
end

local function questGreeting()
  if not active() then return end
  for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
    local title, complete = GetActiveTitle(i)
    local id = GetActiveQuestID and GetActiveQuestID(i)
    if complete and not repeatable(id) and not justTurnedIn(title) then SelectActiveQuest(i); return end
  end
  for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
    local trivial, _, rep
    if GetAvailableQuestInfo then trivial, _, rep = GetAvailableQuestInfo(i) end
    if not rep and not trivial then SelectAvailableQuest(i); return end
  end
end

local function gossipShow()
  if not active() or not C_GossipInfo then return end
  for _, q in ipairs(C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}) do
    if q.isComplete and q.questID and not q.repeatable and (q.frequency or 0) == 0 and not repeatable(q.questID)
      and not justTurnedIn(q.title) then C_GossipInfo.SelectActiveQuest(q.questID); return end
  end
  for _, q in ipairs(C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}) do
    if q.questID and not q.repeatable and (q.frequency or 0) == 0 and not q.isTrivial then
      C_GossipInfo.SelectAvailableQuest(q.questID); return
    end
  end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_GREETING", "GOSSIP_SHOW",
  "QUEST_ACCEPT_CONFIRM" }) do f:RegisterEvent(e) end
f:SetScript("OnEvent", function(_, event)
  if event == "QUEST_DETAIL" then questDetail()
  elseif event == "QUEST_PROGRESS" then questProgress()
  elseif event == "QUEST_COMPLETE" then questComplete()
  elseif event == "QUEST_GREETING" then questGreeting()
  elseif event == "GOSSIP_SHOW" then gossipShow()
  elseif event == "QUEST_ACCEPT_CONFIRM" then
    -- escolta / evento iniciado por alguien del grupo
    if active() and ConfirmAcceptQuest then
      ConfirmAcceptQuest()
      if StaticPopup_Hide then StaticPopup_Hide("QUEST_ACCEPT") end
    end
  end
end)

-- para /cm auto y /cm debug
function CentroDeMando_AutoQuestStatus()
  if oneForAllLoaded() then return "off (OneForAll is loaded and handles quests here)" end
  if CentroDeMandoDB and CentroDeMandoDB.autoQuests == false then return "off (/cm auto to turn on)" end
  return "on (hold Shift while talking to an NPC to skip)"
end
