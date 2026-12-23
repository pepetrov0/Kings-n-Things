# Kings-n-Things

*A buff bar for the raid buffs and consumables you should have*

![WoW WotLK 3.3.5a](https://img.shields.io/badge/WoW-Wrath%20of%20the%20Lich%20King%203.3.5a-9b1c1c?style=flat-square)
![Version](https://img.shields.io/badge/version-1.3.1-blue?style=flat-square)

A bar of buff icons for World of Warcraft: Wrath of the Lich King (3.3.5a). Grayed out while a buff is missing, in colour with a cooldown sweep and the time left while it's active (red under a minute).

## Features

- 🍖 **Consumables first** — Well Fed, then a flask or up to three elixirs, then the pet's Well Fed (hunters and warlocks)
- 👑 **Only what can be cast** — a raid buff is shown when its caster class is in the group (all four blessings with a paladin, both shouts with a warrior); Thorns only in groups of 10 or fewer; a buff you already have is always shown (or turn on **Always show all buffs** to list every raid buff, Thorns included, whatever the group); Blessing of Forgotten Kings (drums) counts as Kings
- ⏳ **Time left at a glance** — an active buff's icon carries Blizzard's cooldown sweep along with the remaining time, red under a minute
- 🖱️ **Hover** an icon for the buff tooltip; **shift-drag** to move (snaps to the screen centre lines); **right-click** for the layout (vertical, horizontal or grid), the number of grid columns, always showing all buffs, the timer's position (inside the icon, above or below it in horizontal and grid layouts, left or right of it in the vertical one, or hidden), icon size, icon spacing and text size
- 🎨 **ElvUI compatible** — icons get ElvUI's cropped, thin-bordered aura look when ElvUI is loaded, and look like Blizzard's otherwise; no background either way

## Usage

| Command | Action |
|---|---|
| `/knt` | Print information and help |
| `/knt on\|off` | Show or hide the bar |
| `/knt toggle` | Toggle the bar |
| `/knt reset` | Move the bar to the screen centre |

`/kingsnthings` works too. Settings are stored in `KingsNThingsDB`.

## License

[MIT](LICENSE)
