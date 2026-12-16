# Blood 2.2.3

Smoothing now accepts 0 for an immediate camera snap, bypassing the acquisition delay and angular speed cap. Existing saved smoothing values are retained. The acquisition report includes the last tracked body part, vertical prediction offset, prediction state, and angular error immediately after camera correction. The above-head issue has not been verified in live gameplay.

Acquisition fixes: failed friendship lookups no longer permanently classify every player as a friend. The lookup uses IsFriendsWithAsync with a legacy fallback and retries failures. Until friendship is confirmed, the player remains eligible. Neutral players are not rejected merely because Team still has the same value. Saved activation keys are validated when loaded.

If aim does not acquire: enable Aim, set Activation to Always temporarily, then open Config and click Copy target acquisition report. The report scans without needing the activation key and counts missing characters, missing aim parts, dead players, forcefields, friends, same-team rejections, distance, off-screen targets, radius and geometry blocks. In FFA, turn Exclude teammates off if all opponents are reported as same team. Visibility filters remain enabled unless you change them.

Rebuilt camera aim with a focused Aim tab. Camera recoil control now has its own Recoil tab; its working algorithm and saved settings are preserved. ESP and sound ESP remain available.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/FrostHubAdmin/Blood/main/Blood.lua?v=2.2.3"))()
```

## Aim

Enable aim and hold right mouse by default. Existing saved activation keys are retained. The activation mode can be changed to Toggle. Status shows when aim is ready, acquiring, tracking or paused.

- Circular acquisition radius in viewport pixels, centered on the screen.
- Closest-to-crosshair acquisition, with a stable lock while the target remains valid. Loss of visibility, death, range or radius causes a new search.
- Head, upper torso, root or nearest body-part selection, with fallback for different character rigs.
- Frame-rate-independent exponential smoothing. Response is a half-life in milliseconds: lower values track faster. An angular speed limit bounds camera movement after smoothing.
- Team, friendship, health, forcefield, visibility, range and on-screen checks. Visibility rays ignore the local character and camera; hitting the intended target counts as visible.
- Camera corrections update the recoil baseline so the two controls cooperate.
- Hold/Toggle activation, keyboard and mouse binding, and pause handling for menus, typing, lost focus, death and scripted cameras.

The compact Aim tab has eight controls and a live status: enable, activation key, activation mode, radius, smoothing, aim point, teammate filtering and aim circle. The separate Aim settings tab has been removed. Target acquisition diagnostics and aim reset are available in Config. Runtime behavior and saved settings are retained, including values for controls hidden by this layout change.

Removed random jitter, artificial overshoot, randomized miss offsets, noisy body-part offsets, three competing aim methods, redundant FOV geometry and prioritization controls, and the experimental generic Silent Aim hook. The script no longer intercepts game raycasts.

Reset aim settings restores only aim defaults and preserves recoil settings. Saved configs ignore removed fields; new settings receive their defaults.

## Recoil

The camera-lock method was recovered from https://pastefy.app/ihYpxG2n/raw. Enable Recoil > Enable recoil control and set strength to 1 for full correction. The default mouse sensitivity remains 0.008. First-person restriction, pause handling, camera replacement handling, numeric normalization and status copying are retained.

Camera recoil control changes camera rotation. Spread and weapon animation are separate. Disable other camera-lock scripts while evaluating it.

## ESP and settings

ESP provides boxes, names, health bars, distance, tracers, external highlights, visibility colors and current-target highlighting. Sound ESP supports labeled markers, duration, cooldown and optional sound replay. Config saving, loading, autoload, reset and unload remain available. Drawing overlays require executor Drawing support.

## Validation

Compiled with the official Luau 0.750 compiler. The local mock tests cover 41 rebuilt aim behaviors, 9 activation key behaviors, 21 recoil/settings regression checks and 5 friendship lookup checks. These include target rejection and reacquisition, visibility, fixed lead bounds, response at 30/144 FPS, angular limits, menu/focus/activation states, mouse keybind normalization and recoil baseline coordination.

Tests use mocked Roblox objects; live aim gameplay and executor compatibility still require user testing. The user confirmed the previous camera recoil implementation works in their game.
