local root = assert(arg[1])
local K = assert(loadfile(root .. "/lua/a11y-graph.lua"))()
Tooltips = assert(loadfile(root .. "/lua/a11y-tooltips.lua"))()
TooltipSource = assert(loadfile(root .. "/lua/a11y-tooltip-source.lua"))()
LootGraph = assert(loadfile(root .. "/lua/a11y-graph-loot.lua"))()
local Host = assert(loadfile(root .. "/lua/a11y-graph-host.lua"))()
local Nav = assert(loadfile(root .. "/lua/a11y-graph-nav.lua"))()
local checks, serial = 0, 0
local function check(ok, message) checks = checks + 1; assert(ok, message) end
local function node(kind, props, children)
    serial = serial + 1
    local id = serial
    return setmetatable({ Type = kind, props = props or {}, children = children or {} },
        { __tostring = function() return kind .. ":" .. id end })
end
local now, published, queue, spoken, interrupts = 0, nil, {}, {}, {}
Ext = { Graph = {}, Loca = { GetTranslatedString = function(handle) return handle end } }
local canvas = node("Canvas")
Pad = { HUD_WIDGETS = { HotBar = true } }
function Ext.Graph.GetRoot() return canvas end
function Ext.Graph.Read(o, name) return o.props[name] ~= nil, o.props[name] end
function Ext.Graph.Children(o) return o.children end
function Ext.Graph.IsAvailable() return true end
function Ext.Graph.IsKeyboardMode() return true end
function Ext.Graph.CanOwnInput() return true end
function Ext.Graph.FocusControl() return true end
function Ext.Graph.Activate() error("loot must not click controls") end
function Host.time() return now end
function Host.speak(line, interrupt)
    spoken[#spoken + 1] = line
    interrupts[#spoken] = interrupt
end
function Host.log() end
function Host.trace() end
function Host.publish(context, keys) published = { context = context, keys = keys }; return true end
function Host.poll() local e = table.remove(queue, 1); if e then return e.context, e.key end end
function Host.release() published, queue = nil, {} end
function Host.subscribe() return 1 end
function Host.unsubscribe() end
local function entry(s, key) for _, row in ipairs(s.entries) do if row.key == key then return row end end end
local function tick(nav) now = now + 100; nav.tick() end
local function key(nav, value)
    check(published ~= nil, "input context published")
    queue[#queue + 1] = { context = published.context, key = value }
    tick(nav)
end

local executed = {}
local function command(name, refuse)
    local cmd = node("ls.DelegateCommand")
    function cmd:CanExecute(parameter) return not refuse end
    function cmd:Execute(parameter) executed[#executed + 1] = { name = name, parameter = parameter } end
    return node("ls.VMCommand", { ActionCommand = cmd })
end
local function item(name, extra)
    local props = { Name = name, Count = 1 }
    for k, v in pairs(extra or {}) do props[k] = v end
    return node("ls.VMItem", props)
end
local potion = item("Potion of Healing", { Count = 3, EntityUUID = "p-1", Gold = 50,
    Description = "Drink to heal.", Stats = node("Stats", { Weight = node("W", { Value = 0.5 }) }) })
local dagger = item("Dagger", { EntityUUID = "d-1", IsStolen = true })
local slots = { node("ls.VMInventorySlot", { Index = 0, Object = potion }),
    node("ls.VMInventorySlot", { Index = 1 }),
    node("ls.VMInventorySlot", { Index = 2, Object = dagger }) }
local body = node("ls.Character", { Name = "Dead Imp", LootInventory = node("Inv", { Slots = slots }) })
local bag = node("ls.Item", { Name = "Pouch", LootInventory = node("Inv", { Slots = {} }) })
local opened = { body }
local model = node("gui::DCContainerInventory", {
    CurrentPlayer = node("Player", { ContainerInventoryList = opened }),
    TakeItemCommand = command("take"), TakeAllAndCloseCommand = command("all") })
local widget = node("ls.UIWidget", { Name = "ContainerWidget", ContextName = "ContainerInventory", DataContext = model })
local hotbar = node("ls.UIWidget", { Name = "HotBar" }, { node("ls.LSButton", { Name = "slot" }) })
canvas.children = { hotbar, widget }

local snapshot = assert(Host.snapshot())
check(snapshot.key == "Loot" and snapshot.title == "Dead Imp", "loot window recognized over the HUD, titled by its container")
check(entry(snapshot, "item/1/p-1").label == "Potion of Healing, quantity 3", "stack count spoken")
check(entry(snapshot, "item/1/d-1").label == "Dagger, stolen", "stolen item marked")
_G.WorldUI = { host = { stealing = function(id) return id == "p-1" end } }
local marked = assert(Host.snapshot())
check(entry(marked, "item/1/p-1").label == "Potion of Healing, quantity 3, steal", "an item someone else owns says steal")
check(entry(marked, "item/1/d-1").label == "Dagger, stolen", "one nobody else owns does not")
-- The game's EntityUUID is a value of its own, not a Lua string: asked by its text.
local uuidValue = setmetatable({}, { __tostring = function() return "p-1" end })
potion.props.EntityUUID = uuidValue
local asValue = assert(Host.snapshot())
local stealLine
for _, e in ipairs(asValue.entries) do if e.label and e.label:find("Potion", 1, true) then stealLine = e.label end end
check(stealLine == "Potion of Healing, quantity 3, steal", "an EntityUUID that is no string is asked by its text: " .. tostring(stealLine))
potion.props.EntityUUID = "p-1"
_G.WorldUI = nil
check(#snapshot.entries == 3, "empty slots are skipped")
check(snapshot.initialKey == "item/1/p-1", "focus starts on the first item")
check(entry(snapshot, "takeAll").stop == "actions", "Take all is its own group")
local page = Host.tooltip(snapshot.context, "item/1/p-1")
local lines = {}
for _, line in ipairs(page and page.lines or {}) do lines[#lines + 1] = line.text end
local described = table.concat(lines, " ")
check(described:find("Drink to heal.", 1, true) and described:find("50", 1, true) and described:find("0.5", 1, true),
    "Space reads description, value and weight")

check(Host.perform(snapshot.context, "item/1/d-1", "focus"), "focusing an item needs no control")
check(#executed == 0, "browsing takes nothing")
check(Host.perform(snapshot.context, "item/1/d-1", "activate"), "Enter takes the item")
check(executed[1].name == "take" and executed[1].parameter == dagger, "TakeItemCommand receives the item view model")
check(Host.perform(snapshot.context, "takeAll", "activate") and executed[2].name == "all"
    and executed[2].parameter == nil, "Take all runs TakeAllAndCloseCommand")
model.props.TakeItemCommand = command("take", true)
snapshot = assert(Host.snapshot())
check(not Host.perform(snapshot.context, "item/1/p-1", "activate") and #executed == 2, "a refused command is not executed")
model.props.TakeItemCommand = command("take")
snapshot = assert(Host.snapshot())
local stale = snapshot.context
slots[1].props.Object = nil
check(not Host.perform(stale, "item/1/p-1", "activate"), "a stale view is rejected after an item leaves")

opened[2] = bag
snapshot = assert(Host.snapshot())
check(snapshot.title == "Loot" and snapshot.stopTitles["container/2"] == "Pouch", "several containers get their own groups")
check(entry(snapshot, "empty/2").label == "Empty", "an empty container says so")

opened[2] = nil
slots[1].props.Object = potion
local nav = Nav.new(Host, K)
nav.start(); tick(nav)
check(spoken[#spoken]:find("Dead Imp", 1, true) and spoken[#spoken]:find("Potion of Healing", 1, true),
    "opening announces container and first item")
local keys = {}
for _, k in ipairs(published.keys) do keys[k] = true end
check(not keys.ESCAPE, "Escape stays with the game, which closes the window")
key(nav, "DOWN")
check(spoken[#spoken]:find("Dagger", 1, true), "Down moves to the next item")
key(nav, "RETURN")
check(executed[#executed].parameter == dagger, "Enter on the focused item takes it")
slots[3].props.Object = nil
tick(nav)
check(not spoken[#spoken]:find("Dagger", 1, true), "focus moves off a taken item")
-- One refresh rule for both devices (a11y-graph-host H.snapshot). With no key for a while, a scan
-- whose mark (the item in each slot) is unchanged keeps the last read; a change the mark does not
-- cover waits for the reread a second after the last whole read; an item leaving, or a key, reads
-- the window whole at once.
for _ = 1, 12 do tick(nav) end
now = now + 1000
local whole = assert(Host.snapshot())
now = now + 100
check(Host.snapshot() == whole, "an unchanged window keeps its last read")
potion.props.Count = 4
now = now + 100
check(Host.snapshot() == whole, "a count changed in place waits for the reread")
now = now + 900
local reread = assert(Host.snapshot())
check(reread ~= whole and entry(reread, "item/1/p-1").label == "Potion of Healing, quantity 4", "and is heard within a second")
key(nav, "UP")
check(Host.snapshot() ~= reread, "a key reads the window whole")
for _ = 1, 5 do tick(nav) end
local settled = assert(Host.snapshot())
now = now + 100
check(Host.snapshot() == settled, "and once the key has settled the read is kept again")
slots[1].props.Object = nil
now = now + 100
check(not entry(assert(Host.snapshot()), "item/1/p-1"), "an item taken by the game changes the mark and is read at once")
slots[1].props.Object = potion; potion.props.Count = 3

opened[1] = nil
check(not Host.snapshot(), "a closed loot list releases input")
-- The keyboard pickpocket page selects the game's slot before using its Steal button.
local ring = item("Ring", { EntityUUID = "r-1" })
local ringSlot = node("ls.VMInventorySlot", { Index = 0, Object = ring })
local gold = item("Gold", { EntityUUID = "g-1", Count = 100 })
local goldSlot = node("ls.VMInventorySlot", { Index = 7, Object = gold })
local roll = node("Roll", { DifficultyCheck = 0, Chance = -1 })
local pickModel = node("ls.DCPickpocket", { Roll = roll,
    Container = node("ls.Character", { Name = "Mattis", Inventory = node("Inv", { Slots = { ringSlot, goldSlot } }) }) })
local steal = node("ls.LSButton", { Name = "StealBtn", IsEnabled = false }, { node("TextBlock", { Text = "Steal" }) })
local close = node("ls.LSButton", { Name = "CloseBtn" })
local pickList = node("ListBox", { Name = "inventoryListBox" })
local pickPage = node("ls.UIWidget", { Name = "Pickpocket", ContextName = "Pickpocket", DataContext = pickModel },
    { pickList, steal, close })
local picked
function Ext.Graph.SetControlValue(control, property, slot)
    assert(control == pickList and property == "SelectedItem")
    control.props.SelectedItem = slot
    return true
end
function Ext.Graph.ScrollItemIntoView() return true end
function Ext.Graph.Activate(control)
    if control == close then canvas.children = { hotbar }; return true end
    assert(control == steal and steal.props.IsEnabled and steal.props.CommandParameter == pickList.props.SelectedItem)
    picked = steal.props.CommandParameter
    return true
end
canvas.children = { hotbar, pickPage }
tick(nav)
key(nav, "DOWN")
check(spoken[#spoken]:find("Gold, quantity 100", 1, true) and not pickList.props.SelectedItem and not picked,
    "browsing reads the item without selecting or stealing it")

local beforeSelection = #spoken
key(nav, "RETURN")
check(pickList.props.SelectedItem == goldSlot and not picked
    and #spoken == beforeSelection + 1 and spoken[#spoken] == "Selected item: Gold, quantity 100",
    "Enter selects the item and says its name once before the difficulty is ready")

steal.props.CommandParameter, steal.props.IsEnabled = ringSlot, true
roll.props.DifficultyCheck, roll.props.Chance = 15, 0.3
snapshot = assert(Host.snapshot())
check(not snapshot.passiveSpeech and not Host.perform(snapshot.context, "button/StealBtn", "activate") and not picked,
    "with several items, Steal rejects a stale target and the preview stays silent")

ringSlot.props.Object = nil
steal.props.CommandParameter = goldSlot
tick(nav)
check(#spoken == beforeSelection + 2 and spoken[#spoken] == "Difficulty: 15" and interrupts[#spoken] == false,
    "the queued difficulty follows the selection without repeating the item")
key(nav, "TAB")
check(spoken[#spoken]:find("Steal 100 Gold. Difficulty 15.", 1, true) and not picked,
    "focusing Steal reads the stack and difficulty without starting a roll")
key(nav, "RETURN")
check(picked == goldSlot, "Enter on Steal uses the selected slot")

Host.speak("Sleight of Hand Successful", false)
local speechCount = #spoken
roll.props.Finished = true
goldSlot.props.Object = nil
tick(nav)
check(#spoken == speechCount and entry(assert(Host.snapshot()), "empty"),
    "the empty list refresh does not interrupt the result")
key(nav, "ESCAPE")
check(canvas.children[2] == nil, "Escape closes the native Pickpocket screen")
print("graph-loot: " .. checks .. " checks passed")
