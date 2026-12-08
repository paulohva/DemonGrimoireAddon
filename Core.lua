--------------------------------------------------------------------------------
-- DemonGrimoire: the spells and ranks each of your demons has learned, for all
-- of them at once, without summoning them.
--
-- The game only shows a demon's spells while that demon is out, so the addon
-- writes them down each time one is (summoned, after a grimoire, at login with
-- a demon out). /dg opens the list; a demon you can summon that hasn't been out
-- since the addon was installed shows up as "summon it once".
--------------------------------------------------------------------------------

local ADDON_NAME = ...
local TITLE = "DemonGrimoire"

local L = {
	notWarlock = "this addon is for warlocks only.",
	summoned = "out now",
	notSeen = "Summon it once to record its spells.",
	noSpells = "No spells.",
	none = "No demon recorded yet: summon one.",
	help = "/dg: open the list   /dg print: the list in the chat   /dg reset: forget the recorded demons",
	forgotten = "recorded demons forgotten. Summon each one again to record it.",
	rank = "Rank %d",
	updated = "%s: %s learned.",
	recorded = "Recorded: %s.",
	trainerHint = "Open a demon trainer's shop to see the ranks you're missing.",
	grimoiresRead = "%d grimoires read at the demon trainer.",
	atTrainer = "At the demon trainer:",
	rankAtLevel = "%s: level %d",
	levelShort = "lvl %d",
	canLearn = "can learn now",
	notLearned = "Not learned",
}
if GetLocale() == "ptBR" then
	L.notWarlock = "este addon é só para bruxos."
	L.summoned = "invocado agora"
	L.notSeen = "Invoque uma vez para registrar os feitiços."
	L.noSpells = "Nenhum feitiço."
	L.none = "Nenhum demônio registrado ainda: invoque um."
	L.help = "/dg: abrir a lista   /dg print: a lista no chat   /dg reset: esquecer os demônios registrados"
	L.forgotten = "demônios registrados esquecidos. Invoque cada um de novo para registrar."
	L.rank = "Grau %d"
	L.updated = "%s: aprendeu %s."
	L.recorded = "Registrado: %s."
	L.trainerHint = "Abra a loja de um treinador de demônios para ver os graus que faltam."
	L.grimoiresRead = "%d grimórios lidos no treinador de demônios."
	L.atTrainer = "No treinador de demônios:"
	L.rankAtLevel = "%s: nível %d"
	L.levelShort = "nv %d"
	L.canLearn = "pode aprender"
	L.notLearned = "Não aprendido"
end

local function Print(text)
	print("|cffffd100" .. TITLE .. "|r: " .. text)
end

--------------------------------------------------------------------------------
-- Secret-safe calls. WoW: Forever runs Midnight's addon restrictions: in some
-- places a unit's identity is "secret" and can't be compared or stored. A
-- secret value counts as unknown.
--------------------------------------------------------------------------------

local function Plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function Call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return Plain(a), Plain(b), Plain(c) end
end

-- the n-th result of fn(...), or nil
local function CallNth(n, fn, ...)
	if type(fn) ~= "function" then return nil end
	local results = { pcall(fn, ...) }
	if results[1] then return Plain(results[n + 1]) end
end

local function Field(t, key)
	if type(t) ~= "table" then return nil end
	local ok, v = pcall(function() return t[key] end)
	if ok then return Plain(v) end
end

--------------------------------------------------------------------------------
-- The warlock's demons, in the spellbook's order: the summoning spells.
-- A demon is recorded under its creature family (Imp, Voidwalker...), as the
-- game names it in the client's language; the summoning spell that brought it
-- is remembered too, to keep the order and to know which demons were never out.
--------------------------------------------------------------------------------

local SUMMONS = {
	688,   -- Summon Imp
	697,   -- Summon Voidwalker
	712,   -- Summon Succubus
	691,   -- Summon Felhunter
	30146, -- Summon Felguard
	1122,  -- Inferno
	18540, -- Ritual of Doom
}
local SUMMON_ORDER = {}
for i, spellID in ipairs(SUMMONS) do SUMMON_ORDER[spellID] = i end

-- Enslave Demon: the pet it makes is someone else's demon, never recorded
local ENSLAVE = { [1098] = true, [11725] = true, [11726] = true }

local function SpellName(spellID)
	if C_Spell and C_Spell.GetSpellName then return Call(C_Spell.GetSpellName, spellID) end
	return Call(GetSpellInfo, spellID)
end

local function SpellIcon(spellID)
	if C_Spell and C_Spell.GetSpellTexture then return Call(C_Spell.GetSpellTexture, spellID) end
	return (select(3, Call(GetSpellInfo, spellID)))
end

local function PlayerKnows(spellID)
	if C_SpellBook and C_SpellBook.IsSpellKnown then
		local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
		return Call(C_SpellBook.IsSpellKnown, spellID, bank) and true or false
	end
	return Call(IsPlayerSpell or IsSpellKnown, spellID) and true or false
end

--------------------------------------------------------------------------------
-- Reading the pet's spellbook (only possible while the pet is out)
--------------------------------------------------------------------------------

local PET_BANK = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
local ITEM_TYPE = Enum and Enum.SpellBookItemType or {}

-- the pet bar's commands, which the pet's spellbook also lists: not spells to record
local COMMANDS = {}
for _, key in ipairs({ "PET_ACTION_ATTACK", "PET_ACTION_FOLLOW", "PET_ACTION_WAIT", "PET_ACTION_MOVE_TO",
	"PET_ACTION_DISMISS", "PET_MODE_AGGRESSIVE", "PET_MODE_DEFENSIVE", "PET_MODE_PASSIVE", "PET_MODE_ASSIST" }) do
	if type(_G[key]) == "string" then COMMANDS[_G[key]] = true end
end

local function NumPetSpells()
	if C_SpellBook and C_SpellBook.HasPetSpells then return Call(C_SpellBook.HasPetSpells) or 0 end
	return Call(HasPetSpells) or 0
end

local function RankOf(sub)
	return sub and tonumber(sub:match("(%d+)")) or nil
end

-- the spellbook item at `slot`: { name, sub, rank, spellID, icon, passive, kind }, or nil
local function PetBookItem(slot)
	if C_SpellBook and C_SpellBook.GetSpellBookItemInfo and PET_BANK then
		local info = Call(C_SpellBook.GetSpellBookItemInfo, slot, PET_BANK)
		if not info then return nil end
		local spellID = Field(info, "spellID")
		local sub = Field(info, "subName")
		if (not sub or sub == "") and spellID and C_Spell and C_Spell.GetSpellSubtext then
			sub = Call(C_Spell.GetSpellSubtext, spellID)
		end
		local kind = Field(info, "itemType")
		return {
			name = Field(info, "name"), sub = sub ~= "" and sub or nil, spellID = spellID,
			icon = Field(info, "iconID"), passive = Field(info, "isPassive") and true or nil,
			kind = kind == ITEM_TYPE.Spell and "spell" or kind == ITEM_TYPE.PetAction and "petaction" or tostring(kind),
		}
	end
	-- older clients
	local kind, spellID = Call(GetSpellBookItemInfo, slot, "pet")
	local name, sub = Call(GetSpellBookItemName, slot, "pet")
	return {
		name = name, sub = sub ~= "" and sub or nil, spellID = spellID,
		icon = Call(GetSpellBookItemTexture, slot, "pet"),
		passive = Call(IsPassiveSpell, slot, "pet") and true or nil,
		kind = kind == "SPELL" and "spell" or kind == "PETACTION" and "petaction" or tostring(kind),
	}
end

-- a spell to record: a real spell (with an ID), not one of the pet bar's commands
local function IsSpell(item)
	if not (item and item.name and item.spellID) then return false end
	if COMMANDS[item.name] then return false end
	return item.kind == "spell" or item.kind == "petaction"
end

-- the pet's spells, one per name (the highest rank), sorted by name
local function ReadPetSpells()
	local byName = {}
	for slot = 1, NumPetSpells() do
		local item = PetBookItem(slot)
		if IsSpell(item) then
			item.rank = RankOf(item.sub)
			item.kind = nil
			local old = byName[item.name]
			if not old or (item.rank or 0) > (old.rank or 0) then byName[item.name] = item end
		end
	end
	local list = {}
	for _, item in pairs(byName) do table.insert(list, item) end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

--------------------------------------------------------------------------------
-- Recording
--   DemonGrimoireCharDB.demons[family] = { name, summon, petName, icon, seen,
--     spells = { { name, sub, rank, spellID, icon, passive }, ... } }
--------------------------------------------------------------------------------

local db   -- DemonGrimoireDB (account): windowPos
local char -- DemonGrimoireCharDB (this character): demons

local lastCast     -- "summon" or "enslave": what made the current pet
local lastSummon   -- the summoning spell last cast, until a demon is recorded with it
local lastSummonAt -- when it was cast
local petChangedAt -- when the pet last came or went
local casting = {} -- spells with a cast bar now: a summon has one (instants never do)
local RefreshWindow -- below

-- a summon and the new pet arrive within this many seconds of each other
local SUMMON_WINDOW = 3

local function CurrentFamily()
	if not Call(UnitExists, "pet") then return nil end
	if Call(UnitIsCharmed, "pet") then return nil end -- not ours
	return Call(UnitCreatureFamily, "pet")
end

local function Record()
	if not char or lastCast == "enslave" then return end
	local family = CurrentFamily()
	if not family then return end
	local spells = ReadPetSpells()
	if #spells == 0 then return end -- spellbook not ready yet

	local demon = char.demons[family]
	local isNew = not demon
	if isNew then
		demon = { name = family }
		char.demons[family] = demon
	end

	-- the summoning spell that brought it (once known, a demon keeps it): the one just
	-- cast, if the pet changed at the same moment (any spell with a cast bar, so a summon
	-- this list doesn't know, like an Incubus's, counts too); else the one whose name has
	-- the family's in it ("Summon Imp" / "Invocar Diabrete"), for a demon that was out
	-- before the addon
	local summon
	if lastSummon and petChangedAt and math.abs(petChangedAt - lastSummonAt) <= SUMMON_WINDOW then
		summon = lastSummon
		lastSummon = nil
	elseif not demon.summon then
		for _, spellID in ipairs(SUMMONS) do
			local name = SpellName(spellID)
			if name and name:find(family, 1, true) then summon = spellID break end
		end
	end
	if summon then
		for _, other in pairs(char.demons) do
			if other.summon == summon then other.summon = nil end
		end
		demon.summon = summon
	end

	-- what changed since last time: new spells or higher ranks (a grimoire)
	local before = {}
	for _, spell in ipairs(demon.spells or {}) do before[spell.name] = spell end
	local learned = {}
	for _, spell in ipairs(spells) do
		local old = before[spell.name]
		if old and (old.rank or 0) > (spell.rank or 0) then
			-- a demon never loses a rank: the highest one's text isn't loaded yet
			spell.rank, spell.sub, spell.spellID, spell.icon = old.rank, old.sub, old.spellID, old.icon
		end
		if not isNew and (not old or (spell.rank or 0) > (old.rank or 0)) then
			table.insert(learned, spell.sub and (spell.name .. " (" .. spell.sub .. ")") or spell.name)
		end
	end

	demon.spells = spells
	demon.petName = Call(UnitName, "pet") or demon.petName
	-- the pet's own icon (an Incubus isn't a Succubus), else its summon's
	demon.icon = Call(GetPetIcon) or (demon.summon and SpellIcon(demon.summon)) or demon.icon or spells[1].icon
	demon.seen = time()

	if isNew then
		Print(L.recorded:format(family))
	elseif #learned > 0 then
		Print(L.updated:format(family, table.concat(learned, ", ")))
	end
	RefreshWindow()

	-- rank texts still loading: look again in a moment
	for _, spell in ipairs(spells) do
		if not spell.sub then
			C_Timer.After(2, Record)
			break
		end
	end
end

local pending
local function ScheduleRecord(delay)
	if pending then return end
	pending = true
	C_Timer.After(delay or 0.5, function()
		pending = nil
		local ok, err = pcall(Record)
		if not ok then geterrorhandler()(err) end
	end)
end

--------------------------------------------------------------------------------
-- What the demon trainer sells: the game can't tell which ranks a demon could
-- still learn, so the addon reads the grimoires in the trainer's shop when it is
-- open: each one's spell, rank, required level and the demon it teaches.
--   DemonGrimoireDB.grimoires = { locale, prefix,
--     spells = { [spellName] = { demon, icon, ranks = { [rank] = level } } } }
-- Account-wide (every warlock buys from the same trainers), and in the client's
-- language, as spell names are: a new language starts it over.
--
-- A grimoire's name is "<prefix><spell> (<rank>)" ("Grimoire of Firebolt (Rank 2)"):
-- the spell is found by the names the demons already know, which also teaches the
-- prefix; a spell no demon knows yet is the name without prefix and rank. The demon
-- is the recorded family named in the item's tooltip ("Teaches your Imp...").
--------------------------------------------------------------------------------

local function Grimoires()
	local g = db.grimoires
	if type(g) ~= "table" or g.locale ~= GetLocale() then
		g = { locale = GetLocale(), spells = {} }
		db.grimoires = g
	end
	g.spells = type(g.spells) == "table" and g.spells or {}
	return g
end

-- the longest of `names` found in `text` (plain search), or nil
local function LongestIn(text, names)
	local best
	for name in pairs(names) do
		if (not best or #name > #best) and text:find(name, 1, true) then best = name end
	end
	return best
end

local function TooltipText(slot)
	if not (C_TooltipInfo and C_TooltipInfo.GetMerchantItem) then return "" end
	local data = Call(C_TooltipInfo.GetMerchantItem, slot)
	local lines = Field(data, "lines")
	local out = {}
	if type(lines) == "table" then
		for i = 1, #lines do
			local text = Field(lines[i], "leftText")
			if type(text) == "string" then table.insert(out, text) end
		end
	end
	return table.concat(out, "\n")
end

local function MinLevel(link)
	if C_Item and C_Item.GetItemInfo then return CallNth(5, C_Item.GetItemInfo, link) end
	return CallNth(5, GetItemInfo, link)
end

local function ItemIcon(link)
	if C_Item and C_Item.GetItemIconByID then
		local id = tonumber(link:match("item:(%d+)"))
		if id then return Call(C_Item.GetItemIconByID, id) end
	end
end

-- a book (Recipe class), as grimoires are: a known spell's name in a sword's name isn't one
local RECIPE_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Recipe or 9
local function IsBook(link)
	local getInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	return CallNth(6, getInstant, link) == RECIPE_CLASS
end

local function ScanMerchant(retry)
	if not char then return end
	local count = Call(GetMerchantNumItems) or 0
	if count == 0 then return end
	local g = Grimoires()

	local families, known = {}, {}
	for family, demon in pairs(char.demons) do
		families[family] = true
		for _, spell in ipairs(demon.spells or {}) do known[spell.name] = true end
	end
	for spellName in pairs(g.spells) do known[spellName] = true end

	local items = {}
	for slot = 1, count do
		local link = Call(GetMerchantItemLink, slot)
		local name = link and link:match("%[(.-)%]")
		if name then
			table.insert(items, { slot = slot, link = link, name = name,
				rank = tonumber(name:match("%(%D*(%d+)%D*%)")) or 1 })
		end
	end

	-- first the grimoires of spells already known (they teach the prefix), then the rest
	local added, missingLevel = 0, false
	for pass = 1, 2 do
		for _, item in ipairs(items) do
			if not item.done then
				local spellName = LongestIn(item.name, known)
				local text = TooltipText(item.slot)
				local demon = LongestIn(text, families)
				if pass == 1 and spellName then
					local at = item.name:find(spellName, 1, true)
					if at and at > 1 then g.prefix = item.name:sub(1, at - 1) end
				elseif pass == 2 and not spellName and demon and g.prefix
					and item.name:sub(1, #g.prefix) == g.prefix then
					spellName = item.name:sub(#g.prefix + 1):gsub("%s*%(.-%)%s*$", "")
				else
					spellName = nil
				end
				if spellName and spellName ~= "" and (demon or (known[spellName] and IsBook(item.link))) then
					item.done = true
					local entry = g.spells[spellName]
					if not entry then
						entry = { ranks = {} }
						g.spells[spellName] = entry
					end
					entry.demon = entry.demon or demon
					entry.icon = entry.icon or ItemIcon(item.link)
					local level = MinLevel(item.link)
					if not level then missingLevel = true end
					if entry.ranks[item.rank] == nil then added = added + 1 end
					entry.ranks[item.rank] = level or entry.ranks[item.rank] or 0
				end
			end
		end
	end

	if added > 0 then Print(L.grimoiresRead:format(added)) end
	-- item data still loading: read again in a moment
	if missingLevel and (retry or 0) < 3 then
		C_Timer.After(1, function() ScanMerchant((retry or 0) + 1) end)
	end
	RefreshWindow()
end

local merchantPending
local function ScheduleMerchantScan()
	if merchantPending then return end
	merchantPending = true
	C_Timer.After(0.3, function()
		merchantPending = nil
		local ok, err = pcall(ScanMerchant)
		if not ok then geterrorhandler()(err) end
	end)
end

-- the ranks of `spellName` sold above `rank`: { { rank, level }, ... } by rank
local function HigherRanks(spellName, rank)
	local entry = db and type(db.grimoires) == "table" and db.grimoires.locale == GetLocale()
		and db.grimoires.spells and db.grimoires.spells[spellName]
	local out = {}
	if not entry then return out end
	for r, level in pairs(entry.ranks) do
		if r > (rank or 0) then table.insert(out, { rank = r, level = level }) end
	end
	table.sort(out, function(a, b) return a.rank < b.rank end)
	return out
end

-- spells the trainer sells for `demon` that it doesn't know: { { name, icon, ranks }, ... }
local function UnlearnedSpells(demon)
	local out = {}
	local g = db and db.grimoires
	if type(g) ~= "table" or g.locale ~= GetLocale() or type(g.spells) ~= "table" then return out end
	local knows = {}
	for _, spell in ipairs(demon.spells or {}) do knows[spell.name] = true end
	for spellName, entry in pairs(g.spells) do
		if entry.demon == demon.name and not knows[spellName] then
			table.insert(out, { name = spellName, icon = entry.icon, ranks = HigherRanks(spellName, 0) })
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

local function HasGrimoires()
	local g = db and db.grimoires
	return type(g) == "table" and g.locale == GetLocale() and type(g.spells) == "table" and next(g.spells) ~= nil
end

--------------------------------------------------------------------------------
-- The list: recorded demons in the spellbook's order, then the demons this
-- character can summon that were never out
--------------------------------------------------------------------------------

local function DemonList()
	local recorded, claimed = {}, {}
	for _, demon in pairs(char.demons) do
		table.insert(recorded, demon)
		if demon.summon then claimed[demon.summon] = true end
	end
	table.sort(recorded, function(a, b)
		local oa, ob = SUMMON_ORDER[a.summon or 0] or 99, SUMMON_ORDER[b.summon or 0] or 99
		if oa ~= ob then return oa < ob end
		return a.name < b.name
	end)
	local unseen = {}
	for _, spellID in ipairs(SUMMONS) do
		if not claimed[spellID] and PlayerKnows(spellID) then
			table.insert(unseen, { summon = spellID, name = SpellName(spellID) or ("#" .. spellID), icon = SpellIcon(spellID) })
		end
	end
	return recorded, unseen
end

--------------------------------------------------------------------------------
-- The window (/dg)
--------------------------------------------------------------------------------

-- the window's round portrait only shows the middle: the logo at 80% on its own background
local PORTRAIT = "Interface\\AddOns\\DemonGrimoire\\Media\\Portrait"
local WIDTH = 330
local HEADER_HEIGHT = 30
local LINE_HEIGHT = 20
local MAX_HEIGHT = 520

local window, content
local lines = {} -- reused rows: an icon, a text on the left and one on the right

local function Line(i)
	local line = lines[i]
	if line then return line end
	line = CreateFrame("Button", nil, content)
	line:SetHeight(LINE_HEIGHT)
	line.Icon = line:CreateTexture(nil, "ARTWORK")
	line.Icon:SetPoint("LEFT", 0, 0)
	line.Left = line:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	line.Left:SetJustifyH("LEFT")
	line.Left:SetWordWrap(false)
	line.Right = line:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	line.Right:SetPoint("RIGHT", -4, 0)
	line.Right:SetJustifyH("RIGHT")
	line.Left:SetPoint("RIGHT", line.Right, "LEFT", -6, 0)
	line:SetScript("OnEnter", function(self)
		if not (self.spellID or self.extra) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if not (self.spellID and GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, self.spellID)) then
			GameTooltip:SetText(self.Left:GetText() or "")
		end
		if self.extra then
			GameTooltip:AddLine(" ")
			for _, extra in ipairs(self.extra) do GameTooltip:AddLine(extra[1], extra[2], extra[3], extra[4]) end
		end
		GameTooltip:Show()
	end)
	line:SetScript("OnLeave", function() GameTooltip:Hide() end)
	lines[i] = line
	return line
end

local function SetLine(i, y, kind, icon, left, right, spellID, extra)
	local line = Line(i)
	line:ClearAllPoints()
	line:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
	line:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	line.spellID, line.extra = spellID, extra
	local height
	if kind == "header" then
		height = HEADER_HEIGHT
		line.Icon:SetSize(24, 24)
		line.Icon:SetPoint("LEFT", 2, 0)
		line.Left:SetFontObject("GameFontNormalLarge")
		line.Right:SetFontObject("GameFontHighlightSmall")
		line.Left:SetPoint("LEFT", line.Icon, "RIGHT", 8, 0)
	elseif kind == "spell" or kind == "unlearned" then
		height = LINE_HEIGHT
		line.Icon:SetSize(16, 16)
		line.Icon:SetPoint("LEFT", 24, 0)
		line.Left:SetFontObject(kind == "spell" and "GameFontHighlight" or "GameFontDisable")
		line.Right:SetFontObject("GameFontNormal")
		line.Left:SetPoint("LEFT", line.Icon, "RIGHT", 6, 0)
	else -- note: a grey line under a header
		height = LINE_HEIGHT
		line.Icon:SetSize(1, 16)
		line.Icon:SetPoint("LEFT", 24, 0)
		line.Left:SetFontObject("GameFontDisable")
		line.Right:SetFontObject("GameFontDisableSmall")
		line.Left:SetPoint("LEFT", line.Icon, "RIGHT", 0, 0)
	end
	line:SetHeight(height)
	line.Icon:SetTexture(icon)
	line.Icon:SetShown(icon ~= nil)
	line.Icon:SetDesaturated(kind == "note" or kind == "unlearned")
	line.Left:SetText(left or "")
	line.Right:SetText(right or "")
	line:Show()
	return height
end

function RefreshWindow()
	if not (window and window:IsShown() and char) then return end
	local recorded, unseen = DemonList()
	local current = CurrentFamily()
	local i, y = 0, 0

	local level = Call(UnitLevel, "player") or 0

	-- the tooltip lines of the ranks still to learn, green when the level allows it
	local function RankLines(ranks)
		if #ranks == 0 then return nil end
		local extra = { { L.atTrainer, 1, 0.82, 0 } }
		for _, r in ipairs(ranks) do
			local ok = r.level <= level
			table.insert(extra, { L.rankAtLevel:format(L.rank:format(r.rank), r.level),
				ok and 0.25 or 0.6, ok and 1 or 0.6, ok and 0.25 or 0.6 })
		end
		return extra
	end

	for _, demon in ipairs(recorded) do
		-- the pet's name, green for the one out now
		local right
		if demon.name == current and lastCast ~= "enslave" then
			right = "|cff20ff20" .. (Call(UnitName, "pet") or demon.petName or L.summoned) .. "|r"
		else
			right = demon.petName and ("|cff999999" .. demon.petName .. "|r") or nil
		end
		i = i + 1
		y = y + SetLine(i, y, "header", demon.icon, demon.name, right)
		local unlearned = UnlearnedSpells(demon)
		if #(demon.spells or {}) == 0 and #unlearned == 0 then
			i = i + 1
			y = y + SetLine(i, y, "note", nil, L.noSpells)
		end
		for _, spell in ipairs(demon.spells or {}) do
			i = i + 1
			local rank = spell.sub or (spell.rank and L.rank:format(spell.rank)) or ""
			-- a higher rank at the trainer: "-> 5" in green if the level allows it,
			-- else the next one's level in grey
			local higher = HigherRanks(spell.name, spell.rank)
			local best, nextLevel
			for _, r in ipairs(higher) do
				if r.level <= level then best = r.rank elseif not nextLevel then nextLevel = r.level end
			end
			if best then
				rank = rank .. " |cff40ff40→ " .. best .. "|r"
			elseif nextLevel then
				rank = rank .. " |cff999999(" .. L.levelShort:format(nextLevel) .. ")|r"
			end
			y = y + SetLine(i, y, "spell", spell.icon, spell.name, rank, spell.spellID, RankLines(higher))
		end
		for _, spell in ipairs(unlearned) do
			i = i + 1
			local first = spell.ranks[1]
			local right = first and (first.level <= level and ("|cff40ff40" .. L.canLearn .. "|r")
				or ("|cff999999" .. L.levelShort:format(first.level) .. "|r")) or ""
			local extra = RankLines(spell.ranks) or {}
			table.insert(extra, 1, { L.notLearned, 0.6, 0.6, 0.6 })
			y = y + SetLine(i, y, "unlearned", spell.icon, spell.name, right, nil, extra)
		end
		y = y + 6
	end

	for _, entry in ipairs(unseen) do
		i = i + 1
		y = y + SetLine(i, y, "header", entry.icon, "|cff999999" .. entry.name .. "|r", nil, entry.summon)
		i = i + 1
		y = y + SetLine(i, y, "note", nil, L.notSeen)
		y = y + 6
	end

	if i == 0 then
		i = i + 1
		y = y + SetLine(i, y, "note", nil, L.none)
	end
	for n = i + 1, #lines do lines[n]:Hide() end
	-- the line under the title: only until the trainer's grimoires were read
	window.Hint:SetShown(not HasGrimoires())

	content:SetHeight(math.max(1, y))
	-- as tall as the list, up to MAX_HEIGHT (then it scrolls)
	window:SetHeight(math.min(MAX_HEIGHT, math.max(160, 92 + y + 12)))
end

local function BuildWindow()
	window = CreateFrame("Frame", "DemonGrimoireFrame", UIParent, "ButtonFrameTemplate")
	window:SetSize(WIDTH, 300)
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relativePoint, x, y = self:GetPoint(1)
		db.windowPos = { point, relativePoint, x, y }
	end)
	local pos = db.windowPos
	if pos then
		window:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else
		window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end

	if window.SetTitle then window:SetTitle(TITLE)
	elseif window.TitleText then window.TitleText:SetText(TITLE) end
	if window.SetPortraitToAsset then pcall(window.SetPortraitToAsset, window, PORTRAIT) end
	if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, window) end

	-- a hint between the title bar and the list (two short lines at most), until the
	-- trainer's grimoires are read
	local hint = window:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	hint:SetPoint("LEFT", window, "TOPLEFT", 64, -43)
	hint:SetPoint("RIGHT", window, "TOPRIGHT", -16, -43)
	hint:SetJustifyH("LEFT")
	hint:SetWordWrap(true)
	if hint.SetMaxLines then hint:SetMaxLines(2) end
	hint:SetText(L.trainerHint)
	window.Hint = hint

	local inset = window.Inset or window
	local scroll = CreateFrame("ScrollFrame", "DemonGrimoireScroll", inset, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -6)
	scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -28, 6)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(WIDTH - 60, 1)
	scroll:SetScrollChild(content)

	-- the template's close button uses HideUIPanel, protected in combat: hide directly
	local close = window.CloseButton or _G["DemonGrimoireFrameCloseButton"]
	if close then close:SetScript("OnClick", function() window:Hide() end) end

	window:SetScript("OnShow", RefreshWindow)
	tinsert(UISpecialFrames, "DemonGrimoireFrame")
	window:Hide()
end

local isWarlock

local function ToggleWindow()
	if not char then return end
	if not isWarlock then
		Print(L.notWarlock)
		return
	end
	if not window then BuildWindow() end
	window:SetShown(not window:IsShown())
end

-- the game's AddOns menu (by the minimap)
function DemonGrimoire_OnAddonCompartmentClick()
	ToggleWindow()
end

-- Registered here rather than in the .toc so the menu keeps the plain icon: the .toc's
-- IconTexture (the AddOns list) carries Zul's Toolkit's mark.
if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
	AddonCompartmentFrame:RegisterAddon({
		text = "DemonGrimoire",
		icon = "Interface\\AddOns\\DemonGrimoire\\Media\\Compartment",
		func = function() DemonGrimoire_OnAddonCompartmentClick() end,
	})
end

--------------------------------------------------------------------------------
-- Chat: /dg print, /dg diag
--------------------------------------------------------------------------------

local function PrintList()
	local recorded, unseen = DemonList()
	if #recorded == 0 and #unseen == 0 then
		Print(L.none)
		return
	end
	for _, demon in ipairs(recorded) do
		local parts = {}
		for _, spell in ipairs(demon.spells or {}) do
			table.insert(parts, spell.rank and ("%s %d"):format(spell.name, spell.rank) or spell.name)
		end
		Print(("|cffffd100%s|r: %s"):format(demon.name, #parts > 0 and table.concat(parts, ", ") or L.noSpells))
	end
	for _, entry in ipairs(unseen) do
		Print(("|cff999999%s|r: %s"):format(entry.name, L.notSeen))
	end
end

-- what the addon sees of the pet now (English on purpose: it goes into bug reports)
local function Diag()
	Print("diag")
	print(("  pet: %s, family: %s, charmed: %s, last cast: %s, last summon: %s"):format(
		tostring(Call(UnitExists, "pet")), tostring(Call(UnitCreatureFamily, "pet")),
		tostring(Call(UnitIsCharmed, "pet")), tostring(lastCast), tostring(lastSummon)))
	local count = NumPetSpells()
	print(("  pet spellbook items: %d (C_SpellBook: %s)"):format(count, tostring(C_SpellBook and PET_BANK and true or false)))
	for slot = 1, count do
		local item = PetBookItem(slot)
		if item then
			print(("  %d. %s [%s] %s spell %s%s%s"):format(slot, tostring(item.name), tostring(item.kind),
				tostring(item.sub), tostring(item.spellID), item.passive and " passive" or "",
				IsSpell(item) and "" or " (skipped)"))
		end
	end
	for _, spellID in ipairs(SUMMONS) do
		print(("  %s (%d): %s"):format(tostring(SpellName(spellID)), spellID, PlayerKnows(spellID) and "known" or "-"))
	end
	local g = db and db.grimoires
	if type(g) == "table" and type(g.spells) == "table" then
		print(("  grimoires (%s, prefix %q):"):format(tostring(g.locale), tostring(g.prefix)))
		for spellName, entry in pairs(g.spells) do
			local ranks = {}
			for r, lvl in pairs(entry.ranks) do table.insert(ranks, ("%d@%d"):format(r, lvl)) end
			table.sort(ranks)
			print(("    %s [%s]: %s"):format(spellName, tostring(entry.demon), table.concat(ranks, " ")))
		end
	else
		print("  grimoires: none read yet")
	end
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, ...)
	if event == "PLAYER_LOGIN" then
		DemonGrimoireDB = type(DemonGrimoireDB) == "table" and DemonGrimoireDB or {}
		DemonGrimoireCharDB = type(DemonGrimoireCharDB) == "table" and DemonGrimoireCharDB or {}
		db, char = DemonGrimoireDB, DemonGrimoireCharDB
		char.demons = type(char.demons) == "table" and char.demons or {}

		isWarlock = select(2, UnitClass("player")) == "WARLOCK"
		if not isWarlock then return end
		events:RegisterEvent("PLAYER_ENTERING_WORLD")
		events:RegisterEvent("SPELLS_CHANGED")
		events:RegisterEvent("PET_BAR_UPDATE")
		events:RegisterUnitEvent("UNIT_PET", "player")
		events:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
		events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		events:RegisterEvent("MERCHANT_SHOW")
		events:RegisterEvent("MERCHANT_UPDATE")
		return
	end

	if event == "UNIT_SPELLCAST_START" then
		local spellID = Plain((select(3, ...)))
		if spellID then casting[spellID] = true end
		return
	end

	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		local spellID = Plain((select(3, ...)))
		if spellID and ENSLAVE[spellID] then
			lastCast, lastSummon = "enslave", nil
		elseif spellID and (SUMMON_ORDER[spellID] or casting[spellID]) then
			lastCast, lastSummon, lastSummonAt = "summon", spellID, GetTime()
		end
		casting = {}
		return
	end

	if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
		ScheduleMerchantScan()
		return
	end

	if event == "UNIT_PET" then petChangedAt = GetTime() end
	if event == "UNIT_PET" and not Call(UnitExists, "pet") then
		-- the pet is gone: whatever comes next is a fresh one
		if lastCast == "enslave" then lastCast = nil end
		RefreshWindow()
		return
	end

	ScheduleRecord(event == "PLAYER_ENTERING_WORLD" and 2 or 0.5)
	RefreshWindow()
end)

--------------------------------------------------------------------------------
-- /dg
--------------------------------------------------------------------------------

SLASH_DEMONGRIMOIRE1 = "/dg"
SLASH_DEMONGRIMOIRE2 = "/demongrimoire"
SlashCmdList.DEMONGRIMOIRE = function(msg)
	if not char then return end
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "print" or msg == "list" then
		if isWarlock then PrintList() else Print(L.notWarlock) end
	elseif msg == "reset" then
		char.demons = {}
		Print(L.forgotten)
		ScheduleRecord(0.1)
		RefreshWindow()
	elseif msg == "diag" then
		Diag()
	elseif msg == "help" or msg == "?" then
		Print(L.help)
	else
		ToggleWindow()
	end
end
