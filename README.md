# Dance Tool

Custom dances from [Uhhhhhh Reanimator](https://github.com/STEVE-916-create/Uhhhhhh)
plus official Roblox emotes, turned into Tools. No UI.

- **Equip** a Tool: the dance/emote and its song start.
- **Unequip** it: everything stops.
- 46 custom dances with real songs, plus official FE emotes that other players can see.
- Works on R6 and R15 (R15 dances are converted from the R6 poses, so they are approximate).

## Install

Run `DanceTool.lua` in your executor. Tools appear in your Backpack; **Limb Mode** is always slot 1.

Your executor needs `HttpGet`. For the songs it also needs `readfile`, `writefile`,
`isfile`, `makefolder` and `getcustomasset`. Without them the dances still play, just silently.

## Tool types

| Prefix | What it is | Who can see it |
| --- | --- | --- |
| `Dance:` | Custom dance from the Uhhhhhh repository, with its song | Only you, unless Limb Mode works in that game |
| `FE Emote:` | Official Roblox emote (R6 and R15) | Everyone |
| `R15 Emote:` | Official Roblox emote that only exists for R15 | Everyone (R15 characters only) |

## Limb Mode (experimental)

Custom dances only move your own client's joints, so other players normally cannot see them.
Limb Mode detaches body parts and writes their positions directly, which Roblox replicates.
It only works in games that let the client remove character parts. Equip the **Limb Mode** Tool to cycle:

`OFF -> LIMBS -> TORSO -> FULL -> OFF`

| Mode | Detached | Notes |
| --- | --- | --- |
| LIMBS | arms and legs | Torso and head stay rigid |
| TORSO | + torso | Neck stays, so the head follows the torso |
| FULL | + head | Neck is disabled, not deleted. **Experimental**: may kill your character; if it does, the mode drops to TORSO |
| OFF | nothing | Reattaches every joint |

Anti-fling and floor-support code keeps detached parts from pushing your character into the sky
or the void. See the header comment in `DanceTool.lua` for details.

## Configuration

Edit the `CONFIG` table at the top of `DanceTool.lua`: tool prefixes, `ShowCustom`, `ShowEmotes`,
`IncludeVariants`, `LimbMode`, `FilterBrokenEmotes`, `MusicVolume`, `StopOnMove`.
You can add your own emotes to `EMOTES`, or your own uploaded animations to `FE_IDS`.

## Status and limits

- Developed against a mock of the Roblox API. Real-game behavior, especially Limb Mode,
  varies by game and may break when Roblox changes things.
- FE emote IDs other than Dance 1-3 come from a public list and are not individually tested.
  Emotes that fail to load in a game are removed automatically.
- Use at your own risk. Running scripts in Roblox games may violate the Roblox Terms of Use or a game's rules.

## Contributors

- **GamerAbhiyan**: author, testing, and direction.
- **Claude** (AI assistant by Anthropic): co-developed the code and documentation.

## Credits and license

- Dance animations, timing data, the `.anim` format and the songs come from
  [Uhhhhhh](https://github.com/STEVE-916-create/Uhhhhhh) by STEVETHEREALONE (MIT).
  This repository does **not** include any animation or music files; they are downloaded
  at runtime. Most of them were made by other people. See `THIRD_PARTY` in the Uhhhhhh
  repository for their credits and licenses.
- Emote ID list: [Eazvy/Public-Scripts](https://github.com/Eazvy/Public-Scripts).
- This project: MIT License, Copyright (c) 2026 GamerAbhiyan. See `LICENSE`.
