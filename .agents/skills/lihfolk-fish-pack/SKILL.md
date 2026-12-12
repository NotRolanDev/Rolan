---
name: lihfolk-fish-pack
description: The LihFolk Fish Pack, 34 rigged, animated low-poly fish for Roblox (GLB models, Motor6D animation player, per-fish swim/idle/signature clips and VFX). Use when adding fish, sea creatures, aquariums, fishing or ocean pets to a Roblox game, or when importing, animating or wiring up VFX for any fish in this pack.
---

# LihFolk Fish Pack

Everything is in `pack/` next to this file. Full upstream notes: `pack/README.md`. License: `pack/LICENSE.txt`.
Free for personal and commercial games, no attribution required. **Never resell or re-upload the pack or its files as an asset pack/model listing.**

## Files
| Path | What |
|---|---|
| `pack/Models/<Fish>.glb` | Rigged model (~6k tris), clips baked in. Imports as a Model of MeshParts + Motor6Ds, root `RootPart`. |
| `pack/Roblox/AutoAnimate/<Fish>Animate.rbxmx` | Drop-in Script: player + clips + VFX in one. `.lua` twin alongside. |
| `pack/Roblox/FishKit/FishPlayer.lua` | Animation player (ModuleScript). |
| `pack/Roblox/FishKit/<Fish>Anim.lua` | Clip data per fish. |
| `pack/Roblox/FishKit/<Fish>VFX.lua` | Particles, glow, signature effect (built-in Roblox textures only). |
| `pack/Roblox/FishTank.client.lua` | Example LocalScript animating every fish in `workspace.FishLineup.Fish`. |
| `pack/Previews/` | Turnaround sheets (`Sheets/`), swim GIFs (`SwimGifs/`), `AllFish_QuickCuts.mp4`. Show these when the user is picking fish. |

## Quick setup (one fish, Studio)
1. 3D Importer → `pack/Models/<Fish>.glb`, keep the rig.
2. Right-click the model → Insert from File → `pack/Roblox/AutoAnimate/<Fish>Animate.rbxmx`.
3. Play: it swims in place and fires its signature move with VFX every 10–18 s.

## Using FishKit in code
Put `FishPlayer` and the fish's `<Fish>Anim` / `<Fish>VFX` ModuleScripts in `ReplicatedStorage.FishKit`. Run on the client (cosmetic).
```lua
local kit = game.ReplicatedStorage.FishKit
local player = require(kit.FishPlayer).new(model, kit.GreatWhiteAnim)
player:Play("Swim", 0)                       -- clip, fade seconds[, speed]
local vfx = require(kit.GreatWhiteVFX).attach(model, { glow = true })
-- each frame:
player:Step(dt)
model.RootPart.CFrame = home * (player.RootCF or CFrame.identity)
-- signature:
player:Play("Bite", 0.15); vfx:Signature()
```
Model names must match the module prefix (`GreatWhite` → `GreatWhiteAnim`) if you reuse `FishTank.client.lua`.

## Clips (every fish has `Swim` and `Idle` plus one signature)
Rarity is not defined by the pack; the four huge legendaries are AbyssLeviathan, CosmicVoidWhale, MagmaDunkleosteus, Mechalodon.

| Fish | Signature | Fish | Signature |
|---|---|---|---|
| AbyssLeviathan | TidalRoar | GreatWhite | Bite |
| AbyssalAngler | LureFlash | Hammerhead | Sweep |
| Barracuda | Strike | Lionfish | SpineFlare |
| BettaFish | Flare | MagmaDunkleosteus | MagmaCrush |
| BloodPiranha | Frenzy | MakoShark | Blitz |
| BlueTang | Flutter | Mechalodon | Overdrive |
| Coelacanth | AncientPulse | Megalodon | Breach |
| CosmicVoidWhale | StarSong | MorayEel | DoubleBite |
| CrystalManta | Barrel | Oarfish | Rise |
| DragonKoi | Ascend | OceanSunfish | Sunbathe |
| ElectricEel | Discharge | ReefClownfish | Dart (base loop: `Idle`) |
| EmberPuffer | PuffUp | Sawfish | SawSweep |
| FlyingFish | Glide | Seahorse | TailCurl |
| GoblinShark | JawSnap | Stingray | Sting |
| GoldenArowana | Leap | ThresherShark | TailWhip |
| | | ThunderSwordfish | Charge |
| | | TigerShark | Ambush |
| | | Viperfish | FangStrike |
| | | WhaleShark | FilterFeed |

## Gotchas
- `player.RootCF` is a whole-model offset from the clip's root track; apply it on top of your own movement CFrame, don't overwrite movement with it.
- Call `vfx:SetSwimming(bool)` if the VFX handle has it (bubbles/trails only while swimming).
- Animate on the client; replicate only position/state from the server.
