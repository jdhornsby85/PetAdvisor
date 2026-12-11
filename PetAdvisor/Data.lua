-- Pet data for WoW Forever (build 1.60.1), gathered December 2026 from fan sites:
-- bindonforever.com, warcrafttavern.com/forever, wowhandbook.com, playfulls.com, lfcarry.com.
-- None of it is from Blizzard. If something is wrong in game, fix it here.
local _, ns = ...

-- Pet level at which each rank becomes learnable.
local BITE_CLAW = { 1, 8, 16, 24, 32, 40, 48, 56 }
local DASH_DIVE = { 30, 40, 50 }             -- one tester could not teach rank 1 until 32
local NEW_FAMILY = { 12, 24, 36, 48, 60 }    -- the Forever family abilities (Swipe, Web, Mine! ...)

ns.abilities = {
  Bite  = { ranks = BITE_CLAW, how = "Learn from a tamed beast that knows it.", what = "Strong bite, 10 sec cooldown." },
  Claw  = { ranks = BITE_CLAW, how = "Learn from a tamed beast that knows it.", what = "Claw attack; spam it while you have Focus." },
  Dash  = { ranks = DASH_DIVE, how = "Learn from a tamed beast that knows it.", what = "Run speed +40/60/80% for 15 sec." },
  Dive  = { ranks = DASH_DIVE, how = "Learn from a tamed beast that knows it.", what = "Flying speed boost, like Dash." },
  Growl = { ranks = { 1, 10, 20, 30, 40, 50, 60 }, how = "Pet Trainer.", what = "Taunt. Turn it off in groups unless your pet tanks." },

  ["Sonic Blast"]       = { ranks = NEW_FAMILY, what = "Nature damage and enemy spells cast 30% slower for 20 sec. 60 sec cooldown." },
  Swipe                 = { ranks = NEW_FAMILY, what = "Hits up to 3 enemies. Only autocasts with more than one target." },
  ["Mine!"]             = { ranks = NEW_FAMILY, what = "Damage and a 3 sec disarm. 90 sec cooldown." },
  Charge                = { ranks = { 1, 12, 24, 36, 48, 60 }, what = "Charges in, roots 1 sec, next hit stronger." },
  ["Demoralizing Screech"] = { ranks = { 8, 24, 48, 56 }, what = "Damage and lowers nearby enemies' melee attack power." },
  Prowl                 = { ranks = { 30, 40, 50 }, what = "Stealth; the first attack from it hits 20/35/50% harder." },
  Pinch                 = { ranks = NEW_FAMILY, what = "Damage and 50% slow for 9 sec." },
  Dismember             = { ranks = NEW_FAMILY, what = "Damage and 25% less healing received for 6 sec. 15 sec cooldown." },
  ["Trickster's Dance"] = { ranks = { 20 }, what = "+50% dodge and 30% faster attacks for 12 sec. 3 min cooldown." },
  Thunderstomp          = { ranks = { 30, 40, 50 }, what = "Nature damage around the pet with lots of threat. Great for holding several mobs." },
  ["Tendon Rip"]        = { ranks = NEW_FAMILY, what = "Bleed and 50% slow for 9 sec." },
  ["Savage Rend"]       = { ranks = NEW_FAMILY, what = "Big bleed over 18 sec." },
  ["Scorpid Poison"]    = { ranks = { 8, 24, 40, 56 }, what = "Stacking poison." },
  Web                   = { ranks = NEW_FAMILY, what = "Roots the target and deals Nature damage over 4 sec." },
  ["Dust Cloud"]        = { ranks = NEW_FAMILY, what = "Lowers the target's armor for 30 sec. Does not stack with Faerie Fire." },
  ["Shell Shield"]      = { ranks = { 20 }, what = "Takes much less damage for 12 sec (reported to slow its attacks)." },
  ["Lightning Breath"]  = { ranks = { 1, 12, 24, 36, 48, 60 }, what = "Ranged Nature damage that ignores armor." },
  ["Furious Howl"]      = { ranks = { 10, 24, 40, 56 }, what = "Melee attack power for you and party members within 15 yd." },
}

-- Names the game might use for the same ability.
ns.abilityAlias = { Screech = "Demoralizing Screech" }

-- special = the family's own ability; learns = shared abilities it can be taught.
ns.families = {
  Bat              = { special = "Sonic Blast",       learns = { "Bite", "Dive" },          diet = "Fruit, Fungus",  icon = "Ability_Hunter_Pet_Bat" },
  Bear             = { special = "Swipe",             learns = { "Bite", "Claw", "Dash" },  diet = "Anything",       icon = "Ability_Hunter_Pet_Bear" },
  ["Bird of Prey"] = { special = "Mine!",             learns = { "Claw", "Dive" },          diet = "Meat",           icon = "Ability_Hunter_Pet_Owl" },
  Boar             = { special = "Charge",            learns = { "Bite", "Dash" },          diet = "Anything",       icon = "Ability_Hunter_Pet_Boar" },
  ["Carrion Bird"] = { special = "Demoralizing Screech", learns = { "Bite", "Claw", "Dive" }, diet = "Fish, Meat",   icon = "Ability_Hunter_Pet_Vulture" },
  Cat              = { special = "Prowl",             learns = { "Bite", "Claw", "Dash" },  diet = "Fish, Meat",     icon = "Ability_Hunter_Pet_Cat" },
  Crab             = { special = "Pinch",             learns = { "Claw", "Dash" },          diet = "Bread, Fish, Fruit, Fungus", icon = "Ability_Hunter_Pet_Crab" },
  Crocolisk        = { special = "Dismember",         learns = { "Bite", "Dash" },          diet = "Fish, Meat",     icon = "Ability_Hunter_Pet_Crocolisk" },
  Fox              = { special = "Trickster's Dance", learns = { "Bite", "Dash" },          diet = "Meat",           icon = "Ability_Hunter_Pet_Wolf" },
  Gorilla          = { special = "Thunderstomp",      learns = { "Bite", "Dive" },          diet = "Fruit, Fungus",  icon = "Ability_Hunter_Pet_Gorilla" },
  Hyena            = { special = "Tendon Rip",        learns = { "Bite", "Dash" },          diet = "Meat, Fruit",    icon = "Ability_Hunter_Pet_Hyena" },
  Raptor           = { special = "Savage Rend",       learns = { "Bite", "Claw", "Dash" },  diet = "Meat",           icon = "Ability_Hunter_Pet_Raptor" },
  Scorpid          = { special = "Scorpid Poison",    learns = { "Claw", "Dash" },          diet = "Meat",           icon = "Ability_Hunter_Pet_Scorpid" },
  Spider           = { special = "Web",               learns = { "Bite", "Dash" },          diet = "Meat",           icon = "Ability_Hunter_Pet_Spider" },
  Tallstrider      = { special = "Dust Cloud",        learns = { "Bite", "Dash" },          diet = "Cheese, Fruit, Fungus", icon = "Ability_Hunter_Pet_TallStrider" },
  Turtle           = { special = "Shell Shield",      learns = { "Bite", "Dash" },          diet = "Fish, Fruit, Fungus", icon = "Ability_Hunter_Pet_Turtle" },
  ["Wind Serpent"] = { special = "Lightning Breath",  learns = { "Bite", "Dive" },          diet = "Bread, Cheese, Fish", icon = "Ability_Hunter_Pet_WindSerpent" },
  Wolf             = { special = "Furious Howl",      learns = { "Bite", "Dash" },          diet = "Meat",           icon = "Ability_Hunter_Pet_Wolf" },
}

-- Names the game might give a family.
ns.familyAlias = { Owl = "Bird of Prey", Vulture = "Carrion Bird" }

-- What to bring for each kind of play.
ns.activities = {
  { key = "leveling", label = "Leveling", picks = {
    { family = "Cat",  why = "Kills fastest. Bite + Claw. A bit fragile later on." },
    { family = "Bear", why = "Toughest. Swipe holds 3 mobs, so pulling extras is safe." },
    { family = "Boar", why = "Durable, and Charge pins mobs for you." },
  } },
  { key = "dungeons", label = "Dungeons", picks = {
    { family = "Wolf", why = "Furious Howl gives your party's melee more attack power." },
    { family = "Cat",  why = "Highest damage. Turn Growl off unless it tanks." },
  } },
  { key = "pvp", label = "PvP", picks = {
    { family = "Crocolisk",    why = "Dismember cuts healing on the target by 25%." },
    { family = "Spider",       why = "Web roots your target from range." },
    { family = "Bat",          why = "Sonic Blast slows enemy casting by 30%." },
    { family = "Bird of Prey", why = "Mine! disarms melee for 3 sec." },
  } },
  { key = "solo", label = "Solo elites", picks = {
    { family = "Bear",   why = "Swipe and high health keep adds on the pet." },
    { family = "Turtle", why = "Shell Shield survives the big hits." },
    { family = "Fox",    why = "Trickster's Dance dodges half the hits for 12 sec." },
  } },
}

-- Notable tames. min/max = beast level (you must be at least min to tame it).
-- zone = "Zone name x, y" (coordinates optional; the zone name must match the game's map name
-- so a click can pin it). speed = attack speed in seconds, where a site lists one (2.0 is normal).
-- rare = a named rare spawn; elite = hits much harder than its level.
ns.tames = {
  -- starter beasts: the easiest place to get each family
  { name = "Juvenile Vuldren",       family = "Fox",  min = 1,  max = 1,  zone = "Zephras Isle" },
  { name = "Ragged Young Wolf",      family = "Wolf", min = 1,  max = 1,  zone = "Dun Morogh" },
  { name = "Mottled Boar",           family = "Boar", min = 1,  max = 2,  zone = "Durotar" },
  { name = "Duskbat",                family = "Bat",  min = 1,  max = 2,  zone = "Tirisfal Glades" },
  { name = "Nightsaber",             family = "Cat",  min = 1,  max = 6,  zone = "Teldrassil" },
  { name = "Plainstrider",           family = "Tallstrider", min = 1, max = 9, zone = "Mulgore" },
  { name = "Night Web Spider",       family = "Spider", min = 2, max = 5, zone = "Tirisfal Glades" },
  { name = "Scorpid Worker",         family = "Scorpid", min = 3, max = 3, zone = "Durotar" },
  { name = "Scrawny Ursera",         family = "Bear", min = 3,  max = 4,  zone = "Zephras Isle" },
  { name = "Strigid Owl",            family = "Bird of Prey", min = 5, max = 9, zone = "Teldrassil" },
  { name = "Wiry Swoop",             family = "Carrion Bird", min = 5, max = 10, zone = "Mulgore" },
  { name = "Bloodtalon Taillasher",  family = "Raptor", min = 6, max = 8, zone = "Durotar" },
  -- notable ones
  { name = "Vulgara the Insatiable", family = "Fox",  min = 8,  max = 8,  zone = "Zephras Isle", elite = true },
  { name = "Dreadmaw Crocolisk",     family = "Crocolisk", min = 9, max = 11, zone = "Durotar" },
  { name = "The Rake",               family = "Cat",  min = 10, max = 10, zone = "Mulgore 51.6, 27.4", rare = true, speed = 1.2 },
  { name = "Coldrasp",               family = "Wolf", min = 12, max = 12, zone = "Tirisfal Glades 19.7, 65.6", rare = true, speed = 1.5 },
  { name = "Mystmane",               family = "Bear", min = 13, max = 13, zone = "Zephras Isle", rare = true, speed = 1.6 },
  { name = "Kolkar Packhound",       family = "Hyena", min = 13, max = 13, zone = "The Barrens" },
  { name = "Oasis Snapjaw",          family = "Turtle", min = 15, max = 16, zone = "The Barrens" },
  { name = "Deviate Coiler",         family = "Wind Serpent", min = 15, max = 16, zone = "The Barrens" },
  { name = "Mist Howler",            family = "Wolf", min = 22, max = 22, zone = "Ashenvale 21, 37", rare = true, speed = 1.3 },
  { name = "Gray Fox",               family = "Fox",  min = 22, max = 23, zone = "Duskwood", note = "Western Duskwood." },
  { name = "Humar the Pridelord",    family = "Cat",  min = 23, max = 23, zone = "The Barrens 62.0, 33.3", rare = true, elite = true, speed = 1.3, note = "Black lion." },
  { name = "Starving Mountain Lion", family = "Cat",  min = 23, max = 24, zone = "Hillsbrad Foothills 37.8, 36.2", speed = 1.2 },
  { name = "Feral Mountain Lion",    family = "Cat",  min = 27, max = 28, zone = "Hillsbrad Foothills 56.7, 60.1", speed = 1.2 },
  { name = "Needles Cougar",         family = "Cat",  min = 27, max = 28, zone = "Thousand Needles 10.8, 8.7", speed = 1.2 },
  { name = "Young Stranglethorn Tiger", family = "Cat", min = 30, max = 31, zone = "Stranglethorn Vale 30.6, 7.6" },
  { name = "Young Panther",          family = "Cat",  min = 30, max = 31, zone = "Stranglethorn Vale 35.0, 14.2" },
  { name = "Mistvale Gorilla",       family = "Gorilla", min = 32, max = 41, zone = "Stranglethorn Vale" },
  { name = "Broken Tooth",           family = "Cat",  min = 37, max = 37, zone = "Badlands 45.8, 36.5", rare = true, speed = 1.0, note = "Fastest cat you can get before 57. Expect to camp it." },
  { name = "Rustleaf Fox",           family = "Fox",  min = 56, max = 56, zone = "Winterspring", note = "Also in Mount Hyjal." },
  { name = "Ta'shkal",               family = "Cat",  min = 57, max = 57, zone = "Mount Hyjal 26, 65", rare = true, speed = 1.0, note = "Summoned with the Corrupted Cat Figurine. Great for PvP." },
}
