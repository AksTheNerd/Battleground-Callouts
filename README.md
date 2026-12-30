# BGC - Battleground Callouts

A lightweight battleground addon for **World of Warcraft Forever** (1.60.1): one-click callouts and timers in a single small window. No libraries.

The window opens by itself when you enter a battleground.

## Callouts

- **1 to 5, 5+**: "3 Incoming to Stables"
- **Send More**: "Send more to Stables"
- **Safe**: "Stables is Safe"
- **On my way**: "On my way", or "On my way to Stables" when you right click and pick a location

Left click calls your current location (On my way sends no location). Right click lets you pick another location in the battleground, and works in combat.

In Warsong Gulch, Send More, Safe and On my way are replaced by **EFC** and **Assist FC** buttons for Ramp, Tunnel and Roof.

Your location is shown at the top of the window. The game doesn't let addons change chat buttons in combat, so if you move during a fight it turns red: left click would still call the old location. Right click and pick the right one instead.

## Timers

| | Captures | Flag | Win timer and bases needed |
|---|---|---|---|
| Arathi Basin | yes | | yes |
| Darkspear Islands | yes | yes | yes |
| Alterac Valley | yes | | |

Every battleground also gets a countdown to the start of the match, and a queue pop shows how long you have left to enter.

Shift+click a timer to report it in chat, for example "Stables: Horde captures in 45 sec". This works out of combat only.

## Commands

Left click the minimap icon to show or hide the window, right click it for options. Or type:

- `/bgc` - show or hide the window
- `/bgc test` - preview the window with sample timers
- `/bgc test wsg` - the same, with the Warsong Gulch buttons
- `/bgc reset` - put the window back in its default position

Drag the window to move it (out of combat).

## Install

Copy the `BGC` folder into `World of Warcraft\_forever_\Interface\AddOns` and restart the game.

## Customize

Messages, buttons, sizes and colors are at the top of `BGC/Config.lua`. Type `/reload` after editing. Callouts and labels are in English.

## License

[MIT](LICENSE) © 2026 AksTheNerd

BGC is not affiliated with Blizzard Entertainment.
