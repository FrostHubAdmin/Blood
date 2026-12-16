# Blood 2.3

Aim rebuilt around the supplied RoSiege reference. It reads fighter models from `Combat.BodyIndex.folder()`, resolves their owners with `BodyIndex.ownerOf(model)`, and locates renamed heads with `Combat.Rules.Head(model)`. Previous releases used `Player.Character` and a literal `Head`, which could select a stale character or miss the live fighter entirely.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/FrostHubAdmin/Blood/main/Blood.lua?v=2.3"))()
```

The Aim tab has eight controls: enable, activation key, activation mode, radius, smoothing, target part, visibility check and aim circle. Hold right mouse in first person by default. Smoothing 1 applies the full correction; higher values soften the pull. The fresh default is 3. A small dot marks the resolved target part while tracking.

Team filtering follows RoSiege's `OVSide` and `OV_T1`/`OV_T2` lists. Empty team lists permit FFA opponents. Live registry models without a Player owner can also be selected as practice bots. The current valid target stays locked until it dies, leaves the circle, disappears or becomes obstructed. Selection then searches for the nearest eligible head or torso to the crosshair. Visibility rays exclude the camera and actual local body.

With recoil inactive and mousemoverel available, aiming uses the reference's viewport-error mouse movement. Fractional motion is retained instead of discarding small corrections, and smoothing is adjusted for frame time. The mouse must be locked to the center. With camera recoil control active, aim uses the resolved part position through the shared camera baseline. A missing mouse API also uses camera fallback. Status displays the active method.

The working recoil-controller implementation is preserved byte for byte. Its toggle, sensitivity, strength, guards and cleanup remain available in Recoil. ESP and sound ESP retain their controls.

Old prediction, randomized delays, turn-speed limits, distance limits and friendship filters have been removed from the aim runtime. Existing configs retain valid activation keys, circle settings, visibility and target-part choices. The new smoothing setting starts at its default if absent. Old upper-torso/root choices migrate to Torso; other unsupported part choices migrate to Head. Retired settings are ignored.

Config contains Copy target acquisition report and Reset aim settings. The report includes the model source, adapter error, eligible/rejected body counts, resolved part and latest control method. If Combat exists but its APIs are unavailable, status reports that condition. Standard Player.Character fallback is used only when Combat is absent.

Validation used the official Luau 0.750 compiler, 38 new aim behavior checks, 21 recoil/settings checks and 9 activation-key checks. Fixtures cover stale Player.Character decoys, renamed heads, OV teams and FFA, practice bots, visibility, mouse corrections, recoil coordination, body-folder replacement, focus/menu/activation states and missing-module errors. A source comparison also confirms the recoil controller is byte-for-byte identical. These are local mocked checks. The new aim implementation still needs live gameplay testing.
