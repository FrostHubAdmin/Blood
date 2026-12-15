# Blood 2.0

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/FrostHubAdmin/Blood/main/Blood.lua"))()
```

## Feature additions

- Aim presets: Smooth, Balanced and Responsive.
- Target priority: closest to crosshair, closest in world distance, or lowest health.
- Nearest body-part selection; configurable prediction limit and mouse sensitivity.
- Circle or square aim FOV; screen-center or mouse origin; target line and FOV color.
- Keyboard or mouse activation with Hold/Toggle controls.
- Independent silent aim key, activation mode, bone, distance, wall/team/friend checks, first-person restriction and FOV indicator.
- ESP health bars, tracers with selectable origins, visibility colors, target highlight, distance limits, display names and adjustable text size.
- Sound markers with player labels, duration and cooldown controls; optional sound replay and pitch.
- Settings reset, saved-config refresh, UI synchronization on load, and unload cleanup.

Distance values use Roblox studs. Drawing overlays require a compatible Drawing API. Weapon recoil and raycast hooks depend on the game's implementation; no universal compatibility is claimed.

## Validation

Compiled with the official Luau 0.750 compiler. Ten isolated behavior checks covered target priorities, FOV shapes, maximum distance, nearest-part selection and bounded prediction. These checks use mocked Roblox objects. Live gameplay and executor compatibility have not been tested.
