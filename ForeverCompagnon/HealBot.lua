local _, root = ...

-- HealBot Continued habillé par ForeverCompagnon, avec les fonctions d'HealBot lui-même (aucun fichier d'HealBot n'est
-- modifié ni copié) : skins « Forever Moderne » (seul et groupe) et « Forever Moderne Raid », vie perdue sur les barres,
-- protection de la prédiction des soins, relevé des réglages. Depuis le 28/11/2026, ForeverCompagnon ne touche plus du
-- tout aux sorts affectés aux clics (demande du joueur) : seule l'apparence change.

local HB = {}
root.HealBot = HB

local FR = root.FR
local T = FR and {
  notLoaded = "HealBot n'est pas chargé : active-le dans l'onglet Addons (puis /reload).",
  combat = "En combat : réessaie à la fin du combat.",
  skinFail = "Skins HealBot : import impossible (%s skin introuvable).",
  noBackup = "HealBot : aucune sauvegarde à remettre.",
  deficitOn = "HealBot : vie manquante affichée en rouge sur les barres.", deficitOff = "HealBot : vie manquante masquée.",
  button = "Configurer HealBot", buttonTip = "Installe les skins « Forever Moderne » (groupe et raid). Les sorts de tes clics ne changent pas. Annuler : /fp healbot annuler",
  modernDone = "HealBot : skins « Forever Moderne » (seul et groupe) et « Forever Moderne Raid » installés, style %s (clics inchangés). Pour les partager : HealBot, Partager, Exporter le skin. Annuler : /fp healbot annuler",
  modernUndone = "HealBot : skins d'avant remis (les skins « Forever Moderne » restent dans la liste d'HealBot).",
  chooseTitle = "Skin HealBot : choisis ton style", chooseNote = "Apparence seulement : les sorts de tes clics ne changent pas.",
  styleA = "A — Liste moderne", styleAD = "une ligne par joueur, débuffs à gauche, buffs à droite",
  styleB = "B — Cartes en ligne", styleBD = "cartes côte à côte, à poser sous ton personnage",
  styleC = "C — Barres fines", styleCD = "le plus épuré : barres fines, petites icônes", current = "(actuel)",
} or {
  notLoaded = "HealBot is not loaded: enable it in the Addons tab (then /reload).",
  combat = "In combat: try again after the fight.",
  skinFail = "HealBot skins: import failed (%s skin not found).",
  noBackup = "HealBot: no backup to restore.",
  deficitOn = "HealBot: missing health shown in red on the bars.", deficitOff = "HealBot: missing health hidden.",
  button = "Set up HealBot", buttonTip = "Installs the \"Forever Moderne\" skins (party and raid). Your click spells don't change. Undo: /fp healbot annuler",
  modernDone = "HealBot: \"Forever Moderne\" (solo and party) and \"Forever Moderne Raid\" skins installed, style %s (clicks unchanged). To share them: HealBot, Share, Export skin. Undo: /fp healbot annuler",
  modernUndone = "HealBot: previous skins restored (the \"Forever Moderne\" skins stay in HealBot's list).",
  chooseTitle = "HealBot skin: pick your style", chooseNote = "Look only: your click spells don't change.",
  styleA = "A — Modern list", styleAD = "one row per player, debuffs left, buffs right",
  styleB = "B — Cards in a row", styleBD = "cards side by side, to place under your character",
  styleC = "C — Thin bars", styleCD = "the cleanest: thin bars, small icons", current = "(current)",
}
HB.T = T

function HB.Available()
  return type(_G.HealBot_Share_SkinLoad) == "function" and type(_G.HealBot_Config) == "table"
end

local function Copy(t)
  if type(t) ~= "table" then return t end
  local c = {}
  for k, v in pairs(t) do c[k] = Copy(v) end
  return c
end

local function Store()
  root.db.healbot = root.db.healbot or {}
  local key = (UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "")
  root.db.healbot[key] = root.db.healbot[key] or {}
  return root.db.healbot[key]
end
HB.Store = Store

-- Skin tiré d'un skin intégré d'HealBot (texte d'import), réglages remplacés : edits[ligne] = { clé = valeur }
local function Val(v) return type(v) == "string" and ('"' .. v .. '"') or tostring(v) end
local function Patch(text, newName, edits)
  local lines, i = {}, 0
  for l in text:gmatch("[^\n]+") do
    i = i + 1
    if i == 2 then l = newName
    else
      local cmd, body = l:match("^([^!]+)!(%b{})%s*$")
      local e = cmd and edits[cmd]
      if e then
        local pairsOut, seen = {}, {}
        for item in body:sub(2, -2):gmatch("[^,]+") do
          local k = item:match("^([^=]+)=")
          if k and e[k] ~= nil then item = k .. "=" .. Val(e[k]); seen[k] = true end
          pairsOut[#pairsOut + 1] = item
        end
        local extra = {}
        for k in pairs(e) do if not seen[k] then extra[#extra + 1] = k end end
        table.sort(extra)
        for _, k in ipairs(extra) do pairsOut[#pairsOut + 1] = k .. "=" .. Val(e[k]) end
        l = cmd .. "!{" .. table.concat(pairsOut, ",") .. "}"
      end
    end
    lines[#lines + 1] = l
  end
  return table.concat(lines, "\n")
end
HB.Patch = Patch

-- Comme Patch, et un réglage propre à un cadre partagé (« HealBar~f~7 » alors que les cadres 2 à 10 recopient le 1 :
-- « HealBar~d!2~3~…~ ») : le cadre est retiré de la ligne de copie et reçoit sa ligne, faite du cadre 1 modifié
local function PatchFrames(text, newName, edits)
  local out = Patch(text, newName, edits)
  for key, e in pairs(edits) do
    local cmd, n = key:match("^(.-)~f~(%d+)$")
    if cmd and n ~= "1" and not out:find("\n" .. key:gsub("%p", "%%%0") .. "!", 1) then
      local lines = {}
      for l in out:gmatch("[^\n]+") do lines[#lines + 1] = l end
      local base
      for _, l in ipairs(lines) do
        local b = l:match("^" .. cmd:gsub("%p", "%%%0") .. "~f~1!(%b{})%s*$")
        if b then base = b end
      end
      for i, l in ipairs(lines) do
        local list = l:match("^" .. cmd:gsub("%p", "%%%0") .. "~d!(.*)$")
        if base and list and ("~" .. list):find("~" .. n .. "~", 1, true) then
          lines[i] = cmd .. "~d!" .. (("~" .. list):gsub("~" .. n .. "~", "~", 1):sub(2))
          local one = Patch("x\nx\n" .. cmd .. "~f~1!" .. base, "x", { [cmd .. "~f~1"] = e })
          table.insert(lines, i + 1, (one:match("\n(" .. cmd:gsub("%p", "%%%0") .. "~f~1!.*)$"):gsub("~f~1!", "~f~" .. n .. "!", 1)))
          break
        end
      end
      out = table.concat(lines, "\n")
    end
  end
  return out
end
HB.PatchFrames = PatchFrames

local function Decompress(s)
  local f = _G.HealBot_Util_Decompress
  if type(f) ~= "function" then return nil end
  local ok, out = pcall(f, s)
  if not (ok and out) then ok, out = pcall(f, s) end           -- 1er appel : HealBot charge sa bibliothèque et ne rend rien
  return ok and out or nil
end

-- Relevé pour Claude (/fp healbot export) : le texte d'import du skin intégré « Group » d'HealBot (noms exacts des
-- réglages : icônes, barres, groupes) et tous les réglages du skin actif. Sert à écrire un skin sans deviner les noms.
local function Dump(v, depth, out, indent)
  if type(v) ~= "table" then out[#out + 1] = indent .. tostring(v); return end
  if depth > 3 then out[#out + 1] = indent .. "{…}"; return end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do
    local x = v[k]
    if type(x) == "table" then
      out[#out + 1] = indent .. tostring(k) .. " = {"
      Dump(x, depth + 1, out, indent .. "  ")
      out[#out + 1] = indent .. "}"
    elseif type(x) ~= "function" then
      out[#out + 1] = indent .. tostring(k) .. " = " .. tostring(x)
    end
  end
end
function HB.ExportText()
  local out = { "-- HealBot : relevé pour Claude (" .. date("%Y-%m-%d %H:%M") .. ")" }
  local ver = _G.C_AddOns and _G.C_AddOns.GetAddOnMetadata and _G.C_AddOns.GetAddOnMetadata("HealBot", "Version")
  out[#out + 1] = "-- version d'HealBot : " .. tostring(ver)
  local data = _G.HealBot_Config_SkinsData
  if type(data) == "table" then
    for _, packed in pairs(data) do
      local text = type(packed) == "string" and Decompress(packed)
      local n = text and text:match("^[^\n]+\n([^\n]+)")
      if n == "Group" then
        out[#out + 1] = "## Skin intégré « Group » (texte d'import)"
        out[#out + 1] = text
      end
    end
  end
  out[#out + 1] = "## Débuffs surveillés"
  out[#out + 1] = (HB.DebuffText())
  local cures = _G.HealBot_Config_Cures
  if type(cures) == "table" then
    out[#out + 1] = "HealBot_Config_Cures = {"
    Dump(cures, 1, out, "  ")
    out[#out + 1] = "}"
  end
  local skins = _G.Healbot_Config_Skins
  if type(skins) == "table" then
    local cur = skins.Current_Skin
    out[#out + 1] = "## Skin actif « " .. tostring(cur) .. " »"
    local cats = {}
    for k, v in pairs(skins) do if type(v) == "table" and v[cur] ~= nil then cats[#cats + 1] = k end end
    table.sort(cats)
    for _, k in ipairs(cats) do
      out[#out + 1] = k .. " = {"
      Dump(skins[k][cur], 1, out, "  ")
      out[#out + 1] = "}"
    end
  end
  return table.concat(out, "\n")
end
-- Débuffs surveillés par HealBot. Sur Forever, en combat, HealBot fait afficher les débuffs par le jeu avec un filtre sur
-- les types de dissipation configurés dans ses réglages « Débuffs » (HealBot_Forever_GetDebuffTypes, Healbot_Aura.lua) :
-- seuls ces types ont une icône. On lit son résultat, sans rien changer.
local TYPE_FR = { Magic = "Magie", Disease = "Maladie", Poison = "Poison", Curse = "Malédiction", Bleed = "Saignement" }
function HB.DebuffInfo()
  local info = { types = {}, spells = {} }
  local f = _G.HealBot_Forever_GetDebuffTypes
  if type(f) == "function" then
    local ok, types, signature = pcall(f)
    if ok and type(types) == "table" then
      for _, n in ipairs({ "Magic", "Disease", "Poison", "Curse", "Bleed" }) do if types[n] then info.types[#info.types + 1] = n end end
      info.signature = signature
    end
  end
  local spell = _G.HealBot_Options_retDebuffCureSpell
  if type(spell) == "function" then
    for _, n in ipairs(info.types) do local ok, sp = pcall(spell, n); if ok and sp then info.spells[n] = sp end end
  end
  local c = type(_G.HealBot_Config_Cures) == "table" and _G.HealBot_Config_Cures or {}
  info.watch, info.inCombat, info.bar, info.dispelOnly = c.DebuffWatch, c.DebuffWatchInCombat, c.CDCshownHB, c.CDCshownHBDispelOnly
  local b = type(_G.HealBot_Config_Buffs) == "table" and _G.HealBot_Config_Buffs or {}
  local g = type(_G.HealBot_Globals) == "table" and _G.HealBot_Globals or {}
  info.buffsInCombat = (b.BuffWatch and b.BuffCustomWatchInCombat and g.CombatAurasOn ~= false) and true or false
  info.nums = g.CombatAurasNums == true
  info.maxdur, info.hots, info.on = g.CombatAurasMaxDur, g.CombatAurasHots, g.CombatAurasOn
  return info
end
function HB.DebuffText()
  local i = HB.DebuffInfo()
  local names = {}
  for _, n in ipairs(i.types) do
    names[#names + 1] = (FR and TYPE_FR[n] or n) .. (i.spells[n] and (" (" .. i.spells[n] .. ")") or "")
  end
  local lines = {
    (FR and "HealBot, débuffs avec une icône : " or "HealBot, debuffs with an icon: ") .. (#names > 0 and table.concat(names, ", ") or (FR and "AUCUN" or "NONE")),
    (FR and "  surveillance : %s, en combat : %s, barre colorée : %s" or "  watch: %s, in combat: %s, coloured bar: %s"):format(tostring(i.watch), tostring(i.inCombat), tostring(i.bar)),
    (FR and "  tes buffs visibles en combat : %s, durée restante affichée : %s" or "  your buffs shown in combat: %s, time left shown: %s"):format(tostring(i.buffsInCombat), tostring(i.nums)),
    (FR and "  rangée de combat : active %s, %s icône(s), buffs cachés au-delà de %s s (0 = aucun)" or "  combat row: on %s, %s icon(s), buffs hidden beyond %s s (0 = none)"):format(tostring(i.on), tostring(i.hots), tostring(i.maxdur)),
    (FR and "  durées en minutes : %d texte(s) de durée, %d compte(s) à rebours (%d abrégé(s), %d sans la fonction)"
        or "  minutes: %d duration text(s), %d countdown(s) (%d shortened, %d without the function)"):format(HB.abbrev.texts or 0, HB.abbrev.found, HB.abbrev.applied, HB.abbrev.nofunc),
  }
  return table.concat(lines, "\n"), i
end

-- Règle les débuffs surveillés : pour chaque type que tu dissipes, le sort de dissipation, surveillé sur tout le groupe
-- (comme les menus « Débuffs » d'HealBot : HealBot_Config_Cures.HealBotDebuffText/DropDown, puis « DebuffReset »).
-- Un emplacement déjà réglé par toi est gardé. Rien d'autre (jamais les clics).
local CURES = {
  PRIEST = { { 552, 528 }, { 527 } },            -- Abolir maladie (sinon Guérison des maladies) ; Dissipation de la magie
  PALADIN = { { 4987, 1152 } },                  -- Épuration (sinon Purification)
  DRUID = { { 2893, 8946 }, { 2782 } },          -- Abolir le poison (sinon Guérison du poison) ; Délivrance de la malédiction
  SHAMAN = { { 2870 }, { 526 } },                -- Guérison des maladies ; Guérison du poison
}
local G_SpellName = root.Game and root.Game.SpellName
local function KnownSpell(id)
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if C_SpellBook and C_SpellBook.IsSpellKnown then local ok, v = pcall(C_SpellBook.IsSpellKnown, id); if ok and v then return true end end
  return IsSpellKnown and IsSpellKnown(id) or false
end
function HB.SetupDebuffs()
  local c = _G.HealBot_Config_Cures
  local slot = _G.HealBot_Options_getDropDownId_bySpec
  if type(c) ~= "table" then return 0, "HealBot_Config_Cures absent" end
  if type(slot) ~= "function" then return 0, "HealBot_Options_getDropDownId_bySpec absent" end
  local _, class = UnitClass("player")
  local plan = CURES[class]
  if not plan then return 0, "classe " .. tostring(class) .. " non prévue" end
  c.HealBotDebuffText = c.HealBotDebuffText or {}
  c.HealBotDebuffDropDown = c.HealBotDebuffDropDown or {}
  local none = _G.HEALBOT_WORDS_NONE or "None"
  local used, n, missing = {}, 0, {}
  for k = 1, 5 do
    local t = c.HealBotDebuffText[slot(k)]
    if t and t ~= none and (c.HealBotDebuffDropDown[slot(k)] or 1) > 1 then used[t] = true end
  end
  local k = 1
  for _, choices in ipairs(plan) do
    local name
    for _, id in ipairs(choices) do
      if not name and KnownSpell(id) then name = G_SpellName and G_SpellName(id) or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) end
    end
    if not name then missing[#missing + 1] = table.concat(choices, "/") end
    if name and not used[name] then
      while k <= 5 do
        local t = c.HealBotDebuffText[slot(k)]
        if not t or t == none or (c.HealBotDebuffDropDown[slot(k)] or 1) <= 1 then break end
        k = k + 1
      end
      if k > 5 then break end
      c.HealBotDebuffText[slot(k)] = name
      c.HealBotDebuffDropDown[slot(k)] = 4                     -- surveillé sur tout le groupe (et le raid)
      used[name], n, k = true, n + 1, k + 1
    end
  end
  c.DebuffWatch, c.DebuffWatchInCombat = true, true
  c.DebuffWatchWhenMounted = true                   -- sinon HealBot cache les débuffs sur une monture (défaut : faux)
  if n > 0 and type(_G.HealBot_Timers_Set) == "function" then pcall(_G.HealBot_Timers_Set, "AURA", "DebuffReset") end
  -- HealBot relit ses réglages de débuffs tout de suite si sa fonction est là (sinon au prochain passage de ses minuteries)
  if n > 0 and type(_G.HealBot_Options_Debuff_Reset) == "function" then pcall(_G.HealBot_Options_Debuff_Reset) end
  local why = (#missing > 0) and ("sorts inconnus : " .. table.concat(missing, ", ")) or nil
  return n, why
end

-- Buffs visibles en combat. Sur Forever, en combat, HealBot fait afficher par le jeu la rangée « HELPFUL|PLAYER » (les buffs
-- que TU as posés : Rénovation, Bouclier, Robustesse…) si HealBot_Config_Buffs.BuffWatch et BuffCustomWatchInCombat sont vrais
-- (HealBot_Forever_BuffsEnabled) et que ses auras de combat sont actives ; le nombre d'icônes suit le skin (5).
-- En combat, la rangée native ne montre que les buffs de la liste « buffs suivis » d'HealBot (HealBot_Globals.WatchHoT,
-- lue par HBCA_ConfiguredBuffFilters) ; celle du prêtre ne contient que des sorts du WoW moderne (sauf Rénovation, Bouclier).
-- On y ajoute les buffs du prêtre de Forever, par leur nom dans ta langue ; valeur 1 = posé par toi, 3 = par n'importe qui.
-- Seulement les buffs du prêtre (choix du joueur, 28/11/2026). Les buffs des autres classes ajoutés par la v4.2.4 (valeur 3 ;
-- ceux d'HealBot valent 1) sont retirés de sa liste.
local WATCH = {
  PRIE = { { 139, 1 }, { 17, 1 }, { 1243, 3 }, { 21562, 3 }, { 588, 1 }, { 14752, 3 }, { 27681, 3 }, { 976, 3 }, { 27683, 3 },
           { 6346, 3 }, { 10060, 3 } },
}
local OLD_OTHERS = {
  MAGE = { 1459, 23028, 1008, 604 }, DRUI = { 1126, 21849, 467, 774, 8936, 29166 },
  PALA = { 19740, 19742, 20217, 1038, 19977, 20911, 25782, 25894, 25898, 25895, 25890, 25899, 1022, 1044, 6940 },
  WARR = { 6673 }, HUNT = { 19506 }, WARL = { 5697, 132 },
}
local function SpellNameOf(id) return G_SpellName and G_SpellName(id) or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) end
function HB.SetupBuffWatch()
  local g = _G.HealBot_Globals
  if type(g) ~= "table" then return 0 end
  g.WatchHoT = g.WatchHoT or {}
  local n = 0
  for key, spells in pairs(WATCH) do
    g.WatchHoT[key] = g.WatchHoT[key] or {}
    local list = g.WatchHoT[key]
    for _, sp in ipairs(spells) do
      local name = SpellNameOf(sp[1])
      if name and list[name] == nil then list[name] = sp[2]; n = n + 1 end
    end
  end
  for key, ids in pairs(OLD_OTHERS) do
    local list = g.WatchHoT[key]
    if type(list) == "table" then
      for _, id in ipairs(ids) do
        local name = SpellNameOf(id)
        if name and list[name] == 3 then list[name] = nil end
      end
    end
  end
  return n
end

function HB.SetupBuffs()
  local b = _G.HealBot_Config_Buffs
  if type(b) ~= "table" then return false end
  b.BuffWatch, b.BuffCustomWatchInCombat = true, true
  b.BuffWatchWhenMounted = true                     -- sinon HealBot cache les buffs sur une monture (défaut : faux)
  pcall(HB.SetupBuffWatch)
  local g = _G.HealBot_Globals
  if type(g) == "table" then
    if g.CombatAurasOn == false then g.CombatAurasOn = true end
    -- durée restante sur les icônes natives (buffs et débuffs) : « toujours » (option nums de /hbca, HealBot_CombatAuras.lua),
    -- quel que soit le seuil du skin ; reconstruit hors combat
    if g.CombatAurasNums ~= true or g.CombatAurasNumsFollowSkin ~= false then
      if type(_G.HealBot_CombatAuras_SetOption) == "function" then pcall(_G.HealBot_CombatAuras_SetOption, "nums", "on")
      else g.CombatAurasNums, g.CombatAurasNumsFollowSkin = true, false end
    end
    -- HealBot cache en combat les buffs de durée totale supérieure à CombatAurasMaxDur (120 s hors Forever, et sur un
    -- HealBot installé avant) : Robustesse, bénédictions… disparaissaient. 0 = aucune limite
    if (g.CombatAurasMaxDur or 0) > 0 then
      if type(_G.HealBot_CombatAuras_SetOption) == "function" then pcall(_G.HealBot_CombatAuras_SetOption, "maxdur", 0)
      else g.CombatAurasMaxDur = 0 end
    end
    if (g.CombatAurasHots or 4) < 5 then
      if type(_G.HealBot_CombatAuras_SetOption) == "function" then pcall(_G.HealBot_CombatAuras_SetOption, "hots", 5) else g.CombatAurasHots = 5 end
    end
  end
  return true
end

-- Emplacements « Débuffs » d'HealBot tels qu'il les a retenus (pour comprendre un « AUCUN »)
function HB.DebuffSlots()
  local c = _G.HealBot_Config_Cures
  local slot = _G.HealBot_Options_getDropDownId_bySpec
  if type(c) ~= "table" or type(slot) ~= "function" then return "?" end
  local parts = {}
  for k = 1, 5 do
    local id = slot(k)
    parts[#parts + 1] = k .. "=" .. tostring(c.HealBotDebuffText and c.HealBotDebuffText[id]) .. "/" .. tostring(c.HealBotDebuffDropDown and c.HealBotDebuffDropDown[id])
  end
  return "spec " .. tostring(_G.HealBot_Config and _G.HealBot_Config.CurrentSpec) .. " : " .. table.concat(parts, ", ")
end

function HB.Export()
  if type(_G.Healbot_Config_Skins) ~= "table" then root.Print(T.notLoaded); return end
  root.ShowText("HealBot — relevé pour Claude (Ctrl+A, Ctrl+C)", HB.ExportText())
end

-- Ce qu'HealBot a retenu pour le skin actif (groupes de barres, familiers), à copier pour Claude
function HB.Diag()
  local skins = _G.Healbot_Config_Skins
  if type(skins) ~= "table" then root.Print(T.notLoaded); return end
  local cur = skins.Current_Skin
  root.Print("HealBot : skin actif « %s »", tostring(cur))
  local groups = type(skins.HealGroups) == "table" and skins.HealGroups[cur] or {}
  local ids = {}
  for k in pairs(groups) do ids[#ids + 1] = k end
  table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(ids) do
    local g = groups[k]
    if type(g) == "table" then root.Print("  %s : %s, cadre %s, %s", tostring(k), tostring(g.NAME), tostring(g.FRAME), g.STATE and "affiché" or "masqué") end
  end
  local h = type(skins.Healing) == "table" and skins.Healing[cur] or {}
  root.Print("  familiers avec leur maître : %s", tostring(h.GROUPPETS))
end

----------------------------------------------------------------------
-- Skin « Forever Moderne » (style A de la maquette, 28/11/2026) : tank, moi, le groupe, puis les familiers en petites
-- barres sous le cadre ; débuffs à gauche, buffs à droite (avec leur durée) ; soins entrants en préremplissage ;
-- fond sombre et liseré doré. Tiré du skin « Group » d'HealBot (noms des réglages relevés par /fp healbot export).
-- NE TOUCHE JAMAIS AUX CLICS (demande du joueur) : seuls le skin et son choix pour « seul » et « groupe » changent.
----------------------------------------------------------------------
HB.SKIN_MODERN = "Forever Moderne"
local GOLDL = { R = 0.94, G = 0.77, B = 0.42 }
HB.MODERN = {
  ["Healing~t"] = { GROUPPETS = "false", SELFPET = "true" },                      -- familiers à part, en bas
  ["General~t"] = { HIDEPARTYF = "false", HIDERAIDF = "false" },
  ["HealGroups~f~1"] = { NAME = "Main tanks", STATE = "true", FRAME = 1 },
  ["HealGroups~f~2"] = { NAME = "Self", STATE = "true", FRAME = 1 },
  ["HealGroups~f~3"] = { NAME = "Raid", STATE = "true", FRAME = 1 },
  ["HealGroups~f~8"] = { NAME = "Pets", STATE = "true", FRAME = 7 },
  ["HealGroups~f~9"] = { STATE = "false" }, ["HealGroups~f~10"] = { STATE = "false" }, ["HealGroups~f~11"] = { STATE = "false" },
  -- 38 de haut : le nom et la vie tiennent sur deux lignes dans la barre (à 30, la vie débordait dessous, 28/11/2026)
  ["HealBar~f~1"] = { WIDTH = 190, HEIGHT = 38, TEXTURE = "Smooth v2", CMARGIN = 2, RMARGIN = 3, NUMCOLS = 1 },
  ["HealBar~f~7"] = { WIDTH = 160, HEIGHT = 20, TEXTURE = "Smooth v2", CMARGIN = 2, RMARGIN = 2, NUMCOLS = 1 },
  -- familiers : nom seul (une ligne), la vie perdue reste affichée par ForeverCompagnon
  ["BarText~f~7"] = { HLTHONBAR = "false", HEIGHT = 10, OFFSET = -5, OFFSET2 = 4 },
  ["Icons~f~7"] = { SHOWCLASS = "false", SHOWROLE = "false" },                       -- pas de rôle pour un familier
  ["StickyFrames~f~7"] = { STUCK = "true", STUCKTO = 1, STUCKPOINT = "TOPLEFT", STUCKTOPOINT = "BOTTOMLEFT" },
  ["Frame~f~1"] = { BACKR = 0.05, BACKG = 0.055, BACKB = 0.075, BACKA = 0.86, BORDERR = 0.84, BORDERG = 0.66, BORDERB = 0.29,
                    BORDERA = 0.6, PADDING = 3 },
  ["Frame~f~7"] = { BACKR = 0.05, BACKG = 0.055, BACKB = 0.075, BACKA = 0.7, BORDERR = 0.84, BORDERG = 0.66, BORDERB = 0.29,
                    BORDERA = 0.35, PADDING = 2 },
  ["FrameAlias~f~1"] = { SHOW = "true", NAME = root.FR and "Groupe" or "Group", ALIAS = root.FR and "Groupe" or "Group", FONT = "Roboto Bold", SIZE = 11, OUTLINE = 2,
                         R = GOLDL.R, G = GOLDL.G, B = GOLDL.B },
  ["FrameAliasBar~f~1"] = { TEXTURE = "Smooth v2", HEIGHT = 16, R = 0.1, G = 0.11, B = 0.14, A = 0.9 },
  ["HeadBar~f~1"] = { SHOW = "false" },
  ["BarCol~f~1"] = { HA = 0.8, BA = 0.85, BR = 0.105, BG = 0.12, BB = 0.15 },
  -- préremplissage : soins entrants couleur de classe (les modes « selon la vie » sont refusés aux addons sur Forever)
  ["BarIACol~f~1"] = { IC = 3, AC = 3, IA = 0.55 },
  -- Texte, d'après le code d'HealBot 26.11.27 (HealBot_Skins.lua, HealBot_Options.lua) : ALIGN 1 = nom à gauche ;
  -- HLTHTXTANCHOR 3 = vie « indépendante à droite » ; hauteur du nom = 5 + OFFSET, de la vie = -7 + HOFFSET : OFFSET -5 et
  -- HOFFSET 7 les mettent tous deux au milieu de la barre, sur la même ligne ; OFFSET2 décale le nom après l'icône de rôle
  ["BarText~f~1"] = { HLTHONBAR = "true", HLTHTYPE = 3, IGNOREONFULL = "false", INCHEALS = 1, SHOWROLE = "true", CLASSONBAR = "false",
                      FONT = "Roboto Bold", HEIGHT = 12, OUTLINE = 2, HFONT = "Roboto Bold", HHEIGHT = 11, HOUTLINE = 2,
                      ALIGN = 1, OFFSET = -5, OFFSET2 = 22, HLTHTXTANCHOR = 3, HOFFSET = 7, HOFFSET2 = -4 },
  -- poste (tank, soigneur, dégâts) : HealBot n'affiche l'icône de rôle qu'avec l'icône de classe activée (SHOWCLASS),
  -- qui prend alors le dessin du rôle ; placée au milieu à gauche de la barre (ancre 1), devant le nom
  ["Icons~f~1"] = { SHOWCLASS = "true", SHOWROLE = "true", CLASSEN = "true", CLASSONBAR = 1, CLASSANCHOR = 1, CLASSVOFFSET = 0,
                    CLASSHOFFSET = 2, CLASSSCALE = 0.5 },
  -- débuffs à gauche (1), buffs à droite (2), À L'EXTÉRIEUR de la barre (ONBAR 2, relevé du 28/11/2026), une rangée, durées
  ["IconSets^1~f~1"] = { DEBUFFANCHOR = 1, BUFFANCHOR = 2, DEBUFFONBAR = 2, BUFFONBAR = 2, DSCALE = 0.9, BSCALE = 0.9,
                         MAXDICONS = 3, MAXBICONS = 5, DEBUFFDOUBLE = "false", BUFFDOUBLE = "false" },
  -- durée restante sur les icônes : HealBot ne l'écrit que sous un seuil (9 s par défaut, DBDURTHRH/BUFFDURTHRH, y compris
  -- sur les icônes natives de Forever, HealBot_CombatAuras.lua) : seuil d'une heure, donc toujours affichée
  -- icônes à 90 % de la barre et texte en 10 : « 51 m » (format du jeu en combat) tient dans l'icône (relevés du 01/12/2026 :
  -- icônes à 70 % et texte 10, chevauchement ; texte 8, illisible)
  ["IconSetsText^1~f~1"] = { DBSDUR = "true", BUFFSDUR = "true", DBDURTHRH = 3600, BUFFDURTHRH = 3600, DBHEIGHT = 10, BUFFHEIGHT = 10 },
  ["BarSort~f~1"] = { RAIDORDER = 3, SUBORDER = 5, SUBPF = "true" },
  ["BarVisibility~f~1"] = { ALERTIC = 0.9, ALERTOC = 0.8 },
}

-- Version raid (10 à 40) : même habillage, tiré du skin « Raid 40 » d'HealBot ; ses groupes de barres (tanks, groupes de
-- raid en colonnes) sont gardés, seuls l'apparence, les icônes et le préremplissage changent ; barres plus petites
HB.SKIN_MODERN_RAID = "Forever Moderne Raid"
HB.MODERN_RAID = {
  ["General~t"] = { HIDEPARTYF = "false", HIDERAIDF = "false" },
  ["HealBar~f~1"] = { WIDTH = 96, HEIGHT = 36, GRPCOLS = "true", TEXTURE = "Smooth v2", CMARGIN = 2, RMARGIN = 2 },
  ["Frame~f~1"] = HB.MODERN["Frame~f~1"],
  ["FrameAlias~f~1"] = { SHOW = "true", NAME = "Raid", ALIAS = "Raid", FONT = "Roboto Bold", SIZE = 11, OUTLINE = 2, R = GOLDL.R, G = GOLDL.G, B = GOLDL.B },
  ["FrameAliasBar~f~1"] = HB.MODERN["FrameAliasBar~f~1"],
  ["BarCol~f~1"] = HB.MODERN["BarCol~f~1"],
  ["BarIACol~f~1"] = HB.MODERN["BarIACol~f~1"],
  ["BarText~f~1"] = { HLTHONBAR = "true", HLTHTYPE = 3, IGNOREONFULL = "false", INCHEALS = 1, SHOWROLE = "true", CLASSONBAR = "false",
                      FONT = "Roboto Bold", HEIGHT = 11, OUTLINE = 2, HFONT = "Roboto Bold", HHEIGHT = 10, HOUTLINE = 2,
                      ALIGN = 1, OFFSET = -5, OFFSET2 = 15, HLTHTXTANCHOR = 3, HOFFSET = 7, HOFFSET2 = -3 },
  -- raid : même disposition que le groupe (rôle, nom à gauche, vie à droite, même ligne), en plus petit
  ["Icons~f~1"] = { SHOWCLASS = "true", SHOWROLE = "true", CLASSEN = "true", CLASSONBAR = 1, CLASSANCHOR = 1, CLASSVOFFSET = 0,
                    CLASSHOFFSET = 1, CLASSSCALE = 0.4 },
  -- barres étroites : 2 débuffs à gauche, 3 buffs à droite, un peu plus petits
  ["IconSets^1~f~1"] = { DEBUFFANCHOR = 1, BUFFANCHOR = 2, DEBUFFONBAR = 1, BUFFONBAR = 1, DSCALE = 0.75, BSCALE = 0.7,
                         MAXDICONS = 2, MAXBICONS = 3, DEBUFFDOUBLE = "false", BUFFDOUBLE = "false" },
  ["IconSetsText^1~f~1"] = { DBSDUR = "true", BUFFSDUR = "true", DBDURTHRH = 3600, BUFFDURTHRH = 3600, DBHEIGHT = 9, BUFFHEIGHT = 9 },
  ["BarVisibility~f~1"] = HB.MODERN["BarVisibility~f~1"],
}
local MODERN_SKINS = {
  { name = HB.SKIN_MODERN, from = "Group", edits = HB.MODERN, flags = { "HEALBOT_WORD_SOLO", "HEALBOT_WORD_PARTY" } },
  { name = HB.SKIN_MODERN_RAID, from = "Raid 40", edits = HB.MODERN_RAID,
    flags = { "HEALBOT_OPTIONS_RAID10", "HEALBOT_OPTIONS_RAID15", "HEALBOT_OPTIONS_RAID20", "HEALBOT_OPTIONS_RAID25", "HEALBOT_OPTIONS_RAID40" } },
}

-- Trois styles (maquette du 28/11/2026) : A liste moderne, B cartes en ligne, C barres fines. Même habillage, seules
-- la taille et la disposition des barres changent (réglages ajoutés par-dessus ceux du style A).
HB.STYLES = {
  A = { group = {}, raid = {} },
  B = { group = { ["HealBar~f~1"] = { WIDTH = 120, HEIGHT = 42, NUMCOLS = 5, CMARGIN = 4, RMARGIN = 4 },
                  ["HealBar~f~7"] = { WIDTH = 120, HEIGHT = 14, NUMCOLS = 5, CMARGIN = 4, RMARGIN = 2 },
                  ["IconSets^1~f~1"] = { MAXDICONS = 2, MAXBICONS = 3, DSCALE = 0.75, BSCALE = 0.7, DEBUFFONBAR = 1, BUFFONBAR = 1 },
                  ["IconSetsText^1~f~1"] = { DBHEIGHT = 9, BUFFHEIGHT = 9 } },
        raid = { ["HealBar~f~1"] = { WIDTH = 100, HEIGHT = 36 } } },
  C = { group = { ["HealBar~f~1"] = { WIDTH = 190, HEIGHT = 26, CMARGIN = 2, RMARGIN = 1 },
                  ["HealBar~f~7"] = { WIDTH = 160, HEIGHT = 14, RMARGIN = 1 },
                  ["BarText~f~1"] = { HEIGHT = 10, HHEIGHT = 10, OFFSET2 = 18 },
                  ["IconSets^1~f~1"] = { DSCALE = 0.85, BSCALE = 0.8 },
                  ["IconSetsText^1~f~1"] = { DBHEIGHT = 8, BUFFHEIGHT = 8 } },
        raid = { ["HealBar~f~1"] = { WIDTH = 90, HEIGHT = 26 }, ["BarText~f~1"] = { HEIGHT = 9, HHEIGHT = 9, OFFSET2 = 13 },
                 ["IconSets^1~f~1"] = { DSCALE = 0.75, BSCALE = 0.7 },
                 ["IconSetsText^1~f~1"] = { DBHEIGHT = 8, BUFFHEIGHT = 8 } } },
}
local function Merge(base, extra)
  local out = {}
  for k, v in pairs(base) do out[k] = Copy(v) end
  for k, v in pairs(extra or {}) do
    out[k] = out[k] or {}
    for kk, vv in pairs(v) do out[k][kk] = vv end
  end
  return out
end
function HB.StyleEdits(style)
  local st = HB.STYLES[style] or HB.STYLES.A
  return Merge(HB.MODERN, st.group), Merge(HB.MODERN_RAID, st.raid)
end

-- Installe les deux skins (style A, B ou C) et les choisit pour seul, groupe et raid. Clics : jamais lus ni écrits ici.
function HB.InstallModern(style)
  style = HB.STYLES[style] and style or (root.db and root.db.healbotStyle) or "A"
  if type(_G.HealBot_Config_SkinsData) ~= "table" or type(_G.HealBot_Share_SkinLoad) ~= "function" or type(_G.HealBot_Config) ~= "table" then
    root.Print(T.notLoaded); return false
  end
  if InCombatLockdown and InCombatLockdown() then root.Print(T.combat); return false end
  local st = Store()
  local cfg = _G.HealBot_Config
  cfg.SkinDefault = cfg.SkinDefault or {}
  if not st.modernBackup then
    st.modernBackup = { default = Copy(cfg.SkinDefault), skin = _G.Healbot_Config_Skins and _G.Healbot_Config_Skins.Current_Skin }
  end
  local byName = {}
  for _, packed in pairs(_G.HealBot_Config_SkinsData) do
    local t = type(packed) == "string" and Decompress(packed)
    local n = t and t:match("^[^\n]+\n([^\n]+)")
    if n then byName[n] = t end
  end
  local groupEdits, raidEdits = HB.StyleEdits(style)
  for _, s in ipairs(MODERN_SKINS) do
    s.edits = (s.name == HB.SKIN_MODERN_RAID) and raidEdits or groupEdits
    local text = byName[s.from]
    if not text then root.Print(T.skinFail, s.from); return false end
    local ok, err = pcall(_G.HealBot_Share_SkinLoad, PatchFrames(text, s.name, s.edits), false)
    if not ok then root.Print(T.skinFail, tostring(err)); return false end
    for _, f in ipairs(s.flags) do
      local id = _G[f]
      if id then
        for skin, t in pairs(cfg.SkinDefault) do if type(t) == "table" and skin ~= s.name then t[id] = nil end end
        cfg.SkinDefault[s.name] = cfg.SkinDefault[s.name] or {}
        cfg.SkinDefault[s.name][id] = true
      end
    end
  end
  if type(_G.HealBot_Options_Set_Current_Skin) == "function" then
    pcall(_G.HealBot_Options_Set_Current_Skin, (IsInRaid and IsInRaid()) and HB.SKIN_MODERN_RAID or HB.SKIN_MODERN)
  end
  if type(_G.HealBot_SetResetFlag) == "function" then pcall(_G.HealBot_SetResetFlag, "SOFT") end
  root.db.healbotStyle = style
  pcall(HB.SetupDebuffs)
  pcall(HB.SetupBuffs)
  root.db.healbotDeficit = true                                   -- vie perdue affichée sur les barres
  root.Print(T.modernDone, style)
  return true
end

function HB.RemoveModern()
  local st = Store()
  local b = st.modernBackup
  if not b then root.Print(T.noBackup); return false end
  if type(_G.HealBot_Config) == "table" then _G.HealBot_Config.SkinDefault = Copy(b.default) end
  if b.skin and type(_G.HealBot_Options_Set_Current_Skin) == "function" then pcall(_G.HealBot_Options_Set_Current_Skin, b.skin) end
  st.modernBackup = nil
  root.Print(T.modernUndone)
  return true
end

-- Aperçu dessiné d'un style dans la fenêtre de choix : barres couleur de classe, débuffs (carrés de couleur) à gauche,
-- buffs à droite, partie claire = soin en cours
local PREVIEW_UNITS = { { 0.78, 0.61, 0.43, 0.55 }, { 1, 1, 1, 0.92 }, { 0.25, 0.78, 0.92, 0.78 }, { 0.67, 0.83, 0.45, 0.3 } }
local function Box(parent, x, y, w, h, r, g, b, a)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetPoint("TOPLEFT", x, -y)
  t:SetSize(w, h)
  t:SetColorTexture(r, g, b, a or 1)
  return t
end
local function Preview(f, key)
  local function Bar(x, y, w, h, u, i, icons)
    Box(f, x, y, w, h, 0.11, 0.12, 0.15)
    Box(f, x, y, math.max(1, w * u[4]), h, u[1], u[2], u[3], 0.9)
    if i == 1 then Box(f, x + w * u[4], y, w * 0.25, h, u[1], u[2], u[3], 0.35) end     -- soin en cours
    if icons then
      local s = math.max(4, math.floor(h * 0.55))
      if i == 1 or i == 3 then Box(f, x + 2, y + (h - s) / 2, s, s, i == 1 and 0.69 or 0.25, i == 1 and 0.48 or 0.55, i == 1 and 0.23 or 1) end
      for k = 1, (i == 2 and 3 or 2) do Box(f, x + w - k * (s + 1) - 1, y + (h - s) / 2, s, s, 0.37, 0.83, 0.54) end
    end
  end
  if key == "A" then
    for i, u in ipairs(PREVIEW_UNITS) do Bar(0, (i - 1) * 11, 100, 9, u, i, true) end
    Box(f, 12, 45, 88, 5, 0.67, 0.83, 0.45, 0.6)                                            -- familier
  elseif key == "B" then
    for i, u in ipairs(PREVIEW_UNITS) do
      local x = (i - 1) * 26
      Box(f, x, 6, 24, 34, 0.09, 0.1, 0.13)
      Bar(x + 2, 12, 20, 14, u, i, false)
      if i ~= 2 then Box(f, x + 2, 30, 5, 5, 0.25, 0.55, 1) end
      Box(f, x + 15, 30, 7, 5, 0.37, 0.83, 0.54)
    end
  else
    for i, u in ipairs(PREVIEW_UNITS) do Bar(0, (i - 1) * 9 + 4, 100, 4, u, i, false) end
    for i = 1, 4 do Box(f, 102, (i - 1) * 9 + 4, 4, 4, 0.37, 0.83, 0.54) end
  end
end
HB.Preview = Preview

-- « Configurer HealBot » : choix du style (A, B, C), puis les skins modernes, rien d'autre
local chooser
function HB.Setup()
  if not HB.Available() then root.Print(T.notLoaded); return false end
  if not chooser then
    chooser = CreateFrame("Frame", "ForeverCompagnonHealBotStyle", UIParent)
    chooser:SetSize(440, 260)
    chooser:SetPoint("CENTER")
    chooser:SetFrameStrata("DIALOG")
    chooser:EnableMouse(true)
    tinsert(UISpecialFrames, "ForeverCompagnonHealBotStyle")
    local C = root.Theme or { bg = { 0.07, 0.08, 0.1 }, goldL = { 0.94, 0.77, 0.42 }, muted = { 0.64, 0.61, 0.55 }, line = { 0.18, 0.2, 0.24 } }
    local bg = chooser:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 0.97)
    root.Kit.Border(chooser, 0.84, 0.66, 0.29, 0.8)
    local title = chooser:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText(T.chooseTitle)
    local note = chooser:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    note:SetText(T.chooseNote)
    local close = CreateFrame("Button", nil, chooser, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() chooser:Hide() end)
    chooser.buttons = {}
    for i, key in ipairs({ "A", "B", "C" }) do
      local b = CreateFrame("Button", nil, chooser)
      b:SetSize(412, 60)
      b:SetPoint("TOPLEFT", 14, -50 - (i - 1) * 66)
      b.bg = b:CreateTexture(nil, "BACKGROUND")
      b.bg:SetAllPoints()
      b.bg:SetColorTexture(0.102, 0.114, 0.141, 1)
      root.Kit.Border(b, C.line[1], C.line[2], C.line[3], 1)
      local hl = b:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(1, 0.82, 0.3, 0.08)
      b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      b.name:SetPoint("TOPLEFT", 10, -7)
      b.name:SetText(T["style" .. key])
      b.desc = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      b.desc:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3)
      b.desc:SetText(T["style" .. key .. "D"])
      b.desc:SetWidth(250)
      b.desc:SetJustifyH("LEFT")
      b.preview = CreateFrame("Frame", nil, b)
      b.preview:SetSize(110, 52)
      b.preview:SetPoint("RIGHT", -8, -2)
      Preview(b.preview, key)
      b.key = key
      b:SetScript("OnClick", function() chooser:Hide(); HB.InstallModern(key) end)
      chooser.buttons[i] = b
    end
  end
  local cur = root.db and root.db.healbotStyle
  for _, b in ipairs(chooser.buttons) do
    b.name:SetText(T["style" .. b.key] .. ((cur == b.key) and ("  |cffa0a0a0" .. T.current .. "|r") or ""))
  end
  chooser:Show()
  return true
end

----------------------------------------------------------------------
-- Protection de la prédiction des soins d'HealBot (client 1.60.1, 15/11/2026) : HealBot 26.11.14, en mode de couleur
-- « selon la vie » (BarIACol IC/AC = 5 ou 6), passe la vie secrète du groupe à SetPredictedValues, ce que le jeu refuse
-- aux addons : ~3 erreurs par seconde en donjon. HealBot appelle sa fonction par son nom global à chaque fois
-- (HealBot_ForeverFrames.lua:19) ; on l'enveloppe : en cas d'erreur, elle rend false et HealBot passe à sa barre simple
-- (sans couleur selon la vie). Aucun fichier d'HealBot n'est modifié. /fp healbot protection : couper ou remettre.
----------------------------------------------------------------------
HB.guard = { absorbed = 0, installed = false }
local function GuardOn() return not (root.db and root.db.healbotGuard == false) end
function HB.GuardPrediction()
  if HB.guard.installed then return true end
  local orig = _G.HealBot_Forever_UpdatePrediction
  if type(orig) ~= "function" then return false end
  HB.guard.installed, HB.guard.orig = true, orig
  _G.HealBot_Forever_UpdatePrediction = function(button, ...)
    if not GuardOn() then return orig(button, ...) end
    local ok, res = pcall(orig, button, ...)
    if ok then return res end
    HB.guard.absorbed = HB.guard.absorbed + 1
    HB.guard.last = tostring(res):sub(1, 200)
    return false
  end
  return true
end
function HB.GuardText()
  if not HB.guard.installed then return nil end
  return string.format(FR and "Protection HealBot (prédiction des soins) : %s, %d erreur(s) absorbée(s) depuis la connexion"
                          or "HealBot guard (heal prediction): %s, %d error(s) absorbed since login",
    GuardOn() and (FR and "active" or "on") or (FR and "coupée" or "off"), HB.guard.absorbed)
end
local gev = CreateFrame("Frame")
gev:RegisterEvent("ADDON_LOADED")
gev:RegisterEvent("PLAYER_LOGIN")
gev:SetScript("OnEvent", function(_, event, name)
  if event == "PLAYER_LOGIN" or name == "HealBot" then pcall(HB.GuardPrediction) end
end)

function HB.Command(arg)
  arg = (arg or ""):lower()
  if arg == "protection" or arg == "guard" then
    root.db.healbotGuard = (root.db.healbotGuard == false)
    HB.GuardPrediction()
    root.Print(HB.GuardText() or (FR and "HealBot : fonction de prédiction absente." or "HealBot: prediction function not found."))
  elseif arg == "annuler" or arg == "undo" or arg == "restore" or arg == "moderne annuler" or arg == "modern undo" then HB.RemoveModern()
  elseif arg == "chiffres" or arg == "numbers" or arg == "vie" then HB.ToggleDeficit()
  elseif arg == "diag" then HB.Diag()
  elseif arg == "debuffs" or arg == "débuffs" or arg == "dispel" or arg == "debuffs regler" or arg == "debuffs régler" or arg == "debuffs setup" then
    -- réglages de surveillance assurés à chaque fois (combat, monture, durées) ; sorts de dissipation ajoutés s'il en manque
    pcall(HB.SetupBuffs)
    local n, why = HB.SetupDebuffs()
    if n > 0 or why then
      root.Print(FR and "HealBot : %d sort(s) de dissipation réglé(s)%s" or "HealBot: %d dispel spell(s) set%s", n, why and (" — " .. why) or "")
    end
    C_Timer.After(1.5, function()
      local text, i2 = HB.DebuffText()
      root.Print(text)
      if #i2.types == 0 then root.Print("  " .. HB.DebuffSlots()) end
    end)
  elseif arg == "a" or arg == "b" or arg == "c" then HB.InstallModern(arg:upper())
  elseif arg == "moderne" or arg == "modern" then HB.InstallModern()
  elseif arg == "export" or arg == "releve" or arg == "relevé" then HB.Export()
  else HB.Setup() end
end

----------------------------------------------------------------------
-- Vie manquante sur les barres d'HealBot. Sur Forever, la vie des alliés est secrète : HealBot (et nous) ne peut ni la
-- lire ni calculer avec, donc HealBot n'affiche que le pourcentage. Mais le jeu donne la vie manquante toute prête
-- (UnitHealthMissing) et accepte de l'afficher telle quelle (sonde du 06/11/2026, en combat) : on la pose en rouge à
-- droite de chaque barre, sans jamais la lire. TruncateWhenZero (fonction du jeu) rend un texte vide si personne n'a
-- perdu de vie, puisqu'on ne peut pas comparer la valeur à 0 nous-mêmes.
----------------------------------------------------------------------
local function DeficitText(unit)
  local missing = _G.UnitHealthMissing and _G.UnitHealthMissing(unit)
  if missing == nil then return "" end
  local su = _G.C_StringUtil
  if su and su.TruncateWhenZero then
    local ok, t = pcall(su.TruncateWhenZero, missing)
    if ok and t ~= nil then return t end
  end
  if _G.AbbreviateNumbers then
    local ok, t = pcall(_G.AbbreviateNumbers, missing)
    if ok and t ~= nil then return t end
  end
  return missing
end
HB.DeficitText = DeficitText

local function DeficitOn() return HB.Available and type(_G.UnitHealthMissing) == "function" and not (root.db and root.db.healbotDeficit == false) end

local function DeficitButton(button)
  local top = button.gref and (button.gref.Top or button.gref.Bar)
  if not (top and top.CreateFontString) then return end
  local fs = button.fcDeficit
  if not fs then
    fs = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local font = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    fs:SetFont(font, 12, "OUTLINE")
    fs:SetJustifyH("RIGHT")
    fs:SetTextColor(1, 0.38, 0.38)
    button.fcDeficit = fs
  end
  -- place : skins Forever Moderne, le % est tout à droite sur la ligne du nom : la vie perdue juste à sa gauche (la place
  -- de « 100% » dans sa police) ; autres skins : tout à droite comme avant
  local skins = _G.Healbot_Config_Skins
  local cur = type(skins) == "table" and skins.Current_Skin or ""
  local x = (cur == HB.SKIN_MODERN or cur == HB.SKIN_MODERN_RAID) and ((cur == HB.SKIN_MODERN_RAID) and -30 or -36) or -4
  if fs.x ~= x then
    fs:ClearAllPoints()
    fs:SetPoint("RIGHT", button.gref.Bar or top, "RIGHT", x, 0)
    fs.x = x
  end
  local unit = button.unit
  if not unit or not DeficitOn() then fs:SetText(""); return end
  local ok = pcall(function()
    local connected = _G.UnitIsConnected and _G.UnitIsConnected(unit)
    if connected == false then fs:SetText(""); return end
    fs:SetText(DeficitText(unit))
  end)
  if not ok then pcall(fs.SetText, fs, DeficitText(unit)) end
end

function HB.UpdateDeficits()
  for _, list in ipairs({ _G.HealBot_Unit_Button, _G.HealBot_Private_Button }) do
    if type(list) == "table" then
      for _, button in pairs(list) do
        if type(button) == "table" then pcall(DeficitButton, button) end
      end
    end
  end
end

function HB.ToggleDeficit()
  root.db.healbotDeficit = (root.db.healbotDeficit == false)
  root.Print(root.db.healbotDeficit and T.deficitOn or T.deficitOff)
  HB.UpdateDeficits()
end

----------------------------------------------------------------------
-- Durée restante lisible : sur Forever, les icônes d'HealBot (rangées natives, HealBot_CombatAuras.lua) écrivent la durée
-- par le compte à rebours du jeu (Cooldown hbcaCD de chaque icône), en secondes brutes (« 1917 »). Le jeu abrège en
-- minutes (« 32m ») au-delà d'un seuil donné par SetCountdownAbbrevThreshold : on le pose sur ces compte à rebours, hors
-- combat (les rangées sont reconstruites hors combat), sans rien lire des icônes.
----------------------------------------------------------------------
local ABBREV = 90
HB.abbrev = { found = 0, applied = 0, nofunc = 0, failed = 0, cooldowns = 0 }
local function AbbrevIn(frame, depth)
  if depth > 5 or not (frame and frame.GetChildren) then return 0 end
  local n = 0
  local ok, kids = pcall(function() return { frame:GetChildren() } end)
  for _, child in ipairs(ok and kids or {}) do
    -- compte à rebours d'une icône d'HealBot (hbcaCD), ou tout Cooldown posé sur une icône de ses rangées natives
    local cd = rawget(child, "hbcaCD")
    if not cd and child.GetObjectType then
      local okT, t = pcall(child.GetObjectType, child)
      if okT and t == "Cooldown" then cd = child; HB.abbrev.cooldowns = HB.abbrev.cooldowns + 1 end
    end
    if cd and not rawget(cd, "fcAbbrev") then
      HB.abbrev.found = HB.abbrev.found + 1
      if not cd.SetCountdownAbbrevThreshold then
        HB.abbrev.nofunc = HB.abbrev.nofunc + 1; cd.fcAbbrev = true
      elseif pcall(cd.SetCountdownAbbrevThreshold, cd, ABBREV) then
        cd.fcAbbrev = true; n = n + 1; HB.abbrev.applied = HB.abbrev.applied + 1
      else
        HB.abbrev.failed = HB.abbrev.failed + 1; cd.fcAbbrev = true
      end
    end
    n = n + AbbrevIn(child, depth + 1)
  end
  return n
end
-- Hors combat, HealBot écrit la durée des icônes classiques lui-même (Healbot_Aura.lua : txt.expire[i]:SetText(secondes)),
-- en secondes brutes. On accroche chaque texte de durée (une fois) : un nombre au-delà de 90 s devient « 32m », au-delà d'une
-- heure « 1h ». Valeur secrète ou texte non numérique : laissé tel quel.
HB.abbrev.texts = 0
local function Short(sec)
  if sec >= 3600 then return math.floor(sec / 3600 + 0.5) .. "h" end
  return math.floor(sec / 60 + 0.5) .. "m"
end
local function HookExpire(fs)
  if not fs or rawget(fs, "fcShort") or not fs.SetText then return end
  fs.fcShort = true
  HB.abbrev.texts = HB.abbrev.texts + 1
  hooksecurefunc(fs, "SetText", function(self, text)
    if rawget(self, "fcBusy") then return end
    if text == nil or (issecretvalue and issecretvalue(text)) then return end
    local sec = tonumber(text)
    if sec and sec >= ABBREV then
      self.fcBusy = true
      pcall(self.SetText, self, Short(sec))
      self.fcBusy = nil
    end
  end)
end
HB.ShortDuration = Short
function HB.HookExpireTexts()
  for _, list in ipairs({ _G.HealBot_Unit_Button, _G.HealBot_Private_Button }) do
    if type(list) == "table" then
      for _, button in pairs(list) do
        local exp = type(button) == "table" and button.gref and button.gref.txt and button.gref.txt.expire
        if type(exp) == "table" then for _, fs in pairs(exp) do pcall(HookExpire, fs) end end
      end
    end
  end
end

function HB.AbbrevCountdowns()
  pcall(HB.HookExpireTexts)
  if InCombatLockdown and InCombatLockdown() then return 0 end
  local n = 0
  for _, list in ipairs({ _G.HealBot_Unit_Button, _G.HealBot_Private_Button }) do
    if type(list) == "table" then
      for _, button in pairs(list) do
        if type(button) == "table" then local ok, k = pcall(AbbrevIn, button, 1); if ok then n = n + k end end
      end
    end
  end
  return n
end

if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(3, function() if _G.HealBot_Unit_Button then HB.AbbrevCountdowns() end end)
  C_Timer.NewTicker(0.25, function() if _G.HealBot_Unit_Button then HB.UpdateDeficits() end end)
end

