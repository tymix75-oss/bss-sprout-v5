-- sprout_hopper.lua
-- File: %APPDATA%\Orion\workspace\sprout_hopper.lua
-- BSS Sprout Studio Pro (v5 — Mobile & Ultra Low FPS Edition):
--   - Responsive Viewport UIScale + Touch Drag + Floating Mobile Control Pill
--   - Ultra Low Quality / Potato Mode (Level01 + zero shadows/particles/decals + Billboard ESP)
--   - Hide Other Players & Auto-Cleanup across teleports to prevent mobile/PC crashes & boost FPS
--   - Auto-Claim free Hive, Zero-429 TeleportSwitchServer + Cache API, Fly + Noclip, Speed Lock, Sprinkler
--   - Wiki-matched Sprout Drop Catalog per Sprout type + 3-State Priority Grid
-- Hotkey (PC): F6 | Mobile: Floating Pill | Unload: getgenv().__sprout_hopper.unload()

local Players           = game:GetService("Players")
local HttpService       = game:GetService("HttpService")
local TeleportService   = game:GetService("TeleportService")
local StarterGui        = game:GetService("StarterGui")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedFirst   = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local Lighting          = game:GetService("Lighting")
local Stats             = game:GetService("Stats")
local CoreGui           = game:GetService("CoreGui")

local env = (getgenv and getgenv()) or _G
if env.__sprout_hopper and type(env.__sprout_hopper.unload) == "function" then
    pcall(env.__sprout_hopper.unload)
end
if env.__sprout_studio and type(env.__sprout_studio.unload) == "function" then
    pcall(env.__sprout_studio.unload)
end

-- Purge legacy HUDs & old state schemas so only the redesigned studio remains
pcall(function()
    local roots = { CoreGui }
    if gethui then
        local ok, hui = pcall(gethui)
        if ok and hui then roots[#roots + 1] = hui end
    end
    local lp = Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    if pg then roots[#roots + 1] = pg end
    for _, root in ipairs(roots) do
        for _, gname in ipairs({ "OrionSproutHopper", "OrionBssSproutSuite", "OrionBssSproutStudioPro" }) do
            local old = root:FindFirstChild(gname)
            if old then old:Destroy() end
        end
    end
    if isfile and delfile then
        for _, stale in ipairs({ "sprout_hopper_state.json", "sprout_studio_state.json" }) do
            local ok_e, ex = pcall(isfile, stale)
            if ok_e and ex then pcall(delfile, stale) end
        end
    end
end)

local CONFIG = {
    ScriptFile           = "sprout_hopper.lua",
    ScriptFileCandidates = { "sprout_hopper.lua", "Sprout_hopper.lua", "SproutHopper.lua", "sprout_hopper.txt" },
    RemoteScriptUrl      = "https://raw.githubusercontent.com/tymix75-oss/bss-sprout-v5/main/sprout_hopper.lua",
    StateFile            = "sprout_studio_v4.json",
    CacheFile            = "sprout_hopper_servers.json",
    ToggleKey            = Enum.KeyCode.F6,
    WinWidth             = 600,
    WinHeight            = 520,
    ReplicationSettleSec = 1.6,
    PostHopDelaySec      = 0.8,
    RetryDelaySec        = 2.0,
    CacheTtlSec          = 900,
    VisitedTtlSec        = 1200,
    MaxVisitedEntries    = 300,
    MaxExcludeArgs       = 25,
    TeleportTimeoutSec   = 15,
    UiRefreshIntervalSec = 0.4,
    MaxLogLines          = 50,
    DefaultFlySpeed      = 35,
    DefaultWalkSpeed     = 60,
    FlyArriveDist        = 4.0,
    FlyTargetHeight      = 4.5,
    FlyTimeoutSec        = 45,
    HiveClaimTimeoutSec  = 4.5,
    DefaultQuietSec      = 3.0,
    DefaultMaxWaitSec    = 24,
    PopInitialGraceSec   = 2.2,
    CollectSweepExtraSec = 4.5,
    AfterTokensResumeSec = 0.8,
    DefaultWebhookUrl    = "https://discord.com/api/webhooks/1513848381020307516/y7KC7aJLnnGRR3U1YdvCJLnQdy23TYgyu2kzuzfdBov56oX47_HOi0hAj--jlLExN_6G",
}

local THEME = {
    Bg          = Color3.fromRGB(11, 14, 20),
    Sidebar     = Color3.fromRGB(15, 19, 28),
    HeaderTop   = Color3.fromRGB(20, 25, 38),
    HeaderBot   = Color3.fromRGB(13, 17, 25),
    Card        = Color3.fromRGB(21, 26, 37),
    CardAlt     = Color3.fromRGB(17, 21, 31),
    IconBack    = Color3.fromRGB(30, 37, 52),
    Border      = Color3.fromRGB(43, 52, 74),
    Text        = Color3.fromRGB(242, 245, 250),
    Muted       = Color3.fromRGB(142, 152, 174),
    Blue        = Color3.fromRGB(24, 138, 255),
    Cyan        = Color3.fromRGB(56, 189, 248),
    Green       = Color3.fromRGB(48, 209, 88),
    GreenBg     = Color3.fromRGB(20, 56, 36),
    Gold        = Color3.fromRGB(255, 202, 40),
    GoldBg      = Color3.fromRGB(62, 47, 14),
    GreyBg      = Color3.fromRGB(22, 26, 35),
    GreyBorder  = Color3.fromRGB(54, 62, 78),
    Amber       = Color3.fromRGB(255, 168, 25),
    Red         = Color3.fromRGB(244, 67, 67),
    BtnNeutral  = Color3.fromRGB(32, 39, 54),
}

-- 9 BSS Sprout types (matched to Bee Swarm Simulator Wiki: Sprout) + "all" filter
local SPROUT_TYPES = {
    {
        id = "all", short = "Wszystkie", full = "Wszystkie Dropy Sproutow",
        cap = THEME.Cyan, leaf = THEME.Green, desc = "Pelna lista dropow ze wszystkich Sproutow",
    },
    {
        id = "normal", short = "Common", full = "Normal / Common Sprout",
        cap = Color3.fromRGB(132, 232, 102), leaf = Color3.fromRGB(76, 190, 72),
        desc = "50k-2.5M | Zwykle dropy + mala szansa na Ticket / Magic Bean / Silver Egg",
        drops = { "MagicBean", "Silver", "Ticket", "RoyalJelly", "FieldDice", "MoonCharm", "Gumdrops", "Strawberry", "Blueberry", "Pineapple", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "rare", short = "Rare", full = "Rare Sprout",
        cap = Color3.fromRGB(84, 168, 255), leaf = Color3.fromRGB(115, 215, 130),
        desc = "250k-12.5M | Silver Egg, materialy (Oil/Enzymes/Glitter), wiecej Ticketow",
        drops = { "Silver", "Glitter", "MagicBean", "Oil", "Enzymes", "RedExtract", "BlueExtract", "FieldDice", "Ticket", "RoyalJelly", "MoonCharm", "Gumdrops", "Strawberry", "Blueberry", "Pineapple", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "epic", short = "Epic", full = "Epic Sprout",
        cap = Color3.fromRGB(196, 102, 255), leaf = Color3.fromRGB(120, 220, 140),
        desc = "2.5M-125M | Gold/Silver Egg, Star Jelly, Glitter, Magic Bean, Micro-Converter",
        drops = { "Gold", "Silver", "StarJelly", "Glitter", "MagicBean", "Oil", "Enzymes", "RedExtract", "BlueExtract", "Micro-Converter", "SmoothDice", "FieldDice", "Ticket", "RoyalJelly", "MoonCharm", "Gumdrops", "Strawberry", "Blueberry", "Pineapple", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "legendary", short = "Legend", full = "Legendary Sprout",
        cap = Color3.fromRGB(255, 196, 52), leaf = Color3.fromRGB(255, 234, 118),
        desc = "10M-500M | Szansa na Diamond Egg, Star Jelly, Gold Egg, Glitter, Super Smoothie",
        drops = { "Diamond", "StarJelly", "Gold", "Silver", "SuperSmoothie", "PurplePotion", "Glitter", "MagicBean", "LoadedDice", "SmoothDice", "Oil", "Enzymes", "RedExtract", "BlueExtract", "Micro-Converter", "TropicalDrink", "FieldDice", "Ticket", "RoyalJelly", "MoonCharm", "Gumdrops", "Strawberry", "Blueberry", "Pineapple", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "supreme", short = "Supreme", full = "Supreme Sprout",
        cap = Color3.fromRGB(115, 248, 255), leaf = Color3.fromRGB(255, 224, 96),
        desc = "15M-750M | Najwyzszy priorytet: Diamond/Mythic Egg, Star Jelly, Waxy, Smoothie",
        drops = { "Diamond", "Mythic", "StarJelly", "Gold", "Silver", "SuperSmoothie", "PurplePotion", "SwirledWax", "CausticWax", "Glitter", "MagicBean", "LoadedDice", "SmoothDice", "HardWax", "SoftWax", "Oil", "Enzymes", "RedExtract", "BlueExtract", "Micro-Converter", "TropicalDrink", "FieldDice", "Ticket", "RoyalJelly", "MoonCharm", "Gumdrops", "Coconut", "Strawberry", "Blueberry", "Pineapple", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "moon", short = "Moon", full = "Moon Sprout",
        cap = Color3.fromRGB(134, 214, 255), leaf = Color3.fromRGB(215, 238, 255),
        desc = "500k-25M (Noc) | Glowny drop: duzo Moon Charmow + Star Jelly, Glitter, Magic Bean",
        drops = { "MoonCharm", "StarJelly", "Glitter", "MagicBean", "Glue", "RoyalJelly", "Ticket", "FieldDice", "Gumdrops", "Blueberry", "Pineapple", "Strawberry", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "gummy", short = "Gummy", full = "Gummy Sprout",
        cap = Color3.fromRGB(255, 108, 206), leaf = Color3.fromRGB(110, 245, 235),
        desc = "1M-50M | Glowne dropy: Glue, duzo Gumdrops, Glitter, Star Jelly, Oil, Enzymes",
        drops = { "Glue", "Gumdrops", "Glitter", "StarJelly", "Oil", "Enzymes", "MagicBean", "Ticket", "RoyalJelly", "Pineapple", "Strawberry", "Blueberry", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "festive", short = "Festive", full = "Festive Sprout",
        cap = Color3.fromRGB(255, 76, 84), leaf = Color3.fromRGB(70, 220, 105),
        desc = "1M-50M (Beesmas) | Festive Bean, Gingerbread Bear, Snowflake, Star Jelly, Jelly Beans",
        drops = { "FestiveBean", "GingerbreadBear", "Snowflake", "StarJelly", "Glitter", "Glue", "Micro-Converter", "JellyBeans", "MagicBean", "Oil", "Enzymes", "RedExtract", "BlueExtract", "Ticket", "RoyalJelly", "MoonCharm", "Gumdrops", "Strawberry", "Blueberry", "Pineapple", "SunflowerSeed", "Treat", "Honey" },
    },
    {
        id = "debug", short = "Debug", full = "Debug Sprout",
        cap = Color3.fromRGB(154, 140, 255), leaf = Color3.fromRGB(95, 245, 215),
        desc = "10M-30M (Dev) | Neonberry, Bitterberry, Star/Atomic Treat, Star Jelly",
        drops = { "StarTreat", "AtomicTreat", "Neonberry", "Bitterberry", "StarJelly", "Glitter", "MagicBean", "Ticket", "RoyalJelly", "Treat", "Honey" },
    },
}

-- Master Sprout-only loot pool ordered globally by highest priority/rarity -> basic drops
-- default_prio: 2 = Gold (priorytet #1), 1 = Green (zbiera), 0 = Grey (omija)
local MASTER_SPROUT_POOL = {
    { key = "Diamond",         name = "Diamond Egg",     prio = 2, tier = "Ultra Rzadki" },
    { key = "Mythic",          name = "Mythic Egg",      prio = 2, tier = "Ultra Rzadki" },
    { key = "StarTreat",       name = "Star Treat",      prio = 2, tier = "Ultra Rzadki" },
    { key = "AtomicTreat",     name = "Atomic Treat",    prio = 2, tier = "Ultra Rzadki" },
    { key = "StarJelly",       name = "Star Jelly",      prio = 2, tier = "B. Rzadki" },
    { key = "Gold",            name = "Gold Egg",        prio = 2, tier = "B. Rzadki" },
    { key = "Silver",          name = "Silver Egg",      prio = 2, tier = "Rzadki" },
    { key = "FestiveBean",     name = "Festive Bean",    prio = 2, tier = "Specjalny" },
    { key = "GingerbreadBear", name = "Gingerbread",     prio = 2, tier = "Beesmas" },
    { key = "SuperSmoothie",   name = "Super Smoothie",  prio = 2, tier = "Rzadki" },
    { key = "PurplePotion",    name = "Purple Potion",   prio = 2, tier = "Rzadki" },
    { key = "SwirledWax",      name = "Swirled Wax",     prio = 2, tier = "Rzadki" },
    { key = "CausticWax",      name = "Caustic Wax",     prio = 2, tier = "Rzadki" },
    { key = "Glitter",         name = "Glitter",         prio = 2, tier = "Wysoki" },
    { key = "Glue",            name = "Glue",            prio = 2, tier = "Wysoki" },
    { key = "MagicBean",       name = "Magic Bean",      prio = 2, tier = "Wysoki" },
    { key = "LoadedDice",      name = "Loaded Dice",     prio = 2, tier = "Wysoki" },
    { key = "SmoothDice",      name = "Smooth Dice",     prio = 1, tier = "Material" },
    { key = "Oil",             name = "Oil",             prio = 2, tier = "Material" },
    { key = "Enzymes",         name = "Enzymes",         prio = 2, tier = "Material" },
    { key = "RedExtract",      name = "Red Extract",     prio = 2, tier = "Material" },
    { key = "BlueExtract",     name = "Blue Extract",    prio = 2, tier = "Material" },
    { key = "TropicalDrink",   name = "Tropical Drink",  prio = 1, tier = "Material" },
    { key = "HardWax",         name = "Hard Wax",        prio = 1, tier = "Wosk" },
    { key = "SoftWax",         name = "Soft Wax",        prio = 1, tier = "Wosk" },
    { key = "Micro-Converter", name = "Micro-Conv.",     prio = 1, tier = "Uzytkowy" },
    { key = "MoonCharm",       name = "Moon Charm",      prio = 2, tier = "Moon" },
    { key = "Ticket",          name = "Ticket",          prio = 2, tier = "Waluta" },
    { key = "RoyalJelly",      name = "Royal Jelly",     prio = 1, tier = "Bazowy" },
    { key = "FieldDice",       name = "Field Dice",      prio = 1, tier = "Boost" },
    { key = "JellyBeans",      name = "Jelly Beans",     prio = 1, tier = "Specjalny" },
    { key = "Neonberry",       name = "Neonberry",       prio = 1, tier = "Mutacja" },
    { key = "Bitterberry",     name = "Bitterberry",     prio = 1, tier = "Mutacja" },
    { key = "Snowflake",       name = "Snowflake",       prio = 1, tier = "Beesmas" },
    { key = "Gumdrops",        name = "Gumdrops",        prio = 1, tier = "Goo" },
    { key = "Coconut",         name = "Coconut",         prio = 1, tier = "Pole Kokos." },
    { key = "Strawberry",      name = "Strawberry",      prio = 1, tier = "Owoc" },
    { key = "Blueberry",       name = "Blueberry",       prio = 1, tier = "Owoc" },
    { key = "Pineapple",       name = "Pineapple",       prio = 1, tier = "Owoc" },
    { key = "SunflowerSeed",   name = "Sunf. Seed",      prio = 1, tier = "Owoc" },
    { key = "Treat",           name = "Treat",           prio = 1, tier = "Podstawa" },
    { key = "Honey",           name = "Honey Token",     prio = 0, tier = "Miod",  is_honey = true },
}

local ITEM_EMOJIS = {
    ["Diamond"]         = "💎",
    ["Mythic"]          = "🔮",
    ["StarTreat"]       = "🌟",
    ["AtomicTreat"]     = "☢️",
    ["StarJelly"]       = "⭐",
    ["Gold"]            = "🥇",
    ["Silver"]          = "🥈",
    ["FestiveBean"]     = "🎄",
    ["GingerbreadBear"] = "🍪",
    ["SuperSmoothie"]   = "🥤",
    ["PurplePotion"]    = "🧪",
    ["SwirledWax"]      = "🌀",
    ["CausticWax"]      = "🧫",
    ["Glitter"]         = "✨",
    ["Glue"]            = "🧴",
    ["MagicBean"]       = "🫘",
    ["LoadedDice"]      = "🎲",
    ["SmoothDice"]      = "🎯",
    ["Oil"]             = "🛢️",
    ["Enzymes"]         = "🧬",
    ["RedExtract"]      = "❤️",
    ["BlueExtract"]     = "💙",
    ["TropicalDrink"]   = "🧉",
    ["HardWax"]         = "🕯️",
    ["SoftWax"]         = "🧈",
    ["Micro-Converter"] = "🔋",
    ["MoonCharm"]       = "🌙",
    ["Ticket"]          = "🎫",
    ["RoyalJelly"]      = "👑",
    ["FieldDice"]       = "🎲",
    ["JellyBeans"]      = "🍬",
    ["Neonberry"]       = "🟢",
    ["Bitterberry"]     = "🟣",
    ["Snowflake"]       = "❄️",
    ["Gumdrops"]        = "🍬",
    ["Coconut"]         = "🥥",
    ["Strawberry"]      = "🍓",
    ["Blueberry"]       = "🫐",
    ["Pineapple"]       = "🍍",
    ["SunflowerSeed"]   = "🌻",
    ["Treat"]           = "🦴",
    ["Honey"]           = "🍯",
}

local function default_session_stats()
    return {
        started_at  = os.time(),
        sprouts     = 0,
        tokens      = 0,
        gold_tokens = 0,
        inv_total   = 0,
        honey       = 0,
        items       = {},
        tok_items   = {},
        last_sprout = "-",
        last_color  = nil,
    }
end

local HUNT_FILTER_DEFS = {
    { id = "normal",    short = "Common", col = Color3.fromRGB(132, 232, 102) },
    { id = "rare",      short = "Rare",   col = Color3.fromRGB(84, 168, 255) },
    { id = "epic",      short = "Epic",   col = Color3.fromRGB(196, 102, 255) },
    { id = "legendary", short = "Legend", col = Color3.fromRGB(255, 196, 52) },
    { id = "supreme",   short = "Suprm",  col = Color3.fromRGB(115, 248, 255) },
    { id = "moon",      short = "Moon",   col = Color3.fromRGB(134, 214, 255) },
    { id = "gummy",     short = "Gummy",  col = Color3.fromRGB(255, 108, 206) },
    { id = "festive",   short = "Festiv", col = Color3.fromRGB(255, 76, 84) },
}

local function default_hunt_filters()
    local out = {}
    for _, f in ipairs(HUNT_FILTER_DEFS) do
        out[f.id] = true
    end
    return out
end

local http_req = request or http_request or (type(http) == "table" and http.request) or (type(syn) == "table" and syn.request) or (type(fluxus) == "table" and fluxus.request)
local queue_tp = queue_on_teleport or queueonteleport or (type(syn) == "table" and syn.queue_on_teleport) or (type(fluxus) == "table" and fluxus.queue_on_teleport)
local copy_fn  = setclipboard or toclipboard
local rng = Random.new()

local function get_viewport_size()
    local cam = workspace.CurrentCamera
    if cam and cam.ViewportSize and cam.ViewportSize.X >= 100 and cam.ViewportSize.Y >= 100 then
        return cam.ViewportSize
    end
    return Vector2.new(1280, 720)
end

local function is_mobile_device()
    if not UserInputService.TouchEnabled then return false end
    if not UserInputService.KeyboardEnabled then return true end
    local vp = get_viewport_size()
    return vp.Y <= 560 or vp.X <= 900
end

local function compute_effective_ui_scale(ui_scale_cfg)
    local vp = get_viewport_size()
    local max_fit_x = (vp.X - 18) / CONFIG.WinWidth
    local max_fit_y = (vp.Y - 20) / CONFIG.WinHeight
    local auto_fit = math.clamp(math.min(1.0, max_fit_x, max_fit_y), 0.48, 1.15)
    local manual = tonumber(ui_scale_cfg) or 0
    if manual > 0 then
        return math.clamp(manual, 0.48, math.max(0.50, math.min(1.20, math.min(max_fit_x, max_fit_y) + 0.08)))
    end
    return auto_fit
end

local function has_native_switch()
    local ok_f, avail = pcall(function() return game:GetEngineFeature("SwitchServerAvailable") end)
    local ok_m, fn = pcall(function() return TeleportService.TeleportSwitchServer end)
    return ok_f and avail == true and ok_m and type(fn) == "function"
end

local state = {
    running         = false,
    auto_hive       = true,
    auto_fly        = true,
    auto_speed60    = true,
    auto_sprinkler  = true,
    auto_dig        = true,
    auto_bee_farm   = true,
    speed_locked    = false,
    auto_collect    = true,
    auto_jump       = true,
    auto_next       = true,
    esp_enabled     = true,
    ultra_low       = true,
    hide_others     = true,
    always_on       = true,       -- Keep hunting active across deaths/hops until explicitly turned off
    hunt_active     = true,
    ui_scale        = 0,          -- 0 = Auto-fit Viewport (Mobile/PC), or 0.50..1.20
    ui_hidden       = false,      -- Minimized into floating Mobile Pill
    pill_pos        = nil,        -- { xs, xo, ys, yo }
    fly_speed       = CONFIG.DefaultFlySpeed,
    walk_speed      = CONFIG.DefaultWalkSpeed,
    quiet_sec       = CONFIG.DefaultQuietSec,
    max_wait_sec    = CONFIG.DefaultMaxWaitSec,
    hop_mode        = has_native_switch() and "native" or "cache",
    active_page     = "radar",    -- "radar" | "icons" | "settings" | "logs"
    selected_sprout = "all",      -- id from SPROUT_TYPES
    prio_filter     = "all",      -- "all" | "gold" | "green" | "grey"
    icon_search     = "",
    collapsed       = false,
    win_pos         = nil,        -- { xs, xo, ys, yo }
    hunt_filters      = default_hunt_filters(),
    webhook_enabled   = true,
    webhook_edit_mode = true,
    webhook_url       = CONFIG.DefaultWebhookUrl,
    webhook_msg_id    = nil,
    session_stats     = default_session_stats(),
    cdn_cache         = { avatar = nil, assets = {} },
    hops              = 0,
    started_at      = 0,
    total_collected = 0,
    gold_collected  = 0,
    visited         = {},
    recent_list     = {},
    logs            = {},
    icon_priorities = nil,        -- map[icon_id] -> 0 (Grey/Skip) | 1 (Green/Collect) | 2 (Gold/Priority #1)
    last_status     = "Gotowy - Sprout Studio Pro",
    last_accent     = THEME.Muted,
    found           = nil,
}

local server_cache = {
    fetched_at = 0,
    sort_order = "Asc",
    cursor     = "",
    servers    = {},
}

local hp_tracker = {
    inst        = nil,
    start_hp    = nil,
    last_hp     = nil,
    last_change = 0,
    started_at  = 0,
}

local fly_state = {
    active       = false,
    target_pos   = nil,
    target_field = nil,
    dist         = 0,
    eta_sec      = 0,
}

local pop_state = {
    active           = false,
    collecting       = false,
    field            = nil,
    snap             = nil,
    spawned_drops    = 0,
    collected_tokens = 0,
    pop_at           = 0,
    last_drop_at     = 0,
}

local hive_state = {
    claiming = false,
    hive_id  = nil,
}

local dig_state = {
    active = false,
    field  = nil,
    tool   = "-",
    swings = 0,
}

local sprout_catalog = {}     -- curated array from MASTER_SPROUT_POOL mapped with real EggTypes/Honey icon IDs
local catalog_by_key = {}     -- map[key] -> item
local catalog_by_id = {}      -- map[icon_id] -> item
local egg_drop_id_set = {}    -- map[icon_id] -> true for non-Honey EggTypes drops (used for pop burst detection)
local all_egg_names_by_key = {}
local all_item_names_by_id = {}
local ui_icon_tiles = {}      -- map[item.key] -> { tile, stroke, badge, rank_lbl }
local ui_sprout_btns = {}     -- map[sprout_id] -> { btn, stroke, glow }

local conns = {}
local gui_root = nil
local reveal_conn = nil
local potato_desc_conn = nil
local potato_plr_conns = {}
local potato_token = 0
local live_fps = 60
local fps_frames = 0
local fps_clock_t = os.clock()
local unload_confirm_until = 0
local fly_step_conn = nil
local fly_hb_conn = nil
local fly_saved_cc = {}
local pop_collect_conn = nil
local speed_hb_conn = nil
local speed_prop_conn = nil
local speed_char_conn = nil
local speed_hum_ref = nil
local watched_sprout = nil
local handling_sprout_inst = nil
local sprout_session = nil
local search_token = 0
local fly_token = 0
local pop_watch_token = 0
local dig_token = 0
local cached_local_collect = nil
local hop_in_flight = false
local hop_deadline = 0
local current_target_job = nil
local native_fails = 0
local ui = {}
local rt = {
    unloaded = false,
    stop_confirm_until = 0,
    arrived_inst = nil,
    engage_busy = false,
    rebuilding_ui = false,
    last_watchdog_t = 0,
    farm_token = 0,
    farm_active = false,
    farm_field = nil,
    prepop_tokens = 0,
}

local set_status, start_loop, stop_loop, request_toggle_hunt, refresh_ui, refresh_icon_grid
local handle_found, fly_to_position, fly_to_sprout, stop_fly
local stop_pop_watch, on_sprout_removed, get_owned_hive_id, ensure_hive_claimed, apply_speed_lock, deploy_sprinkler
local start_dig_loop, stop_dig_loop, start_prepop_farm, stop_prepop_farm, on_arrived_at_sprout_field
local snapshot_inventory, send_sprout_report
local apply_ultra_low_quality, apply_hide_others, strip_world_now, apply_responsive_layout

local function now_sec()
    return os.time()
end

local function normalize_icon_id(raw)
    if type(raw) ~= "string" then return nil end
    local digits = raw:match("(%d+)")
    return digits or (raw ~= "" and raw or nil)
end

local function add_log(msg)
    local stamp = os.date("%H:%M:%S")
    local line = string.format("[%s] %s", stamp, tostring(msg))
    state.logs[#state.logs + 1] = line
    while #state.logs > CONFIG.MaxLogLines do
        table.remove(state.logs, 1)
    end
end

set_status = function(text, accent, skip_log)
    state.last_status = text
    state.last_accent = accent or THEME.Muted
    if not skip_log then add_log(text) end
end

local function prune_visited(tbl)
    if type(tbl) ~= "table" then return {} end
    local cutoff = now_sec() - CONFIG.VisitedTtlSec
    local kept, keys = {}, {}
    for job_id, ts in pairs(tbl) do
        if type(job_id) == "string" and type(ts) == "number" and ts >= cutoff then
            kept[job_id] = ts
            keys[#keys + 1] = { id = job_id, ts = ts }
        end
    end
    if #keys > CONFIG.MaxVisitedEntries then
        table.sort(keys, function(a, b) return a.ts > b.ts end)
        local trimmed = {}
        for i = 1, CONFIG.MaxVisitedEntries do
            trimmed[keys[i].id] = keys[i].ts
        end
        return trimmed
    end
    return kept
end

local function record_recent(job_id)
    if type(job_id) == "string" and job_id ~= "" then
        state.visited[job_id] = now_sec()
        for i = #state.recent_list, 1, -1 do
            if state.recent_list[i] == job_id then
                table.remove(state.recent_list, i)
            end
        end
        table.insert(state.recent_list, 1, job_id)
        while #state.recent_list > CONFIG.MaxExcludeArgs do
            table.remove(state.recent_list)
        end
    end
end

local function load_json_file(path)
    if not (isfile and readfile) then return nil end
    local oke, exists = pcall(isfile, path)
    if not oke or not exists then return nil end
    local okr, raw = pcall(readfile, path)
    if not okr or type(raw) ~= "string" or raw == "" then return nil end
    local okd, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okd or type(decoded) ~= "table" then return nil end
    return decoded
end

local function save_json_file(path, tbl)
    if not writefile then return end
    pcall(function()
        writefile(path, HttpService:JSONEncode(tbl))
    end)
end

-- Build Sprout-Only Loot Catalog using exact live asset icons from EggTypes & ItemPackages
local function build_sprout_loot_catalog()
    sprout_catalog = {}
    catalog_by_key = {}
    catalog_by_id = {}
    egg_drop_id_set = {}
    all_egg_names_by_key = {}
    all_item_names_by_id = {}

    local all_eggs = {}
    pcall(function()
        local mod = ReplicatedStorage:FindFirstChild("EggTypes") or ReplicatedStorage:WaitForChild("EggTypes", 5)
        if not mod then return end
        local EggTypes = require(mod)
        if type(EggTypes) == "table" and type(EggTypes.GetTypes) == "function" then
            all_eggs = EggTypes.GetTypes() or {}
        end
    end)

    -- Record all real EggTypes asset IDs so generation-quiet detector works for any Sprout drop
    for e_key, v in pairs(all_eggs) do
        if type(v) == "table" then
            local disp = (type(v.Name) == "string" and v.Name ~= "") and v.Name or tostring(e_key)
            all_egg_names_by_key[tostring(e_key)] = disp
            if type(v.Icon) == "string" and v.Icon ~= "" then
                local id = normalize_icon_id(v.Icon)
                if id then
                    egg_drop_id_set[id] = true
                    if not all_item_names_by_id[id] then
                        all_item_names_by_id[id] = disp
                    end
                end
            end
        end
    end

    local honey_icon = "rbxassetid://1472135114"
    pcall(function()
        local mod = ReplicatedStorage:FindFirstChild("ItemPackages") or ReplicatedStorage:WaitForChild("ItemPackages", 5)
        if not mod then return end
        local IP = require(mod)
        if type(IP) == "table" and type(IP.Icon) == "function" then
            local ic = IP.Icon({ Category = "Honey" })
            if type(ic) == "string" and ic ~= "" then honey_icon = ic end
        end
    end)

    for rank, spec in ipairs(MASTER_SPROUT_POOL) do
        local raw_icon = nil
        if spec.is_honey then
            raw_icon = honey_icon
        else
            local e = all_eggs[spec.key]
            if type(e) == "table" and type(e.Icon) == "string" and e.Icon ~= "" then
                raw_icon = e.Icon
            end
        end
        local id = normalize_icon_id(raw_icon)
        if id then
            local entry = {
                key          = spec.key,
                id           = id,
                name         = spec.name,
                icon         = tostring(raw_icon),
                tier         = spec.tier,
                global_rank  = rank,
                default_prio = spec.prio,
            }
            sprout_catalog[#sprout_catalog + 1] = entry
            catalog_by_key[spec.key] = entry
            if not catalog_by_id[id] then
                catalog_by_id[id] = entry
            end
            all_egg_names_by_key[spec.key] = spec.name
            all_item_names_by_id[id] = spec.name
        end
    end

    if state.icon_priorities == nil then
        local def = {}
        for _, entry in ipairs(sprout_catalog) do
            def[entry.id] = entry.default_prio
        end
        state.icon_priorities = def
    end
end

local function get_sprout_def(sprout_id)
    for _, sp in ipairs(SPROUT_TYPES) do
        if sp.id == sprout_id then return sp end
    end
    return SPROUT_TYPES[1]
end

local function get_ordered_items_for_sprout(sprout_id)
    local sp = get_sprout_def(sprout_id)
    if not sp or sp.id == "all" or type(sp.drops) ~= "table" then
        local list = {}
        for i, item in ipairs(sprout_catalog) do
            list[#list + 1] = { item = item, rank = i }
        end
        return list
    end
    local out = {}
    local idx = 0
    for _, item_key in ipairs(sp.drops) do
        local item = catalog_by_key[item_key]
        if item then
            idx += 1
            out[#out + 1] = { item = item, rank = idx }
        end
    end
    return out
end

local function apply_priority_preset(mode)
    if not state.icon_priorities then state.icon_priorities = {} end
    local ordered = get_ordered_items_for_sprout(state.selected_sprout)
    local q = (state.icon_search or ""):lower()

    for _, row in ipairs(ordered) do
        local item = row.item
        local cur = state.icon_priorities[item.id] or 0
        local pass_p = (state.prio_filter == "all")
            or (state.prio_filter == "gold" and cur == 2)
            or (state.prio_filter == "green" and cur == 1)
            or (state.prio_filter == "grey" and cur == 0)
        local pass_q = (q == "") or item.name:lower():find(q, 1, true) ~= nil
        if mode == "defaults" then
            state.icon_priorities[item.id] = item.default_prio
        elseif pass_p and pass_q then
            if mode == "all_green" then
                state.icon_priorities[item.id] = 1
            elseif mode == "all_gold" then
                state.icon_priorities[item.id] = 2
            elseif mode == "all_grey" then
                state.icon_priorities[item.id] = 0
            end
        end
    end
end

local function load_state()
    local decoded = load_json_file(CONFIG.StateFile)
    if decoded then
        state.running         = decoded.running == true
        if decoded.auto_hive ~= nil then state.auto_hive = decoded.auto_hive == true end
        if decoded.auto_fly ~= nil then state.auto_fly = decoded.auto_fly == true end
        if decoded.auto_speed60 ~= nil then state.auto_speed60 = decoded.auto_speed60 == true end
        if decoded.auto_sprinkler ~= nil then state.auto_sprinkler = decoded.auto_sprinkler == true end
        if decoded.auto_dig ~= nil then state.auto_dig = decoded.auto_dig == true end
        if decoded.auto_bee_farm ~= nil then state.auto_bee_farm = decoded.auto_bee_farm == true end
        state.speed_locked    = decoded.speed_locked == true
        if decoded.auto_collect ~= nil then state.auto_collect = decoded.auto_collect == true end
        if decoded.auto_jump ~= nil then state.auto_jump = decoded.auto_jump == true end
        if decoded.auto_next ~= nil then state.auto_next = decoded.auto_next == true end
        if decoded.esp_enabled ~= nil then state.esp_enabled = decoded.esp_enabled == true end
        if decoded.ultra_low ~= nil then state.ultra_low = decoded.ultra_low == true end
        if decoded.hide_others ~= nil then state.hide_others = decoded.hide_others == true end
        if decoded.always_on ~= nil then state.always_on = decoded.always_on == true end
        if decoded.hunt_active ~= nil then
            state.hunt_active = decoded.hunt_active == true
        else
            state.hunt_active = state.always_on or state.running
        end
        if decoded.ui_scale ~= nil then
            local sc = tonumber(decoded.ui_scale) or 0
            state.ui_scale = (sc <= 0) and 0 or math.clamp(sc, 0.50, 1.20)
        end
        if decoded.ui_hidden ~= nil then state.ui_hidden = decoded.ui_hidden == true end
        if type(decoded.pill_pos) == "table" and tonumber(decoded.pill_pos.xo) and tonumber(decoded.pill_pos.yo) then
            state.pill_pos = {
                xs = tonumber(decoded.pill_pos.xs) or 0,
                xo = tonumber(decoded.pill_pos.xo),
                ys = tonumber(decoded.pill_pos.ys) or 0,
                yo = tonumber(decoded.pill_pos.yo),
            }
        end
        state.fly_speed       = math.clamp(tonumber(decoded.fly_speed) or CONFIG.DefaultFlySpeed, 20, 60)
        state.walk_speed      = math.clamp(tonumber(decoded.walk_speed) or CONFIG.DefaultWalkSpeed, 20, 100)
        state.quiet_sec       = math.clamp(tonumber(decoded.quiet_sec) or CONFIG.DefaultQuietSec, 1.5, 15)
        state.max_wait_sec    = math.clamp(tonumber(decoded.max_wait_sec) or CONFIG.DefaultMaxWaitSec, 8, 60)
        if decoded.hop_mode == "native" and has_native_switch() then
            state.hop_mode = "native"
        elseif decoded.hop_mode == "cache" then
            state.hop_mode = "cache"
        end
        if type(decoded.active_page) == "string" and (decoded.active_page == "radar" or decoded.active_page == "icons" or decoded.active_page == "settings" or decoded.active_page == "logs") then
            state.active_page = decoded.active_page
        end
        if type(decoded.selected_sprout) == "string" and decoded.selected_sprout ~= "" then
            state.selected_sprout = decoded.selected_sprout
        end
        if type(decoded.prio_filter) == "string" and (decoded.prio_filter == "all" or decoded.prio_filter == "gold" or decoded.prio_filter == "green" or decoded.prio_filter == "grey") then
            state.prio_filter = decoded.prio_filter
        end
        if type(decoded.icon_search) == "string" then
            state.icon_search = decoded.icon_search
        end
        if decoded.collapsed ~= nil then
            state.collapsed = decoded.collapsed == true
        end
        if type(decoded.win_pos) == "table" and tonumber(decoded.win_pos.xo) and tonumber(decoded.win_pos.yo) then
            state.win_pos = {
                xs = tonumber(decoded.win_pos.xs) or 1,
                xo = tonumber(decoded.win_pos.xo),
                ys = tonumber(decoded.win_pos.ys) or 0,
                yo = tonumber(decoded.win_pos.yo),
            }
        end
        if type(decoded.hunt_filters) == "table" then
            local hf = default_hunt_filters()
            for _, f in ipairs(HUNT_FILTER_DEFS) do
                if decoded.hunt_filters[f.id] ~= nil then
                    hf[f.id] = decoded.hunt_filters[f.id] == true
                end
            end
            state.hunt_filters = hf
        end
        if decoded.webhook_enabled ~= nil then
            state.webhook_enabled = decoded.webhook_enabled == true
        end
        if decoded.webhook_edit_mode ~= nil then
            state.webhook_edit_mode = decoded.webhook_edit_mode == true
        end
        if type(decoded.webhook_url) == "string" then
            state.webhook_url = decoded.webhook_url
        end
        if type(decoded.webhook_msg_id) == "string" and decoded.webhook_msg_id ~= "" then
            state.webhook_msg_id = decoded.webhook_msg_id
        end
        if type(decoded.session_stats) == "table" then
            local dss = decoded.session_stats
            local ss = default_session_stats()
            ss.started_at  = tonumber(dss.started_at) or ss.started_at
            ss.sprouts     = tonumber(dss.sprouts) or 0
            ss.tokens      = tonumber(dss.tokens) or 0
            ss.gold_tokens = tonumber(dss.gold_tokens) or 0
            ss.inv_total   = ss.tokens
            ss.honey       = tonumber(dss.honey) or 0
            ss.last_sprout = type(dss.last_sprout) == "string" and dss.last_sprout:gsub("%(%+%d+ eq, ", "(") or "-"
            ss.last_color  = tonumber(dss.last_color)
            -- Drop legacy full-inventory dumps if a prior version recorded unloaded ClientStatCache diffs
            local legacy_inv = tonumber(dss.inv_total) or 0
            local had_legacy_items = type(dss.items) == "table" and next(dss.items) ~= nil
            if (legacy_inv > math.max(250, ss.tokens * 20)) or ss.honey > 50000000000 or had_legacy_items then
                if ss.honey > 50000000000 then
                    ss.honey = 0
                end
            end
            if type(dss.tok_items) == "table" then
                for k, v in pairs(dss.tok_items) do
                    local n = tonumber(v)
                    if n and n > 0 then ss.tok_items[tostring(k)] = n end
                end
            end
            state.session_stats = ss
        end
        if type(decoded.cdn_cache) == "table" then
            state.cdn_cache = {
                avatar = type(decoded.cdn_cache.avatar) == "string" and decoded.cdn_cache.avatar or nil,
                assets = type(decoded.cdn_cache.assets) == "table" and decoded.cdn_cache.assets or {},
            }
        end
        state.hops            = tonumber(decoded.hops) or 0
        state.started_at      = tonumber(decoded.started_at) or 0
        state.total_collected = tonumber(decoded.total_collected) or 0
        state.gold_collected  = tonumber(decoded.gold_collected) or 0
        state.visited         = prune_visited(decoded.visited)
        if type(decoded.icon_priorities) == "table" then
            local prios = {}
            for k, v in pairs(decoded.icon_priorities) do
                local n = tonumber(v)
                if n == 0 or n == 1 or n == 2 then
                    prios[tostring(k)] = n
                elseif v == true then
                    prios[tostring(k)] = 1
                end
            end
            state.icon_priorities = prios
        end
        if type(decoded.recent_list) == "table" then
            local clean = {}
            for _, id in ipairs(decoded.recent_list) do
                if type(id) == "string" and id ~= "" and #clean < CONFIG.MaxExcludeArgs then
                    clean[#clean + 1] = id
                end
            end
            state.recent_list = clean
        end
        if type(decoded.logs) == "table" then
            local cl = {}
            for i = math.max(1, #decoded.logs - CONFIG.MaxLogLines + 1), #decoded.logs do
                if type(decoded.logs[i]) == "string" then cl[#cl + 1] = decoded.logs[i] end
            end
            state.logs = cl
        end
    end

    local cached = load_json_file(CONFIG.CacheFile)
    if cached and type(cached.servers) == "table" then
        server_cache.fetched_at = tonumber(cached.fetched_at) or 0
        server_cache.sort_order = (cached.sort_order == "Desc") and "Desc" or "Asc"
        server_cache.cursor     = type(cached.cursor) == "string" and cached.cursor or ""
        server_cache.servers    = cached.servers
    end
end

local function save_state()
    state.visited = prune_visited(state.visited)
    save_json_file(CONFIG.StateFile, {
        running         = state.running,
        auto_hive       = state.auto_hive,
        auto_fly        = state.auto_fly,
        auto_speed60    = state.auto_speed60,
        auto_sprinkler  = state.auto_sprinkler,
        auto_dig        = state.auto_dig,
        auto_bee_farm   = state.auto_bee_farm ~= false,
        speed_locked    = state.speed_locked,
        auto_collect    = state.auto_collect,
        auto_jump       = state.auto_jump,
        auto_next       = state.auto_next,
        esp_enabled     = state.esp_enabled,
        ultra_low       = state.ultra_low,
        hide_others     = state.hide_others,
        always_on       = state.always_on == true,
        hunt_active     = state.hunt_active == true,
        ui_scale        = state.ui_scale or 0,
        ui_hidden       = state.ui_hidden == true,
        pill_pos        = state.pill_pos,
        fly_speed       = state.fly_speed,
        walk_speed      = state.walk_speed,
        quiet_sec       = state.quiet_sec,
        max_wait_sec    = state.max_wait_sec,
        hop_mode        = state.hop_mode,
        active_page     = state.active_page,
        selected_sprout = state.selected_sprout,
        prio_filter     = state.prio_filter,
        icon_search     = state.icon_search,
        collapsed       = state.collapsed,
        win_pos         = state.win_pos,
        hunt_filters      = state.hunt_filters or default_hunt_filters(),
        webhook_enabled   = state.webhook_enabled,
        webhook_edit_mode = state.webhook_edit_mode,
        webhook_url       = state.webhook_url or CONFIG.DefaultWebhookUrl,
        webhook_msg_id    = state.webhook_msg_id,
        session_stats     = state.session_stats or default_session_stats(),
        cdn_cache         = state.cdn_cache or { avatar = nil, assets = {} },
        hops              = state.hops,
        started_at      = state.started_at,
        total_collected = state.total_collected,
        gold_collected  = state.gold_collected,
        visited         = state.visited,
        recent_list     = state.recent_list,
        icon_priorities = state.icon_priorities or {},
        logs            = state.logs,
    })
end

local function save_cache()
    save_json_file(CONFIG.CacheFile, server_cache)
end

local function notify(title, text, duration)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title    = title,
            Text     = text,
            Duration = duration or 6,
        })
    end)
    print(string.format("[sprout_studio] %s: %s", tostring(title), tostring(text)))
end

local function fmt_num(n)
    if type(n) ~= "number" then return "-" end
    if n >= 1000000000 then return string.format("%.2fB", n / 1000000000) end
    if n >= 1000000 then return string.format("%.2fM", n / 1000000) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(math.floor(n + 0.5))
end

local function fmt_duration(sec)
    sec = math.max(0, math.floor(sec))
    return string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
end

local function color3_to_int(c)
    if typeof(c) ~= "Color3" then return 3066993 end
    return math.clamp(math.floor(c.R * 255), 0, 255) * 65536
        + math.clamp(math.floor(c.G * 255), 0, 255) * 256
        + math.clamp(math.floor(c.B * 255), 0, 255)
end

snapshot_inventory = function()
    local eggs = {}
    local honey = 0
    pcall(function()
        local sc = require(ReplicatedStorage:WaitForChild("ClientStatCache")):Get()
        if sc and type(sc.Eggs) == "table" then
            for k, v in pairs(sc.Eggs) do
                if type(v) == "number" then
                    eggs[tostring(k)] = v
                end
            end
        end
        local lp = Players.LocalPlayer
        local cs = lp and lp:FindFirstChild("CoreStats")
        local hv = cs and cs:FindFirstChild("Honey")
        if hv and type(hv.Value) == "number" then
            honey = hv.Value
        elseif sc and sc.Totals and type(sc.Totals.Honey) == "number" then
            honey = sc.Totals.Honey
        end
    end)
    return { eggs = eggs, honey = honey, ts = os.clock() }
end

local function get_item_display_name(key)
    local k = tostring(key)
    local cat = catalog_by_key[k]
    if cat and cat.name then return cat.name end
    if all_egg_names_by_key[k] then return all_egg_names_by_key[k] end
    return k:gsub("(%l)(%u)", "%1 %2")
end

local function compute_inventory_gains(before_inv, after_inv)
    local honey_delta = 0
    if before_inv and after_inv then
        local before_h = tonumber(before_inv.honey) or 0
        local after_h = tonumber(after_inv.honey) or 0
        local before_has_save = type(before_inv.eggs) == "table" and next(before_inv.eggs) ~= nil and before_h > 0
        if before_has_save and after_h > before_h then
            local raw_h = math.floor(after_h - before_h)
            if raw_h < 50000000000 then
                honey_delta = raw_h
            end
        end
    end
    return {}, honey_delta
end

local function get_item_emoji(key_or_name)
    local k = tostring(key_or_name or "")
    if ITEM_EMOJIS[k] then return ITEM_EMOJIS[k] end
    for _, entry in ipairs(sprout_catalog) do
        if entry.name == k and ITEM_EMOJIS[entry.key] then
            return ITEM_EMOJIS[entry.key]
        end
    end
    return "🎁"
end

local function ensure_cdn_icons(preferred_asset_id)
    if not state.cdn_cache then state.cdn_cache = { avatar = nil, assets = {} } end
    if not state.cdn_cache.assets then state.cdn_cache.assets = {} end
    local dirty = false

    if http_req then
        local lp = Players.LocalPlayer
        if not state.cdn_cache.avatar and lp and lp.UserId and lp.UserId > 0 then
            local ok_av, resp_av = pcall(http_req, {
                Url = string.format("https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=%d&size=150x150&format=Png&isCircular=true", lp.UserId),
                Method = "GET",
            })
            if ok_av and type(resp_av) == "table" and tonumber(resp_av.StatusCode) == 200 and type(resp_av.Body) == "string" then
                local okd, dec = pcall(function() return HttpService:JSONDecode(resp_av.Body) end)
                local url_av = okd and type(dec) == "table" and type(dec.data) == "table" and dec.data[1] and dec.data[1].imageUrl
                if type(url_av) == "string" and url_av:match("^https://") then
                    state.cdn_cache.avatar = url_av
                    dirty = true
                end
            end
        end

        local want_id = tostring(preferred_asset_id or "1472135114")
        if not state.cdn_cache.assets[want_id] then
            local ids_q = want_id .. ",2542899798,1472135114"
            local ok_as, resp_as = pcall(http_req, {
                Url = string.format("https://thumbnails.roblox.com/v1/assets?assetIds=%s&size=150x150&format=Png&returnPolicy=PlaceHolder", ids_q),
                Method = "GET",
            })
            if ok_as and type(resp_as) == "table" and tonumber(resp_as.StatusCode) == 200 and type(resp_as.Body) == "string" then
                local okd, dec = pcall(function() return HttpService:JSONDecode(resp_as.Body) end)
                if okd and type(dec) == "table" and type(dec.data) == "table" then
                    for _, row in ipairs(dec.data) do
                        if type(row) == "table" and row.targetId and type(row.imageUrl) == "string" and row.imageUrl:match("^https://") then
                            state.cdn_cache.assets[tostring(row.targetId)] = row.imageUrl
                            dirty = true
                        end
                    end
                end
            end
        end
    end
    if dirty then save_state() end
    local aid = tostring(preferred_asset_id or "1472135114")
    return state.cdn_cache.avatar, state.cdn_cache.assets[aid] or state.cdn_cache.assets["2542899798"] or state.cdn_cache.assets["1472135114"]
end

local function deliver_discord_webhook(payload_tbl)
    local raw_url = tostring(state.webhook_url or ""):gsub("^%s*(.-)%s*$", "%1")
    if raw_url == "" or not (raw_url:match("^https?://")) then
        return false, "Pusty lub zly URL"
    end
    local clean_url = raw_url:match("^([^%?]+)") or raw_url
    if not http_req then
        return false, "Executor nie ma request()"
    end
    local ok_enc, body_json = pcall(function() return HttpService:JSONEncode(payload_tbl) end)
    if not ok_enc or type(body_json) ~= "string" then
        return false, "Blad JSONEncode"
    end

    local function call_http(method, target_url)
        local ok, resp = pcall(http_req, {
            Url     = target_url,
            Method  = method,
            Headers = { ["Content-Type"] = "application/json" },
            Body    = body_json,
        })
        if not ok or type(resp) ~= "table" then
            return false, 0, nil
        end
        local code = tonumber(resp.StatusCode) or 0
        return (code >= 200 and code < 300), code, resp.Body
    end

    if state.webhook_edit_mode and type(state.webhook_msg_id) == "string" and state.webhook_msg_id ~= "" then
        local patch_url = clean_url .. "/messages/" .. state.webhook_msg_id
        local ok_p, code_p = call_http("PATCH", patch_url)
        if code_p == 429 then
            task.wait(1.5)
            ok_p, code_p = call_http("PATCH", patch_url)
        end
        if ok_p then
            return true, "PATCH " .. tostring(code_p)
        end
        -- If message was deleted (404) or PATCH disallowed, fall back cleanly to fresh POST
        state.webhook_msg_id = nil
    end

    local post_url = clean_url .. "?wait=true"
    local ok_n, code_n, body_n = call_http("POST", post_url)
    if code_n == 429 then
        task.wait(1.5)
        ok_n, code_n, body_n = call_http("POST", post_url)
    end
    if ok_n then
        if type(body_n) == "string" and body_n ~= "" then
            local okd, dec = pcall(function() return HttpService:JSONDecode(body_n) end)
            if okd and type(dec) == "table" and dec.id then
                state.webhook_msg_id = tostring(dec.id)
                save_state()
            end
        end
        return true, "POST " .. tostring(code_n)
    end
    return false, (code_n > 0 and ("HTTP " .. tostring(code_n)) or "Blad polaczenia HTTP")
end

send_sprout_report = function(report)
    if not state.webhook_enabled then return false, "Webhook wylaczony" end
    local url = tostring(state.webhook_url or ""):gsub("^%s*(.-)%s*$", "%1")
    if url == "" then return false, "Brak URL" end

    local ss = state.session_stats or default_session_stats()
    state.session_stats = ss

    local _, honey_delta = compute_inventory_gains(report.inv_before, report.inv_after)
    local run_tok = 0
    for _, tcnt in pairs(report.tok_counts or {}) do
        if tcnt > 0 then
            run_tok += tcnt
        end
    end
    local eff_tok = math.max(run_tok, report.total_tok or 0)

    -- Build display copy for preview vs real permanent session accumulation (strictly picked tokens, never raw backpack)
    local view_ss = ss
    local elapsed = math.max(1, math.round(report.duration_sec or 0))
    if not report.is_test then
        ss.sprouts     += 1
        ss.tokens      += eff_tok
        ss.gold_tokens += (report.gold_tok or 0)
        ss.inv_total   = ss.tokens
        ss.honey       += honey_delta
        ss.items       = {}
        for tname, tcnt in pairs(report.tok_counts or {}) do
            if tcnt > 0 then
                ss.tok_items[tname] = (ss.tok_items[tname] or 0) + tcnt
            end
        end
        ss.last_sprout = string.format("%s — %s (+%d zebr., %ds)",
            tostring(report.tier or "Sprout"), tostring(report.field or "Pole"),
            eff_tok, elapsed)
        ss.last_color = color3_to_int(report.tier_color)
        save_state()
    else
        view_ss = {
            started_at  = ss.started_at,
            sprouts     = ss.sprouts + (eff_tok > 0 and 1 or 0),
            tokens      = ss.tokens + eff_tok,
            gold_tokens = ss.gold_tokens + (report.gold_tok or 0),
            inv_total   = ss.tokens + eff_tok,
            honey       = ss.honey + honey_delta,
            items       = {},
            tok_items   = {},
            last_sprout = (eff_tok == 0 and ss.last_sprout and ss.last_sprout ~= "-") and ss.last_sprout or string.format("[TEST] %s — %s (+%d zebr., %ds)",
                tostring(report.tier or "Sprout"), tostring(report.field or "Pole"),
                eff_tok, elapsed),
            last_color  = color3_to_int(report.tier_color),
        }
        for k, v in pairs(ss.tok_items or {}) do view_ss.tok_items[k] = v end
        for k, v in pairs(report.tok_counts or {}) do
            if v > 0 then view_ss.tok_items[k] = (view_ss.tok_items[k] or 0) + v end
        end
    end

    local tok_rows = {}
    for tname, tcnt in pairs(view_ss.tok_items or {}) do
        if tcnt > 0 then
            local found_rank, found_id = 999, nil
            for _, entry in ipairs(sprout_catalog) do
                if entry.name == tname then
                    found_rank = entry.global_rank
                    found_id = entry.id
                    break
                end
            end
            tok_rows[#tok_rows + 1] = {
                name  = tname,
                emoji = get_item_emoji(tname),
                count = tcnt,
                rank  = found_rank,
                id    = found_id,
            }
        end
    end
    table.sort(tok_rows, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)

    local tok_lines = {}
    local tok_chars = 0
    local hidden_cnt = 0
    for _, tr in ipairs(tok_rows) do
        local line = string.format("%s **%s**: `x%s`", tr.emoji, tr.name, fmt_num(tr.count))
        if tok_chars + #line + 2 <= 940 then
            tok_lines[#tok_lines + 1] = line
            tok_chars += #line + 1
        else
            hidden_cnt += 1
        end
    end
    if hidden_cnt > 0 then
        tok_lines[#tok_lines + 1] = string.format("...oraz **%d** kolejnych typow", hidden_cnt)
    end
    local picked_text = (#tok_lines > 0) and table.concat(tok_lines, "\n") or "_Jeszcze nie zebrano zadnych tokenow w tej sesji_"

    local top_asset_id = (tok_rows[1] and tok_rows[1].id) or "2542899798"
    local avatar_url, top_item_url = ensure_cdn_icons(top_asset_id)

    local lp = Players.LocalPlayer
    local hive_id = get_owned_hive_id()
    local sess_elapsed = math.max(1, now_sec() - (view_ss.started_at or now_sec()))
    local sp_word = (view_ss.sprouts == 1) and "Sprout"
        or ((view_ss.sprouts >= 2 and view_ss.sprouts <= 4) and "Sprouty" or "Sproutow")

    local fields = {
        {
            name   = "📊 Podsumowanie Sesji",
            value  = string.format("🌱 Sprouty: **%d**\n🪙 Zebrane: **%s** (**%d** rodz.)\n🌟 Zlote priorytety: **%s**\n🍯 Miod: **+%s**",
                view_ss.sprouts,
                fmt_num(view_ss.tokens),
                #tok_rows,
                fmt_num(view_ss.gold_tokens),
                fmt_num(view_ss.honey)),
            inline = true,
        },
        {
            name   = "⚙️ Serwer & Postac",
            value  = string.format("👤 **%s** (🐝 Ul **%s**)\n🚀 Skoki: **#%d** • ⏱️ **%s**\n🛠️ **%s** • 🏃 WS **%d**\n📡 `%s`",
                lp and lp.Name or "?",
                hive_id and ("#" .. tostring(hive_id)) or "Brak",
                state.hops or 0,
                fmt_duration(sess_elapsed),
                tostring(dig_state.tool or "Palka"),
                state.walk_speed or 60,
                tostring(game.JobId):sub(1, 10)),
            inline = true,
        },
        {
            name   = string.format("🎒 Zebrane przedmioty (%d rodz., lacznie %s)", #tok_rows, fmt_num(view_ss.tokens)),
            value  = picked_text,
            inline = false,
        },
        {
            name   = "⚡ Ostatni Sprout",
            value  = tostring(view_ss.last_sprout or "-"),
            inline = false,
        },
    }

    local embed = {
        author = {
            name     = string.format("%s  •  BSS Sprout Studio Pro", lp and lp.Name or "Gracz"),
            icon_url = avatar_url,
        },
        title       = string.format("🌱 RAPORT SESJI — %d %s", view_ss.sprouts, sp_word),
        description = "Podsumowanie wylacznie podniesionych przedmiotow z calej sesji (odswiezane po kazdym Sproutcie).",
        color       = view_ss.last_color or color3_to_int(report.tier_color),
        fields      = fields,
        footer      = {
            text     = string.format("%s • %s",
                state.webhook_edit_mode and "Live Refresh (1 wpis)" or "Nowy wpis co Sprout",
                state.hop_mode == "native" and "Native 0 API" or "Cache API"),
            icon_url = top_item_url or avatar_url,
        },
        timestamp   = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    }
    if top_item_url then
        embed.thumbnail = { url = top_item_url }
    end

    local payload = {
        username   = "Sprout Studio Pro",
        avatar_url = top_item_url or avatar_url,
        embeds     = { embed },
    }

    local ok, info = deliver_discord_webhook(payload)
    if ok then
        add_log(string.format("Webhook OK (%s | sesja: %d sp, %s zebr.)", tostring(info), view_ss.sprouts, fmt_num(view_ss.tokens)))
    else
        add_log("Blad Webhooka: " .. tostring(info))
    end
    return ok, info
end

local function parse_pollen_number(txt)
    if type(txt) ~= "string" then return nil end
    local digits = txt:gsub("[^%d]", "")
    if digits == "" then return nil end
    return tonumber(digits)
end

local function get_pos(inst)
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Model") then return inst:GetPivot().Position end
    local part = inst:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position or nil
end

local function resolve_field_name(pos)
    if not pos then return "Nieznane pole", math.huge end
    local fz = workspace:FindFirstChild("FlowerZones")
    if not fz then return "Nieznane pole", math.huge end

    local best_name, best_dist = "Poza polem", math.huge
    for _, zone in ipairs(fz:GetChildren()) do
        if zone:IsA("BasePart") then
            local dx = math.abs(pos.X - zone.Position.X)
            local dz = math.abs(pos.Z - zone.Position.Z)
            local hx = zone.Size.X * 0.5 + 10
            local hz = zone.Size.Z * 0.5 + 10
            local dist = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(zone.Position.X, 0, zone.Position.Z)).Magnitude
            if dx <= hx and dz <= hz and math.abs(pos.Y - zone.Position.Y) <= 45 then
                return zone.Name, dist
            end
            if dist < best_dist then
                best_dist = dist
                best_name = zone.Name
            end
        end
    end
    return best_name, best_dist
end

local function get_field_zone_part(field_name)
    local fz = workspace:FindFirstChild("FlowerZones")
    if not fz or type(field_name) ~= "string" then return nil end
    local z = fz:FindFirstChild(field_name)
    return (z and z:IsA("BasePart")) and z or nil
end

local function make_field_snapshot(field_name, pos, inst)
    if not pos then return nil end
    local fname = field_name or resolve_field_name(pos)
    return {
        instance = inst,
        field    = fname,
        pos      = pos,
        zone     = get_field_zone_part(fname),
    }
end

local function is_pos_in_field(pos, snap)
    if not pos or not snap then return false end
    if snap.zone and snap.zone.Parent then
        local zp = snap.zone.Position
        local hs = snap.zone.Size
        return math.abs(pos.X - zp.X) <= (hs.X * 0.5 + 18)
            and math.abs(pos.Z - zp.Z) <= (hs.Z * 0.5 + 18)
            and math.abs(pos.Y - zp.Y) <= 55
    end
    local dx = pos.X - snap.pos.X
    local dz = pos.Z - snap.pos.Z
    return (dx * dx + dz * dz) <= (85 * 85) and math.abs(pos.Y - snap.pos.Y) <= 55
end

local function clamp_pos_to_field(pos, snap, base_y)
    local y = base_y or pos.Y
    if snap and snap.zone and snap.zone.Parent then
        local zp = snap.zone.Position
        local hs = snap.zone.Size
        local hx = math.max(5, hs.X * 0.5 - 5)
        local hz = math.max(5, hs.Z * 0.5 - 5)
        return Vector3.new(
            math.clamp(pos.X, zp.X - hx, zp.X + hx),
            y,
            math.clamp(pos.Z, zp.Z - hz, zp.Z + hz)
        )
    end
    local anchor = (snap and snap.pos) or pos
    local flat = Vector3.new(pos.X - anchor.X, 0, pos.Z - anchor.Z)
    if flat.Magnitude > 28 then
        flat = flat.Unit * 28
    end
    return Vector3.new(anchor.X + flat.X, y, anchor.Z + flat.Z)
end

local function read_sprout_text(inst)
    local seen, parts = {}, {}
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("TextLabel") and type(d.Text) == "string" then
            local t = d.Text:gsub("^%s*(.-)%s*$", "%1")
            if t ~= "" and not seen[t] then
                seen[t] = true
                parts[#parts + 1] = t
            end
        end
    end
    return table.concat(parts, " | ")
end

local function estimate_sprout_tier(inst, label)
    if inst:FindFirstChild("RainbowTag", true) then
        return "Supreme (Rainbow)", Color3.fromRGB(115, 248, 255), "Diamond/Mythic Egg, Star Jelly, Waxy", "supreme"
    end
    local r, g, b = 170, 170, 170
    local pl = inst:FindFirstChild("PointLight")
    if pl and pl:IsA("PointLight") then
        r, g, b = pl.Color.R * 255, pl.Color.G * 255, pl.Color.B * 255
    elseif inst:IsA("BasePart") then
        r, g, b = inst.Color.R * 255, inst.Color.G * 255, inst.Color.B * 255
    end
    local hp = parse_pollen_number(label) or 0
    local clock = Lighting.ClockTime
    local is_night = (clock >= 18 or clock < 6)

    if r > 220 and b > 160 and g < 155 then
        return "Gummy Sprout", Color3.fromRGB(255, 108, 206), "Glue, duzo Gumdrops, Glitter", "gummy"
    elseif r > 195 and g < 85 and b < 95 then
        return "Festive Sprout", Color3.fromRGB(255, 76, 84), "Festive Bean, Gingerbread, Snowflake", "festive"
    elseif is_night and b > 170 and r < 180 and g > 140 then
        return "Moon Sprout", Color3.fromRGB(134, 214, 255), "Moon Charms, Star Jelly, Glitter", "moon"
    elseif r > 205 and g > 145 and b < 110 then
        return "Legendary Sprout", Color3.fromRGB(255, 196, 52), "Diamond/Gold Egg, Star Jelly, Glitter", "legendary"
    elseif r > 155 and b > 165 and g < 120 then
        return "Epic Sprout", Color3.fromRGB(196, 102, 255), "Gold Egg, Star Jelly, Magic Bean", "epic"
    elseif b > r + 45 and b > g + 25 then
        return "Rare Sprout", Color3.fromRGB(84, 168, 255), "Silver Egg, Ticket, Oil/Enzymes", "rare"
    elseif hp >= 10000000 then
        return "Legendary+ (HP)", Color3.fromRGB(255, 196, 52), "Wysoki prog pylku", "legendary"
    elseif hp >= 2500000 then
        return "Epic / High (HP)", Color3.fromRGB(196, 102, 255), "Srednio-wysoki pylek", "epic"
    elseif hp >= 250000 then
        return "Rare / Moon (HP)", Color3.fromRGB(165, 200, 235), "Treats i materialy", "rare"
    end
    return "Normal / Common", Color3.fromRGB(132, 232, 102), "Treats, owoce, Royal Jelly", "normal"
end

local function inspect_sprouts()
    local folder = workspace:FindFirstChild("Sprouts")
    if not folder then return {} end
    local found = {}
    for _, child in ipairs(folder:GetChildren()) do
        if child.Name == "Sprout" then
            local pos = get_pos(child)
            local field_name = resolve_field_name(pos)
            local label = read_sprout_text(child)
            local tier_name, tier_color, drop_hint, kind_id = estimate_sprout_tier(child, label)
            found[#found + 1] = {
                instance   = child,
                name       = child.Name,
                field      = field_name,
                pos        = pos,
                text       = label,
                hp         = parse_pollen_number(label),
                tier       = tier_name,
                tier_color = tier_color,
                drop_hint  = drop_hint,
                kind_id    = kind_id,
            }
        end
    end
    return found
end

local function is_sprout_allowed(item)
    if not state.hunt_filters then return true end
    local k = (item and item.kind_id) or "normal"
    return state.hunt_filters[k] ~= false
end

local function inspect_matching_sprouts()
    local all = inspect_sprouts()
    local matched = {}
    for _, item in ipairs(all) do
        if is_sprout_allowed(item) then
            matched[#matched + 1] = item
        end
    end
    return matched, all
end

local function apply_hunt_preset(mode)
    local hf = state.hunt_filters or default_hunt_filters()
    if mode == "all" then
        for _, f in ipairs(HUNT_FILTER_DEFS) do hf[f.id] = true end
    elseif mode == "rare+" then
        hf.normal = false
        hf.rare = true; hf.epic = true; hf.legendary = true; hf.supreme = true; hf.moon = true; hf.gummy = true; hf.festive = true
    elseif mode == "epic+" then
        hf.normal = false; hf.rare = false
        hf.epic = true; hf.legendary = true; hf.supreme = true; hf.moon = true; hf.gummy = true; hf.festive = true
    elseif mode == "leg+" then
        hf.normal = false; hf.rare = false; hf.epic = false
        hf.legendary = true; hf.supreme = true; hf.moon = true; hf.gummy = true; hf.festive = true
    end
    state.hunt_filters = hf
    save_state()
end

local function count_cached_available()
    local n = 0
    for _, srv in ipairs(server_cache.servers) do
        if type(srv) == "table" and type(srv.id) == "string" and srv.id ~= game.JobId and not state.visited[srv.id] then
            n += 1
        end
    end
    return n
end

local function disable_hide_sprouts(folder)
    pcall(function()
        local cs = ReplicatedStorage:FindFirstChild("ClientScripts")
        local lpt_mod = cs and cs:FindFirstChild("LocalPartTools")
        if lpt_mod then
            local lpt = require(lpt_mod)
            if type(lpt) == "table" then lpt.HideSproutsOnLoad = function() end end
        end
    end)
    -- Skip expensive full-VM getgc(true) scan on mobile / Ultra Low mode to prevent frame spikes and OOM crashes
    if state.ultra_low or is_mobile_device() then return end
    if not (getgc and folder) then return end
    local targets = folder:GetChildren()
    if #targets == 0 then return end
    local ok, gc = pcall(getgc, true)
    if not ok or type(gc) ~= "table" then return end
    for i = 1, #gc do
        local obj = gc[i]
        if type(obj) == "table" then
            for _, child in ipairs(targets) do
                if rawget(obj, child) ~= nil then
                    pcall(table.clear, obj)
                    break
                end
            end
        end
    end
end

local function unhide_sprout_once(inst)
    if not inst or not inst.Parent then return end
    if inst:IsA("BasePart") and inst.Transparency >= 0.9 then
        inst.Transparency = 0
    end
    local pl = inst:FindFirstChild("PointLight")
    if pl and pl:IsA("PointLight") then
        pl.Enabled = not state.ultra_low
    end
    local gp = inst:FindFirstChild("GuiPos")
    local gui = gp and gp:FindFirstChild("Gui")
    if gui and gui:IsA("BillboardGui") then gui.Enabled = true end
    local sp = inst:FindFirstChild("Sparkles")
    if sp and sp:IsA("ParticleEmitter") then
        sp.Enabled = not state.ultra_low
    end
end

local function sync_highlight_marker(item, enabled)
    local inst = item and item.instance
    if not inst or not inst.Parent then return end
    local old_hl = inst:FindFirstChild("OrionSproutESP")
    local old_box = inst:FindFirstChild("OrionSproutBox")
    local old_tag = inst:FindFirstChild("OrionSproutTag")
    if not enabled then
        if old_hl then old_hl:Destroy() end
        if old_box then old_box:Destroy() end
        if old_tag then old_tag:Destroy() end
        return
    end

    local col = item.tier_color or THEME.Green
    if state.ultra_low then
        -- Mobile / Potato safe ESP: zero full-screen Highlight shader pass (avoids mobile VRAM crash & FPS drop)
        if old_hl then old_hl:Destroy() end
        local adornee = inst:IsA("BasePart") and inst or inst:FindFirstChildWhichIsA("BasePart", true)
        if adornee then
            if not old_box then
                local box = Instance.new("BoxHandleAdornment")
                box.Name = "OrionSproutBox"
                box.AlwaysOnTop = true
                box.ZIndex = 5
                box.Transparency = 0.58
                box.Size = adornee.Size + Vector3.new(1.2, 1.2, 1.2)
                box.Color3 = col
                box.Adornee = adornee
                box.Parent = inst
            end
            if not old_tag then
                local bb = Instance.new("BillboardGui")
                bb.Name = "OrionSproutTag"
                bb.AlwaysOnTop = true
                bb.Size = UDim2.fromOffset(140, 26)
                bb.StudsOffset = Vector3.new(0, 6, 0)
                bb.Adornee = adornee
                bb.Parent = inst
                local lbl = Instance.new("TextLabel")
                lbl.Size = UDim2.fromScale(1, 1)
                lbl.BackgroundColor3 = Color3.fromRGB(11, 14, 20)
                lbl.BackgroundTransparency = 0.25
                lbl.TextColor3 = col
                lbl.TextStrokeTransparency = 0.4
                lbl.Font = Enum.Font.GothamBold
                lbl.TextSize = 11
                lbl.Text = string.format("%s [%s]", tostring(item.field or "Pole"), tostring(item.tier or "Sprout"))
                lbl.Parent = bb
                local cr = Instance.new("UICorner")
                cr.CornerRadius = UDim.new(0, 5)
                cr.Parent = lbl
            end
        end
    else
        if old_box then old_box:Destroy() end
        if old_tag then old_tag:Destroy() end
        if not old_hl then
            local hl = Instance.new("Highlight")
            hl.Name = "OrionSproutESP"
            hl.FillColor = col
            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
            hl.FillTransparency = 0.45
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = inst
            hl.Parent = inst
        end
    end
end

-- =============================================================================
-- ULTRA LOW QUALITY / ANTI-CRASH / HIDE OTHERS ENGINE
-- =============================================================================

local function get_protected_root(inst, cols, sps, lchar, pg, cg)
    local p = inst
    while p and p ~= workspace and p ~= game do
        if p == gui_root or p == pg or p == cg or p == cols or (p.Parent == workspace and p.Name == "Collectibles") then
            return "skip_all"
        end
        if p == sps or (p.Parent == workspace and p.Name == "Sprouts") then
            return "sprout"
        end
        if p == lchar then
            return "self_char"
        end
        p = p.Parent
    end
    return nil
end

local function strip_instance_potato(inst, cols, sps, lchar, pg, cg, particles_folder)
    if not inst or not inst.Parent then return end
    local prot = get_protected_root(inst, cols, sps, lchar, pg, cg)
    if prot == "skip_all" then return end

    if prot == "sprout" then
        if inst:IsA("ParticleEmitter") or inst:IsA("Sparkles") or inst:IsA("Trail") or inst:IsA("Beam") then
            pcall(function()
                inst.Enabled = false
                if inst:IsA("ParticleEmitter") then inst:Clear() end
            end)
        end
        return
    end

    if prot == "self_char" then
        if inst:IsA("BasePart") then
            pcall(function() inst.CastShadow = false end)
        elseif inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") then
            pcall(function() inst.Enabled = false end)
        end
        return
    end

    if inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles") then
        pcall(function()
            inst.Enabled = false
            if inst:IsA("ParticleEmitter") or inst:IsA("Trail") then inst:Clear() end
        end)
    elseif inst:IsA("Explosion") then
        pcall(function() inst.Visible = false end)
    elseif inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
        pcall(function() inst.Enabled = false end)
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        pcall(function()
            inst.Transparency = 1
            inst.Texture = ""
        end)
    elseif inst:IsA("SurfaceAppearance") then
        pcall(function() inst:Destroy() end)
    elseif inst:IsA("SpecialMesh") then
        pcall(function() inst.TextureId = "" end)
    elseif inst:IsA("BasePart") then
        pcall(function()
            if inst.CastShadow then inst.CastShadow = false end
            if inst.Reflectance ~= 0 then inst.Reflectance = 0 end
            if inst.Material ~= Enum.Material.SmoothPlastic then inst.Material = Enum.Material.SmoothPlastic end
        end)
    elseif particles_folder and inst:IsA("BillboardGui") and inst:IsDescendantOf(particles_folder) then
        pcall(function() inst.Enabled = false end)
    end
end

local function apply_potato_environment_flags(enabled)
    pcall(function()
        local rs = settings()
        if rs and rs.Rendering then
            rs.Rendering.QualityLevel = enabled and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
            pcall(function()
                rs.Rendering.MeshPartDetailLevel = enabled and Enum.MeshPartDetailLevel.Level01 or Enum.MeshPartDetailLevel.DistanceBased
            end)
        end
    end)

    pcall(function()
        Lighting.GlobalShadows = not enabled
        if enabled then
            Lighting.FogEnd = 9e9
            Lighting.FogStart = 9e9
            pcall(function() Lighting.ShadowSoftness = 0 end)
            pcall(function() Lighting.EnvironmentDiffuseScale = 0 Lighting.EnvironmentSpecularScale = 0 end)
        else
            pcall(function() Lighting.EnvironmentDiffuseScale = 1 Lighting.EnvironmentSpecularScale = 1 end)
        end
        for _, obj in ipairs(Lighting:GetChildren()) do
            if obj:IsA("PostEffect") or obj:IsA("Atmosphere") or obj:IsA("Clouds") then
                pcall(function() obj.Enabled = not enabled end)
            end
        end
        local cam = workspace.CurrentCamera
        if cam then
            for _, obj in ipairs(cam:GetChildren()) do
                if obj:IsA("PostEffect") then
                    pcall(function() obj.Enabled = not enabled end)
                end
            end
        end
    end)

    pcall(function()
        local ter = workspace:FindFirstChildOfClass("Terrain")
        if ter then
            if enabled then
                ter.WaterWaveSize = 0
                ter.WaterWaveSpeed = 0
                ter.WaterReflectance = 0
                ter.WaterTransparency = 0
            end
            if sethiddenproperty then
                pcall(sethiddenproperty, ter, "Decoration", not enabled)
            end
        end
    end)
end

strip_world_now = function(show_toast)
    potato_token += 1
    local my_token = potato_token
    apply_potato_environment_flags(true)

    local lp = Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    local cg = CoreGui
    local cols = workspace:FindFirstChild("Collectibles")
    local sps = workspace:FindFirstChild("Sprouts")
    local particles_folder = workspace:FindFirstChild("Particles")
    local lchar = lp and lp.Character

    task.spawn(function()
        local descs = workspace:GetDescendants()
        local total = #descs
        for i = 1, total do
            if my_token ~= potato_token or not state.ultra_low then return end
            strip_instance_potato(descs[i], cols, sps, lchar, pg, cg, particles_folder)
            if (i % 350) == 0 then
                RunService.Heartbeat:Wait()
                cols = workspace:FindFirstChild("Collectibles")
                sps = workspace:FindFirstChild("Sprouts")
                particles_folder = workspace:FindFirstChild("Particles")
                lchar = Players.LocalPlayer and Players.LocalPlayer.Character
            end
        end
        if show_toast and my_token == potato_token then
            add_log("Ultra Low FPS: wyczyszczono " .. tostring(total) .. " obiektow mapy")
        end
    end)
end

apply_ultra_low_quality = function(enabled, persist)
    state.ultra_low = enabled == true
    potato_token += 1
    if potato_desc_conn then
        pcall(function() potato_desc_conn:Disconnect() end)
        potato_desc_conn = nil
    end

    apply_potato_environment_flags(state.ultra_low)

    for _, item in ipairs(inspect_sprouts()) do
        unhide_sprout_once(item.instance)
        sync_highlight_marker(item, state.esp_enabled)
    end

    if state.ultra_low then
        strip_world_now(false)
        potato_desc_conn = workspace.DescendantAdded:Connect(function(inst)
            if not state.ultra_low then return end
            local lp = Players.LocalPlayer
            local pg = lp and lp:FindFirstChild("PlayerGui")
            local cols = workspace:FindFirstChild("Collectibles")
            local sps = workspace:FindFirstChild("Sprouts")
            local particles_folder = workspace:FindFirstChild("Particles")
            local lchar = lp and lp.Character
            strip_instance_potato(inst, cols, sps, lchar, pg, CoreGui, particles_folder)
        end)
    end

    if persist ~= false then save_state() end
end

local function set_char_hidden_for_fps(char, hidden)
    if not char or not char.Parent then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            pcall(function()
                d.LocalTransparencyModifier = hidden and 1 or 0
                if hidden then d.CastShadow = false end
            end)
        elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("BillboardGui") then
            pcall(function() d.Enabled = not hidden end)
        end
    end
end

local function disconnect_hide_others_watchers()
    for _, c in ipairs(potato_plr_conns) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(potato_plr_conns)
end

apply_hide_others = function(enabled, persist)
    state.hide_others = enabled == true
    disconnect_hide_others_watchers()

    local lp = Players.LocalPlayer
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp then
            if p.Character then
                set_char_hidden_for_fps(p.Character, state.hide_others)
            end
            if state.hide_others then
                table.insert(potato_plr_conns, p.CharacterAdded:Connect(function(c)
                    task.wait(0.2)
                    if state.hide_others then set_char_hidden_for_fps(c, true) end
                end))
            end
        end
    end

    if state.hide_others then
        table.insert(potato_plr_conns, Players.PlayerAdded:Connect(function(p)
            if p == Players.LocalPlayer then return end
            if p.Character then set_char_hidden_for_fps(p.Character, true) end
            table.insert(potato_plr_conns, p.CharacterAdded:Connect(function(c)
                task.wait(0.2)
                if state.hide_others then set_char_hidden_for_fps(c, true) end
            end))
        end))
    end

    if persist ~= false then save_state() end
end

local function ensure_sprouts_visible()
    local folder = workspace:FindFirstChild("Sprouts")
    if not folder then return end
    disable_hide_sprouts(folder)
    for _, ch in ipairs(folder:GetChildren()) do
        unhide_sprout_once(ch)
    end
    if reveal_conn then
        pcall(function() reveal_conn:Disconnect() end)
        reveal_conn = nil
    end
    local deadline = os.clock() + 10
    reveal_conn = RunService.Heartbeat:Connect(function()
        if not folder.Parent or os.clock() > deadline then
            if reveal_conn then
                pcall(function() reveal_conn:Disconnect() end)
                reveal_conn = nil
            end
            return
        end
        for _, ch in ipairs(folder:GetChildren()) do
            unhide_sprout_once(ch)
        end
    end)
    table.insert(conns, reveal_conn)
end

-- Permanent WalkSpeed Lock (60 na stale)
local function disconnect_speed_watchers()
    if speed_hb_conn then pcall(function() speed_hb_conn:Disconnect() end) speed_hb_conn = nil end
    if speed_prop_conn then pcall(function() speed_prop_conn:Disconnect() end) speed_prop_conn = nil end
    if speed_char_conn then pcall(function() speed_char_conn:Disconnect() end) speed_char_conn = nil end
    speed_hum_ref = nil
end

local function attach_humanoid_speed_hook(hum)
    if speed_prop_conn then pcall(function() speed_prop_conn:Disconnect() end) speed_prop_conn = nil end
    speed_hum_ref = hum
    if not (hum and hum.Parent) then return end
    if state.speed_locked then
        hum.WalkSpeed = state.walk_speed
    end
    speed_prop_conn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
        if state.speed_locked and hum.Parent and hum.WalkSpeed ~= state.walk_speed then
            hum.WalkSpeed = state.walk_speed
        end
    end)
end

apply_speed_lock = function(enabled, speed_val)
    if speed_val then
        state.walk_speed = math.clamp(math.floor(speed_val), 16, 100)
    end
    state.speed_locked = enabled == true
    disconnect_speed_watchers()

    if not state.speed_locked then
        save_state()
        return
    end

    local lp = Players.LocalPlayer
    local char = lp and lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        attach_humanoid_speed_hook(hum)
    end
    if lp then
        speed_char_conn = lp.CharacterAdded:Connect(function(new_char)
            if not state.speed_locked then return end
            local h = new_char:WaitForChild("Humanoid", 8)
            if h and state.speed_locked then
                attach_humanoid_speed_hook(h)
            end
        end)
    end
    speed_hb_conn = RunService.Heartbeat:Connect(function()
        if not state.speed_locked then return end
        local p = Players.LocalPlayer
        local c = p and p.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        if h and h.Parent then
            if h ~= speed_hum_ref then
                attach_humanoid_speed_hook(h)
            elseif h.WalkSpeed ~= state.walk_speed then
                h.WalkSpeed = state.walk_speed
            end
        end
    end)
    save_state()
end

-- Slow Fly + Noclip Engine
local function cleanup_fly_connections()
    if fly_hb_conn then pcall(function() fly_hb_conn:Disconnect() end) fly_hb_conn = nil end
    if fly_step_conn then pcall(function() fly_step_conn:Disconnect() end) fly_step_conn = nil end
    for part, orig_cc in pairs(fly_saved_cc) do
        if part and part.Parent then
            pcall(function() part.CanCollide = orig_cc end)
        end
    end
    table.clear(fly_saved_cc)
    local lp = Players.LocalPlayer
    local char = lp and lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Parent then
        pcall(function()
            hum.PlatformStand = false
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end
    if hrp then
        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    fly_state.active = false
    fly_state.target_pos = nil
    fly_state.target_field = nil
    fly_state.dist = 0
    fly_state.eta_sec = 0
end

stop_fly = function(reason)
    local was = fly_state.active
    fly_token += 1
    cleanup_fly_connections()
    if was and reason then
        set_status(reason, THEME.Muted)
        if refresh_ui then pcall(refresh_ui) end
    end
end

local function wait_for_character_hrp(max_wait, check_fn)
    local deadline = os.clock() + (max_wait or 12)
    while (not rt.unloaded) and os.clock() < deadline do
        if check_fn and not check_fn() then return nil, nil, nil end
        local lp = Players.LocalPlayer
        local char = lp and lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if char and hrp and hum and hum.Health > 0 then
            return char, hrp, hum
        end
        task.wait(0.15)
    end
    return nil, nil, nil
end

fly_to_position = function(target_pos, field_label, inst_ref, y_offset)
    if not target_pos then return false, "Brak pozycji docelowej" end
    stop_prepop_farm()
    stop_dig_loop()
    stop_fly()
    fly_token += 1
    local my_token = fly_token

    local h_off = (y_offset ~= nil) and y_offset or CONFIG.FlyTargetHeight
    local dest = target_pos + Vector3.new(0, h_off, 0)
    fly_state.active = true
    fly_state.target_pos = dest
    fly_state.target_field = field_label or "cel"

    local lp = Players.LocalPlayer
    local need_settle = not (lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart"))
    if need_settle then
        set_status("Czekam na postac przed lotem -> " .. fly_state.target_field, THEME.Blue, true)
        if refresh_ui then pcall(refresh_ui) end
    end

    local char, hrp, hum = wait_for_character_hrp(14, function() return my_token == fly_token end)
    if rt.unloaded then
        cleanup_fly_connections()
        return false, "Skrypt wylaczony"
    end
    if my_token ~= fly_token then
        cleanup_fly_connections()
        return false, "Przerwano lot"
    end
    if not hrp then
        cleanup_fly_connections()
        set_status("Brak HumanoidRootPart przed lotem", THEME.Red)
        if refresh_ui then pcall(refresh_ui) end
        return false, "Brak HumanoidRootPart"
    end
    if need_settle then
        task.wait(0.45)
        if my_token ~= fly_token then
            cleanup_fly_connections()
            return false, "Przerwano lot"
        end
    end

    if hum and hum.Sit then pcall(function() hum.Sit = false end) end

    local speed = math.clamp(state.fly_speed or CONFIG.DefaultFlySpeed, 20, 60)
    local start_dist = (hrp.Position - dest).Magnitude
    fly_state.dist = start_dist
    fly_state.eta_sec = start_dist / math.max(speed, 1)
    set_status(string.format("Lec (noclip) -> %s: %dm (~%.0fs)", fly_state.target_field, math.round(start_dist), fly_state.eta_sec), THEME.Cyan)
    if refresh_ui then pcall(refresh_ui) end

    fly_step_conn = RunService.Stepped:Connect(function()
        if my_token ~= fly_token then return end
        if char and char.Parent then
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("BasePart") then
                    if fly_saved_cc[d] == nil then
                        fly_saved_cc[d] = d.CanCollide
                    end
                    if d.CanCollide then
                        d.CanCollide = false
                    end
                end
            end
        end
        if hum and hum.Parent and not hum.PlatformStand then
            hum.PlatformStand = true
        end
    end)

    local arrived = false
    local fly_err = nil
    local start_t = os.clock()
    fly_hb_conn = RunService.Heartbeat:Connect(function(dt)
        if my_token ~= fly_token then return end
        local ok_step, er = pcall(function()
            if not (char and char.Parent and hrp and hrp.Parent) or (hum and hum.Health <= 0) then
                fly_err = "Postac zniknela podczas lotu"
                return
            end
            if inst_ref and inst_ref.Parent then
                local live_p = get_pos(inst_ref)
                if live_p then
                    dest = live_p + Vector3.new(0, h_off, 0)
                    fly_state.target_pos = dest
                end
            end
            local cur = hrp.Position
            local diff = dest - cur
            local dist = diff.Magnitude
            fly_state.dist = dist
            fly_state.eta_sec = dist / math.max(speed, 1)
            if dist <= CONFIG.FlyArriveDist then
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
                hrp.CFrame = CFrame.new(dest) * (hrp.CFrame - hrp.CFrame.Position)
                arrived = true
                return
            end
            local flat = Vector3.new(diff.X, 0, diff.Z)
            local nav_target = dest
            if flat.Magnitude > 22 and cur.Y < (dest.Y + 6) then
                nav_target = Vector3.new(dest.X, math.max(dest.Y + 6, cur.Y), dest.Z)
            end
            local nav_diff = nav_target - cur
            local nav_dist = nav_diff.Magnitude
            local clamped_dt = math.min(dt, 0.05)
            local step = math.min(nav_dist, speed * clamped_dt)
            local dir_u = (nav_dist > 0.01) and (nav_diff / nav_dist) or diff.Unit
            local nxt = cur + dir_u * step
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            if flat.Magnitude > 0.1 then
                local aim = Vector3.new(dest.X, nxt.Y, dest.Z)
                hrp.CFrame = CFrame.lookAt(nxt, aim)
            else
                hrp.CFrame = CFrame.new(nxt) * (hrp.CFrame - hrp.CFrame.Position)
            end
        end)
        if not ok_step then
            fly_err = tostring(er)
        end
    end)

    while my_token == fly_token and (not arrived) and (not fly_err) and (os.clock() - start_t) < CONFIG.FlyTimeoutSec do
        if rt.unloaded then
            fly_err = "Skrypt wylaczony"
            break
        end
        task.wait(0.05)
    end

    if my_token ~= fly_token then
        cleanup_fly_connections()
        return false, "Przerwano lot"
    end

    cleanup_fly_connections()
    if arrived then
        return true, field_label
    end
    local reason = fly_err or "Timeout lotu"
    set_status("Blad lotu: " .. tostring(reason), THEME.Amber)
    if refresh_ui then pcall(refresh_ui) end
    return false, reason
end

deploy_sprinkler = function(field_hint)
    local lp = Players.LocalPlayer
    local char = lp and lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hrp and hum and hum.Health > 0) then
        return false, "Brak postaci"
    end

    local eq_name = nil
    local spr_count = 1
    pcall(function()
        local sc = require(ReplicatedStorage:WaitForChild("ClientStatCache")):Get()
        eq_name = sc and sc.EquippedSprinkler
        if type(eq_name) == "string" and eq_name ~= "None" and eq_name ~= "" then
            local SprinklersMod = require(ReplicatedStorage:FindFirstChild("Sprinklers"))
            local def = SprinklersMod and SprinklersMod.Get(eq_name)
            if def and tonumber(def.Count) then
                spr_count = math.clamp(tonumber(def.Count), 1, 4)
            end
        end
    end)

    if not eq_name or eq_name == "None" or eq_name == "" then
        return false, "Brak zalozonego Sprinklera"
    end

    local settle_deadline = os.clock() + 2.0
    while hum.Parent and hum.FloorMaterial == Enum.Material.Air and os.clock() < settle_deadline do
        task.wait(0.05)
    end
    task.wait(0.12)

    local function fire_once()
        local ok_pa = pcall(function()
            local PA = require(ReplicatedStorage:WaitForChild("PlayerActives"))
            local sb = PA.Get("Sprinkler Builder")
            if sb and type(sb.ClientActivate) == "function" then
                sb:ClientActivate(true)
            else
                require(ReplicatedStorage:WaitForChild("Events")).ClientCall("PlayerActivesCommand", { Name = "Sprinkler Builder" })
            end
        end)
        return ok_pa
    end

    local placed = 0
    for idx = 1, spr_count do
        if fire_once() then placed += 1 end
        if idx < spr_count then
            task.wait(0.55)
            if hum.Parent and hrp.Parent then
                local ang = (idx - 1) * (math.pi * 0.66)
                hum:MoveTo(hrp.Position + Vector3.new(math.cos(ang) * 5, 0, math.sin(ang) * 5))
                task.wait(0.25)
            end
        end
    end

    if placed > 0 then
        local fname = field_hint or resolve_field_name(hrp.Position)
        add_log(string.format("Postawiono Sprinkler: %s (x%d) na %s", tostring(eq_name), placed, tostring(fname)))
        return true, eq_name
    end
    return false, "Blad uzycia Sprinkler Builder"
end

stop_dig_loop = function()
    local was = dig_state.active
    dig_token += 1
    dig_state.active = false
    dig_state.field = nil
    return was
end

local function get_local_collect()
    if cached_local_collect then return cached_local_collect end
    local ok, mod = pcall(function()
        local folder = ReplicatedStorage:FindFirstChild("Collectors")
        local lc = folder and folder:FindFirstChild("LocalCollect")
        return lc and require(lc) or nil
    end)
    if ok and type(mod) == "table" and type(mod.Run) == "function" then
        cached_local_collect = mod
        return mod
    end
    return nil
end

start_dig_loop = function(field_hint, max_duration_sec)
    dig_token += 1
    local my_token = dig_token
    dig_state.active = true
    dig_state.field = field_hint
    dig_state.swings = 0

    local lc = get_local_collect()
    if lc and type(lc.GetCollectorType) == "function" then
        local okt, tname = pcall(lc.GetCollectorType)
        if okt and tname then dig_state.tool = tostring(tname) end
    end

    local deadline = max_duration_sec and (os.clock() + max_duration_sec) or nil
    task.spawn(function()
        while my_token == dig_token and (not rt.unloaded) do
            if deadline and os.clock() >= deadline then break end
            if (not max_duration_sec) and (not state.auto_dig) then break end
            if state.running or hop_in_flight or fly_state.active then
                task.wait(0.15)
                continue
            end
            local lp = Players.LocalPlayer
            local char = lp and lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not (char and hrp and hum and hum.Health > 0) then
                task.wait(0.2)
                continue
            end
            local mod = get_local_collect()
            if not mod then
                local tool = char:FindFirstChildOfClass("Tool")
                if tool and type(tool.Activate) == "function" then
                    pcall(function() tool:Activate() end)
                    dig_state.swings += 1
                end
                task.wait(0.28)
                continue
            end
            local wait_s = 0.25
            local ok_r, next_cd = pcall(function()
                if type(mod.GetCollectorType) == "function" then
                    local tn = mod.GetCollectorType()
                    if tn then dig_state.tool = tostring(tn) end
                end
                local rem = (type(mod.GetCooldownNow) == "function") and (tonumber(mod.GetCooldownNow()) or 0) or 0
                if rem <= 0.025 then
                    local ran = pcall(function() mod.Run() end)
                    if not ran then
                        local tool = char:FindFirstChildOfClass("Tool")
                        if tool and type(tool.Activate) == "function" then
                            pcall(function() tool:Activate() end)
                        end
                    end
                    dig_state.swings += 1
                    local after_cd = (type(mod.GetCooldownNow) == "function") and tonumber(mod.GetCooldownNow())
                        or (type(mod.GetCollectorCooldown) == "function") and tonumber(mod.GetCollectorCooldown())
                        or 0.28
                    return math.clamp(after_cd, 0.08, 1.2)
                else
                    return math.clamp(rem, 0.05, 0.8)
                end
            end)
            if not ok_r then
                local tool = char:FindFirstChildOfClass("Tool")
                if tool and type(tool.Activate) == "function" then
                    pcall(function() tool:Activate() end)
                    dig_state.swings += 1
                end
            elseif type(next_cd) == "number" then
                wait_s = next_cd
            end
            task.wait(wait_s)
        end
        if my_token == dig_token then
            dig_state.active = false
            dig_state.field = nil
            if refresh_ui then pcall(refresh_ui) end
        end
    end)
    return true
end

on_arrived_at_sprout_field = function(field_name)
    if state.auto_speed60 and not state.speed_locked then
        apply_speed_lock(true, state.walk_speed)
        add_log("Doleciano do Sprouta -> zablokowano Speed " .. tostring(state.walk_speed) .. " na stale")
    end
    if state.auto_dig and not dig_state.active then
        start_dig_loop(field_name)
        add_log("Auto-Kopanie aktywne (" .. tostring(dig_state.tool ~= "-" and dig_state.tool or "Palka") .. ") na " .. tostring(field_name))
    end
    if state.auto_sprinkler then
        deploy_sprinkler(field_name)
    end
    if state.auto_dig and not dig_state.active then
        start_dig_loop(field_name)
    end
    if state.auto_bee_farm and not pop_state.active then
        local farm_snap = watched_sprout
        if not farm_snap or (field_name and farm_snap.field ~= field_name) then
            local lp_a = Players.LocalPlayer
            local hrp_a = lp_a and lp_a.Character and lp_a.Character:FindFirstChild("HumanoidRootPart")
            if hrp_a then
                farm_snap = make_field_snapshot(field_name, hrp_a.Position, watched_sprout and watched_sprout.instance)
            end
        end
        if farm_snap then
            if not watched_sprout then watched_sprout = farm_snap end
            start_prepop_farm(farm_snap)
        end
    end
    if not pop_state.active then
        local extras = {}
        if state.auto_bee_farm then extras[#extras + 1] = "Ruch+Pszczoly" end
        if state.auto_dig then extras[#extras + 1] = "Palka ON" end
        local extra_txt = (#extras > 0) and (" | " .. table.concat(extras, " | ")) or ""
        set_status(string.format("Na polu %s (Speed %d LOCK%s) - czekam na pęknięcie...",
            tostring(field_name), state.walk_speed, extra_txt), THEME.Green)
        if refresh_ui then pcall(refresh_ui) end
    end
end

fly_to_sprout = function(entry)
    if not entry then return false, "Brak Sprouta" end
    local pos = entry.instance and entry.instance.Parent and get_pos(entry.instance) or entry.pos
    if not pos then return false, "Brak pozycji Sprouta" end
    local ok, info = fly_to_position(pos, entry.field, entry.instance, CONFIG.FlyTargetHeight)
    if ok then
        rt.arrived_inst = entry.instance
        on_arrived_at_sprout_field(entry.field)
    end
    return ok, info
end

-- Auto-Claim Free Hive (live Workspace checks only)
get_owned_hive_id = function()
    local lp = Players.LocalPlayer
    if not lp then return nil end
    local hp = workspace:FindFirstChild("HivePlatforms")
    if hp then
        for _, plat_model in ipairs(hp:GetChildren()) do
            local pref = plat_model:FindFirstChild("PlayerRef")
            local hval = plat_model:FindFirstChild("Hive")
            local hid = hval and hval.Value and hval.Value:FindFirstChild("HiveID")
            if pref and pref.Value == lp and hid then
                return hid.Value
            end
        end
    end
    local hc_folder = workspace:FindFirstChild("Honeycombs")
    if hc_folder then
        for _, h in ipairs(hc_folder:GetChildren()) do
            local owner = h:FindFirstChild("Owner")
            local hid = h:FindFirstChild("HiveID")
            if owner and owner.Value == lp and hid then
                return hid.Value
            end
        end
    end
    return nil
end

ensure_hive_claimed = function()
    while hive_state.claiming and (not rt.unloaded) do
        task.wait(0.15)
    end
    local existing = get_owned_hive_id()
    if existing ~= nil then
        hive_state.hive_id = existing
        return true, "Posiadasz ul #" .. tostring(existing)
    end
    hive_state.claiming = true

    local lp = Players.LocalPlayer
    local char, hrp = wait_for_character_hrp(10)
    if not (char and hrp) then
        hive_state.claiming = false
        return false, "Brak postaci przed zajeciem ula"
    end

    local hp = workspace:FindFirstChild("HivePlatforms") or workspace:WaitForChild("HivePlatforms", 8)
    if not hp then
        hive_state.claiming = false
        return false, "Brak HivePlatforms"
    end

    local candidates = {}
    for _, plat_model in ipairs(hp:GetChildren()) do
        local pref = plat_model:FindFirstChild("PlayerRef")
        local ppart = plat_model:FindFirstChild("Platform") or plat_model:FindFirstChildWhichIsA("BasePart")
        local hval = plat_model:FindFirstChild("Hive")
        local hive_obj = hval and hval.Value
        local owner = hive_obj and hive_obj:FindFirstChild("Owner")
        local hid = hive_obj and hive_obj:FindFirstChild("HiveID")
        if (not pref or pref.Value == nil) and (not owner or owner.Value == nil) and ppart and hid then
            candidates[#candidates + 1] = {
                id   = hid.Value,
                pos  = ppart.Position,
                dist = (ppart.Position - hrp.Position).Magnitude,
            }
        end
    end

    if #candidates == 0 then
        hive_state.claiming = false
        set_status("Wszystkie ule zajete!", THEME.Amber)
        if refresh_ui then pcall(refresh_ui) end
        return false, "Brak wolnego ula"
    end

    table.sort(candidates, function(a, b) return a.dist < b.dist end)

    local claimed_id = nil
    for _, cand in ipairs(candidates) do
        set_status("Zajmuje wolny ul #" .. tostring(cand.id) .. "...", THEME.Cyan)
        if refresh_ui then pcall(refresh_ui) end

        local ok_fly = fly_to_position(cand.pos, "Ul #" .. tostring(cand.id), nil, 3.5)
        if not ok_fly then break end

        pcall(function()
            require(ReplicatedStorage:WaitForChild("Events")).ClientCall("ClaimHive", cand.id)
        end)

        local t0 = os.clock()
        while (os.clock() - t0) < CONFIG.HiveClaimTimeoutSec do
            local owned = get_owned_hive_id()
            if owned ~= nil then
                claimed_id = owned
                break
            end
            task.wait(0.2)
        end
        if claimed_id ~= nil then break end
    end

    hive_state.claiming = false
    if claimed_id ~= nil then
        hive_state.hive_id = claimed_id
        set_status("Zajeto ul #" .. tostring(claimed_id) .. " -> pszczoly aktywne", THEME.Green)
        if refresh_ui then pcall(refresh_ui) end
        return true, "Zajeto ul #" .. tostring(claimed_id)
    end

    set_status("Nie udalo sie zajac ula", THEME.Red)
    if refresh_ui then pcall(refresh_ui) end
    return false, "ClaimHive nie zadzialal"
end

-- 3-State Priority Collector: Gold (2) preempts immediately -> Green (1) second -> Grey (0) skipped & dodged
local function get_collectible_icon_id(part)
    local fd = part:FindFirstChild("FrontDecal")
    local tex = (fd and fd:IsA("Decal")) and tostring(fd.Texture or "") or ""
    if tex ~= "" then return normalize_icon_id(tex) end
    local bd = part:FindFirstChild("BackDecal")
    local btex = (bd and bd:IsA("Decal")) and tostring(bd.Texture or "") or ""
    return normalize_icon_id(btex)
end

local function is_collectible_alive(part)
    if not (part and part.Parent and part:IsA("BasePart") and part.Name == "C") then return false end
    if part.Transparency >= 0.65 then return false end
    -- AnimateCollect rotates tokens 90deg immediately around X/Z; uncollected tokens stay strictly upright (~1.0)
    if math.abs(part.CFrame.UpVector.Y) < 0.97 then return false end
    if part.Size.X > 0.8 or part.Size.Y > 4.6 then return false end
    return true
end

local function is_sprout_drop_token(part)
    if not (part and part.Parent and part:IsA("BasePart") and part.Name == "C") then return false end
    if part.Transparency >= 0.65 then return false end
    local id = get_collectible_icon_id(part)
    if id then return egg_drop_id_set[id] == true end
    local c = part.Color
    return math.abs(c.R * 255 - 110) <= 15
        and math.abs(c.G * 255 - 244) <= 15
        and math.abs(c.B * 255 - 240) <= 15
end

local function get_token_priority(part)
    local prios = state.icon_priorities
    if not prios then return 0 end
    local id = get_collectible_icon_id(part)
    if not id then return 0 end
    return tonumber(prios[id]) or 0
end

local function get_token_item_name(part)
    local id = get_collectible_icon_id(part)
    if not id then return "Inny token" end
    if all_item_names_by_id[id] then return all_item_names_by_id[id] end
    local cat = catalog_by_id[id]
    if cat and cat.name then return cat.name end
    return "Token #" .. tostring(id)
end

local function compute_step_avoiding_unwanted(hrp_pos, target_pos, unwanted_list, snap)
    local flat_to = Vector3.new(target_pos.X - hrp_pos.X, 0, target_pos.Z - hrp_pos.Z)
    local seg_len = flat_to.Magnitude
    if seg_len <= 3.2 or #unwanted_list == 0 then
        return target_pos
    end
    local dir = flat_to / seg_len
    local perp = Vector3.new(-dir.Z, 0, dir.X)

    for _, bad in ipairs(unwanted_list) do
        local rel = Vector3.new(bad.X - hrp_pos.X, 0, bad.Z - hrp_pos.Z)
        local along = rel:Dot(dir)
        if along > 0.8 and along < (seg_len - 1.5) then
            local lateral = rel:Dot(perp)
            if math.abs(lateral) < 4.5 then
                local side = (lateral >= 0) and -1 or 1
                local wp = hrp_pos + dir * math.min(along + 1.0, seg_len * 0.65) + perp * (side * 6.0)
                wp = Vector3.new(wp.X, target_pos.Y, wp.Z)
                if is_pos_in_field(wp, snap) then return wp end
                local alt = hrp_pos + dir * math.min(along + 1.0, seg_len * 0.65) - perp * (side * 6.0)
                alt = Vector3.new(alt.X, target_pos.Y, alt.Z)
                if is_pos_in_field(alt, snap) then return alt end
            end
        end
    end
    return target_pos
end

local function step_collect_field_once(snap, cooldown_map, collected_seen, track_state, dt_arg)
    local cols = workspace:FindFirstChild("Collectibles")
    local lp = Players.LocalPlayer
    local char = lp and lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (cols and hrp and hum and hum.Health > 0) then return 0, 0 end

    local now_t = os.clock()
    local cur_pos = hrp.Position
    local seen_near = track_state.seen_near
    if not seen_near then
        seen_near = {}
        track_state.seen_near = seen_near
    end
    local tok_counts = track_state.tok_counts
    if not tok_counts then
        tok_counts = {}
        track_state.tok_counts = tok_counts
    end

    for tok, info_rec in pairs(seen_near) do
        if not is_collectible_alive(tok) then
            seen_near[tok] = nil
            if not collected_seen[tok] then
                collected_seen[tok] = true
                track_state.collected_count = (track_state.collected_count or 0) + 1
                pop_state.collected_tokens += 1
                state.total_collected += 1
                local p_val = (type(info_rec) == "table") and info_rec.prio or info_rec
                local t_name = (type(info_rec) == "table") and info_rec.name or nil
                if p_val == 2 then
                    state.gold_collected += 1
                    track_state.gold_count_run = (track_state.gold_count_run or 0) + 1
                end
                if t_name then
                    tok_counts[t_name] = (tok_counts[t_name] or 0) + 1
                end
            end
        end
    end

    if track_state.last_target and (not track_state.last_target.Parent or not is_collectible_alive(track_state.last_target)) then
        if not collected_seen[track_state.last_target] then
            collected_seen[track_state.last_target] = true
            track_state.collected_count = (track_state.collected_count or 0) + 1
            pop_state.collected_tokens += 1
            state.total_collected += 1
            if track_state.last_prio == 2 then
                state.gold_collected += 1
                track_state.gold_count_run = (track_state.gold_count_run or 0) + 1
            end
            if track_state.last_name then
                tok_counts[track_state.last_name] = (tok_counts[track_state.last_name] or 0) + 1
            end
        end
        track_state.last_target = nil
        track_state.last_prio = 0
        track_state.last_name = nil
        track_state.target_started = 0
        track_state.best_dist = math.huge
        track_state.progress_at = 0
    end

    local best_gold, best_gold_dist = nil, math.huge
    local second_gold, second_gold_dist = nil, math.huge
    local best_green, best_green_dist = nil, math.huge
    local second_green, second_green_dist = nil, math.huge
    local unwanted_positions = {}
    local gold_count, green_count = 0, 0

    for _, ch in ipairs(cols:GetChildren()) do
        if is_collectible_alive(ch) and is_pos_in_field(ch.Position, snap) then
            local tp = ch.Position
            local dx = tp.X - cur_pos.X
            local dy = tp.Y - cur_pos.Y
            local dz = tp.Z - cur_pos.Z
            local fdist = math.sqrt(dx * dx + dz * dz)
            local d_cur = math.sqrt(dx * dx + dy * dy + dz * dz)
            local prio = get_token_priority(ch)
            if prio >= 1 then
                if fdist <= 9.5 and math.abs(dy) <= 7.0 then
                    if not seen_near[ch] then
                        seen_near[ch] = { prio = prio, name = get_token_item_name(ch) }
                    end
                end
                if fdist <= 3.6 and math.abs(dy) <= 5.5 then
                    -- Token touched inside BSS ~4.0-4.3 stud hitbox: hold cooldown past 0.8s AnimateCollect to prevent left-right wobble
                    cooldown_map[ch] = now_t + 0.85
                    if track_state.last_target == ch then
                        track_state.last_target = nil
                        track_state.last_prio = 0
                        track_state.best_dist = math.huge
                    end
                elseif (cooldown_map[ch] or 0) <= now_t then
                    local score = fdist + math.abs(dy) * 1.4
                    if ch == track_state.last_target then
                        score -= 3.5
                    end
                    if prio == 2 then
                        gold_count += 1
                        if score < best_gold_dist then
                            second_gold, second_gold_dist = best_gold, best_gold_dist
                            best_gold, best_gold_dist = ch, score
                        elseif score < second_gold_dist then
                            second_gold, second_gold_dist = ch, score
                        end
                    else
                        green_count += 1
                        if score < best_green_dist then
                            second_green, second_green_dist = best_green, best_green_dist
                            best_green, best_green_dist = ch, score
                        elseif score < second_green_dist then
                            second_green, second_green_dist = ch, score
                        end
                    end
                end
            else
                unwanted_positions[#unwanted_positions + 1] = tp
            end
        end
    end

    -- Gold (2) ALWAYS immediately overrides Green (1)
    local target = best_gold or best_green
    local target_prio = best_gold and 2 or (best_green and 1 or 0)
    local next_target = best_gold and (second_gold or best_green) or second_green

    if target then
        local raw_dist = (target.Position - cur_pos).Magnitude
        if track_state.last_target ~= target then
            track_state.last_target = target
            track_state.last_prio = target_prio
            track_state.last_name = get_token_item_name(target)
            track_state.target_started = now_t
            track_state.best_dist = raw_dist
            track_state.progress_at = now_t
        else
            if raw_dist < ((track_state.best_dist or math.huge) - 1.2) then
                track_state.best_dist = raw_dist
                track_state.progress_at = now_t
            elseif (now_t - (track_state.progress_at or now_t)) > 0.65 then
                cooldown_map[target] = now_t + 2.2
                track_state.last_target = nil
                track_state.last_prio = 0
                track_state.best_dist = math.huge
                return gold_count + green_count, gold_count
            end
        end

        local dest = compute_step_avoiding_unwanted(cur_pos, target.Position, unwanted_positions, snap)
        local flat = Vector3.new(dest.X - cur_pos.X, 0, dest.Z - cur_pos.Z)
        local fdist = flat.Magnitude
        local aim = dest

        -- Lead ahead through token only when more tokens wait after it; aim straight on sole/final token to avoid overshoot backtrack
        if dest == target.Position and next_target ~= nil and fdist > 3.6 and fdist <= 16 then
            local lead_dir = flat / fdist
            local lead = dest + lead_dir * 5.2
            local lead_ok = is_pos_in_field(lead, snap)
            if lead_ok and #unwanted_positions > 0 then
                local mid = dest + lead_dir * 2.6
                for _, bad in ipairs(unwanted_positions) do
                    local dl = Vector3.new(bad.X - lead.X, 0, bad.Z - lead.Z).Magnitude
                    local dm = Vector3.new(bad.X - mid.X, 0, bad.Z - mid.Z).Magnitude
                    if dl < 5.0 or dm < 4.5 then
                        lead_ok = false
                        break
                    end
                end
            end
            if lead_ok then
                aim = lead
            end
        end
        track_state.was_moving = true
        hum:MoveTo(aim)

        if state.auto_jump and (target.Position.Y - cur_pos.Y) > 3.8 and fdist <= 16 then
            hum.Jump = true
        end
    elseif track_state.was_moving then
        track_state.was_moving = false
        hum:MoveTo(cur_pos)
    end

    return gold_count + green_count, gold_count
end

stop_prepop_farm = function()
    local was = rt.farm_active
    rt.farm_token = (rt.farm_token or 0) + 1
    rt.farm_active = false
    rt.farm_field = nil
    return was
end

start_prepop_farm = function(snap)
    if not snap or not snap.pos then return false end
    stop_prepop_farm()
    if pop_state.active or state.running or hop_in_flight or fly_state.active or rt.unloaded or not state.auto_bee_farm then
        return false
    end

    local my_token = rt.farm_token
    rt.farm_active = true
    rt.farm_field = snap.field

    local anchor = snap.pos
    local rx, rz = 16, 16
    if snap.zone and snap.zone.Parent then
        rx = math.clamp(snap.zone.Size.X * 0.34, 8, 20)
        rz = math.clamp(snap.zone.Size.Z * 0.34, 8, 20)
    end
    local patrol_offsets = {
        Vector3.new( rx,       0,  0),
        Vector3.new( rx * 0.7, 0,  rz * 0.7),
        Vector3.new( 0,        0,  rz),
        Vector3.new(-rx * 0.7, 0,  rz * 0.7),
        Vector3.new(-rx,       0,  0),
        Vector3.new(-rx * 0.7, 0, -rz * 0.7),
        Vector3.new( 0,        0, -rz),
        Vector3.new( rx * 0.7, 0, -rz * 0.7),
    }

    task.spawn(function()
        local cooldown_map = {}
        local seen_near = {}
        local last_target, best_dist, progress_at = nil, math.huge, 0
        local patrol_idx = 1
        local patrol_t = 0
        local last_dig_check = 0

        add_log("Farma przed popem ON (" .. tostring(snap.field) .. "): ruch po polu + tokeny pszczol + palka")
        if refresh_ui then pcall(refresh_ui) end

        while my_token == rt.farm_token and (not rt.unloaded) do
            if (not state.auto_bee_farm) or pop_state.active or state.running or hop_in_flight then
                break
            end
            if not (watched_sprout and watched_sprout.instance and watched_sprout.instance.Parent) then
                break
            end
            if fly_state.active then
                RunService.Heartbeat:Wait()
                continue
            end

            local lp = Players.LocalPlayer
            local char = lp and lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not (char and hrp and hum and hum.Health > 0) then
                task.wait(0.2)
                continue
            end

            local now_t = os.clock()
            if state.auto_dig and (not dig_state.active) and (now_t - last_dig_check) >= 0.4 then
                last_dig_check = now_t
                start_dig_loop(snap.field)
            end

            local cur_pos = hrp.Position
            for tok in pairs(seen_near) do
                if not is_collectible_alive(tok) then
                    seen_near[tok] = nil
                    rt.prepop_tokens = (rt.prepop_tokens or 0) + 1
                end
            end

            local cols = workspace:FindFirstChild("Collectibles")
            local best_bee, best_bee_score = nil, math.huge
            local best_sec, best_sec_score = nil, math.huge

            if cols then
                for _, ch in ipairs(cols:GetChildren()) do
                    if is_collectible_alive(ch) and (ch.Transparency or 0) <= 0.35 and is_pos_in_field(ch.Position, snap) then
                        local id = get_collectible_icon_id(ch)
                        if id then
                            local prio = get_token_priority(ch)
                            local is_egg = (egg_drop_id_set[id] == true)
                            local is_honey = (id == "1472135114")
                            local is_bee_ability = (not is_egg) and (not is_honey)
                            local dx = ch.Position.X - cur_pos.X
                            local dy = ch.Position.Y - cur_pos.Y
                            local dz = ch.Position.Z - cur_pos.Z
                            local fdist = math.sqrt(dx * dx + dz * dz)

                            local want_tier = 0
                            if prio == 2 or is_bee_ability then
                                want_tier = 1
                            elseif prio == 1 or (is_honey and fdist <= 16) then
                                want_tier = 2
                            end

                            if want_tier > 0 then
                                if fdist <= 9.5 and math.abs(dy) <= 7.0 then
                                    seen_near[ch] = true
                                end
                                if fdist <= 3.6 and math.abs(dy) <= 5.5 then
                                    cooldown_map[ch] = now_t + 0.85
                                    if last_target == ch then
                                        last_target = nil
                                        best_dist = math.huge
                                    end
                                elseif (cooldown_map[ch] or 0) <= now_t then
                                    local score = fdist + math.abs(dy) * 1.4
                                    if ch == last_target then score -= 3.0 end
                                    if want_tier == 1 then
                                        if score < best_bee_score then
                                            best_bee, best_bee_score = ch, score
                                        end
                                    else
                                        if score < best_sec_score then
                                            best_sec, best_sec_score = ch, score
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end

            local target = best_bee or best_sec
            if target then
                local raw_dist = (target.Position - cur_pos).Magnitude
                if last_target ~= target then
                    last_target = target
                    best_dist = raw_dist
                    progress_at = now_t
                else
                    if raw_dist < (best_dist - 1.1) then
                        best_dist = raw_dist
                        progress_at = now_t
                    elseif (now_t - progress_at) > 0.65 then
                        cooldown_map[target] = now_t + 2.0
                        last_target = nil
                        best_dist = math.huge
                        target = nil
                    end
                end
            else
                last_target = nil
                best_dist = math.huge
            end

            if target then
                local dest = clamp_pos_to_field(target.Position, snap, target.Position.Y)
                local flat = Vector3.new(dest.X - cur_pos.X, 0, dest.Z - cur_pos.Z)
                hum:MoveTo(dest)
                if state.auto_jump and (target.Position.Y - cur_pos.Y) > 3.8 and flat.Magnitude <= 16 then
                    hum.Jump = true
                end
            else
                local live_anchor = (watched_sprout and watched_sprout.instance and watched_sprout.instance.Parent and get_pos(watched_sprout.instance)) or anchor
                local off = patrol_offsets[patrol_idx]
                local wp = clamp_pos_to_field(live_anchor + off, snap, cur_pos.Y)
                local wp_flat = Vector3.new(wp.X - cur_pos.X, 0, wp.Z - cur_pos.Z)
                if wp_flat.Magnitude <= 4.2 or (now_t - patrol_t) >= 1.75 then
                    patrol_idx = (patrol_idx % #patrol_offsets) + 1
                    patrol_t = now_t
                    wp = clamp_pos_to_field(live_anchor + patrol_offsets[patrol_idx], snap, cur_pos.Y)
                end
                hum:MoveTo(wp)
            end

            RunService.Heartbeat:Wait()
        end

        if my_token == rt.farm_token then
            rt.farm_active = false
            rt.farm_field = nil
            pcall(function()
                local lp_s = Players.LocalPlayer
                local hrp_s = lp_s and lp_s.Character and lp_s.Character:FindFirstChild("HumanoidRootPart")
                local hum_s = lp_s and lp_s.Character and lp_s.Character:FindFirstChildOfClass("Humanoid")
                if hum_s and hrp_s and not pop_state.active and not fly_state.active then
                    hum_s:MoveTo(hrp_s.Position)
                end
            end)
            if refresh_ui then pcall(refresh_ui) end
        end
    end)
    return true
end

stop_pop_watch = function(reason)
    pop_watch_token += 1
    if pop_collect_conn then pcall(function() pop_collect_conn:Disconnect() end) pop_collect_conn = nil end
    local was = pop_state.active or pop_state.collecting
    pop_state.active = false
    pop_state.collecting = false
    pop_state.field = nil
    pop_state.spawned_drops = 0
    pop_state.collected_tokens = 0
    if was and reason then
        set_status(reason, THEME.Muted)
        if refresh_ui then pcall(refresh_ui) end
    end
end

local function watch_pop_and_resume(snap)
    if not snap then return end
    stop_prepop_farm()
    local sess = sprout_session
    sprout_session = nil
    if not sess or not sess.inv_before or (sess.inv_before.honey or 0) <= 0 or next(sess.inv_before.eggs or {}) == nil then
        local fresh_inv = snapshot_inventory()
        if not sess then
            sess = {
                field      = snap.field,
                tier       = "Sprout",
                tier_color = THEME.Green,
                started_at = os.clock(),
                inv_before = fresh_inv,
            }
        elseif (fresh_inv.honey or 0) > 0 or next(fresh_inv.eggs or {}) ~= nil then
            sess.inv_before = fresh_inv
        end
    end
    stop_pop_watch()
    pop_watch_token += 1
    local my_token = pop_watch_token

    local pop_at = os.clock()
    pop_state.active = true
    pop_state.collecting = state.auto_collect
    pop_state.field = snap.field
    pop_state.snap = snap
    pop_state.spawned_drops = 0
    pop_state.collected_tokens = 0
    pop_state.pop_at = pop_at
    pop_state.last_drop_at = pop_at

    local col_folder = workspace:FindFirstChild("Collectibles")
    if col_folder then
        pop_collect_conn = col_folder.ChildAdded:Connect(function(child)
            if my_token ~= pop_watch_token then return end
            task.defer(function()
                if my_token ~= pop_watch_token then return end
                if is_sprout_drop_token(child) and is_pos_in_field(child.Position, snap) then
                    pop_state.spawned_drops += 1
                    pop_state.last_drop_at = os.clock()
                end
            end)
        end)
    end

    add_log("Sprout pekl na " .. tostring(snap.field) .. " -> stopuje tokeny pszczol, zbieram TYLKO priorytety ze Sprouta")
    if refresh_ui then pcall(refresh_ui) end

    task.spawn(function()
        local cooldown_map = {}
        local collected_seen = {}
        local track_state = { last_target = nil, last_prio = 0, last_name = nil, target_started = 0, best_dist = math.huge, progress_at = 0, seen_near = {}, tok_counts = {}, collected_count = 0, gold_count_run = 0 }

        if state.auto_speed60 and not state.speed_locked then
            apply_speed_lock(true, state.walk_speed)
        end
        if state.auto_dig and not dig_state.active then
            start_dig_loop(snap.field)
        end

        local quiet_goal = math.max(1.5, tonumber(state.quiet_sec) or CONFIG.DefaultQuietSec)
        local max_wait = math.max(8, tonumber(state.max_wait_sec) or CONFIG.DefaultMaxWaitSec)
        local last_step_t = os.clock()
        local last_ui_t = 0

        while my_token == pop_watch_token and (not rt.unloaded) do
            local new_sprouts = inspect_matching_sprouts()
            if #new_sprouts > 0 then
                stop_pop_watch()
                handle_found(new_sprouts)
                return
            end

            local now_t = os.clock()
            local dt_s = math.clamp(now_t - last_step_t, 0.001, 0.05)
            last_step_t = now_t

            if state.auto_dig and (not dig_state.active) and (not fly_state.active) then
                start_dig_loop(snap.field)
            end

            local rem_all, rem_gold = 0, 0
            if state.auto_collect and not fly_state.active then
                pop_state.collecting = true
                rem_all, rem_gold = step_collect_field_once(snap, cooldown_map, collected_seen, track_state, dt_s)
            else
                pop_state.collecting = false
            end

            local lp_c = Players.LocalPlayer
            local hrp_c = lp_c and lp_c.Character and lp_c.Character:FindFirstChild("HumanoidRootPart")
            local far_after_death = hrp_c and snap.pos and ((hrp_c.Position - snap.pos).Magnitude > 110)

            local since_pop = now_t - pop_state.pop_at
            local since_last = now_t - pop_state.last_drop_at
            if (since_pop >= CONFIG.PopInitialGraceSec and since_last >= quiet_goal)
                or since_pop >= max_wait
                or (far_after_death and rem_all == 0 and since_last >= 2.5 and (state.hunt_active or state.always_on)) then
                break
            end

            if not fly_state.active and (now_t - last_ui_t) >= 0.18 then
                last_ui_t = now_t
                set_status(string.format("Zbieram (%s) | Zebr: %d | Zlote: %d | Cele: %d | Cisza %.1f/%.1fs",
                    snap.field, pop_state.collected_tokens, rem_gold, rem_all,
                    math.min(since_last, quiet_goal), quiet_goal),
                    rem_gold > 0 and THEME.Gold or THEME.Amber, true)
            end
            RunService.Heartbeat:Wait()
        end

        if my_token == pop_watch_token and (not rt.unloaded) and state.auto_collect then
            local sweep_deadline = os.clock() + CONFIG.CollectSweepExtraSec
            local sweep_ui_t = 0
            while my_token == pop_watch_token and (not rt.unloaded) and os.clock() < sweep_deadline do
                local new_sprouts = inspect_matching_sprouts()
                if #new_sprouts > 0 then
                    stop_pop_watch()
                    handle_found(new_sprouts)
                    return
                end
                local now_s = os.clock()
                local dt_s = math.clamp(now_s - last_step_t, 0.001, 0.05)
                last_step_t = now_s
                if state.auto_dig and (not dig_state.active) and (not fly_state.active) then
                    start_dig_loop(snap.field)
                end
                local rem, rem_gold = step_collect_field_once(snap, cooldown_map, collected_seen, track_state, dt_s)
                if rem == 0 then break end
                if (now_s - sweep_ui_t) >= 0.18 then
                    sweep_ui_t = now_s
                    set_status(string.format("Koncze zbierac (%s): %d (zlotych: %d)...", snap.field, rem, rem_gold),
                        rem_gold > 0 and THEME.Gold or THEME.Cyan, true)
                end
                RunService.Heartbeat:Wait()
            end
        end

        pcall(function()
            local lp = Players.LocalPlayer
            local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            local hum = lp and lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
            if hum and hrp then hum:MoveTo(hrp.Position) end
        end)

        if my_token ~= pop_watch_token or rt.unloaded then
            if pop_collect_conn then pcall(function() pop_collect_conn:Disconnect() end) pop_collect_conn = nil end
            pop_state.active = false
            pop_state.collecting = false
            pop_state.snap = nil
            return
        end

        local total_tok = track_state.collected_count or pop_state.collected_tokens
        local total_drops = pop_state.spawned_drops
        if pop_collect_conn then pcall(function() pop_collect_conn:Disconnect() end) pop_collect_conn = nil end
        pop_state.active = false
        pop_state.collecting = false
        pop_state.snap = nil
        stop_dig_loop()
        save_state()

        if state.webhook_enabled then
            local ok_wh, info_wh = pcall(send_sprout_report, {
                field         = sess.field or snap.field,
                tier          = sess.tier or "Sprout",
                tier_color    = sess.tier_color,
                inv_before    = sess.inv_before,
                inv_after     = snapshot_inventory(),
                tok_counts    = track_state.tok_counts,
                total_tok     = total_tok,
                gold_tok      = track_state.gold_count_run or 0,
                spawned_drops = total_drops,
                duration_sec  = os.clock() - (sess.started_at or pop_at),
            })
            if not ok_wh then
                add_log("Blad wysylki Webhooka: " .. tostring(info_wh))
            end
        end

        if (not state.auto_next) and (not state.hunt_active) and (not state.always_on) then
            set_status(string.format("Zakonczono na %s (zebrano: %d, dropow: %d). Auto-Next OFF.", snap.field, total_tok, total_drops), THEME.Muted)
            if refresh_ui then pcall(refresh_ui) end
            return
        end

        set_status(string.format("Tokeny gotowe (%s | zebrano %d) -> kolejny serwer za %.1fs...", snap.field, total_tok, CONFIG.AfterTokensResumeSec), THEME.Green)
        if refresh_ui then pcall(refresh_ui) end
        task.wait(CONFIG.AfterTokensResumeSec)

        if my_token ~= pop_watch_token or rt.unloaded or state.running then return end
        if (not state.hunt_active) and (not state.always_on) and (not state.auto_next) then return end
        local late_sprouts = inspect_matching_sprouts()
        if #late_sprouts > 0 then
            handle_found(late_sprouts)
            return
        end
        stop_fly()
        start_loop()
    end)
end

local function run_manual_collect_on_current_field(duration_sec)
    local lp = Players.LocalPlayer
    local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false, "Brak HumanoidRootPart" end
    local fname = resolve_field_name(hrp.Position)
    local snap = make_field_snapshot(fname, hrp.Position, nil)
    if state.auto_speed60 and not state.speed_locked then
        apply_speed_lock(true, state.walk_speed)
    end
    stop_pop_watch()
    pop_watch_token += 1
    local my_token = pop_watch_token
    pop_state.active = true
    pop_state.collecting = true
    pop_state.field = fname
    pop_state.collected_tokens = 0
    pop_state.spawned_drops = 0

    local cooldown_map = {}
    local collected_seen = {}
    local track_state = { last_target = nil, last_prio = 0, target_started = 0, best_dist = math.huge, progress_at = 0, seen_near = {}, collected_count = 0 }
    local deadline = os.clock() + (duration_sec or 8)
    local last_step_t = os.clock()
    local last_ui_t = 0
    while my_token == pop_watch_token and (not rt.unloaded) and os.clock() < deadline do
        local now_t = os.clock()
        local dt_s = math.clamp(now_t - last_step_t, 0.001, 0.05)
        last_step_t = now_t
        local rem, rgold = step_collect_field_once(snap, cooldown_map, collected_seen, track_state, dt_s)
        if (now_t - last_ui_t) >= 0.18 then
            last_ui_t = now_t
            set_status(string.format("Zbieranie (%s) | Zebrano: %d | Zlote: %d | Cele: %d", fname, track_state.collected_count, rgold, rem),
                rgold > 0 and THEME.Gold or THEME.Cyan, true)
        end
        RunService.Heartbeat:Wait()
    end
    pcall(function()
        local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
        if hum and hrp then hum:MoveTo(hrp.Position) end
    end)
    local got = track_state.collected_count or 0
    pop_state.active = false
    pop_state.collecting = false
    set_status(string.format("Zakonczono zbieranie (%s): %d ikon", fname, got), THEME.Green)
    if refresh_ui then pcall(refresh_ui) end
    return true, got
end

on_sprout_removed = function()
    if state.running or hop_in_flight then return end
    local remaining = inspect_matching_sprouts()
    if #remaining > 0 then
        local active_inst = watched_sprout and watched_sprout.instance
        if active_inst ~= remaining[1].instance then
            handle_found(remaining)
        else
            if refresh_ui then pcall(refresh_ui) end
        end
        return
    end
    if watched_sprout and not pop_state.active then
        stop_prepop_farm()
        local snap = watched_sprout
        watched_sprout = nil
        handling_sprout_inst = nil
        rt.arrived_inst = nil
        watch_pop_and_resume(snap)
    else
        handling_sprout_inst = nil
        rt.arrived_inst = nil
        if refresh_ui then pcall(refresh_ui) end
    end
end

-- Server Switching & Cache API Helpers
local function parse_reset_sec(headers)
    if type(headers) ~= "table" then return 10 end
    for k, v in pairs(headers) do
        local kl = tostring(k):lower()
        if kl == "x-ratelimit-reset" or kl == "retry-after" then
            local n = tonumber(v)
            if n and n > 0 then return math.clamp(math.ceil(n), 2, 65) end
        end
    end
    return 12
end

local function fetch_server_batch(token)
    if not http_req then return false, "Brak funkcji request()" end
    local url = string.format(
        "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100&excludeFullGames=true",
        game.PlaceId, server_cache.sort_order
    )
    if server_cache.cursor ~= "" then
        url = url .. "&cursor=" .. HttpService:UrlEncode(server_cache.cursor)
    end

    local ok, resp = pcall(http_req, { Url = url, Method = "GET", Headers = { ["Accept"] = "application/json" } })
    if token ~= search_token or not state.running then return false, "stopped" end
    if not ok or type(resp) ~= "table" then return false, "Blad HTTP" end

    local code = tonumber(resp.StatusCode) or 0
    if code == 429 then
        local wait_s = parse_reset_sec(resp.Headers)
        set_status(string.format("Cache API limit 429 - czekam %ds...", wait_s), THEME.Amber)
        if refresh_ui then pcall(refresh_ui) end
        task.wait(wait_s)
        return false, "429"
    end
    if code ~= 200 or type(resp.Body) ~= "string" then
        return false, "HTTP " .. tostring(code)
    end

    local okd, decoded = pcall(function() return HttpService:JSONDecode(resp.Body) end)
    if not okd or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
        return false, "Blad JSON"
    end

    server_cache.fetched_at = now_sec()
    server_cache.servers = {}
    for _, srv in ipairs(decoded.data) do
        if type(srv) == "table" and type(srv.id) == "string" then
            local playing = tonumber(srv.playing) or 0
            local maxp = tonumber(srv.maxPlayers) or 6
            if playing > 0 and playing < maxp then
                server_cache.servers[#server_cache.servers + 1] = {
                    id         = srv.id,
                    playing    = playing,
                    maxPlayers = maxp,
                    ping       = tonumber(srv.ping) or 999,
                }
            end
        end
    end

    local nxt = type(decoded.nextPageCursor) == "string" and decoded.nextPageCursor or ""
    if nxt == "" then
        server_cache.sort_order = (server_cache.sort_order == "Asc") and "Desc" or "Asc"
        server_cache.cursor = ""
    else
        server_cache.cursor = nxt
    end
    save_cache()
    add_log(string.format("Cache odswiezone: %d serwerow (%s)", #server_cache.servers, server_cache.sort_order))
    return true, nil
end

local function pick_cached_server(token)
    local function get_avail()
        local out = {}
        for _, srv in ipairs(server_cache.servers) do
            if type(srv) == "table" and srv.id ~= game.JobId and not state.visited[srv.id] then
                out[#out + 1] = srv
            end
        end
        return out
    end

    local avail = get_avail()
    if #avail == 0 or (now_sec() - server_cache.fetched_at) > CONFIG.CacheTtlSec then
        local ok, err = fetch_server_batch(token)
        if not ok then return nil, err end
        avail = get_avail()
        if #avail == 0 then
            server_cache.servers = {}
            return nil, "Brak swiezych serwerow"
        end
    end
    return avail[rng:NextInteger(1, #avail)], nil
end

local function queue_reload_script()
    if not queue_tp then
        return false, "Executor nie ma queue_on_teleport"
    end
    local okf, src, found_name = false, nil, nil
    if type(env.__sprout_hopper_source) == "string" and #env.__sprout_hopper_source > 100 then
        okf = true
        src = env.__sprout_hopper_source
    end
    if (not okf) and isfile and readfile then
        for _, cand in ipairs(CONFIG.ScriptFileCandidates) do
            local oke, ex = pcall(isfile, cand)
            if oke and ex then
                local okr, content = pcall(readfile, cand)
                if okr and type(content) == "string" and #content > 100 then
                    okf = true
                    src = content
                    found_name = cand
                    break
                end
            end
        end
    end
    if not okf or type(src) ~= "string" or #src < 50 then
        local url_fb = (type(env.__sprout_hopper_url) == "string" and env.__sprout_hopper_url ~= "")
            and env.__sprout_hopper_url
            or ((type(CONFIG.RemoteScriptUrl) == "string" and CONFIG.RemoteScriptUrl ~= "") and CONFIG.RemoteScriptUrl or nil)
        if url_fb then
            src = string.format([[
                task.spawn(function()
                    if not game:IsLoaded() then game.Loaded:Wait() end
                    local ok, body = pcall(function() return game:HttpGet(%q) end)
                    if ok and type(body) == "string" and #body > 50 then
                        local fn = loadstring(body)
                        if fn then fn() end
                    end
                end)
            ]], url_fb)
        else
            src = string.format([[
                task.spawn(function()
                    if not game:IsLoaded() then game.Loaded:Wait() end
                    if readfile and isfile then
                        for _, f in ipairs({%q, "Sprout_hopper.lua", "SproutHopper.lua"}) do
                            local ok_e, ex = pcall(isfile, f)
                            if ok_e and ex then
                                local ok, code = pcall(readfile, f)
                                if ok and type(code) == "string" and code ~= "" then
                                    local fn = loadstring(code)
                                    if fn then fn() return end
                                end
                            end
                        end
                    end
                end)
            ]], found_name or CONFIG.ScriptFile)
        end
    end
    local okq, err = pcall(queue_tp, src)
    return okq, err
end

local function wait_for_world_ready(token)
    local t0 = os.clock()
    while (not game:IsLoaded() or not workspace:FindFirstChild("Sprouts") or not workspace:FindFirstChild("FlowerZones")) and (os.clock() - t0) < 15 do
        if token ~= search_token or not state.running then return false end
        task.wait(0.2)
    end
    local okP, place_info = pcall(require, ReplicatedFirst:FindFirstChild("PlaceInfo"))
    if okP and type(place_info) == "table" and place_info.PlaceType ~= "Main" then
        state.running = false
        state.hunt_active = false
        save_state()
        set_status("Zatrzymano: zla mapa (" .. tostring(place_info.PlaceType) .. ")", THEME.Red)
        if refresh_ui then pcall(refresh_ui) end
        return false
    end
    local lp = Players.LocalPlayer
    if lp and not lp.Character then
        local cwait = 0
        while not lp.Character and cwait < 8 do
            if token ~= search_token or not state.running then return false end
            task.wait(0.15)
            cwait += 0.15
        end
    end
    local elapsed = 0
    while elapsed < CONFIG.ReplicationSettleSec do
        if token ~= search_token or not state.running then return false end
        local early = inspect_matching_sprouts()
        if #early > 0 then return true end
        task.wait(0.15)
        elapsed += 0.15
    end
    return true
end

handle_found = function(list)
    if not list or #list == 0 then return end
    local first = list[1]
    if handling_sprout_inst == first.instance then return end
    handling_sprout_inst = first.instance
    rt.arrived_inst = nil
    state.running = false
    hop_in_flight = false
    stop_pop_watch()
    state.found = list
    ensure_sprouts_visible()
    for _, item in ipairs(list) do
        sync_highlight_marker(item, state.esp_enabled)
    end
    watched_sprout = make_field_snapshot(first.field, first.pos, first.instance)
    sprout_session = {
        field      = first.field,
        tier       = first.tier,
        tier_color = first.tier_color,
        started_at = os.clock(),
        inv_before = snapshot_inventory(),
    }
    save_state()

    local hp_part = (first.text ~= "") and (" (" .. first.text .. ")") or ""
    local msg = string.format("ZNALEZIONO: %s | %s%s", first.field, first.tier, hp_part)
    set_status(msg, THEME.Green)
    notify("Sprout znaleziony!", string.format("%s | %s%s", first.field, first.tier, hp_part), 9)
    if refresh_ui then pcall(refresh_ui) end

    if state.auto_fly then
        rt.engage_busy = true
        task.spawn(function()
            local ok_e, err_e = pcall(function()
                for attempt = 1, 5 do
                    if rt.unloaded or state.running or (not watched_sprout) then return end
                    if state.auto_hive and get_owned_hive_id() == nil then
                        ensure_hive_claimed()
                    end
                    if rt.unloaded or state.running or (not watched_sprout) then return end
                    local ok_f, info_f = false, nil
                    if first.instance and first.instance.Parent then
                        ok_f, info_f = fly_to_sprout(first)
                    elseif watched_sprout then
                        ok_f, info_f = fly_to_position(watched_sprout.pos, watched_sprout.field, nil, CONFIG.FlyTargetHeight)
                        if ok_f then
                            rt.arrived_inst = watched_sprout.instance
                            on_arrived_at_sprout_field(watched_sprout.field)
                        end
                    end
                    if ok_f then return end
                    if info_f == "Przerwano lot" or info_f == "Skrypt wylaczony" then return end
                    if not (state.hunt_active or state.always_on) then return end
                    set_status("Zgineles / przerwa -> wracam na Sprout (" .. tostring(attempt) .. "/5)...", THEME.Amber)
                    local _, hrp_r = wait_for_character_hrp(14, function()
                        return (not rt.unloaded) and (not state.running)
                    end)
                    if not hrp_r then return end
                    task.wait(0.35)
                    if not (first.instance and first.instance.Parent) then return end
                end
            end)
            rt.engage_busy = false
            if not ok_e then
                add_log("Blad lotu do Sprouta: " .. tostring(err_e))
            end
        end)
    elseif state.auto_hive then
        task.spawn(ensure_hive_claimed)
    end
end

local function invoke_native_switch()
    local excl = {}
    if type(game.JobId) == "string" and game.JobId ~= "" then
        excl[1] = game.JobId
    end
    for _, id in ipairs(state.recent_list) do
        if id ~= game.JobId and #excl < CONFIG.MaxExcludeArgs then
            excl[#excl + 1] = id
        end
    end
    local ok, err = pcall(function()
        if #excl > 0 then
            TeleportService:TeleportSwitchServer(excl)
        else
            TeleportService:TeleportSwitchServer()
        end
    end)
    if not ok and #excl > 0 then
        local ok2, err2 = pcall(function()
            TeleportService:TeleportSwitchServer()
        end)
        if ok2 then return true, nil end
        return false, err2 or err
    end
    return ok, err
end

start_loop = function()
    if state.running then return end
    stop_prepop_farm()
    stop_dig_loop()
    stop_pop_watch()
    stop_fly()
    watched_sprout = nil
    handling_sprout_inst = nil
    rt.arrived_inst = nil
    sprout_session = nil
    state.hunt_active = true
    state.running = true
    state.found = nil
    if state.started_at == 0 then state.started_at = now_sec() end
    record_recent(game.JobId)
    save_state()
    if refresh_ui then pcall(refresh_ui) end

    search_token += 1
    local token = search_token

    task.spawn(function()
        if not wait_for_world_ready(token) then return end

        while token == search_token and state.running do
            local found, all_here = inspect_matching_sprouts()
            if #found > 0 then
                handle_found(found)
                return
            end
            if #all_here > 0 then
                add_log("Pominieto Sprout [" .. tostring(all_here[1].tier) .. "] (filtr) -> szukam dalej")
            end

            local qok, qerr = queue_reload_script()
            if not qok then
                state.running = false
                save_state()
                set_status("Blad kolejkowania: " .. tostring(qerr), THEME.Red)
                if refresh_ui then pcall(refresh_ui) end
                return
            end

            record_recent(game.JobId)

            if state.hop_mode == "native" and has_native_switch() then
                state.hops += 1
                save_state()
                current_target_job = nil
                hop_in_flight = true
                hop_deadline = os.clock() + CONFIG.TeleportTimeoutSec
                set_status(string.format("Skok #%d: Natywny SwitchServer...", state.hops), THEME.Blue)
                if refresh_ui then pcall(refresh_ui) end

                local ok_sw = invoke_native_switch()
                if not ok_sw then
                    hop_in_flight = false
                    state.hops = math.max(0, state.hops - 1)
                    state.hop_mode = "cache"
                    save_state()
                    set_status("SwitchServer niedostepny -> Cache API", THEME.Amber)
                    if refresh_ui then pcall(refresh_ui) end
                    task.wait(0.6)
                    continue
                end
            else
                set_status(string.format("Skok #%d: dobieram serwer z Cache...", state.hops + 1), THEME.Blue, true)
                if refresh_ui then pcall(refresh_ui) end
                local srv, pick_err = pick_cached_server(token)
                if token ~= search_token or not state.running then return end

                if not srv then
                    set_status("Ponawiam (" .. tostring(pick_err) .. ")", THEME.Amber)
                    if refresh_ui then pcall(refresh_ui) end
                    task.wait(CONFIG.RetryDelaySec)
                    continue
                end

                record_recent(srv.id)
                state.hops += 1
                save_state()
                current_target_job = srv.id
                hop_in_flight = true
                hop_deadline = os.clock() + CONFIG.TeleportTimeoutSec
                set_status(string.format("Skok #%d -> %s (%d/%d)", state.hops, srv.id:sub(1, 8), tonumber(srv.playing) or 0, tonumber(srv.maxPlayers) or 6), THEME.Blue)
                if refresh_ui then pcall(refresh_ui) end

                local ok_tp, tp_err = pcall(function()
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, Players.LocalPlayer)
                end)
                if not ok_tp then
                    hop_in_flight = false
                    set_status("Blad TP: " .. tostring(tp_err), THEME.Red)
                    if refresh_ui then pcall(refresh_ui) end
                    task.wait(CONFIG.RetryDelaySec)
                    continue
                end
            end

            while hop_in_flight and token == search_token and state.running and os.clock() < hop_deadline do
                task.wait(0.25)
            end
            if hop_in_flight and token == search_token and state.running then
                hop_in_flight = false
                set_status("Timeout teleportu - ponawiam...", THEME.Amber)
                if refresh_ui then pcall(refresh_ui) end
                task.wait(CONFIG.PostHopDelaySec)
            end
        end
    end)
end

stop_loop = function(reason, turn_off_hunt)
    search_token += 1
    hop_in_flight = false
    stop_prepop_farm()
    stop_dig_loop()
    stop_pop_watch()
    stop_fly()
    watched_sprout = nil
    handling_sprout_inst = nil
    rt.arrived_inst = nil
    sprout_session = nil
    state.running = false
    if turn_off_hunt ~= false then
        state.hunt_active = false
    end
    rt.stop_confirm_until = 0
    save_state()
    set_status(reason or "Zatrzymano przez uzytkownika", THEME.Muted)
    if refresh_ui then pcall(refresh_ui) end
end

request_toggle_hunt = function()
    local active_now = state.running or state.hunt_active
    if not active_now then
        rt.stop_confirm_until = 0
        state.hunt_active = true
        start_loop()
        return
    end
    if state.always_on then
        local now_t = os.clock()
        if now_t < (rt.stop_confirm_until or 0) then
            state.always_on = false
            state.hunt_active = false
            rt.stop_confirm_until = 0
            stop_loop("Wylaczono szukanie (2x STOP)", true)
        else
            rt.stop_confirm_until = now_t + 3.0
            set_status("Tryb Zawsze ON — kliknij STOP 2x zeby calkiem wylaczyc", THEME.Amber, true)
            if refresh_ui then pcall(refresh_ui) end
        end
    else
        stop_loop("Zatrzymano przez uzytkownika", true)
    end
end

-- =============================================================================
-- REDESIGNED MENU ("SPROUT STUDIO PRO" v4)
-- =============================================================================

local function add_corner(inst, px)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, px or 7)
    c.Parent = inst
    return c
end

local function add_stroke(inst, color, thick)
    local st = Instance.new("UIStroke")
    st.Color = color or THEME.Border
    st.Thickness = thick or 1
    st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    st.Parent = inst
    return st
end

local function add_grad(inst, c0, c1, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c0, c1)
    g.Rotation = rot or 90
    g.Parent = inst
    return g
end

local function make_card(parent, bg)
    local f = Instance.new("Frame")
    f.BackgroundColor3 = bg or THEME.Card
    f.BorderSizePixel = 0
    f.Parent = parent
    add_corner(f, 8)
    add_stroke(f, THEME.Border, 1)
    return f
end

local function make_btn(parent, text, bg, tc, ts)
    local b = Instance.new("TextButton")
    b.AutoButtonColor = true
    b.BackgroundColor3 = bg or THEME.BtnNeutral
    b.BorderSizePixel = 0
    b.Font = Enum.Font.GothamBold
    b.TextSize = ts or 11
    b.TextColor3 = tc or THEME.Text
    b.Text = text
    b.Parent = parent
    add_corner(b, 6)
    return b
end

local function make_label(parent, text, size, tc, font, align)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Font = font or Enum.Font.Gotham
    l.TextSize = size or 11
    l.TextColor3 = tc or THEME.Text
    l.TextXAlignment = align or Enum.TextXAlignment.Left
    l.Text = text or ""
    l.Parent = parent
    return l
end

-- Vector stylized glowing Sprout Icon (leaves + rounded bulb + inner highlight)
local function build_sprout_emblem(parent, cap_col, leaf_col, scale_px)
    local s = scale_px or 22
    local holder = Instance.new("Frame")
    holder.Size = UDim2.fromOffset(s, s)
    holder.BackgroundTransparency = 1
    holder.Parent = parent

    -- Two angled sprout leaves at top
    local l1 = Instance.new("Frame")
    l1.Size = UDim2.fromOffset(math.round(s * 0.42), math.round(s * 0.24))
    l1.Position = UDim2.fromOffset(math.round(s * 0.12), math.round(s * 0.08))
    l1.Rotation = -26
    l1.BackgroundColor3 = leaf_col
    l1.BorderSizePixel = 0
    l1.Parent = holder
    add_corner(l1, 99)

    local l2 = Instance.new("Frame")
    l2.Size = UDim2.fromOffset(math.round(s * 0.42), math.round(s * 0.24))
    l2.Position = UDim2.fromOffset(math.round(s * 0.46), math.round(s * 0.08))
    l2.Rotation = 26
    l2.BackgroundColor3 = leaf_col
    l2.BorderSizePixel = 0
    l2.Parent = holder
    add_corner(l2, 99)

    -- Rounded glowing Sprout bulb body
    local bulb = Instance.new("Frame")
    bulb.Size = UDim2.fromOffset(math.round(s * 0.68), math.round(s * 0.56))
    bulb.Position = UDim2.fromOffset(math.round(s * 0.16), math.round(s * 0.34))
    bulb.BackgroundColor3 = cap_col
    bulb.BorderSizePixel = 0
    bulb.Parent = holder
    add_corner(bulb, 99)
    add_stroke(bulb, Color3.fromRGB(255, 255, 255), 1)

    local shine = Instance.new("Frame")
    shine.Size = UDim2.fromOffset(math.max(3, math.round(s * 0.22)), math.max(3, math.round(s * 0.14)))
    shine.Position = UDim2.fromOffset(math.round(s * 0.16), math.round(s * 0.14))
    shine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    shine.BackgroundTransparency = 0.45
    shine.BorderSizePixel = 0
    shine.Parent = bulb
    add_corner(shine, 99)

    return holder
end

local function style_tile_for_prio(ref, prio, rank_num)
    if prio == 2 then
        ref.tile.BackgroundColor3 = THEME.GoldBg
        ref.stroke.Color = THEME.Gold
        ref.stroke.Thickness = 1.8
        ref.badge.Text = "PRIORYTET"
        ref.badge.TextColor3 = THEME.Gold
        if ref.ibg then ref.ibg.BackgroundColor3 = Color3.fromRGB(78, 60, 18) end
    elseif prio == 1 then
        ref.tile.BackgroundColor3 = THEME.GreenBg
        ref.stroke.Color = THEME.Green
        ref.stroke.Thickness = 1.4
        ref.badge.Text = "ZBIERA"
        ref.badge.TextColor3 = THEME.Green
        if ref.ibg then ref.ibg.BackgroundColor3 = Color3.fromRGB(24, 62, 42) end
    else
        ref.tile.BackgroundColor3 = THEME.GreyBg
        ref.stroke.Color = THEME.GreyBorder
        ref.stroke.Thickness = 1
        ref.badge.Text = "OMIJA"
        ref.badge.TextColor3 = THEME.Muted
        if ref.ibg then ref.ibg.BackgroundColor3 = THEME.IconBack end
    end
    if ref.rank_lbl then
        ref.rank_lbl.Text = "#" .. tostring(rank_num)
        ref.rank_lbl.TextColor3 = (rank_num <= 3) and THEME.Gold or THEME.Muted
    end
end

refresh_icon_grid = function()
    if not ui.icon_scroll then return end
    local q = (state.icon_search or ""):lower()
    local pfilt = state.prio_filter or "all"
    local prios = state.icon_priorities or {}
    local ordered = get_ordered_items_for_sprout(state.selected_sprout)

    -- Update Sprout Strip highlighting
    local sp_def = get_sprout_def(state.selected_sprout)
    for sid, sb in pairs(ui_sprout_btns) do
        local active = (sid == state.selected_sprout)
        sb.btn.BackgroundColor3 = active and THEME.Card or THEME.CardAlt
        sb.stroke.Color = active and sb.cap or THEME.Border
        sb.stroke.Thickness = active and 1.8 or 1
    end
    if ui.sprout_info_lbl then
        ui.sprout_info_lbl.Text = sp_def.full .. "  —  " .. sp_def.desc
        ui.sprout_info_lbl.TextColor3 = sp_def.cap
    end

    -- Hide all first, then show and order matching items in exact Sprout priority rank
    local rank_by_key = {}
    for _, row in ipairs(ordered) do
        rank_by_key[row.item.key] = row.rank
    end

    local gold_cnt, green_cnt, grey_cnt, shown = 0, 0, 0, 0
    for _, entry in ipairs(sprout_catalog) do
        local ref = ui_icon_tiles[entry.key]
        if ref and ref.tile then
            local rank = rank_by_key[entry.key]
            if not rank then
                ref.tile.Visible = false
            else
                local pval = tonumber(prios[entry.id]) or 0
                if pval == 2 then gold_cnt += 1 elseif pval == 1 then green_cnt += 1 else grey_cnt += 1 end

                local pass_p = (pfilt == "all")
                    or (pfilt == "gold" and pval == 2)
                    or (pfilt == "green" and pval == 1)
                    or (pfilt == "grey" and pval == 0)
                local pass_q = (q == "") or entry.name:lower():find(q, 1, true) ~= nil
                local vis = pass_p and pass_q
                ref.tile.Visible = vis
                ref.tile.LayoutOrder = rank
                if vis then shown += 1 end
                style_tile_for_prio(ref, pval, rank)
            end
        end
    end

    if ui.icon_stats then
        ui.icon_stats.Text = string.format("Zlote (Priorytet): %d  |  Zielone: %d  |  Szare: %d  (Pokaz: %d)",
            gold_cnt, green_cnt, grey_cnt, shown)
    end
    if ui.pfilt_btns then
        for k, b in pairs(ui.pfilt_btns) do
            local act = (pfilt == k)
            b.BackgroundColor3 = act and THEME.Blue or THEME.CardAlt
            b.TextColor3 = act and THEME.Text or THEME.Muted
        end
    end
end

local function populate_icon_tiles()
    if not ui.icon_scroll then return end
    table.clear(ui_icon_tiles)
    for _, ch in ipairs(ui.icon_scroll:GetChildren()) do
        if ch:IsA("GuiObject") then ch:Destroy() end
    end

    for idx, entry in ipairs(sprout_catalog) do
        local tile = Instance.new("TextButton")
        tile.Name = "Drop_" .. entry.key
        tile.LayoutOrder = idx
        tile.AutoButtonColor = false
        tile.Text = ""
        tile.BackgroundColor3 = THEME.GreyBg
        tile.BorderSizePixel = 0
        tile.Parent = ui.icon_scroll
        add_corner(tile, 8)
        local st = add_stroke(tile, THEME.GreyBorder, 1)

        local rank_lbl = make_label(tile, "#" .. tostring(idx), 8, THEME.Muted, Enum.Font.Code)
        rank_lbl.Size = UDim2.fromOffset(24, 12)
        rank_lbl.Position = UDim2.fromOffset(5, 3)

        local ibg = Instance.new("Frame")
        ibg.Size = UDim2.fromOffset(36, 36)
        ibg.Position = UDim2.new(0.5, -18, 0, 8)
        ibg.BackgroundColor3 = THEME.IconBack
        ibg.BorderSizePixel = 0
        ibg.Parent = tile
        add_corner(ibg, 18)

        local img = Instance.new("ImageLabel")
        img.Size = UDim2.new(1, -6, 1, -6)
        img.Position = UDim2.fromOffset(3, 3)
        img.BackgroundTransparency = 1
        img.Image = entry.icon
        img.ScaleType = Enum.ScaleType.Fit
        img.Parent = ibg

        local nm = make_label(tile, entry.name, 9, THEME.Text, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
        nm.Size = UDim2.new(1, -6, 0, 18)
        nm.Position = UDim2.fromOffset(3, 46)
        nm.TextWrapped = true
        nm.TextTruncate = Enum.TextTruncate.AtEnd

        local badge = make_label(tile, "OMIJA", 8, THEME.Muted, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
        badge.Size = UDim2.new(1, -4, 0, 12)
        badge.Position = UDim2.fromOffset(2, 65)

        ui_icon_tiles[entry.key] = { tile = tile, stroke = st, badge = badge, rank_lbl = rank_lbl, ibg = ibg }

        -- 3-State Click Cycle: 0 (Grey / Omija) -> 1 (Green / Zbiera) -> 2 (Gold / Priorytet #1) -> 0
        tile.MouseButton1Click:Connect(function()
            if not state.icon_priorities then state.icon_priorities = {} end
            local cur = tonumber(state.icon_priorities[entry.id]) or 0
            local nxt = (cur + 1) % 3
            state.icon_priorities[entry.id] = nxt
            save_state()
            refresh_icon_grid()
        end)
    end

    refresh_icon_grid()
end

refresh_ui = function()
    if not (ui.win and gui_root and gui_root.Parent) then return end

    local live_matched, live_list = inspect_matching_sprouts()
    local has_found = #live_matched > 0
    local any_sprout = #live_list > 0
    if has_found then
        state.found = live_matched
        if not watched_sprout then
            watched_sprout = make_field_snapshot(live_matched[1].field, live_matched[1].pos, live_matched[1].instance)
        end
    elseif state.found then
        state.found = nil
        hp_tracker.inst = nil
        if watched_sprout and not pop_state.active and not state.running and not hop_in_flight then
            task.defer(on_sprout_removed)
        end
    end

    if fly_state.active and not pop_state.active then
        set_status(string.format("Lec (noclip) -> %s: %dm (~%.0fs)",
            tostring(fly_state.target_field or "cel"),
            math.round(fly_state.dist or 0),
            math.max(0, fly_state.eta_sec or 0)),
            THEME.Cyan, true)
    end

    if ui.badge and ui.badge_dot and ui.badge_lbl then
        local btxt, bcol
        if hive_state.claiming then
            btxt, bcol = "ZAJMUJE UL", THEME.Cyan
        elseif fly_state.active then
            btxt, bcol = "LOT NOCLIP", THEME.Cyan
        elseif pop_state.active then
            btxt, bcol = "ZBIERANIE", THEME.Amber
        elseif rt.farm_active then
            btxt, bcol = "FARMA + KOP", THEME.Green
        elseif has_found then
            btxt, bcol = "ZNALEZIONO", THEME.Green
        elseif state.running then
            btxt, bcol = "SZUKAM...", THEME.Blue
        elseif state.last_accent == THEME.Red then
            btxt, bcol = "BLAD", THEME.Red
        else
            btxt, bcol = "GOTOWY", THEME.Muted
        end
        ui.badge_dot.BackgroundColor3 = bcol
        ui.badge_lbl.Text = btxt
        ui.badge_lbl.TextColor3 = bcol
    end

    if ui.status_lbl and ui.status_bar then
        ui.status_lbl.Text = state.last_status
        ui.status_lbl.TextColor3 = state.last_accent or THEME.Text
        ui.status_bar.BackgroundColor3 = state.last_accent or THEME.Blue
    end

    local owned_hive = get_owned_hive_id()
    local lp = Players.LocalPlayer
    local hum = lp and lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    local live_ws = hum and math.round(hum.WalkSpeed) or nil
    if ui.hdr_meta then
        ui.hdr_meta.Text = string.format("Ul: %s | WS: %s%s",
            owned_hive and ("#" .. tostring(owned_hive)) or "BRAK",
            live_ws and tostring(live_ws) or "-",
            state.speed_locked and " LOCK" or "")
    end

    local visited_cnt = 0
    for _ in pairs(state.visited) do visited_cnt += 1 end
    local elapsed = (state.started_at > 0) and (now_sec() - state.started_at) or 0
    if ui.kpi1_val then
        ui.kpi1_val.Text = tostring(state.hops)
        ui.kpi1_sub.Text = string.format("odw: %d | %s", visited_cnt, fmt_duration(elapsed))
    end
    if ui.kpi2_val then
        ui.kpi2_val.Text = string.format("WS %s", live_ws and tostring(live_ws) or "-")
        ui.kpi2_val.TextColor3 = state.speed_locked and THEME.Green or THEME.Text
        ui.kpi2_sub.Text = owned_hive and ("Ul #" .. tostring(owned_hive) .. " OK") or "Ul: BRAK"
        ui.kpi2_sub.TextColor3 = owned_hive and THEME.Green or THEME.Amber
    end
    if ui.kpi3_val then
        ui.kpi3_val.Text = string.format("%d (%d*)", state.total_collected, state.gold_collected)
        local ct = Lighting.ClockTime
        local night = (ct >= 18 or ct < 6)
        ui.kpi3_sub.Text = night and "NOC (Moon%)" or string.format("%.1fh (Dzien)", ct)
    end

    if ui.sp_card then
        if any_sprout then
            local first = has_found and live_matched[1] or live_list[1]
            local skipped_by_filter = not is_sprout_allowed(first)
            local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            local dist = (hrp and first.pos) and math.round((hrp.Position - first.pos).Magnitude) or nil
            if hp_tracker.inst ~= first.instance then
                hp_tracker.inst = first.instance
                hp_tracker.start_hp = first.hp
                hp_tracker.last_hp = first.hp
                hp_tracker.started_at = os.clock()
                hp_tracker.last_change = os.clock()
            elseif first.hp and first.hp ~= hp_tracker.last_hp then
                hp_tracker.last_hp = first.hp
                hp_tracker.last_change = os.clock()
            end
            ui.sp_title.Text = string.format("%s  (%d na mapie)%s", first.field, #live_list, skipped_by_filter and " [FILTR]" or "")
            ui.sp_tier.Text = skipped_by_filter and (first.tier .. " (Pomija)") or first.tier
            ui.sp_tier.TextColor3 = skipped_by_filter and THEME.Muted or (first.tier_color or THEME.Green)
            local frac = 1
            local dps_txt = skipped_by_filter and "odfiltrowany" or "czeka na zbior"
            if first.hp and hp_tracker.start_hp and hp_tracker.start_hp > 0 then
                frac = math.clamp(first.hp / hp_tracker.start_hp, 0, 1)
                local col_amt = hp_tracker.start_hp - first.hp
                local dt = math.max(1, os.clock() - hp_tracker.started_at)
                if col_amt > 0 then
                    local rate = col_amt / dt
                    dps_txt = string.format("%s/s | ETA ~%s", fmt_num(rate), fmt_duration(first.hp / math.max(rate, 1)))
                end
            end
            ui.sp_meta.Text = string.format("Pylek: %s | Dystans: %sm | %s",
                first.text ~= "" and first.text or "-",
                dist and tostring(dist) or "-",
                dps_txt)
            ui.sp_sub.Text = first.drop_hint
            if ui.sp_bar then
                TweenService:Create(ui.sp_bar, TweenInfo.new(0.2), {
                    Size = UDim2.new(frac, 0, 1, 0),
                    BackgroundColor3 = skipped_by_filter and THEME.GreyBorder or (first.tier_color or THEME.Green),
                }):Play()
            end
        elseif pop_state.active then
            ui.sp_title.Text = tostring(pop_state.field or "Pole") .. " (ZBIERANIE)"
            ui.sp_tier.Text = "Priorytet: Zlote -> Zielone"
            ui.sp_tier.TextColor3 = THEME.Gold
            local q = math.max(1.5, state.quiet_sec)
            local qrem = math.max(0, q - (os.clock() - pop_state.last_drop_at))
            ui.sp_meta.Text = string.format("Zebrano: %d | Dropy Sprouta: %d | Cisza: -%.1fs",
                pop_state.collected_tokens, pop_state.spawned_drops, qrem)
            ui.sp_sub.Text = state.auto_next and "Omija szare ikony, po koncu leci dalej" or "Auto-Next wylaczony"
            if ui.sp_bar then
                ui.sp_bar.Size = UDim2.new(math.clamp(1 - (qrem / q), 0, 1), 0, 1, 0)
                ui.sp_bar.BackgroundColor3 = THEME.Gold
            end
        else
            ui.sp_title.Text = "Brak aktywnego Sprouta na mapie"
            ui.sp_tier.Text = "Oczekiwanie"
            ui.sp_tier.TextColor3 = THEME.Muted
            ui.sp_meta.Text = is_mobile_device()
                and "Kliknij SZUKAJ — bot zajmie ul, doleci, postawi Sprinkler"
                or "Kliknij SZUKAJ (F6) — bot zajmie ul, doleci, postawi Sprinkler"
            ui.sp_sub.Text = "Ultra Low: " .. (state.ultra_low and "ON (Max FPS)" or "OFF") .. " | Klik ikony: 1x Zielony, 2x Zloty"
            if ui.sp_bar then ui.sp_bar.Size = UDim2.new(0, 0, 1, 0) end
        end
    end

    local okm_h, mem_h = pcall(function() return math.round(Stats:GetTotalMemoryUsageMb()) end)
    if ui.hdr_meta then
        ui.hdr_meta.Text = string.format("%d FPS | %sMB | Ul:%s",
            live_fps,
            okm_h and tostring(mem_h) or "-",
            owned_hive and ("#" .. tostring(owned_hive)) or "-")
    end
    if ui.close_btn then
        if os.clock() < unload_confirm_until then
            ui.close_btn.Text = "?"
            ui.close_btn.BackgroundColor3 = THEME.Amber
            ui.close_btn.TextColor3 = THEME.Bg
        else
            ui.close_btn.Text = "X"
            ui.close_btn.BackgroundColor3 = Color3.fromRGB(58, 26, 30)
            ui.close_btn.TextColor3 = THEME.Text
        end
    end
    if ui.side_potato_btn then
        ui.side_potato_btn.Text = state.ultra_low
            and string.format("POTATO ON | %d FPS", live_fps)
            or string.format("POTATO OFF | %d FPS", live_fps)
        ui.side_potato_btn.BackgroundColor3 = state.ultra_low and Color3.fromRGB(22, 68, 42) or THEME.CardAlt
        ui.side_potato_btn.TextColor3 = state.ultra_low and THEME.Green or THEME.Muted
    end

    local function sync_tog(btn, label, val, on_col)
        if not btn then return end
        btn.Text = label .. ": " .. (val and "ON" or "OFF")
        btn.BackgroundColor3 = val and (on_col or THEME.GreenBg) or THEME.BtnNeutral
        btn.TextColor3 = val and THEME.Text or THEME.Muted
    end
    sync_tog(ui.tog_hive, "Auto-Ul", state.auto_hive, Color3.fromRGB(24, 72, 102))
    sync_tog(ui.tog_fly, "Auto-Lot", state.auto_fly, Color3.fromRGB(24, 86, 62))
    sync_tog(ui.tog_spd, "Speed " .. tostring(state.walk_speed), state.speed_locked, Color3.fromRGB(28, 95, 58))
    sync_tog(ui.tog_spr, "Sprinkler", state.auto_sprinkler, Color3.fromRGB(26, 92, 92))
    sync_tog(ui.tog_col, "Zbieranie", state.auto_collect, Color3.fromRGB(24, 86, 62))
    sync_tog(ui.tog_next, "Auto-Next", state.auto_next, Color3.fromRGB(24, 86, 62))
    sync_tog(ui.tog_esp, "ESP 3D", state.esp_enabled, Color3.fromRGB(36, 72, 118))
    sync_tog(ui.tog_potato, "Ultra Low", state.ultra_low, Color3.fromRGB(24, 96, 52))
    sync_tog(ui.tog_others, "Ukryj Innych", state.hide_others, Color3.fromRGB(48, 72, 112))
    if ui.hunt_btns then
        local hf = state.hunt_filters or default_hunt_filters()
        for id, ref in pairs(ui.hunt_btns) do
            local on = hf[id] ~= false
            ref.btn.BackgroundColor3 = on and Color3.fromRGB(24, 52, 42) or THEME.BtnNeutral
            ref.btn.TextColor3 = on and THEME.Text or THEME.Muted
            ref.stroke.Color = on and ref.col or THEME.Border
            ref.stroke.Thickness = on and 1.5 or 1
        end
    end

    local dig_label = (dig_state.tool and dig_state.tool ~= "-") and ("Kop: " .. dig_state.tool) or "Auto-Kopanie"
    sync_tog(ui.tog_dig, dig_label, state.auto_dig, dig_state.active and THEME.GreenBg or Color3.fromRGB(32, 82, 54))
    sync_tog(ui.tog_jump, "Skok gorki", state.auto_jump, Color3.fromRGB(36, 76, 98))
    if ui.tog_mode then
        ui.tog_mode.Text = (state.hop_mode == "native") and "Tryb: 0 API" or "Tryb: Cache"
        ui.tog_mode.BackgroundColor3 = (state.hop_mode == "native") and Color3.fromRGB(26, 56, 86) or Color3.fromRGB(68, 52, 26)
        ui.tog_mode.TextColor3 = THEME.Text
    end

    local hunting_now = state.running or state.hunt_active
    local confirm_stop = hunting_now and state.always_on and (os.clock() < (rt.stop_confirm_until or 0))
    local start_lbl_idle = is_mobile_device() and "SZUKAJ" or "SZUKAJ (F6)"
    local stop_lbl_run   = confirm_stop and "KLIK 2x (OFF)" or (state.always_on and "Zawsze ON (2x OFF)" or (is_mobile_device() and "STOP" or "STOP (F6)"))
    local stop_col       = confirm_stop and THEME.Amber or THEME.Red
    if ui.side_start_btn then
        ui.side_start_btn.Text = hunting_now and (confirm_stop and "KLIK 2x (OFF)" or (is_mobile_device() and "STOP (2x)" or "STOP (F6)")) or start_lbl_idle
        ui.side_start_btn.BackgroundColor3 = hunting_now and stop_col or THEME.Blue
        ui.side_start_btn.TextColor3 = confirm_stop and THEME.Bg or THEME.Text
    end
    if ui.main_start_btn then
        ui.main_start_btn.Text = hunting_now and stop_lbl_run or "SZUKAJ SERWERA"
        ui.main_start_btn.BackgroundColor3 = hunting_now and stop_col or THEME.Blue
        ui.main_start_btn.TextColor3 = confirm_stop and THEME.Bg or THEME.Text
    end
    if ui.main_act_btn then
        if fly_state.active then
            ui.main_act_btn.Text = string.format("Przerwij lot (%dm)", math.round(fly_state.dist or 0))
            ui.main_act_btn.BackgroundColor3 = THEME.Red
        elseif pop_state.active then
            ui.main_act_btn.Text = "Pomin i szukaj teraz"
            ui.main_act_btn.BackgroundColor3 = THEME.Amber
        elseif has_found then
            ui.main_act_btn.Text = "Lec do " .. live_matched[1].field
            ui.main_act_btn.BackgroundColor3 = Color3.fromRGB(32, 128, 76)
        elseif any_sprout then
            ui.main_act_btn.Text = "Lec mimo filtra (" .. live_list[1].field .. ")"
            ui.main_act_btn.BackgroundColor3 = Color3.fromRGB(76, 62, 34)
        elseif owned_hive == nil then
            ui.main_act_btn.Text = "Zajmij Wolny Ul"
            ui.main_act_btn.BackgroundColor3 = Color3.fromRGB(30, 92, 130)
        else
            ui.main_act_btn.Text = "Zbieraj teraz na polu"
            ui.main_act_btn.BackgroundColor3 = THEME.BtnNeutral
        end
    end

    if ui.set_ws_val then ui.set_ws_val.Text = tostring(state.walk_speed) end
    if ui.set_fs_val then ui.set_fs_val.Text = tostring(state.fly_speed) end
    if ui.set_qs_val then ui.set_qs_val.Text = string.format("%.1fs", state.quiet_sec) end
    if ui.set_mw_val then ui.set_mw_val.Text = tostring(state.max_wait_sec) .. "s" end
    if ui.set_sc_val then
        local eff = compute_effective_ui_scale(state.ui_scale)
        ui.set_sc_val.Text = (tonumber(state.ui_scale) or 0) <= 0
            and string.format("Auto %.2fx", eff)
            or string.format("%.2fx", tonumber(state.ui_scale))
    end
    if ui.set_potato_btn then
        ui.set_potato_btn.Text = state.ultra_low and "Ultra Low FPS: ON" or "Ultra Low FPS: OFF"
        ui.set_potato_btn.BackgroundColor3 = state.ultra_low and Color3.fromRGB(24, 96, 52) or THEME.BtnNeutral
        ui.set_potato_btn.TextColor3 = state.ultra_low and THEME.Text or THEME.Muted
    end
    if ui.set_others_btn then
        ui.set_others_btn.Text = state.hide_others and "Ukryj Graczy: ON" or "Ukryj Graczy: OFF"
        ui.set_others_btn.BackgroundColor3 = state.hide_others and Color3.fromRGB(48, 72, 112) or THEME.BtnNeutral
        ui.set_others_btn.TextColor3 = state.hide_others and THEME.Text or THEME.Muted
    end
    if ui.set_always_btn then
        ui.set_always_btn.Text = state.always_on
            and "Zawsze ON: AKTYWNE"
            or "Zawsze ON: WYLACZONE"
        ui.set_always_btn.BackgroundColor3 = state.always_on and Color3.fromRGB(26, 86, 62) or THEME.BtnNeutral
        ui.set_always_btn.TextColor3 = state.always_on and THEME.Text or THEME.Muted
    end
    if ui.set_beefarm_btn then
        ui.set_beefarm_btn.Text = state.auto_bee_farm
            and "Ruch+Pszczoly (przed popem): ON"
            or "Ruch+Pszczoly (przed popem): OFF"
        ui.set_beefarm_btn.BackgroundColor3 = state.auto_bee_farm and Color3.fromRGB(26, 86, 62) or THEME.BtnNeutral
        ui.set_beefarm_btn.TextColor3 = state.auto_bee_farm and THEME.Text or THEME.Muted
    end
    if ui.set_mode_btn then
        ui.set_mode_btn.Text = state.hop_mode == "native"
            and "Tryb: SwitchServer (0 API)"
            or string.format("Tryb: Cache API (%d)", count_cached_available())
    end
    if ui.set_jump_btn then
        ui.set_jump_btn.Text = state.auto_jump
            and "Skok po wyzsze tokeny: ON"
            or "Skok po wyzsze tokeny: OFF"
        ui.set_jump_btn.BackgroundColor3 = state.auto_jump and THEME.GreenBg or THEME.BtnNeutral
    end
    if ui.set_spd_tog then
        ui.set_spd_tog.Text = state.speed_locked
            and ("Speed " .. tostring(state.walk_speed) .. " LOCK: ON")
            or ("Speed " .. tostring(state.walk_speed) .. " LOCK: OFF")
        ui.set_spd_tog.BackgroundColor3 = state.speed_locked and THEME.GreenBg or THEME.BtnNeutral
    end
    if ui.set_wh_tog then
        ui.set_wh_tog.Text = state.webhook_enabled and "Webhook: ON" or "Webhook: OFF"
        ui.set_wh_tog.BackgroundColor3 = state.webhook_enabled and THEME.GreenBg or THEME.BtnNeutral
        ui.set_wh_tog.TextColor3 = state.webhook_enabled and THEME.Text or THEME.Muted
    end
    if ui.set_wh_mode then
        ui.set_wh_mode.Text = state.webhook_edit_mode and "Odswiezaj" or "Nowy wpis"
        ui.set_wh_mode.BackgroundColor3 = state.webhook_edit_mode and Color3.fromRGB(26, 72, 92) or THEME.BtnNeutral
    end
    if ui.set_wh_box and not ui.set_wh_box:IsFocused() then
        local cur_u = tostring(state.webhook_url or "")
        if ui.set_wh_box.Text ~= cur_u then
            ui.set_wh_box.Text = cur_u
        end
    end

    if ui.srv_info then
        ui.srv_info.Text = string.format(
            "PlaceId: %d  |  Gracze: %d/%d  |  %d FPS  |  Pamiec: %s MB\nJobId: %s\nUl: %s  |  Speed: %s (%s)  |  UltraLow: %s  |  Cache: %d",
            game.PlaceId, #Players:GetPlayers(), Players.MaxPlayers,
            live_fps, okm_h and tostring(mem_h) or "-",
            tostring(game.JobId),
            owned_hive and ("#" .. tostring(owned_hive)) or "Brak",
            live_ws and tostring(live_ws) or "-",
            state.speed_locked and "LOCK" or "Normal",
            state.ultra_low and "ON" or "OFF",
            count_cached_available()
        )
    end
    if ui.log_lbl then
        ui.log_lbl.Text = (#state.logs > 0) and table.concat(state.logs, "\n") or "(brak wpisow)"
    end

    if ui.nav_btns and ui.pages then
        for pid, pframe in pairs(ui.pages) do
            pframe.Visible = (not state.collapsed) and (state.active_page == pid)
        end
        for pid, nb in pairs(ui.nav_btns) do
            local act = (state.active_page == pid)
            nb.btn.BackgroundColor3 = act and THEME.Card or THEME.Sidebar
            nb.btn.TextColor3 = act and THEME.Text or THEME.Muted
            nb.bar.Visible = act
        end
    end
    if ui.body then
        ui.body.Visible = not state.collapsed
    end

    if ui.mob_pill and ui.mob_pill_lbl and ui.mob_pill_dot and ui.mob_pill_act then
        local p_col = THEME.Muted
        local p_txt = "GOTOWY"
        if hive_state.claiming then
            p_col, p_txt = THEME.Cyan, "UL..."
        elseif fly_state.active then
            p_col, p_txt = THEME.Cyan, string.format("LOT %dm", math.round(fly_state.dist or 0))
        elseif pop_state.active then
            p_col, p_txt = THEME.Gold, string.format("ZBIER %d", pop_state.collected_tokens or 0)
        elseif has_found then
            p_col, p_txt = THEME.Green, tostring(live_matched[1].field or "SPROUT")
        elseif state.running or state.hunt_active then
            p_col, p_txt = THEME.Blue, "#" .. tostring(state.hops)
        end
        ui.mob_pill_dot.BackgroundColor3 = p_col
        ui.mob_pill_lbl.Text = string.format("%s | %d FPS", p_txt, live_fps)
        ui.mob_pill_lbl.TextColor3 = p_col
        local pill_hunting = state.running or state.hunt_active
        local pill_confirm = pill_hunting and state.always_on and (os.clock() < (rt.stop_confirm_until or 0))
        ui.mob_pill_act.Text = pill_hunting and (pill_confirm and "?" or "■") or "▶"
        ui.mob_pill_act.BackgroundColor3 = pill_hunting and (pill_confirm and THEME.Amber or THEME.Red) or THEME.Blue
        ui.mob_pill.Visible = state.ui_hidden == true
    end

    ui.win.Visible = not (state.ui_hidden == true)
    ui.win.Size = state.collapsed and UDim2.fromOffset(CONFIG.WinWidth, 40) or UDim2.fromOffset(CONFIG.WinWidth, CONFIG.WinHeight)
    if apply_responsive_layout then apply_responsive_layout() end
end

local function mount_gui_root()
    local target_parent = nil
    if gethui then
        local ok, hui = pcall(gethui)
        if ok and typeof(hui) == "Instance" then
            if hui:IsA("ScreenGui") then
                pcall(function()
                    hui.Enabled = true
                    hui.ResetOnSpawn = false
                end)
                local wrap = Instance.new("Frame")
                wrap.Name = "OrionBssSproutStudioPro"
                wrap.Size = UDim2.fromScale(1, 1)
                wrap.BackgroundTransparency = 1
                wrap.BorderSizePixel = 0
                wrap.ZIndex = 10
                local okw = pcall(function() wrap.Parent = hui end)
                if okw and wrap.Parent then
                    return wrap
                end
                pcall(function() wrap:Destroy() end)
            else
                target_parent = hui
            end
        end
    end

    local sg = Instance.new("ScreenGui")
    sg.Name = "OrionBssSproutStudioPro"
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = false
    sg.DisplayOrder = 999
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    if target_parent then
        local okh = pcall(function() sg.Parent = target_parent end)
        if okh and sg.Parent then return sg end
    end

    local okc = pcall(function() sg.Parent = CoreGui end)
    if okc and sg.Parent then return sg end

    local lp = Players.LocalPlayer
    if not lp then
        local t0 = os.clock()
        while not lp and (os.clock() - t0) < 10 do
            task.wait(0.1)
            lp = Players.LocalPlayer
        end
    end
    local pg = lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 10))
    if pg then
        local okp = pcall(function() sg.Parent = pg end)
        if okp and sg.Parent then return sg end
    end
    return sg
end

local function build_ui()
    local sg = mount_gui_root()
    gui_root = sg

    local win = Instance.new("Frame")
    win.Active = true
    win.Size = state.collapsed and UDim2.fromOffset(CONFIG.WinWidth, 40) or UDim2.fromOffset(CONFIG.WinWidth, CONFIG.WinHeight)
    win.BackgroundColor3 = THEME.Bg
    win.BorderSizePixel = 0
    win.ClipsDescendants = true
    win.Visible = not (state.ui_hidden == true)
    win.Parent = sg
    ui.win = win
    add_corner(win, 10)
    add_stroke(win, THEME.Border, 1.2)

    local win_scale = Instance.new("UIScale")
    win_scale.Scale = compute_effective_ui_scale(state.ui_scale)
    win_scale.Parent = win
    ui.win_scale = win_scale

    local function clamp_frame_to_viewport(frame, abs_w, abs_h, pos_tbl_or_udim)
        local vp = get_viewport_size()
        local px, py
        if type(pos_tbl_or_udim) == "table" and tonumber(pos_tbl_or_udim.xo) and tonumber(pos_tbl_or_udim.yo) then
            px = (tonumber(pos_tbl_or_udim.xs) or 0) * vp.X + tonumber(pos_tbl_or_udim.xo)
            py = (tonumber(pos_tbl_or_udim.ys) or 0) * vp.Y + tonumber(pos_tbl_or_udim.yo)
        elseif typeof(pos_tbl_or_udim) == "UDim2" then
            px = pos_tbl_or_udim.X.Scale * vp.X + pos_tbl_or_udim.X.Offset
            py = pos_tbl_or_udim.Y.Scale * vp.Y + pos_tbl_or_udim.Y.Offset
        else
            if is_mobile_device() or abs_w >= vp.X * 0.72 then
                px = (vp.X - abs_w) * 0.5
                py = math.max(8, (vp.Y - abs_h) * 0.5)
            else
                px = vp.X - abs_w - 18
                py = 18
            end
        end
        local max_x = math.max(6, vp.X - abs_w - 6)
        local max_y = math.max(6, vp.Y - abs_h - 6)
        return UDim2.fromOffset(math.floor(math.clamp(px, 6, max_x)), math.floor(math.clamp(py, 6, max_y)))
    end

    -- Floating Mobile Control Pill (visible when minimized to tray/icon)
    local pill = Instance.new("Frame")
    pill.Name = "OrionSproutMobilePill"
    pill.Active = true
    pill.Size = UDim2.fromOffset(168, 40)
    pill.BackgroundColor3 = THEME.HeaderTop
    pill.BorderSizePixel = 0
    pill.Visible = state.ui_hidden == true
    pill.Parent = sg
    ui.mob_pill = pill
    add_corner(pill, 20)
    add_stroke(pill, THEME.Border, 1.3)
    add_grad(pill, THEME.HeaderTop, THEME.HeaderBot, 90)

    local pill_scale = Instance.new("UIScale")
    pill_scale.Scale = is_mobile_device() and 0.94 or 1.0
    pill_scale.Parent = pill
    ui.mob_pill_scale = pill_scale

    local pill_open = Instance.new("TextButton")
    pill_open.AutoButtonColor = false
    pill_open.Text = ""
    pill_open.BackgroundTransparency = 1
    pill_open.Size = UDim2.new(1, -42, 1, 0)
    pill_open.Parent = pill

    local p_emb = build_sprout_emblem(pill_open, THEME.Green, Color3.fromRGB(162, 245, 130), 18)
    p_emb.Position = UDim2.fromOffset(9, 11)

    local p_dot = Instance.new("Frame")
    p_dot.Size = UDim2.fromOffset(7, 7)
    p_dot.Position = UDim2.fromOffset(32, 9)
    p_dot.BackgroundColor3 = THEME.Muted
    p_dot.BorderSizePixel = 0
    p_dot.Parent = pill_open
    add_corner(p_dot, 4)
    ui.mob_pill_dot = p_dot

    local p_title = make_label(pill_open, "SPROUT PRO", 10, THEME.Text, Enum.Font.GothamBold)
    p_title.Size = UDim2.new(1, -44, 0, 14)
    p_title.Position = UDim2.fromOffset(42, 5)

    local p_sub = make_label(pill_open, "GOTOWY | 60 FPS", 9, THEME.Muted, Enum.Font.Code)
    p_sub.Size = UDim2.new(1, -38, 0, 14)
    p_sub.Position = UDim2.fromOffset(32, 21)
    p_sub.TextTruncate = Enum.TextTruncate.AtEnd
    ui.mob_pill_lbl = p_sub

    local pill_act = make_btn(pill, "▶", THEME.Blue, THEME.Text, 12)
    pill_act.Size = UDim2.fromOffset(32, 30)
    pill_act.Position = UDim2.new(1, -37, 0.5, -15)
    add_corner(pill_act, 15)
    ui.mob_pill_act = pill_act

    apply_responsive_layout = function()
        if not (ui.win and ui.win_scale) then return end
        local eff = compute_effective_ui_scale(state.ui_scale)
        ui.win_scale.Scale = eff
        local cur_h = state.collapsed and 40 or CONFIG.WinHeight
        ui.win.Position = clamp_frame_to_viewport(ui.win, CONFIG.WinWidth * eff, cur_h * eff, state.win_pos or ui.win.Position)
        if ui.mob_pill and ui.mob_pill_scale then
            local psc = is_mobile_device() and 0.92 or 1.0
            ui.mob_pill_scale.Scale = psc
            ui.mob_pill.Position = clamp_frame_to_viewport(ui.mob_pill, 168 * psc, 40 * psc, state.pill_pos or UDim2.fromOffset(14, 72))
        end
    end

    if type(state.win_pos) == "table" and tonumber(state.win_pos.xo) and tonumber(state.win_pos.yo) then
        win.Position = clamp_frame_to_viewport(win, CONFIG.WinWidth * win_scale.Scale, (state.collapsed and 40 or CONFIG.WinHeight) * win_scale.Scale, state.win_pos)
    else
        win.Position = clamp_frame_to_viewport(win, CONFIG.WinWidth * win_scale.Scale, (state.collapsed and 40 or CONFIG.WinHeight) * win_scale.Scale, nil)
    end
    pill.Position = clamp_frame_to_viewport(pill, 168 * pill_scale.Scale, 40 * pill_scale.Scale, state.pill_pos or UDim2.fromOffset(14, 72))

    -- Mobile Pill Drag + Tap to Reopen
    do
        local p_drag, p_drag_inp, p_start, p_pos0, p_moved = false, nil, nil, nil, false
        table.insert(conns, pill_open.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                p_drag = true
                p_drag_inp = inp
                p_start = inp.Position
                p_pos0 = pill.Position
                p_moved = false
            end
        end))
        table.insert(conns, UserInputService.InputChanged:Connect(function(inp)
            if not p_drag then return end
            if inp == p_drag_inp or inp.UserInputType == Enum.UserInputType.MouseMovement then
                local d = inp.Position - p_start
                if d.Magnitude > 7 then p_moved = true end
                if p_moved then
                    local psc = ui.mob_pill_scale and ui.mob_pill_scale.Scale or 1
                    local raw = UDim2.new(p_pos0.X.Scale, p_pos0.X.Offset + d.X, p_pos0.Y.Scale, p_pos0.Y.Offset + d.Y)
                    pill.Position = clamp_frame_to_viewport(pill, 168 * psc, 40 * psc, raw)
                end
            end
        end))
        table.insert(conns, UserInputService.InputEnded:Connect(function(inp)
            if p_drag and (inp == p_drag_inp or inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
                p_drag = false
                p_drag_inp = nil
                if p_moved then
                    state.pill_pos = {
                        xs = pill.Position.X.Scale,
                        xo = pill.Position.X.Offset,
                        ys = pill.Position.Y.Scale,
                        yo = pill.Position.Y.Offset,
                    }
                    save_state()
                else
                    state.ui_hidden = false
                    save_state()
                    refresh_ui()
                end
            end
        end))
    end
    table.insert(conns, pill_act.MouseButton1Click:Connect(function()
        request_toggle_hunt()
    end))

    -- Header Bar with subtle gradient & custom brand emblem
    local hdr = Instance.new("Frame")
    hdr.Active = true
    hdr.Size = UDim2.new(1, 0, 0, 40)
    hdr.BackgroundColor3 = THEME.HeaderTop
    hdr.BorderSizePixel = 0
    hdr.Parent = win
    add_grad(hdr, THEME.HeaderTop, THEME.HeaderBot, 90)

    local hdr_sep = Instance.new("Frame")
    hdr_sep.Size = UDim2.new(1, 0, 0, 1)
    hdr_sep.Position = UDim2.new(0, 0, 1, -1)
    hdr_sep.BackgroundColor3 = THEME.Border
    hdr_sep.BorderSizePixel = 0
    hdr_sep.Parent = hdr

    local logo = build_sprout_emblem(hdr, THEME.Green, Color3.fromRGB(162, 245, 130), 22)
    logo.Position = UDim2.fromOffset(10, 9)

    local title = make_label(hdr, "SPROUT STUDIO PRO", 12, THEME.Text, Enum.Font.GothamBold)
    title.Size = UDim2.fromOffset(132, 40)
    title.Position = UDim2.fromOffset(36, 0)

    local badge = Instance.new("Frame")
    badge.Size = UDim2.fromOffset(100, 22)
    badge.Position = UDim2.fromOffset(170, 9)
    badge.BackgroundColor3 = THEME.Card
    badge.BorderSizePixel = 0
    badge.Parent = hdr
    add_corner(badge, 11)
    add_stroke(badge, THEME.Border, 1)
    ui.badge = badge

    local bdot = Instance.new("Frame")
    bdot.Size = UDim2.fromOffset(7, 7)
    bdot.Position = UDim2.new(0, 8, 0.5, -3)
    bdot.BorderSizePixel = 0
    bdot.Parent = badge
    add_corner(bdot, 4)
    ui.badge_dot = bdot

    local blbl = make_label(badge, "GOTOWY", 9, THEME.Muted, Enum.Font.Code)
    blbl.Size = UDim2.new(1, -20, 1, 0)
    blbl.Position = UDim2.fromOffset(19, 0)
    ui.badge_lbl = blbl

    local hdr_meta = make_label(hdr, "60 FPS | -MB | Ul:-", 10, THEME.Muted, Enum.Font.Code, Enum.TextXAlignment.Right)
    hdr_meta.Size = UDim2.new(1, -384, 1, 0)
    hdr_meta.Position = UDim2.fromOffset(274, 0)
    ui.hdr_meta = hdr_meta

    local hide_btn = make_btn(hdr, "_", THEME.CardAlt, THEME.Cyan, 13)
    hide_btn.Size = UDim2.fromOffset(30, 26)
    hide_btn.Position = UDim2.new(1, -104, 0.5, -13)

    local col_btn = make_btn(hdr, state.collapsed and "+" or "-", THEME.CardAlt, THEME.Muted, 14)
    col_btn.Size = UDim2.fromOffset(30, 26)
    col_btn.Position = UDim2.new(1, -70, 0.5, -13)

    local close_btn = make_btn(hdr, "X", Color3.fromRGB(58, 26, 30), THEME.Text, 11)
    close_btn.Size = UDim2.fromOffset(30, 26)
    close_btn.Position = UDim2.new(1, -36, 0.5, -13)
    ui.close_btn = close_btn

    local dragging, drag_inp, drag_start, start_pos, drag_moved = false, nil, nil, nil, false
    table.insert(conns, hdr.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            drag_inp = inp
            drag_start = inp.Position
            start_pos = win.Position
            drag_moved = false
        end
    end))
    table.insert(conns, UserInputService.InputChanged:Connect(function(inp)
        if not dragging then return end
        if inp == drag_inp or inp.UserInputType == Enum.UserInputType.MouseMovement then
            local d = inp.Position - drag_start
            if d.Magnitude > 4 then drag_moved = true end
            if drag_moved then
                local eff = ui.win_scale and ui.win_scale.Scale or 1
                local cur_h = state.collapsed and 40 or CONFIG.WinHeight
                local raw = UDim2.new(start_pos.X.Scale, start_pos.X.Offset + d.X, start_pos.Y.Scale, start_pos.Y.Offset + d.Y)
                win.Position = clamp_frame_to_viewport(win, CONFIG.WinWidth * eff, cur_h * eff, raw)
            end
        end
    end))
    table.insert(conns, UserInputService.InputEnded:Connect(function(inp)
        if dragging and (inp == drag_inp or inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            drag_inp = nil
            if drag_moved then
                state.win_pos = {
                    xs = win.Position.X.Scale,
                    xo = win.Position.X.Offset,
                    ys = win.Position.Y.Scale,
                    yo = win.Position.Y.Offset,
                }
                save_state()
            end
        end
    end))

    -- Body
    local body = Instance.new("Frame")
    body.Size = UDim2.new(1, 0, 1, -40)
    body.Position = UDim2.fromOffset(0, 40)
    body.BackgroundTransparency = 1
    body.Parent = win
    ui.body = body

    -- Sidebar
    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 136, 1, 0)
    sidebar.BackgroundColor3 = THEME.Sidebar
    sidebar.BorderSizePixel = 0
    sidebar.Parent = body

    local sb_line = Instance.new("Frame")
    sb_line.Size = UDim2.new(0, 1, 1, 0)
    sb_line.Position = UDim2.new(1, -1, 0, 0)
    sb_line.BackgroundColor3 = THEME.Border
    sb_line.BorderSizePixel = 0
    sb_line.Parent = sidebar

    ui.nav_btns = {}
    local nav_items = {
        { id = "radar",    label = "Glowny Panel" },
        { id = "icons",    label = "Dropy Sproutow" },
        { id = "settings", label = "Ustawienia" },
        { id = "logs",     label = "Serwer i Logi" },
    }
    for i, item in ipairs(nav_items) do
        local nb = make_btn(sidebar, "   " .. item.label, THEME.Sidebar, THEME.Muted, 11)
        nb.Size = UDim2.new(1, -12, 0, 35)
        nb.Position = UDim2.fromOffset(6, 10 + (i - 1) * 38)
        nb.TextXAlignment = Enum.TextXAlignment.Left

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(0, 3, 1, -12)
        bar.Position = UDim2.fromOffset(3, 6)
        bar.BackgroundColor3 = THEME.Cyan
        bar.BorderSizePixel = 0
        bar.Visible = false
        bar.Parent = nb
        add_corner(bar, 2)

        ui.nav_btns[item.id] = { btn = nb, bar = bar }
        table.insert(conns, nb.MouseButton1Click:Connect(function()
            state.active_page = item.id
            if item.id == "icons" and next(ui_icon_tiles) == nil then
                populate_icon_tiles()
            end
            save_state()
            refresh_ui()
        end))
    end

    local side_potato_btn = make_btn(sidebar, "POTATO ON | 60 FPS", Color3.fromRGB(22, 68, 42), THEME.Green, 9)
    side_potato_btn.Size = UDim2.new(1, -16, 0, 30)
    side_potato_btn.Position = UDim2.new(0, 8, 1, -188)
    add_stroke(side_potato_btn, THEME.Border, 1)
    ui.side_potato_btn = side_potato_btn

    local legend_card = make_card(sidebar, THEME.CardAlt)
    legend_card.Size = UDim2.new(1, -16, 0, 64)
    legend_card.Position = UDim2.new(0, 8, 1, -152)
    local leg_lbl = make_label(legend_card, "Klik ikony:\n1x Zielony = Zbiera\n2x Zloty = Priorytet\n3x Szary = Omija", 9, THEME.Muted, Enum.Font.Gotham)
    leg_lbl.Size = UDim2.new(1, -10, 1, -6)
    leg_lbl.Position = UDim2.fromOffset(6, 3)
    leg_lbl.TextWrapped = true

    local side_start_btn = make_btn(sidebar, "SZUKAJ", THEME.Blue, THEME.Text, 12)
    side_start_btn.Size = UDim2.new(1, -16, 0, 36)
    side_start_btn.Position = UDim2.new(0, 8, 1, -80)
    ui.side_start_btn = side_start_btn

    local side_hint = make_label(sidebar, "Mobile + Potato FPS\n+ Fly + Sprinkler", 9, THEME.Muted, Enum.Font.Gotham, Enum.TextXAlignment.Center)
    side_hint.Size = UDim2.new(1, -12, 0, 32)
    side_hint.Position = UDim2.new(0, 6, 1, -40)
    side_hint.TextWrapped = true

    -- Content Area (464w)
    local content = Instance.new("Frame")
    content.Size = UDim2.new(1, -136, 1, 0)
    content.Position = UDim2.fromOffset(136, 0)
    content.BackgroundTransparency = 1
    content.Parent = body

    ui.pages = {}
    local function new_page(id)
        local p = Instance.new("Frame")
        p.Size = UDim2.new(1, -20, 1, -18)
        p.Position = UDim2.fromOffset(10, 9)
        p.BackgroundTransparency = 1
        p.Visible = false
        p.Parent = content
        ui.pages[id] = p
        return p
    end

    -- PAGE 1: RADAR & PIPELINE
    local p_radar = new_page("radar")
    local st_card = make_card(p_radar, THEME.Card)
    st_card.Size = UDim2.new(1, 0, 0, 44)
    add_grad(st_card, THEME.Card, THEME.CardAlt, 90)
    local st_bar = Instance.new("Frame")
    st_bar.Size = UDim2.new(0, 4, 1, -12)
    st_bar.Position = UDim2.fromOffset(7, 6)
    st_bar.BorderSizePixel = 0
    st_bar.Parent = st_card
    add_corner(st_bar, 2)
    ui.status_bar = st_bar

    local st_lbl = make_label(st_card, state.last_status, 11, THEME.Text, Enum.Font.GothamMedium)
    st_lbl.Size = UDim2.new(1, -24, 1, -8)
    st_lbl.Position = UDim2.fromOffset(17, 4)
    st_lbl.TextWrapped = true
    ui.status_lbl = st_lbl

    local kpi_row = Instance.new("Frame")
    kpi_row.Size = UDim2.new(1, 0, 0, 60)
    kpi_row.Position = UDim2.fromOffset(0, 48)
    kpi_row.BackgroundTransparency = 1
    kpi_row.Parent = p_radar

    local function make_kpi(x_scale, x_off, lbl_t)
        local c = make_card(kpi_row, THEME.CardAlt)
        c.Size = UDim2.new(0.333, -4, 1, 0)
        c.Position = UDim2.new(x_scale, x_off, 0, 0)
        add_grad(c, THEME.Card, THEME.CardAlt, 90)
        local t = make_label(c, lbl_t, 9, THEME.Muted, Enum.Font.GothamBold)
        t.Size = UDim2.new(1, -12, 0, 14)
        t.Position = UDim2.fromOffset(8, 4)
        local v = make_label(c, "-", 15, THEME.Text, Enum.Font.Code)
        v.Size = UDim2.new(1, -12, 0, 22)
        v.Position = UDim2.fromOffset(8, 18)
        local s = make_label(c, "-", 9, THEME.Muted, Enum.Font.Gotham)
        s.Size = UDim2.new(1, -12, 0, 14)
        s.Position = UDim2.fromOffset(8, 42)
        return v, s
    end
    ui.kpi1_val, ui.kpi1_sub = make_kpi(0, 0, "SKOKI / CZAS")
    ui.kpi2_val, ui.kpi2_sub = make_kpi(0.333, 2, "PREDKOSC / UL")
    ui.kpi3_val, ui.kpi3_sub = make_kpi(0.666, 4, "ZEBRANO (*ZLOTE)")

    local sp_card = make_card(p_radar, THEME.Card)
    sp_card.Size = UDim2.new(1, 0, 0, 104)
    sp_card.Position = UDim2.fromOffset(0, 114)
    add_grad(sp_card, THEME.Card, THEME.CardAlt, 90)
    ui.sp_card = sp_card

    local sp_title = make_label(sp_card, "Brak aktywnego Sprouta", 12, THEME.Text, Enum.Font.GothamBold)
    sp_title.Size = UDim2.new(0.60, -10, 0, 20)
    sp_title.Position = UDim2.fromOffset(10, 8)
    ui.sp_title = sp_title

    local sp_tier = make_label(sp_card, "Oczekiwanie", 10, THEME.Muted, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
    sp_tier.Size = UDim2.new(0.40, -10, 0, 20)
    sp_tier.Position = UDim2.new(0.60, 0, 0, 8)
    ui.sp_tier = sp_tier

    local sp_meta = make_label(sp_card, "-", 10, THEME.Text, Enum.Font.Code)
    sp_meta.Size = UDim2.new(1, -20, 0, 18)
    sp_meta.Position = UDim2.fromOffset(10, 31)
    ui.sp_meta = sp_meta

    local bar_bg = Instance.new("Frame")
    bar_bg.Size = UDim2.new(1, -20, 0, 8)
    bar_bg.Position = UDim2.fromOffset(10, 56)
    bar_bg.BackgroundColor3 = THEME.Bg
    bar_bg.BorderSizePixel = 0
    bar_bg.Parent = sp_card
    add_corner(bar_bg, 4)

    local sp_bar = Instance.new("Frame")
    sp_bar.Size = UDim2.new(0, 0, 1, 0)
    sp_bar.BackgroundColor3 = THEME.Green
    sp_bar.BorderSizePixel = 0
    sp_bar.Parent = bar_bg
    add_corner(sp_bar, 4)
    ui.sp_bar = sp_bar

    local sp_sub = make_label(sp_card, "-", 10, THEME.Muted, Enum.Font.Gotham)
    sp_sub.Size = UDim2.new(1, -20, 0, 24)
    sp_sub.Position = UDim2.fromOffset(10, 72)
    sp_sub.TextWrapped = true
    ui.sp_sub = sp_sub

    -- Hunt Rarity Filter Card (8 Sprout Tier Toggles + Quick Presets)
    local hunt_card = make_card(p_radar, THEME.CardAlt)
    hunt_card.Size = UDim2.new(1, 0, 0, 68)
    hunt_card.Position = UDim2.fromOffset(0, 224)
    local hunt_hdr = make_label(hunt_card, "SZUKANE SPROUTY (FILTR):", 9, THEME.Muted, Enum.Font.GothamBold)
    hunt_hdr.Size = UDim2.fromOffset(175, 18)
    hunt_hdr.Position = UDim2.fromOffset(8, 4)

    local preset_specs = {
        { id = "all",   lbl = "Wszystkie", x = 192, w = 68 },
        { id = "rare+", lbl = "Rare+",     x = 264, w = 54 },
        { id = "epic+", lbl = "Epic+",     x = 322, w = 54 },
        { id = "leg+",  lbl = "Leg+",      x = 380, w = 56 },
    }
    for _, pr in ipairs(preset_specs) do
        local pb = make_btn(hunt_card, pr.lbl, THEME.BtnNeutral, THEME.Cyan, 9)
        pb.Size = UDim2.fromOffset(pr.w, 18)
        pb.Position = UDim2.fromOffset(pr.x, 4)
        add_stroke(pb, THEME.Border, 1)
        table.insert(conns, pb.MouseButton1Click:Connect(function()
            apply_hunt_preset(pr.id)
            refresh_ui()
        end))
    end

    ui.hunt_btns = {}
    for idx, hd in ipairs(HUNT_FILTER_DEFS) do
        local hb = make_btn(hunt_card, hd.short, THEME.BtnNeutral, THEME.Text, 9)
        hb.Size = UDim2.new(0.125, -4, 0, 34)
        hb.Position = UDim2.new((idx - 1) * 0.125, 4, 0, 28)
        local hst = add_stroke(hb, hd.col, 1)
        ui.hunt_btns[hd.id] = { btn = hb, stroke = hst, col = hd.col }
        table.insert(conns, hb.MouseButton1Click:Connect(function()
            if not state.hunt_filters then state.hunt_filters = default_hunt_filters() end
            state.hunt_filters[hd.id] = not (state.hunt_filters[hd.id] ~= false)
            save_state()
            refresh_ui()
        end))
    end

    local tog_wrap = Instance.new("Frame")
    tog_wrap.Size = UDim2.new(1, 0, 0, 112)
    tog_wrap.Position = UDim2.fromOffset(0, 294)
    tog_wrap.BackgroundTransparency = 1
    tog_wrap.Parent = p_radar

    local function make_tog(col, row, txt)
        local b = make_btn(tog_wrap, txt, THEME.BtnNeutral, THEME.Text, 10)
        b.Size = UDim2.new(0.25, -4, 0, 33)
        b.Position = UDim2.new(col * 0.25, col * 1, 0, row * 37)
        add_stroke(b, THEME.Border, 1)
        return b
    end
    ui.tog_hive   = make_tog(0, 0, "Auto-Ul: ON")
    ui.tog_fly    = make_tog(1, 0, "Auto-Lot: ON")
    ui.tog_spd    = make_tog(2, 0, "Speed 60: OFF")
    ui.tog_spr    = make_tog(3, 0, "Sprinkler: ON")
    ui.tog_col    = make_tog(0, 1, "Zbieranie: ON")
    ui.tog_next   = make_tog(1, 1, "Auto-Next: ON")
    ui.tog_esp    = make_tog(2, 1, "ESP 3D: ON")
    ui.tog_mode   = make_tog(3, 1, "Tryb: 0 API")
    ui.tog_dig    = make_tog(0, 2, "Auto-Kop: ON")
    ui.tog_jump   = make_tog(1, 2, "Skok gorki: ON")
    ui.tog_potato = make_tog(2, 2, "Ultra Low: ON")
    ui.tog_others = make_tog(3, 2, "Ukryj Innych: ON")

    local main_start_btn = make_btn(p_radar, "SZUKAJ SERWERA", THEME.Blue, THEME.Text, 12)
    main_start_btn.Size = UDim2.new(0.50, -4, 0, 36)
    main_start_btn.Position = UDim2.new(0, 0, 1, -40)
    ui.main_start_btn = main_start_btn

    local main_act_btn = make_btn(p_radar, "Zajmij Wolny Ul", THEME.BtnNeutral, THEME.Text, 11)
    main_act_btn.Size = UDim2.new(0.50, -4, 0, 36)
    main_act_btn.Position = UDim2.new(0.50, 4, 1, -40)
    ui.main_act_btn = main_act_btn

    -- PAGE 2: DROPY SPROUTOW (Clickable Sprout Picker + Priority Grid)
    local p_icons = new_page("icons")

    -- Clickable Sprout Strip (2 rows x 5 Sprout icon cards)
    local sp_strip = Instance.new("Frame")
    sp_strip.Size = UDim2.new(1, 0, 0, 86)
    sp_strip.BackgroundTransparency = 1
    sp_strip.Parent = p_icons

    table.clear(ui_sprout_btns)
    for i, sp in ipairs(SPROUT_TYPES) do
        local col_i = (i - 1) % 5
        local row_i = math.floor((i - 1) / 5)
        local sb = Instance.new("TextButton")
        sb.AutoButtonColor = false
        sb.Text = ""
        sb.Size = UDim2.new(0.20, -4, 0, 40)
        sb.Position = UDim2.new(col_i * 0.20, col_i * 1, 0, row_i * 44)
        sb.BackgroundColor3 = THEME.CardAlt
        sb.BorderSizePixel = 0
        sb.Parent = sp_strip
        add_corner(sb, 6)
        local st = add_stroke(sb, THEME.Border, 1)

        local emb = build_sprout_emblem(sb, sp.cap, sp.leaf, 18)
        emb.Position = UDim2.new(0.5, -9, 0, 4)

        local slbl = make_label(sb, sp.short, 9, THEME.Text, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
        slbl.Size = UDim2.new(1, -4, 0, 14)
        slbl.Position = UDim2.fromOffset(2, 24)

        ui_sprout_btns[sp.id] = { btn = sb, stroke = st, cap = sp.cap }
        table.insert(conns, sb.MouseButton1Click:Connect(function()
            state.selected_sprout = sp.id
            save_state()
            refresh_icon_grid()
        end))
    end

    local sp_desc = make_label(p_icons, "", 9, THEME.Cyan, Enum.Font.GothamMedium)
    sp_desc.Size = UDim2.new(1, 0, 0, 15)
    sp_desc.Position = UDim2.fromOffset(0, 90)
    sp_desc.TextTruncate = Enum.TextTruncate.AtEnd
    ui.sprout_info_lbl = sp_desc

    local istats = make_label(p_icons, "", 10, THEME.Text, Enum.Font.GothamBold)
    istats.Size = UDim2.new(1, 0, 0, 16)
    istats.Position = UDim2.fromOffset(0, 108)
    ui.icon_stats = istats

    -- Priority Filter Chips
    local pfbar = Instance.new("Frame")
    pfbar.Size = UDim2.new(1, 0, 0, 24)
    pfbar.Position = UDim2.fromOffset(0, 128)
    pfbar.BackgroundTransparency = 1
    pfbar.Parent = p_icons

    ui.pfilt_btns = {}
    local pfilters = {
        { id = "all",   label = "Wszystkie",        w = 0.23 },
        { id = "gold",  label = "Zlote (Priorytet)",w = 0.30 },
        { id = "green", label = "Zielone (Zbiera)", w = 0.27 },
        { id = "grey",  label = "Szare (Omija)",    w = 0.20 },
    }
    local px = 0
    for _, pf in ipairs(pfilters) do
        local fb = make_btn(pfbar, pf.label, THEME.CardAlt, THEME.Muted, 9)
        fb.Size = UDim2.new(pf.w, -4, 1, 0)
        fb.Position = UDim2.new(px, 0, 0, 0)
        px += pf.w
        ui.pfilt_btns[pf.id] = fb
        table.insert(conns, fb.MouseButton1Click:Connect(function()
            state.prio_filter = pf.id
            save_state()
            refresh_icon_grid()
        end))
    end

    -- Search + Preset Row
    local sbar = Instance.new("Frame")
    sbar.Size = UDim2.new(1, 0, 0, 26)
    sbar.Position = UDim2.fromOffset(0, 156)
    sbar.BackgroundTransparency = 1
    sbar.Parent = p_icons

    local sbox = Instance.new("TextBox")
    sbox.Size = UDim2.new(0.36, -4, 1, 0)
    sbox.BackgroundColor3 = THEME.CardAlt
    sbox.BorderSizePixel = 0
    sbox.Font = Enum.Font.Gotham
    sbox.TextSize = 10
    sbox.TextColor3 = THEME.Text
    sbox.PlaceholderText = "Szukaj dropu..."
    sbox.PlaceholderColor3 = THEME.Muted
    sbox.Text = state.icon_search or ""
    sbox.ClearTextOnFocus = false
    sbox.Parent = sbar
    add_corner(sbox, 5)
    add_stroke(sbox, THEME.Border, 1)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 7)
    pad.Parent = sbox

    local b_def = make_btn(sbar, "Auto Priorytety", Color3.fromRGB(68, 52, 18), THEME.Gold, 9)
    b_def.Size = UDim2.new(0.24, -4, 1, 0)
    b_def.Position = UDim2.new(0.36, 2, 0, 0)

    local b_grn = make_btn(sbar, "Zielone", Color3.fromRGB(22, 74, 46), THEME.Green, 9)
    b_grn.Size = UDim2.new(0.14, -4, 1, 0)
    b_grn.Position = UDim2.new(0.60, 2, 0, 0)

    local b_gld = make_btn(sbar, "Zlote", Color3.fromRGB(82, 62, 16), THEME.Gold, 9)
    b_gld.Size = UDim2.new(0.13, -4, 1, 0)
    b_gld.Position = UDim2.new(0.74, 2, 0, 0)

    local b_clr = make_btn(sbar, "Szare", Color3.fromRGB(50, 56, 68), THEME.Muted, 9)
    b_clr.Size = UDim2.new(0.13, 0, 1, 0)
    b_clr.Position = UDim2.new(0.87, 2, 0, 0)

    local iscroll = Instance.new("ScrollingFrame")
    iscroll.Size = UDim2.new(1, 0, 1, -188)
    iscroll.Position = UDim2.fromOffset(0, 188)
    iscroll.BackgroundColor3 = THEME.HeaderBot
    iscroll.BorderSizePixel = 0
    iscroll.CanvasSize = UDim2.fromOffset(0, 0)
    iscroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    iscroll.ScrollBarThickness = 5
    iscroll.Parent = p_icons
    add_corner(iscroll, 8)
    add_stroke(iscroll, THEME.Border, 1)
    ui.icon_scroll = iscroll

    local ip = Instance.new("UIPadding")
    ip.PaddingTop = UDim.new(0, 6)
    ip.PaddingBottom = UDim.new(0, 6)
    ip.PaddingLeft = UDim.new(0, 6)
    ip.Parent = iscroll

    local grid = Instance.new("UIGridLayout")
    grid.CellSize = UDim2.fromOffset(80, 80)
    grid.CellPadding = UDim2.fromOffset(5, 5)
    grid.SortOrder = Enum.SortOrder.LayoutOrder
    grid.Parent = iscroll

    table.insert(conns, sbox:GetPropertyChangedSignal("Text"):Connect(function()
        state.icon_search = sbox.Text
        save_state()
        refresh_icon_grid()
    end))
    table.insert(conns, b_def.MouseButton1Click:Connect(function()
        apply_priority_preset("defaults")
        save_state()
        refresh_icon_grid()
    end))
    table.insert(conns, b_grn.MouseButton1Click:Connect(function()
        apply_priority_preset("all_green")
        save_state()
        refresh_icon_grid()
    end))
    table.insert(conns, b_gld.MouseButton1Click:Connect(function()
        apply_priority_preset("all_gold")
        save_state()
        refresh_icon_grid()
    end))
    table.insert(conns, b_clr.MouseButton1Click:Connect(function()
        apply_priority_preset("all_grey")
        save_state()
        refresh_icon_grid()
    end))

    -- PAGE 3: USTAWIENIA (Scrollable for Touch & Extra FPS Controls)
    local p_set = Instance.new("ScrollingFrame")
    p_set.Size = UDim2.new(1, -20, 1, -18)
    p_set.Position = UDim2.fromOffset(10, 9)
    p_set.BackgroundTransparency = 1
    p_set.BorderSizePixel = 0
    p_set.CanvasSize = UDim2.fromOffset(0, 560)
    p_set.AutomaticCanvasSize = Enum.AutomaticSize.Y
    p_set.ScrollingDirection = Enum.ScrollingDirection.Y
    p_set.ScrollBarThickness = 5
    p_set.ScrollingEnabled = true
    p_set.Visible = false
    p_set.Parent = content
    ui.pages["settings"] = p_set

    local p_set_pad = Instance.new("UIPadding")
    p_set_pad.PaddingRight = UDim.new(0, 8)
    p_set_pad.PaddingBottom = UDim.new(0, 10)
    p_set_pad.Parent = p_set

    local function make_stepper(y, title_txt, dec_cb, inc_cb)
        local row = make_card(p_set, THEME.CardAlt)
        row.Size = UDim2.new(1, 0, 0, 42)
        row.Position = UDim2.fromOffset(0, y)
        local lbl = make_label(row, title_txt, 11, THEME.Text, Enum.Font.GothamMedium)
        lbl.Size = UDim2.new(1, -156, 1, 0)
        lbl.Position = UDim2.fromOffset(10, 0)
        local minus = make_btn(row, "-", THEME.BtnNeutral, THEME.Text, 13)
        minus.Size = UDim2.fromOffset(30, 26)
        minus.Position = UDim2.new(1, -144, 0.5, -13)
        local val_lbl = make_label(row, "-", 11, THEME.Cyan, Enum.Font.Code, Enum.TextXAlignment.Center)
        val_lbl.Size = UDim2.fromOffset(72, 26)
        val_lbl.Position = UDim2.new(1, -110, 0.5, -13)
        local plus = make_btn(row, "+", THEME.BtnNeutral, THEME.Text, 13)
        plus.Size = UDim2.fromOffset(30, 26)
        plus.Position = UDim2.new(1, -36, 0.5, -13)
        table.insert(conns, minus.MouseButton1Click:Connect(dec_cb))
        table.insert(conns, plus.MouseButton1Click:Connect(inc_cb))
        return val_lbl
    end

    ui.set_ws_val = make_stepper(0, "Predkosc biegu (WalkSpeed Lock)", function()
        state.walk_speed = math.clamp(state.walk_speed - 5, 20, 100)
        if state.speed_locked then apply_speed_lock(true, state.walk_speed) else save_state() end
        refresh_ui()
    end, function()
        state.walk_speed = math.clamp(state.walk_speed + 5, 20, 100)
        if state.speed_locked then apply_speed_lock(true, state.walk_speed) else save_state() end
        refresh_ui()
    end)

    ui.set_fs_val = make_stepper(48, "Predkosc lotu (Noclip Fly)", function()
        state.fly_speed = math.clamp(state.fly_speed - 5, 20, 60)
        save_state()
        refresh_ui()
    end, function()
        state.fly_speed = math.clamp(state.fly_speed + 5, 20, 60)
        save_state()
        refresh_ui()
    end)

    ui.set_qs_val = make_stepper(96, "Okno ciszy po spawnie dropow", function()
        state.quiet_sec = math.clamp(state.quiet_sec - 0.5, 1.5, 15)
        save_state()
        refresh_ui()
    end, function()
        state.quiet_sec = math.clamp(state.quiet_sec + 0.5, 1.5, 15)
        save_state()
        refresh_ui()
    end)

    ui.set_mw_val = make_stepper(144, "Max limit czekania na polu", function()
        state.max_wait_sec = math.clamp(state.max_wait_sec - 2, 8, 60)
        save_state()
        refresh_ui()
    end, function()
        state.max_wait_sec = math.clamp(state.max_wait_sec + 2, 8, 60)
        save_state()
        refresh_ui()
    end)

    ui.set_sc_val = make_stepper(192, "Skala Menu (Auto = Telefon / PC)", function()
        local cur = tonumber(state.ui_scale) or 0
        if cur <= 0 then
            state.ui_scale = math.clamp(math.floor(compute_effective_ui_scale(0) * 20 - 1) / 20, 0.50, 1.20)
        elseif cur <= 0.55 then
            state.ui_scale = 0
        else
            state.ui_scale = math.clamp(math.floor((cur - 0.05) * 20 + 0.5) / 20, 0.50, 1.20)
        end
        save_state()
        refresh_ui()
    end, function()
        local cur = tonumber(state.ui_scale) or 0
        if cur <= 0 then
            state.ui_scale = math.clamp(math.floor(compute_effective_ui_scale(0) * 20 + 1) / 20, 0.50, 1.20)
        elseif cur >= 1.15 then
            state.ui_scale = 0
        else
            state.ui_scale = math.clamp(math.floor((cur + 0.05) * 20 + 0.5) / 20, 0.50, 1.20)
        end
        save_state()
        refresh_ui()
    end)

    local set_potato_btn = make_btn(p_set, "Ultra Low FPS: ON", Color3.fromRGB(24, 96, 52), THEME.Text, 10)
    set_potato_btn.Size = UDim2.new(0.50, -3, 0, 34)
    set_potato_btn.Position = UDim2.fromOffset(0, 240)
    ui.set_potato_btn = set_potato_btn

    local set_others_btn = make_btn(p_set, "Ukryj Graczy: ON", Color3.fromRGB(48, 72, 112), THEME.Text, 10)
    set_others_btn.Size = UDim2.new(0.50, -3, 0, 34)
    set_others_btn.Position = UDim2.new(0.50, 3, 0, 240)
    ui.set_others_btn = set_others_btn

    local strip_now_btn = make_btn(p_set, "Wyczysc Mape Teraz (Max FPS)", Color3.fromRGB(28, 72, 86), THEME.Cyan, 10)
    strip_now_btn.Size = UDim2.new(0.50, -3, 0, 34)
    strip_now_btn.Position = UDim2.fromOffset(0, 280)

    local spd_tog = make_btn(p_set, "Speed 60 LOCK: OFF", THEME.BtnNeutral, THEME.Text, 10)
    spd_tog.Size = UDim2.new(0.50, -3, 0, 34)
    spd_tog.Position = UDim2.new(0.50, 3, 0, 280)
    ui.set_spd_tog = spd_tog

    local mode_btn = make_btn(p_set, "Tryb: SwitchServer (0 API)", Color3.fromRGB(26, 36, 52), THEME.Text, 10)
    mode_btn.Size = UDim2.new(0.50, -3, 0, 34)
    mode_btn.Position = UDim2.fromOffset(0, 320)
    ui.set_mode_btn = mode_btn

    local jump_btn = make_btn(p_set, "Skok po wyzsze tokeny: ON", THEME.GreenBg, THEME.Text, 10)
    jump_btn.Size = UDim2.new(0.50, -3, 0, 34)
    jump_btn.Position = UDim2.new(0.50, 3, 0, 320)
    ui.set_jump_btn = jump_btn

    local man_hive = make_btn(p_set, "Zajmij Ul", Color3.fromRGB(30, 88, 124), THEME.Text, 10)
    man_hive.Size = UDim2.new(0.25, -3, 0, 34)
    man_hive.Position = UDim2.fromOffset(0, 360)

    local man_spr = make_btn(p_set, "Sprinkler", Color3.fromRGB(26, 98, 98), THEME.Text, 10)
    man_spr.Size = UDim2.new(0.25, -3, 0, 34)
    man_spr.Position = UDim2.new(0.25, 1, 0, 360)

    local man_dig = make_btn(p_set, "Kop Palka (8s)", Color3.fromRGB(110, 82, 26), THEME.Text, 10)
    man_dig.Size = UDim2.new(0.25, -3, 0, 34)
    man_dig.Position = UDim2.new(0.50, 2, 0, 360)

    local man_col = make_btn(p_set, "Zbieraj (8s)", Color3.fromRGB(32, 112, 68), THEME.Text, 10)
    man_col.Size = UDim2.new(0.25, -2, 0, 34)
    man_col.Position = UDim2.new(0.75, 3, 0, 360)

    -- Discord Webhook Card
    local wh_card = make_card(p_set, THEME.CardAlt)
    wh_card.Size = UDim2.new(1, 0, 0, 86)
    wh_card.Position = UDim2.fromOffset(0, 402)

    local wh_lbl = make_label(wh_card, "WEBHOOK:", 10, THEME.Cyan, Enum.Font.GothamBold)
    wh_lbl.Size = UDim2.fromOffset(66, 24)
    wh_lbl.Position = UDim2.fromOffset(8, 7)

    local wh_tog = make_btn(wh_card, "Webhook: ON", THEME.GreenBg, THEME.Text, 9)
    wh_tog.Size = UDim2.fromOffset(76, 24)
    wh_tog.Position = UDim2.fromOffset(78, 7)
    ui.set_wh_tog = wh_tog

    local wh_mode = make_btn(wh_card, "Odswiezaj", Color3.fromRGB(26, 72, 92), THEME.Text, 9)
    wh_mode.Size = UDim2.fromOffset(82, 24)
    wh_mode.Position = UDim2.fromOffset(158, 7)
    ui.set_wh_mode = wh_mode

    local wh_reset = make_btn(wh_card, "Reset Sesji", Color3.fromRGB(84, 42, 46), THEME.Text, 9)
    wh_reset.Size = UDim2.fromOffset(80, 24)
    wh_reset.Position = UDim2.fromOffset(244, 7)

    local wh_test = make_btn(wh_card, "Test Webhook", Color3.fromRGB(48, 62, 118), THEME.Text, 9)
    wh_test.Size = UDim2.new(1, -336, 0, 24)
    wh_test.Position = UDim2.fromOffset(328, 7)

    local wh_box = Instance.new("TextBox")
    wh_box.Size = UDim2.new(1, -16, 0, 36)
    wh_box.Position = UDim2.fromOffset(8, 40)
    wh_box.BackgroundColor3 = THEME.Bg
    wh_box.BorderSizePixel = 0
    wh_box.Font = Enum.Font.Code
    wh_box.TextSize = 10
    wh_box.TextColor3 = THEME.Text
    wh_box.PlaceholderText = "https://discord.com/api/webhooks/..."
    wh_box.PlaceholderColor3 = THEME.Muted
    wh_box.TextXAlignment = Enum.TextXAlignment.Left
    wh_box.TextTruncate = Enum.TextTruncate.AtEnd
    wh_box.ClearTextOnFocus = false
    wh_box.Text = tostring(state.webhook_url or "")
    wh_box.Parent = wh_card
    add_corner(wh_box, 5)
    add_stroke(wh_box, THEME.Border, 1)
    local wh_pad = Instance.new("UIPadding")
    wh_pad.PaddingLeft = UDim.new(0, 8)
    wh_pad.PaddingRight = UDim.new(0, 8)
    wh_pad.Parent = wh_box
    ui.set_wh_box = wh_box

    local set_always_btn = make_btn(p_set, "Zawsze ON: AKTYWNE", Color3.fromRGB(26, 86, 62), THEME.Text, 10)
    set_always_btn.Size = UDim2.new(0.50, -3, 0, 34)
    set_always_btn.Position = UDim2.fromOffset(0, 496)
    add_stroke(set_always_btn, THEME.Border, 1)
    ui.set_always_btn = set_always_btn

    local set_beefarm_btn = make_btn(p_set, "Ruch+Pszczoly (przed popem): ON", Color3.fromRGB(26, 86, 62), THEME.Text, 9)
    set_beefarm_btn.Size = UDim2.new(0.50, -3, 0, 34)
    set_beefarm_btn.Position = UDim2.new(0.50, 3, 0, 496)
    add_stroke(set_beefarm_btn, THEME.Border, 1)
    ui.set_beefarm_btn = set_beefarm_btn

    local man_pill = make_btn(p_set, "Schowaj (Ikona)", Color3.fromRGB(28, 56, 86), THEME.Cyan, 10)
    man_pill.Size = UDim2.new(0.32, -3, 0, 34)
    man_pill.Position = UDim2.fromOffset(0, 536)

    local man_reset = make_btn(p_set, "Przywroc Domyslne", Color3.fromRGB(76, 48, 32), THEME.Text, 10)
    man_reset.Size = UDim2.new(0.36, -4, 0, 34)
    man_reset.Position = UDim2.new(0.32, 2, 0, 536)

    local man_unload = make_btn(p_set, "Wylacz Skrypt", Color3.fromRGB(98, 30, 34), THEME.Text, 10)
    man_unload.Size = UDim2.new(0.32, -2, 0, 34)
    man_unload.Position = UDim2.new(0.68, 2, 0, 536)

    table.insert(conns, set_always_btn.MouseButton1Click:Connect(function()
        state.always_on = not state.always_on
        if state.always_on then
            state.hunt_active = true
            set_status("Zawsze ON: Wlaczone (nie wygasnie po smierci)", THEME.Green)
        else
            set_status("Zawsze ON: Wylaczone (pojedynczy STOP zatrzyma)", THEME.Amber)
        end
        save_state()
        refresh_ui()
    end))
    table.insert(conns, set_beefarm_btn.MouseButton1Click:Connect(function()
        state.auto_bee_farm = not state.auto_bee_farm
        if not state.auto_bee_farm then
            stop_prepop_farm()
            set_status("Ruch + tokeny pszczol (przed popem): OFF", THEME.Amber)
        else
            if watched_sprout and not pop_state.active and not state.running and not fly_state.active and rt.arrived_inst == watched_sprout.instance then
                start_prepop_farm(watched_sprout)
            end
            set_status("Ruch + tokeny pszczol (przed popem): ON", THEME.Green)
        end
        save_state()
        refresh_ui()
    end))

    table.insert(conns, set_potato_btn.MouseButton1Click:Connect(function()
        apply_ultra_low_quality(not state.ultra_low)
        set_status(state.ultra_low and "Ultra Low FPS wlaczone (mniej crashy)" or "Ultra Low wylaczone (pelna jakosc po skoku)", THEME.Cyan)
        refresh_ui()
    end))
    table.insert(conns, set_others_btn.MouseButton1Click:Connect(function()
        apply_hide_others(not state.hide_others)
        set_status(state.hide_others and "Ukryto innych graczy (+FPS)" or "Inni gracze widoczni", THEME.Cyan)
        refresh_ui()
    end))
    table.insert(conns, strip_now_btn.MouseButton1Click:Connect(function()
        if not state.ultra_low then
            apply_ultra_low_quality(true)
        else
            strip_world_now(true)
        end
        set_status("Czyszcze mape w trybie Ultra Low...", THEME.Green)
        refresh_ui()
    end))
    table.insert(conns, man_pill.MouseButton1Click:Connect(function()
        state.ui_hidden = true
        save_state()
        refresh_ui()
    end))
    table.insert(conns, man_unload.MouseButton1Click:Connect(function()
        if env.__sprout_hopper then env.__sprout_hopper.unload() end
    end))

    table.insert(conns, wh_tog.MouseButton1Click:Connect(function()
        state.webhook_enabled = not state.webhook_enabled
        save_state()
        refresh_ui()
    end))
    table.insert(conns, wh_mode.MouseButton1Click:Connect(function()
        state.webhook_edit_mode = not state.webhook_edit_mode
        save_state()
        refresh_ui()
    end))
    table.insert(conns, wh_reset.MouseButton1Click:Connect(function()
        state.session_stats = default_session_stats()
        state.webhook_msg_id = nil
        save_state()
        set_status("Zresetowano sesje webhooka (od zera)", THEME.Cyan)
        refresh_ui()
    end))
    table.insert(conns, wh_test.MouseButton1Click:Connect(function()
        state.webhook_url = wh_box.Text:gsub("^%s*(.-)%s*$", "%1")
        save_state()
        task.spawn(function()
            local inv_now = snapshot_inventory()
            local ok_w, info_w = send_sprout_report({
                is_test       = true,
                field         = "Test Studio Pro",
                tier          = "Test Raport",
                tier_color    = THEME.Cyan,
                inv_before    = inv_now,
                inv_after     = inv_now,
                tok_counts    = { ["Royal Jelly"] = 3, ["Glitter"] = 1, ["Strawberry"] = 5 },
                total_tok     = 9,
                gold_tok      = 4,
                spawned_drops = 9,
                duration_sec  = 4,
            })
            set_status(ok_w and ("Webhook wyslany OK (" .. tostring(info_w) .. ")") or ("Blad Webhooka: " .. tostring(info_w)),
                ok_w and THEME.Green or THEME.Red)
            refresh_ui()
        end)
    end))
    table.insert(conns, wh_box.FocusLost:Connect(function()
        state.webhook_url = wh_box.Text:gsub("^%s*(.-)%s*$", "%1")
        save_state()
        refresh_ui()
    end))

    table.insert(conns, spd_tog.MouseButton1Click:Connect(function()
        apply_speed_lock(not state.speed_locked, state.walk_speed)
        refresh_ui()
    end))
    table.insert(conns, mode_btn.MouseButton1Click:Connect(function()
        if state.hop_mode == "native" then
            state.hop_mode = "cache"
        elseif has_native_switch() then
            state.hop_mode = "native"
        end
        save_state()
        refresh_ui()
    end))
    table.insert(conns, jump_btn.MouseButton1Click:Connect(function()
        state.auto_jump = not state.auto_jump
        save_state()
        refresh_ui()
    end))
    table.insert(conns, man_hive.MouseButton1Click:Connect(function()
        task.spawn(ensure_hive_claimed)
    end))
    table.insert(conns, man_spr.MouseButton1Click:Connect(function()
        task.spawn(function()
            local ok_s, info_s = deploy_sprinkler()
            set_status(ok_s and ("Postawiono: " .. tostring(info_s)) or ("Sprinkler: " .. tostring(info_s)),
                ok_s and THEME.Green or THEME.Amber)
            refresh_ui()
        end)
    end))
    table.insert(conns, man_dig.MouseButton1Click:Connect(function()
        start_dig_loop(nil, 8)
        set_status("Test kopania palka (8s) -> " .. tostring(dig_state.tool), THEME.Gold)
        refresh_ui()
    end))
    table.insert(conns, man_col.MouseButton1Click:Connect(function()
        task.spawn(function() run_manual_collect_on_current_field(8) end)
    end))
    table.insert(conns, man_reset.MouseButton1Click:Connect(function()
        state.fly_speed = CONFIG.DefaultFlySpeed
        state.walk_speed = CONFIG.DefaultWalkSpeed
        state.quiet_sec = CONFIG.DefaultQuietSec
        state.max_wait_sec = CONFIG.DefaultMaxWaitSec
        state.auto_hive = true
        state.auto_fly = true
        state.auto_speed60 = true
        state.auto_sprinkler = true
        state.auto_dig = true
        state.auto_bee_farm = true
        state.auto_collect = true
        state.auto_jump = true
        state.auto_next = true
        state.esp_enabled = true
        state.ultra_low = true
        state.hide_others = true
        state.always_on = true
        state.hunt_active = true
        state.ui_scale = 0
        state.ui_hidden = false
        state.webhook_enabled = true
        state.webhook_edit_mode = true
        state.webhook_url = CONFIG.DefaultWebhookUrl
        state.webhook_msg_id = nil
        state.session_stats = default_session_stats()
        state.hunt_filters = default_hunt_filters()
        apply_priority_preset("defaults")
        apply_ultra_low_quality(true, false)
        apply_hide_others(true, false)
        save_state()
        if next(ui_icon_tiles) ~= nil then refresh_icon_grid() end
        refresh_ui()
    end))

    -- PAGE 4: SERWER & LOGI
    local p_logs = new_page("logs")
    local srv_card = make_card(p_logs, THEME.CardAlt)
    srv_card.Size = UDim2.new(1, 0, 0, 66)
    local srv_info = make_label(srv_card, "", 10, THEME.Text, Enum.Font.Code)
    srv_info.Size = UDim2.new(1, -16, 1, -8)
    srv_info.Position = UDim2.fromOffset(8, 4)
    srv_info.TextWrapped = true
    ui.srv_info = srv_info

    local copy_btn = make_btn(p_logs, "Kopiuj JobId", THEME.BtnNeutral, THEME.Text, 10)
    copy_btn.Size = UDim2.new(0.50, -4, 0, 28)
    copy_btn.Position = UDim2.fromOffset(0, 72)

    local clr_btn = make_btn(p_logs, "Wyczysc Logi", THEME.BtnNeutral, THEME.Text, 10)
    clr_btn.Size = UDim2.new(0.50, -4, 0, 28)
    clr_btn.Position = UDim2.new(0.50, 4, 0, 72)

    local lscroll = Instance.new("ScrollingFrame")
    lscroll.Size = UDim2.new(1, 0, 1, -108)
    lscroll.Position = UDim2.fromOffset(0, 106)
    lscroll.BackgroundColor3 = THEME.HeaderBot
    lscroll.BorderSizePixel = 0
    lscroll.CanvasSize = UDim2.fromOffset(0, 0)
    lscroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    lscroll.ScrollBarThickness = 5
    lscroll.Parent = p_logs
    add_corner(lscroll, 8)
    add_stroke(lscroll, THEME.Border, 1)

    local log_lbl = make_label(lscroll, "(brak wpisow)", 10, THEME.Muted, Enum.Font.Code)
    log_lbl.Size = UDim2.new(1, -14, 0, 0)
    log_lbl.Position = UDim2.fromOffset(7, 6)
    log_lbl.AutomaticSize = Enum.AutomaticSize.Y
    log_lbl.TextWrapped = true
    log_lbl.TextYAlignment = Enum.TextYAlignment.Top
    ui.log_lbl = log_lbl

    table.insert(conns, copy_btn.MouseButton1Click:Connect(function()
        if copy_fn then
            pcall(copy_fn, tostring(game.JobId))
            add_log("Skopiowano JobId: " .. tostring(game.JobId))
            refresh_ui()
        end
    end))
    table.insert(conns, clr_btn.MouseButton1Click:Connect(function()
        state.logs = {}
        save_state()
        refresh_ui()
    end))

    -- Global HUD Interactions
    table.insert(conns, side_potato_btn.MouseButton1Click:Connect(function()
        apply_ultra_low_quality(not state.ultra_low)
        set_status(state.ultra_low and "Ultra Low FPS wlaczone (Max FPS / Anti-Crash)" or "Ultra Low wylaczone", THEME.Cyan)
        refresh_ui()
    end))
    table.insert(conns, hide_btn.MouseButton1Click:Connect(function()
        state.ui_hidden = true
        save_state()
        refresh_ui()
    end))
    table.insert(conns, col_btn.MouseButton1Click:Connect(function()
        state.collapsed = not state.collapsed
        col_btn.Text = state.collapsed and "+" or "-"
        save_state()
        refresh_ui()
    end))
    table.insert(conns, close_btn.MouseButton1Click:Connect(function()
        local now_t = os.clock()
        if now_t < unload_confirm_until then
            if env.__sprout_hopper then env.__sprout_hopper.unload() end
        else
            unload_confirm_until = now_t + 2.6
            set_status("Kliknij [?] jeszcze raz aby wylaczyc skrypt", THEME.Amber, true)
            refresh_ui()
        end
    end))
    table.insert(conns, side_start_btn.MouseButton1Click:Connect(function()
        request_toggle_hunt()
    end))
    table.insert(conns, main_start_btn.MouseButton1Click:Connect(function()
        request_toggle_hunt()
    end))
    table.insert(conns, ui.tog_hive.MouseButton1Click:Connect(function()
        state.auto_hive = not state.auto_hive
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_fly.MouseButton1Click:Connect(function()
        state.auto_fly = not state.auto_fly
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_spd.MouseButton1Click:Connect(function()
        apply_speed_lock(not state.speed_locked, state.walk_speed)
        refresh_ui()
    end))
    table.insert(conns, ui.tog_spr.MouseButton1Click:Connect(function()
        state.auto_sprinkler = not state.auto_sprinkler
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_dig.MouseButton1Click:Connect(function()
        state.auto_dig = not state.auto_dig
        if not state.auto_dig then
            stop_dig_loop()
        elseif not state.running and not fly_state.active and (watched_sprout or pop_state.active) then
            start_dig_loop(pop_state.field or (watched_sprout and watched_sprout.field))
        end
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_jump.MouseButton1Click:Connect(function()
        state.auto_jump = not state.auto_jump
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_col.MouseButton1Click:Connect(function()
        state.auto_collect = not state.auto_collect
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_next.MouseButton1Click:Connect(function()
        state.auto_next = not state.auto_next
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_esp.MouseButton1Click:Connect(function()
        state.esp_enabled = not state.esp_enabled
        for _, item in ipairs(inspect_sprouts()) do
            sync_highlight_marker(item, state.esp_enabled)
        end
        save_state()
        refresh_ui()
    end))
    table.insert(conns, ui.tog_potato.MouseButton1Click:Connect(function()
        apply_ultra_low_quality(not state.ultra_low)
        set_status(state.ultra_low and "Ultra Low FPS wlaczone (Max FPS / Anti-Crash)" or "Ultra Low wylaczone", THEME.Cyan)
        refresh_ui()
    end))
    table.insert(conns, ui.tog_others.MouseButton1Click:Connect(function()
        apply_hide_others(not state.hide_others)
        set_status(state.hide_others and "Ukryto innych graczy (+FPS)" or "Inni gracze widoczni", THEME.Cyan)
        refresh_ui()
    end))
    table.insert(conns, ui.tog_mode.MouseButton1Click:Connect(function()
        if state.hop_mode == "native" then
            state.hop_mode = "cache"
        elseif has_native_switch() then
            state.hop_mode = "native"
        end
        save_state()
        refresh_ui()
    end))
    table.insert(conns, main_act_btn.MouseButton1Click:Connect(function()
        if fly_state.active then
            stop_fly("Przerwano lot przez uzytkownika")
            return
        end
        if pop_state.active then
            stop_pop_watch("Pominieto zbieranie -> szukam")
            start_loop()
            return
        end
        local live = inspect_sprouts()
        if #live > 0 then
            watched_sprout = watched_sprout or make_field_snapshot(live[1].field, live[1].pos, live[1].instance)
            task.spawn(function()
                if state.auto_hive then ensure_hive_claimed() end
                fly_to_sprout(live[1])
            end)
        elseif get_owned_hive_id() == nil then
            task.spawn(ensure_hive_claimed)
        else
            task.spawn(function() run_manual_collect_on_current_field(8) end)
        end
    end))
end

local function unload()
    rt.unloaded = true
    search_token += 1
    potato_token += 1
    hop_in_flight = false
    stop_prepop_farm()
    stop_dig_loop()
    stop_pop_watch()
    stop_fly()
    disconnect_speed_watchers()
    if potato_desc_conn then pcall(function() potato_desc_conn:Disconnect() end) potato_desc_conn = nil end
    disconnect_hide_others_watchers()
    if state.hide_others then
        pcall(apply_hide_others, false, false)
    end
    for _, item in ipairs(inspect_sprouts()) do
        pcall(sync_highlight_marker, item, false)
    end
    watched_sprout = nil
    handling_sprout_inst = nil
    rt.arrived_inst = nil
    sprout_session = nil
    state.running = false
    save_state()
    if reveal_conn then pcall(function() reveal_conn:Disconnect() end) reveal_conn = nil end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    conns = {}
    if gui_root then pcall(function() gui_root:Destroy() end) gui_root = nil end
    ui = {}
    table.clear(ui_icon_tiles)
    table.clear(ui_sprout_btns)
    if env.__sprout_hopper then env.__sprout_hopper = nil end
    if env.__sprout_studio then env.__sprout_studio = nil end
    print("[sprout_studio_pro] unloaded")
end

-- Boot Sequence (protected startup so mobile emulators never fail silently)
if not game:IsLoaded() then
    pcall(function()
        local t0 = os.clock()
        while not game:IsLoaded() and (os.clock() - t0) < 12 do
            task.wait(0.1)
        end
    end)
end

local boot_ok, boot_err = xpcall(function()
    load_state()
    do
        local lc = get_local_collect()
        if lc and type(lc.GetCollectorType) == "function" then
            local okt, tn = pcall(lc.GetCollectorType)
            if okt and tn and tostring(tn) ~= "" then dig_state.tool = tostring(tn) end
        end
    end
    build_sprout_loot_catalog()
    build_ui()
    task.defer(populate_icon_tiles)
    notify("Sprout Studio Pro v5", state.ui_hidden and "Menu zminimalizowane (ikona SPROUT)" or "Zaladowano! Menu widoczne.", 4)
end, function(err)
    return (debug and debug.traceback) and debug.traceback(tostring(err), 2) or tostring(err)
end)

if not boot_ok then
    warn("[sprout_studio_pro] Boot error: " .. tostring(boot_err))
    notify("Sprout Studio Blad", tostring(boot_err):sub(1, 140), 10)
    return { loaded = false, error = tostring(boot_err) }
end

if state.ultra_low then
    apply_ultra_low_quality(true, false)
end
if state.hide_others then
    apply_hide_others(true, false)
end

-- Live FPS Counter + Responsive Viewport Listener + Pre-Teleport Teardown Safety
table.insert(conns, RunService.RenderStepped:Connect(function()
    fps_frames += 1
    local now_t = os.clock()
    local dt = now_t - fps_clock_t
    if dt >= 0.5 then
        live_fps = math.max(1, math.round(fps_frames / dt))
        fps_frames = 0
        fps_clock_t = now_t
    end
end))
do
    local cam = workspace.CurrentCamera
    if cam then
        table.insert(conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            if apply_responsive_layout then pcall(apply_responsive_layout) end
        end))
    end
    local lp = Players.LocalPlayer
    if lp and lp.OnTeleport then
        table.insert(conns, lp.OnTeleport:Connect(function(tp_state)
            if tp_state == Enum.TeleportState.Started or tp_state == Enum.TeleportState.InProgress then
                potato_token += 1
                if potato_desc_conn then
                    pcall(function() potato_desc_conn:Disconnect() end)
                    potato_desc_conn = nil
                end
            elseif tp_state == Enum.TeleportState.Failed and state.ultra_low and not potato_desc_conn then
                apply_ultra_low_quality(true, false)
            end
        end))
    end
    if lp then
        table.insert(conns, lp.CharacterAdded:Connect(function(new_char)
            task.spawn(function()
                local hum = new_char:WaitForChild("Humanoid", 8)
                local hrp = new_char:WaitForChild("HumanoidRootPart", 8)
                if rt.unloaded or not (hum and hrp) then return end
                task.wait(0.35)
                if rt.unloaded or state.running or hop_in_flight or fly_state.active or rt.engage_busy then return end
                if pop_state.active and pop_state.snap and pop_state.snap.pos and state.auto_fly then
                    if (hrp.Position - pop_state.snap.pos).Magnitude > 75 then
                        fly_to_position(pop_state.snap.pos, pop_state.snap.field, nil, CONFIG.FlyTargetHeight)
                    end
                    if state.auto_dig and pop_state.active and not dig_state.active then
                        start_dig_loop(pop_state.snap.field)
                    end
                    return
                end
                if watched_sprout and watched_sprout.instance and watched_sprout.instance.Parent and state.auto_fly then
                    local live_p = get_pos(watched_sprout.instance) or watched_sprout.pos
                    if live_p and (hrp.Position - live_p).Magnitude > 75 then
                        set_status("Respawn po smierci -> wracam na Sprout (" .. tostring(watched_sprout.field) .. ")", THEME.Cyan)
                        local ok_r = fly_to_position(live_p, watched_sprout.field, watched_sprout.instance, CONFIG.FlyTargetHeight)
                        if ok_r and watched_sprout then
                            rt.arrived_inst = watched_sprout.instance
                            on_arrived_at_sprout_field(watched_sprout.field)
                        end
                    end
                end
            end)
        end))
    end
end

if state.speed_locked then
    apply_speed_lock(true, state.walk_speed)
end

-- UI Refresh + Self-Heal + Always-ON Death/Stall Watchdog
task.spawn(function()
    while not rt.unloaded do
        if (not gui_root or not gui_root.Parent) and not rt.rebuilding_ui then
            rt.rebuilding_ui = true
            pcall(build_ui)
            task.defer(populate_icon_tiles)
            rt.rebuilding_ui = false
        end
        pcall(refresh_ui)

        local now_w = os.clock()
        if (now_w - (rt.last_watchdog_t or 0)) >= 1.4 then
            rt.last_watchdog_t = now_w
            if (state.hunt_active or state.always_on)
                and (not state.running)
                and (not hop_in_flight)
                and (not fly_state.active)
                and (not pop_state.active)
                and (not hive_state.claiming)
                and (not rt.engage_busy)
            then
                local live_m = inspect_matching_sprouts()
                if #live_m == 0 then
                    watched_sprout = nil
                    handling_sprout_inst = nil
                    rt.arrived_inst = nil
                    set_status("Zawsze ON: wznawiam szukanie serwerow...", THEME.Blue)
                    start_loop()
                else
                    local lp_w = Players.LocalPlayer
                    local char_w = lp_w and lp_w.Character
                    local hrp_w = char_w and char_w:FindFirstChild("HumanoidRootPart")
                    local hum_w = char_w and char_w:FindFirstChildOfClass("Humanoid")
                    local first_m = live_m[1]
                    local on_field_w = (watched_sprout and hrp_w and is_pos_in_field(hrp_w.Position, watched_sprout))
                        or (hrp_w and first_m.pos and (hrp_w.Position - first_m.pos).Magnitude <= 95)
                    local far_or_unarrived = (rt.arrived_inst ~= first_m.instance) or (not on_field_w)
                    if state.auto_fly and char_w and hrp_w and hum_w and hum_w.Health > 0 and far_or_unarrived then
                        handling_sprout_inst = nil
                        handle_found(live_m)
                    elseif (not far_or_unarrived) and char_w and hrp_w and hum_w and hum_w.Health > 0 then
                        if not watched_sprout or watched_sprout.instance ~= first_m.instance then
                            watched_sprout = make_field_snapshot(first_m.field, first_m.pos, first_m.instance)
                        end
                        if state.auto_dig and not dig_state.active then
                            start_dig_loop(first_m.field)
                        end
                        if state.auto_bee_farm and not rt.farm_active then
                            start_prepop_farm(watched_sprout)
                        end
                    end
                end
            end
        end
        task.wait(CONFIG.UiRefreshIntervalSec)
    end
end)

table.insert(conns, TeleportService.TeleportInitFailed:Connect(function(_, result, err_msg)
    if not hop_in_flight then return end
    hop_in_flight = false
    if current_target_job then
        record_recent(current_target_job)
        save_state()
    end
    local rname = tostring(result and result.Name or err_msg or "Failed")
    if state.hop_mode == "native" then
        native_fails += 1
        if native_fails >= 2 then
            state.hop_mode = "cache"
            save_state()
            set_status("Natywny Switch odrzucony (" .. rname .. ") -> Cache API", THEME.Amber)
            refresh_ui()
            return
        end
    end
    set_status("Teleport odrzucony (" .. rname .. ") - ponawiam...", THEME.Amber)
    refresh_ui()
end))

table.insert(conns, UserInputService.InputBegan:Connect(function(inp, processed)
    if processed then return end
    if inp.KeyCode == CONFIG.ToggleKey then
        request_toggle_hunt()
    end
end))

task.spawn(function()
    local sprouts_folder = workspace:FindFirstChild("Sprouts") or workspace:WaitForChild("Sprouts", 15)
    if sprouts_folder and gui_root then
        table.insert(conns, sprouts_folder.ChildAdded:Connect(function()
            task.defer(function()
                local now_found = inspect_matching_sprouts()
                if #now_found > 0 then
                    handle_found(now_found)
                end
            end)
        end))
        table.insert(conns, sprouts_folder.ChildRemoved:Connect(function()
            task.defer(on_sprout_removed)
        end))
    end
end)

local api = {
    start           = start_loop,
    stop            = stop_loop,
    unload          = unload,
    scan            = inspect_sprouts,
    scan_matched    = inspect_matching_sprouts,
    set_hunt_filter = function(id, val)
        if not state.hunt_filters then state.hunt_filters = default_hunt_filters() end
        state.hunt_filters[tostring(id)] = val == true
        save_state()
        if refresh_ui then pcall(refresh_ui) end
    end,
    set_hunt_preset = function(mode)
        apply_hunt_preset(mode)
        if refresh_ui then pcall(refresh_ui) end
    end,
    save            = save_state,
    send_webhook    = function(report)
        local inv = snapshot_inventory()
        return send_sprout_report(report or {
            is_test = true, field = "Test API", tier = "Test Webhook", tier_color = THEME.Cyan,
            inv_before = inv, inv_after = inv, tok_counts = { ["Glitter"] = 1, ["Ticket"] = 2, ["Treat"] = 5 },
            total_tok = 8, gold_tok = 3, spawned_drops = 8, duration_sec = 3,
        })
    end,
    set_webhook     = function(url, en, edit_mode)
        if type(url) == "string" then state.webhook_url = url end
        if en ~= nil then state.webhook_enabled = en == true end
        if edit_mode ~= nil then state.webhook_edit_mode = edit_mode == true end
        save_state()
        if refresh_ui then pcall(refresh_ui) end
    end,
    reset_session   = function()
        state.session_stats = default_session_stats()
        state.webhook_msg_id = nil
        save_state()
        if refresh_ui then pcall(refresh_ui) end
    end,
    claim_hive      = ensure_hive_claimed,
    has_hive        = function() return get_owned_hive_id() ~= nil end,
    fly             = function() local s = inspect_sprouts(); return #s > 0 and fly_to_sprout(s[1]) or false end,
    fly_pos         = fly_to_position,
    stop_fly        = stop_fly,
    set_speed_lock  = apply_speed_lock,
    place_sprinkler = deploy_sprinkler,
    dig_now         = function(dur) return start_dig_loop(nil, dur or 8) end,
    stop_dig        = stop_dig_loop,
    dig_state       = dig_state,
    collect_now     = run_manual_collect_on_current_field,
    set_auto_dig    = function(v) state.auto_dig = v == true; if not state.auto_dig then stop_dig_loop() end; save_state(); if refresh_ui then pcall(refresh_ui) end end,
    set_auto_bee_farm = function(v) state.auto_bee_farm = v == true; if not state.auto_bee_farm then stop_prepop_farm() elseif watched_sprout and not pop_state.active then start_prepop_farm(watched_sprout) end; save_state(); if refresh_ui then pcall(refresh_ui) end end,
    set_auto_jump   = function(v) state.auto_jump = v == true; save_state(); if refresh_ui then pcall(refresh_ui) end end,
    stop_pop_watch  = stop_pop_watch,
    queue_reload    = queue_reload_script,
    switch_server   = invoke_native_switch,
    set_always_on   = function(v) state.always_on = v == true; if state.always_on then state.hunt_active = true end; save_state(); if refresh_ui then pcall(refresh_ui) end end,
    toggle_hunt     = request_toggle_hunt,
    is_hunting      = function() return state.running or state.hunt_active end,
    set_ultra_low   = function(v) apply_ultra_low_quality(v == true); if refresh_ui then pcall(refresh_ui) end end,
    set_hide_others = function(v) apply_hide_others(v == true); if refresh_ui then pcall(refresh_ui) end end,
    strip_now       = function() strip_world_now(true) end,
    set_ui_scale    = function(sc) state.ui_scale = (tonumber(sc) or 0); save_state(); if refresh_ui then pcall(refresh_ui) end end,
    toggle_hidden   = function(v) state.ui_hidden = (v ~= nil) and (v == true) or (not state.ui_hidden); save_state(); if refresh_ui then pcall(refresh_ui) end end,
    get_fps         = function() return live_fps end,
    catalog_count   = function() return #sprout_catalog end,
    get_sprout_list = get_ordered_items_for_sprout,
    set_icon_prio   = function(id_or_key, prio_val)
        local p = math.clamp(math.floor(tonumber(prio_val) or 0), 0, 2)
        if not state.icon_priorities then state.icon_priorities = {} end
        local byk = catalog_by_key[tostring(id_or_key)]
        local tid = byk and byk.id or tostring(id_or_key)
        state.icon_priorities[tid] = p
        save_state()
        if next(ui_icon_tiles) ~= nil then refresh_icon_grid() end
    end,
    select_sprout   = function(sid)
        state.selected_sprout = tostring(sid or "all")
        save_state()
        refresh_icon_grid()
    end,
    state           = state,
}
env.__sprout_hopper = api
env.__sprout_studio = api

local initial_found, initial_all = inspect_matching_sprouts()
if #initial_found > 0 then
    if state.always_on then state.hunt_active = true end
    handle_found(initial_found)
elseif state.running or state.hunt_active or state.always_on then
    state.running = false
    state.hunt_active = true
    if #initial_all > 0 then
        set_status("Pominieto Sprout [" .. tostring(initial_all[1].tier) .. "] (filtr) - szukam...", THEME.Amber)
    else
        set_status("Zawsze ON: szukam Sproutow...", THEME.Blue)
    end
    refresh_ui()
    start_loop()
else
    if state.auto_hive and get_owned_hive_id() == nil then
        task.spawn(ensure_hive_claimed)
    end
    set_status("Gotowy (" .. (state.hop_mode == "native" and "Natywny 0 API" or "Cache API") .. ") | Sprout dropy: " .. tostring(#sprout_catalog), THEME.Muted, true)
    refresh_ui()
end

return {
    loaded         = true,
    version        = 5,
    studio         = "OrionBssSproutStudioPro",
    file           = CONFIG.ScriptFile,
    mobile_ready   = true,
    is_touch       = is_mobile_device(),
    ultra_low      = state.ultra_low,
    hide_others    = state.hide_others,
    hop_mode       = state.hop_mode,
    native_switch  = has_native_switch(),
    drops_loaded   = #sprout_catalog,
    has_hive       = get_owned_hive_id() ~= nil,
    sprouts_here   = #initial_found,
    resumed        = state.running,
    queue_tp_ready = type(queue_tp) == "function",
}
