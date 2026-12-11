# Pet Advisor for WoW: Forever (Hunter)

Helps hunters pick, find and train pets in World of Warcraft: Forever (client 1.60.1).

## In-game addon: `PetAdvisor/`

- Reads your pet's family and level and lists what it can learn: green ranks are ready now, and the right side shows the pet level for the next rank.
- Shows your pet's happiness, loyalty and free training points.
- Recommends pet families for Leveling, Dungeons, PvP or Solo elites, and says when your pet is one of them.
- Lists tames near your level and coming up, with zone, level and attack speed. Rare spawns have a star, and elites have an ELITE tag.
- Click a pet to pin its spot on your map, or right-click to open the world map there.
- Prints a message when your pet reaches a level with a new rank to learn.

**Install:** copy the `PetAdvisor` folder into
`C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`, then log in again.

**Use:** type `/pets`, or click the beast-taming button on the minimap.
`/pets minimap` hides or shows the button. `/pets debug` prints what the game reports for your pet's spells.

## Accuracy

Forever launched in November 2026. Pet data comes from fan sites, not Blizzard, and some of it isn't confirmed in Forever yet: rank levels for the new family abilities (Swipe, Web, Mine! and others), some tame levels and locations, and attack speeds. Players report that attack speed no longer changes pet damage much. Fix anything wrong in `PetAdvisor/Data.lua`.

Sources: bindonforever.com, warcrafttavern.com, wowhandbook.com, playfulls.com, lfcarry.com.
