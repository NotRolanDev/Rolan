# LihFolk Fish Pack

34 animated low-poly fish with VFX, ready for Roblox. Made by **LihFolk**.

Huge legendaries: Magma Dunkleosteus, Cosmic Void Whale, Mechalodon, Abyss Leviathan.

Abyssal Angler, Barracuda, Betta Fish, Blood Piranha, Blue Tang, Coelacanth, Crystal Manta, Dragon Koi,
Electric Eel, Ember Puffer, Flying Fish, Goblin Shark, Golden Arowana, Great White, Hammerhead, Lionfish,
Mako Shark, Megalodon, Moray Eel, Oarfish, Ocean Sunfish, Reef Clownfish, Sawfish, Seahorse, Stingray,
Thresher Shark, Thunder Swordfish, Tiger Shark, Viperfish, Whale Shark.

## What's inside
- `Models/` – one `.glb` per fish (game-optimised, ~6k tris on average), rigged, with its animations built in (Swim, Idle and a signature move; they play in Blender or any glTF viewer).
- `Roblox/AutoAnimate/` – one drop-in Script per fish (`<Fish>Animate.rbxmx`) with the animation player, clips and VFX all inside it.
- `Roblox/FishKit/` – `FishPlayer.lua` (animation player), `<Fish>Anim.lua` (swim, idle and a signature move per fish), `<Fish>VFX.lua` (particles, glow, signature-move effects; built-in Roblox textures only).
- `Roblox/FishTank.client.lua` – example LocalScript: every fish swims in place and plays its signature move with VFX every 10–18 s.
- `Previews/` – turnaround sheets, swim GIFs, a 9 s video per fish and a quick-cut video of all 34.

## Setup in Roblox Studio (quick)
1. Import the fish's `.glb` with the 3D Importer (keep the rig). It arrives as a Model of MeshParts joined by Motor6Ds, root part `RootPart`.
2. Right-click the model > Insert from File > `Roblox/AutoAnimate/<Fish>Animate.rbxmx`.
3. Press Play. The fish swims in place and plays its signature move with VFX every 10–18 s.

## Using the modules yourself
`Roblox/FishKit/` has the same code as separate ModuleScripts (put them in a `ReplicatedStorage.FishKit` folder); `Roblox/FishTank.client.lua` animates every fish in `Workspace.FishLineup.Fish` at once.
Use it in your own code:
```lua
local kit = game.ReplicatedStorage.FishKit
local player = require(kit.FishPlayer).new(model, kit.GreatWhiteAnim)
player:Play("Swim", 0)               -- clip name, blend time
local vfx = require(kit.GreatWhiteVFX).attach(model, { glow = true })
-- every frame: player:Step(dt); model.RootPart.CFrame = home * (player.RootCF or CFrame.identity)
-- signature: player:Play("Bite", 0.15); vfx:Signature()
```
Clip names per fish are the keys of `Clips` in its `<Fish>Anim.lua`.

## License
See `LICENSE.txt`. Free to use, including in commercial games.
