# Blood 2.4

Aim replaced with a new six-control system: enable, hold key, circle radius, Snap/Smooth, Head/Torso and circle visibility. Enable Aim and hold right mouse by default. Snap directly faces the selected part. Smooth uses frame-time-based interpolation. Valid saved key, radius and aim-point choices are retained. Old activation modes, smoothing values and hidden settings are retired.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/FrostHubAdmin/Blood/main/Blood.lua?v=2.4"))()
```

Character discovery begins with rendered Workspace Humanoids and tracks additions and removals. Player characters and the RoSiege registry add to that cache. Registry lookup errors do not disable Workspace discovery. Ownership is resolved before eligibility checks through available registry data, Player.Character, explicit user-ID attributes and matching player names. Local characters, the camera subject, camera descendants, dead characters, teammates, obstructed targets and off-screen parts are excluded.

Head resolution supports standard Head parts, the optional RoSiege Rules.Head function, explicit HN part-name attributes and a Neck Motor6D's Part1. A missing head is never replaced with an arbitrary root offset. Torso is a separate selection. RoSiege team lists are used when available, with normal team checks for standard characters outside Combat games. Anonymous live NPC models remain eligible.

Status shows Off, the hold key, a character count while searching, or the locked character. The old output-copy workflow and separate aim-reset controls have been removed. Camera corrections coordinate with the existing recoil baseline. The recoil controller itself is preserved. ESP and sound ESP continue to use their existing controls.

Source review informed this implementation: Exunys's Aimbot V3 for camera locking and target lifecycle, yepimzenon's AimAssist for Workspace Humanoid targeting, and the user's supplied RoSiege reference for body/head and team metadata. The implementation does not import those scripts at runtime.

- https://github.com/Exunys/Aimbot-V3
- https://github.com/yepimzenon/robloxthings/blob/main/AimAssist.lua

Validation passed the official Luau 0.750 compiler, 34 replacement aim behavior checks, 21 recoil/settings checks and 9 keybind checks. The recoil controller also passes a byte-for-byte source comparison against 2.3. Tests use local mock Roblox objects. Current-game compatibility and aim feel remain unverified until tested in Roblox.
