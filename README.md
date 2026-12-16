# Blood 2.1.1

Numeric settings from sliders and saved configs are normalized before use. This fixes the string-versus-number comparison that prevented camera recoil control from starting. The status report now gives a specific pause reason and clears an old error after a successful camera update.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/FrostHubAdmin/Blood/main/Blood.lua"))()
```

## Feature additions

### Camera recoil control

The recoil toggle now uses the camera-lock method recovered from https://pastefy.app/ihYpxG2n/raw. It no longer searches the garbage collector for guessed weapon fields.

Open Aim, enable camera recoil control, and set strength to 1 for full correction. Control is disabled by default on a fresh configuration. It runs in first person by default, pauses for menus, typing, lost focus, death and scripted cameras, and recaptures the current view when resuming or when the camera changes. Mouse sensitivity is adjustable; 0.008 matches the recovered script. Camera aim adjustments update the stored view so aim and recoil control do not overwrite each other. Unload removes the render binding and input connections.

This controls camera rotation only. Bullet spread and weapon animation are separate. Disable other camera-lock/no-recoil scripts while evaluating it.

### Existing features

- Aim presets: Smooth, Balanced and Responsive.
- Target priority: closest to crosshair, closest in world distance, or lowest health.
- Nearest body-part selection; configurable prediction limit and mouse sensitivity.
- Circle or square aim FOV; screen-center or mouse origin; target line and FOV color.
- Keyboard or mouse activation with Hold/Toggle controls.
- Independent silent aim key, activation mode, bone, distance, wall/team/friend checks, first-person restriction and FOV indicator.
- ESP health bars, tracers with selectable origins, visibility colors, target highlight, distance limits, display names and adjustable text size.
- Sound markers with player labels, duration and cooldown controls; optional sound replay and pitch.
- Settings reset, saved-config refresh, UI synchronization on load, and unload cleanup.

Distance values use Roblox studs. Drawing overlays require a compatible Drawing API. Camera update order and raycast hooks depend on the game's implementation; no universal compatibility is claimed.

## Validation

Compiled with the official Luau 0.750 compiler. Ten isolated behavior checks covered target priorities, FOV shapes, maximum distance, nearest-part selection and bounded prediction. Twenty-one additional checks covered full-strength camera correction, preservation of position and roll, mouse input, pitch limits, disabling/re-enabling, focus, menus, typing, third-person views, camera replacement, zero strength, death, scripted cameras, numeric strings and invalid numeric input. These checks use mocked Roblox objects. Live gameplay and executor compatibility have not been tested.
