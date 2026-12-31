-- The bag, the equipment and the list a slot opens on the keyboard's character panel, against
-- objects that behave as the game's (tests/game-fixture.lua): what a row says of its item, and
-- what Enter and the item's menu do. Names and nesting are from CharacterPanel.xaml,
-- CharacterSheetTemplates_k.xaml and DataTemplates.xaml (Patch 8).
local root = assert(arg[1])
local K = assert(loadfile(root .. "/lua/a11y-graph.lua"))()
Tooltips = assert(loadfile(root .. "/lua/a11y-tooltips.lua"))()
TooltipSource = assert(loadfile(root .. "/lua/a11y-tooltip-source.lua"))()
InventoryGraph = assert(loadfile(root .. "/lua/a11y-graph-inventory.lua"))()
PanelsGraph = assert(loadfile(root .. "/lua/a11y-graph-panels.lua"))()
local Host = assert(loadfile(root .. "/lua/a11y-graph-host.lua"))()
local Nav = assert(loadfile(root .. "/lua/a11y-graph-nav.lua"))()
local game = assert(loadfile(root .. "/tests/game-fixture.lua"))().new()
local checks = 0
local function check(ok, message) checks = checks + 1; assert(ok, message) end
local node = game.view
local function text(s, name) return node("TextBlock", { Text = s, Name = name }) end
local function items(list) return game.list("Noesis::BaseCollection", list) end
local TWO_HANDED, WARES = "h71bfc5dcg7f7dg4f57gbae4g047a4a7f6fc2", "h312452fbg64ddg44d0gaab4g5e3ed03689be"
local loca = { ha1ff7c28g1ddcg41d2g92e4g3b15371c596d = "Equipped", h7660812bg5518g4b67g8fbdg835faf6ef636 = "Equipped by [1]",
    h823595e6g550fg4614gb1ddgdcd323bb4c69 = "Empty", [TWO_HANDED] = '<LSTag Tooltip="TwoHanded">Two-Handed</LSTag>',
    [WARES] = "Wares", heb7ba0d5g7f4cg49e9g9ce2g86cf5e5bd277 = "[Rare]" }
Lang = { t = function(key, fallback) return loca[key] or fallback or key end,
    f = function(key, fallback, ...)
        if not loca[key] then return string.format(fallback, ...) end
        local values = { ... }
        return (loca[key]:gsub("%[(%d)%]", function(i) return tostring(values[tonumber(i)]) end))
    end }

local now, published, queue, spoken = 0, nil, {}, {}
local canvas = node("Canvas")
Ext = { Graph = game.graph(function() return canvas end),
    Loca = { GetTranslatedString = function(handle) return loca[handle] or handle end } }
Pad = { HUD_WIDGETS = { HotBar = true } }
function Ext.Graph.IsKeyboardMode() return true end
function Ext.Graph.CanOwnInput() return true end
function Ext.Graph.FocusControl() return true end
function Ext.Graph.ScrollItemIntoView() return true end
function Ext.Graph.SetControlValue(control, name, value)
    game.behind(control).props[name] = value
    return true
end
local pressed
function Ext.Graph.Activate(control) pressed(game.behind(control)); return true end
function Host.time() return now end
function Host.speak(line) spoken[#spoken + 1] = line end
function Host.log() end
function Host.trace() end
function Host.publish(context, keys) published = { context = context, keys = keys }; return true end
function Host.poll() local e = table.remove(queue, 1); if e then return e.context, e.key end end
function Host.release() published, queue = nil, {} end
function Host.subscribe() return 1 end
function Host.unsubscribe() end
local function snap() return assert(game.update(Host.snapshot)) end
local function perform(...) return game.update(Host.perform, ...) end
local function row(key) for _, e in ipairs(snap().entries) do if e.key == key then return e end end end
local function tick(nav) now = now + 100; game.update(nav.tick) end
local function key(nav, value)
    queue[#queue + 1] = { context = assert(published, "input context published").context, key = value }
    tick(nav)
end
local function last() return spoken[#spoken] or "" end

-- The item's Equipped is an enum of its own (DataTemplates.xaml compares it with NotEquipped; the
-- type's name is in the binary), EquippedBy the wearer.
local function worn(state) return game.enum("gui::VMItem::EPartyEquippedType", state, state == "NotEquipped" and 0 or 1) end
local function item(name, extra)
    local props = { Name = name, Count = 1, EntityUUID = name:lower(), IsNew = false, IsStolen = false,
        IsEquipment = true, Equipped = worn("NotEquipped"), EquippedBy = game.none }
    for k, v in pairs(extra or {}) do props[k] = v end
    return node("ls.VMItem", props)
end
local tav, gale = node("ls.Character", { Name = "Tav" }), node("ls.Character", { Name = "Gale" })
local dagger, rope = item("Dagger"), item("Rope", { IsEquipment = false })
local violin, lute, drum = item("Violin", { Equipped = worn("Equipped"), EquippedBy = tav }), item("Lute"),
    item("Drum", { Equipped = worn("Equipped"), EquippedBy = gale })

local model = node("ls.DCAlchemy", { CurrentPlayer = node("ls.LocalPlayer", { SelectedCharacter = tav, PartyGold = 10 }) })
local function bagCell(it)
    return node("ListBoxItem", { DataContext = node("ls.VMInventorySlot", { Object = it }) },
        { node("ls.LSEntityObject", { Name = "invCellBase", DataContext = it }) })
end
local bag = node("ListBox", { Name = "InventoryHolder", HasItems = true }, { bagCell(dagger), bagCell(rope) })
local function slot(slotType, it, how)
    return node("ls.LSButton", { Name = "Equipment" .. slotType .. "Slot", IsEnabled = true, DataContext = node("ls.VMEquipmentSlot",
        { SlotType = game.enum("gui::VMEquipmentSlot::ESlotType", slotType, 1), Item = it or game.none, IsEnabled = true,
          IsNew = false, EquippedType = game.enum("gui::VMEquipmentSlot::EEquippedType", how or (it and "Equipped" or "None"), 1) }) },
        { node("Grid", { Name = "root" }) })
end
local instrument = slot("MusicalInstrument", violin)
local bow = item("Longbow", { IsStolen = true })
local equipment = node("Control", { Name = "EquipmentHolder" }, { instrument, slot("RangedMainHand", bow),
    slot("RangedOffHand", bow, "FromTwoHanded"), slot("MeleeMainHand", item("Mace")), slot("MeleeOffHand") })
-- The list a slot opens: each cell an LSButton around invCellBase (SingleClickBaseInvContainerItemStyle).
local function listCell(it)
    return node("ListBoxItem", { DataContext = node("ls.VMInventorySlot", { Object = it }) },
        { node("ls.LSButton", { IsEnabled = true }, { node("ls.LSEntityObject", { Name = "invCellBase", DataContext = it }) }) })
end
local popup = node("ls.LSNineSliceImage", { Name = "EquipmentInvHolder", Visibility = "Collapsed" }, {
    text("Instrument", "EquipmentFilterHeader"),
    node("ListBox", { Name = "PopOutInventoryHolder" }, { listCell(violin), listCell(lute), listCell(drum) }) })
local panel = node("ls.UIWidget", { Name = "CharacterPanel", ContextName = "Alchemy", DataContext = model }, {
    node("Grid", { Name = "CharacterSheetPage" }, { equipment, bag }), popup })
canvas.children = { panel }

-- The list a slot opens marks what is worn, and by whom.
popup.props.Visibility = "Visible"
check(snap().key == "InventoryAvailable", "the slot's list is the screen")
check(row("available/violin").reason == "Equipped", "the worn item of the list says so: " .. tostring(row("available/violin").reason))
check(row("available/lute").reason == nil, "one that nobody wears has no mark")
check(row("available/drum").reason == "Equipped by Gale", "one a companion wears names the wearer: " .. tostring(row("available/drum").reason))
popup.props.Visibility = "Collapsed"
check(row("slot/MusicalInstrument").reason == nil, "the slot itself is not marked, it is the equipment")
check(row("item/dagger").reason == nil, "nor is an item in the bag")

-- A bow fills both hands' slots with itself; the second one is taken, not a second bow.
check(row("slot/RangedMainHand").label == "RangedMainHand: Longbow" and row("slot/RangedMainHand").reason == "stolen",
    "the main hand names the bow")
check(row("slot/RangedOffHand").label == "RangedOffHand: Two-Handed" and row("slot/RangedOffHand").reason == nil,
    "the second hand says it is taken: " .. row("slot/RangedOffHand").label)
check(row("slot/MeleeMainHand").label == "MeleeMainHand: Mace" and row("slot/MeleeOffHand").label == "MeleeOffHand: Empty",
    "a one-handed weapon leaves the other hand free")

-- What the picture tells of a thing in the bag: wares, a rarity above common, and on a container the
-- number of things in it and whether some are new (ContainerInfoStyle: Inventories, NewItemsInside).
local function holding(...)
    local slots = {}
    for i, it in ipairs({ ... }) do slots[i] = node("ls.VMInventorySlot", { Index = i - 1, Object = it }) end
    return items({ node("ls.VMInventory", { Slots = items(slots) }) })
end
local rarity = function(label) return game.enum("ItemDataRarity", label, 1) end
dagger.props.IsWare, dagger.props.Rarity, dagger.props.IsNew, dagger.props.IsContainer = true, rarity("Rare"), true, false
rope.props.IsContainer, rope.props.Inventories, rope.props.NewItemsInside, rope.props.Rarity =
    true, holding(item("Gem"), game.none, item("Key")), false, rarity("Common")
now = now + 5000
check(row("item/dagger").reason == "new, Wares, Rare", "wares and rarity follow new: " .. tostring(row("item/dagger").reason))
check(row("item/rope").reason == "contains 2", "a container says how much it holds, without its empty slots: " .. tostring(row("item/rope").reason))
rope.props.NewItemsInside = true
now = now + 1000 -- past the host's one-second reread
check(row("item/rope").reason == "contains 2, some new", "and that new things are among it")
rope.props.Inventories, rope.props.NewItemsInside = holding(game.none), false
now = now + 1000
check(row("item/rope").reason == nil, "an empty one shows no number and says none")
dagger.props.IsWare, dagger.props.Rarity, dagger.props.IsNew = false, rarity("Common"), false
now = now + 1000

-- Landing on something new takes the mark away, as the pointer does (ClearItemNewFlag(item);
-- UpdateEquipmentSlotNewFlagCommand(slot) on the paperdoll), after the row was said.
local ran = {}
local function command(name, act)
    model.props[name] = node("ls.DelegateCommand")
    model.props[name].CanExecute = function() return true end
    model.props[name].Execute = function(_, parameter)
        ran[#ran + 1] = { name = name, parameter = game.behind(parameter) }
        act(game.behind(parameter).props)
    end
end
command("ClearItemNewFlag", function(props) props.IsNew = false end)
command("UpdateEquipmentSlotNewFlagCommand", function(props) props.IsNew = false end)
dagger.props.IsNew, dagger.props.IsStolen = true, true
local slotModel = instrument.props.DataContext
violin.props.IsNew, slotModel.props.IsNew = true, true
local nav = Nav.new(Host, K)
nav.start(); tick(nav)
check(last():find("Dagger", 1, true) and last():find("new, stolen", 1, true), "the first landing says new: " .. last())
check(#ran == 1 and ran[1].name == "ClearItemNewFlag" and ran[1].parameter == dagger, "and the game is told of the visit, once")
local said = #spoken
tick(nav); tick(nav)
check(#spoken == said and row("item/dagger").reason == "stolen", "the mark going is not said, nor the one that stays: " .. last())
key(nav, "DOWN")
check(#ran == 1, "a thing that is not new tells the game nothing")
key(nav, "UP")
check(last():find("Dagger, stolen", 1, true) and #ran == 1, "the next landing no longer says new: " .. last())
check(perform(snap().context, "slot/MusicalInstrument", "focus") and #ran == 2 and ran[2].parameter == slotModel
    and ran[2].name == "UpdateEquipmentSlotNewFlagCommand", "a slot has its own command")
dagger.props.IsStolen, violin.props.IsNew = false, false
tick(nav)
said = #spoken
dagger.props.IsStolen = true
key(nav, "HOME")
check(#spoken > said and last():find("stolen", 1, true), "a mark an item gains under the cursor is said")
dagger.props.IsStolen = false
nav.stop()

-- Putting on and taking off. The two halves of the mod are joined as in the game: the server hears
-- Osiris' Equipped(item, character) and Unequipped(item, character), the item as template name and
-- uuid ("WPN_HUM_Shield_A_0_12d5d491-...", Osiris log of 2026-12-26), and tells the client.
_P = function() end
local osiris, received, sent = {}, {}, nil
Ext.Osiris = { RegisterListener = function(name, arity, _, handler) osiris[name .. "/" .. arity] = handler end }
Ext.Json = { Stringify = function(message) sent = message; return "message" end, Parse = function() return sent end }
Ext.Net = { BroadcastMessage = function(channel, body)
    for _, handler in ipairs(received) do handler({ Channel = channel, Payload = body }) end
end, PostMessageToServer = function() end }
Ext.Events = { NetMessage = { Subscribe = function(_, handler) received[#received + 1] = handler; return #received end } }
Ext.Utils = { MonotonicTime = function() return now end }
A11y = assert(loadfile(root .. "/lua/a11y-menu.lua"))()
assert(loadfile(root .. "/lua/a11y-nav.lua"))().listen()
assert(loadfile(root .. "/lua/a11y-nav-server.lua"))().wearListen()
local function story(event, uuid)
    game.call(osiris[event .. "/2"], "WPN_HUM_Thing_A_0_" .. uuid, "S_Player_Tav_c774d764-4a17-48dc-b470-32ace9ce447d")
end
local daggerId, violinId = "12d5d491-0080-c9d8-0ba4-81f57e05fecf", "9e04fdc5-9b27-90ee-4b8e-3476cd5c12ed"
dagger.props.EntityUUID, violin.props.EntityUUID = daggerId, violinId
local used
command("UseGameObject", function(props) used = props.Name end)

nav = Nav.new(Host, K)
nav.start(); tick(nav)
key(nav, "HOME")
local cells = bag.children
said = #spoken
key(nav, "RETURN")
check(used == "Dagger" and #spoken == said, "Enter uses the item, and nothing is said before the game answers")
story("Equipped", "00000000-0000-0000-0000-000000000000")
story("Equipped", daggerId)
tick(nav)
check(#spoken == said, "the event alone waits for the bag")
bag.children = { cells[2] }
tick(nav); tick(nav)
check(#spoken == said + 2 and last() == "Dagger: Equipped",
    "the row the cursor goes to is said, then what became of the item: " .. table.concat(spoken, " | ", said))
for _ = 1, 15 do tick(nav) end
check(#spoken == said + 2, "answered once")

nav.stop()
bag.children = cells
now = now + 5000
nav = Nav.new(Host, K)
nav.start(); tick(nav)
said = #spoken
key(nav, "RETURN")
for _ = 1, 9 do tick(nav) end
check(#spoken == said, "a press is given its second")
tick(nav); tick(nav)
check(#spoken == said + 1 and last() == "Nothing happened", "a press nothing came of says so: " .. last())
key(nav, "DOWN")
said = #spoken
key(nav, "RETURN")
check(used == "Rope", "a thing that is not worn is used")
for _ = 1, 15 do tick(nav) end
check(#spoken == said, "and has no such answer")

-- In the slot's list the item stays, and its mark is the answer.
local dress
violin.props.Rarity = rarity("Rare") -- a mark that stays is not said again with the one that changes
function pressed() if dress then dress() end end
popup.props.Visibility = "Visible"
tick(nav)
key(nav, "HOME")
dress = function() violin.props.Equipped, violin.props.EquippedBy = worn("NotEquipped"), game.none; story("Unequipped", violinId) end
said = #spoken
key(nav, "RETURN"); tick(nav); tick(nav)
check(#spoken == said + 1 and last() == "Violin: taken off", "Enter on the worn item takes it off, and says so: " .. last())
dress = function() violin.props.Equipped, violin.props.EquippedBy = worn("Equipped"), tav; story("Equipped", violinId) end
said = #spoken
key(nav, "RETURN"); tick(nav); tick(nav)
check(#spoken == said + 1 and last() == "Equipped", "put on again it is said once, by the row: " .. last())
dress = nil
said = #spoken
key(nav, "RETURN")
for _ = 1, 12 do tick(nav) end
check(#spoken == said + 1 and last() == "Nothing happened", "a press the list shows nothing of says so")
key(nav, "RETURN")
popup.props.Visibility = "Collapsed"
bag.children = { cells[2] }
now = now + 60000
said = #spoken
tick(nav); tick(nav)
check(table.concat(spoken, "|", said + 1):find("Nothing happened", 1, true) == nil, "a press left behind long ago is not answered")
bag.children = cells
nav.stop()

-- The world object's menu (WorldContextMenu.xaml: WorldContextEntity's ContextMenu; rows and their
-- Header from DefaultTheme.Styles.xaml). A row's command leaves the menu open, as every log has it.
local function menuRow(label, extra)
    local header = { Header = label, IsTitle = false, IsIndented = false, IsEnabled = true }
    local props = { IsEnabled = true, Command = node("ls.DelegateCommand"), Header = node("ls.VMContextMenuItem", header) }
    for k, v in pairs(extra or {}) do props[k] = v end
    return node("ls.ContextMenuItem", props)
end
-- IsLegal sits on the row itself; the game colours the text by it (DefaultTheme.Styles.xaml).
local use, attack = menuRow("Use", { IsLegal = true }), menuRow("Attack", { IsLegal = false })
local menu = node("ls.ContextMenu", { IsOpen = true }, { use, attack })
local world = node("ls.UIWidget", { Name = "WorldContextMenu", ContextName = "WorldContextMenu" },
    { node("Control", { Name = "WorldContextEntity", ContextMenu = menu }) })
canvas.children = { world }
now = now + 5000
local order, takes = {}, true
function Ext.Graph.RunCommand(control)
    order[#order + 1] = game.behind(control).props.Header.props.Header .. (menu.props.IsOpen and ", open" or ", closed")
    return takes
end
check(snap().key == "InventoryMenu", "the object's menu is the screen")
check(row("menu/2").reason == "forbidden" and row("menu/1").reason == nil, "a choice that is a crime says forbidden, another nothing")
attack.props.IsEnabled = false
check(row("menu/2").reason == "forbidden" and row("menu/2").enabled == false, "so does one that cannot be chosen now, drawn red too")
attack.props.IsEnabled = true
takes = false
check(not perform(snap().context, "menu/2", "activate") and menu.props.IsOpen, "a choice the game refuses leaves the menu open")
takes = true
check(perform(snap().context, "menu/1", "activate") and not menu.props.IsOpen, "a choice it takes closes the menu")
check(table.concat(order, "|") == "Attack, open|Use, open", "after the command: " .. table.concat(order, "|"))
menu.props.IsOpen = true
check(perform(snap().context, "menu/1", "focus") and menu.props.IsOpen, "walking the menu does not close it")
canvas.children = { panel }

-- Backspace on an item whose menu the game never opens (2026-12-26, on a slot: silence).
nav = Nav.new(Host, K)
nav.start(); tick(nav); key(nav, "HOME")
local openMenu = Ext.Graph.OpenContextMenu
Ext.Graph.OpenContextMenu = function() return true end
said = #spoken
key(nav, "BACKSPACE")
for _ = 1, 8 do tick(nav) end
check(#spoken == said, "the menu is given its second: " .. last())
for _ = 1, 6 do tick(nav) end
check(#spoken == said + 1 and last() == "unavailable", "then it is said that none came, once: " .. last())
Ext.Graph.OpenContextMenu = openMenu
nav.stop()

-- Alchemy: an ingredient's kind, name and count are one line (CraftingSlot: Title, Name, Count); a
-- count after a button is not the ingredient's.
panel.children[1].props.Visibility = "Collapsed"
panel.children[3] = node("Grid", { Name = "AlchemyPanel" }, { node("StackPanel", { Name = "EntryRoot" },
    { text("Salt:", "Title"), text("Bogrot", "Name"), text("0/1", "Count") }),
    node("ls.LSButton", { Name = "ExtractCraftingButton", IsEnabled = true }, { text("Extract") }), text("2/3", "ExtractResultCount") })
now = now + 5000
local lines = {}
for _, e in ipairs(snap().entries) do if e.stop == "craft" then lines[#lines + 1] = e.label end end
check(table.concat(lines, "|") == "Salt: Bogrot, 0/1|Extract|2/3", "each count stands with its own line: " .. table.concat(lines, "|"))

print("graph-items: " .. checks .. " checks passed")
