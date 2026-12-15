# DigitalWorld — Native Godot Game

DigitalWorld is an online company-building and operations game implemented with **Godot 4.8.0 and GDScript**. Player accounts and authoritative career records are stored through API-GODOT and Supabase. The client keeps its private authentication session separately and maintains a versioned, account-scoped career recovery cache on-device.

This repository contains the game itself, not a website wrapper. The running game uses native Godot Node3D, MeshInstance3D, Camera3D, WorldEnvironment, Control, and CanvasLayer nodes. It does not embed React, a browser, or Three.js.

## Current game flow

1. **Main menu** — Start Game, Load Game, Settings, and Exit Game.
2. **Founder setup** — enter the founder's name, company name, and choose a company insignia.
3. **Career preparation** — generate the walkable company campus and prepare the phone and creation workspaces.
4. **Company campus career home** — the campus is the persistent home world. The player explores it in eye-level first-person view while the career HUD displays the company insignia and name, available balance, in-game date, and Pause/Play control.
5. **Phone apps** — open the phone to access Explore, Worksite, Research, Staffs, Create, Products, Marketing, Media, Office, and Statistics. Worksite, Research, Staffs, and Explore open their destination lists inside the phone; available scenes launch from those lists and return to the same campus career.
6. **Career operations** — manage staff, research and product workspaces from the phone while retaining the same company career and campus session.

## Company campus

The career home is an **800 m × 600 m** walkable campus covering **480,000 m² (48 hectares)**. Its thirty-two independent plots are arranged as eight columns by four rows, with each plot measuring **94 m × 138 m**. The original campus footprint is unchanged.

The original sixteen campus sections are each divided into an east and west parcel. Each pair retains its original section identity, with individual parcel IDs LAND-01 through LAND-32.

Each former 188 × 138 m parcel is split along its longer 188 m side into two 94 × 138 m plots. The campus remains 800 × 600 m, with the existing twelve-metre road corridors between the original parcel footprints. A shared merged asphalt surface carries lightweight instanced lane markings; plot ground remains grass. Plots have individual gates on road-facing internal boundaries, while the two halves of each former parcel share a fenced divider without a gate. Gate fronts face the roads, and the outer campus perimeter has no plot gates. LAND-01 starts accessible with its two road-facing entrances open; the other thirty-one plots start locked.

The player begins on the central east-west asphalt aisle, outside the plots, and uses direct analogue joystick movement with an eye-only first-person camera. Existing careers migrate each former parcel into two child plots, preserving saved access, tenure, installed gate designs, and ground finishes on both halves. The campus is generated as part of the career loading flow and remains the home world while phone apps and external workspaces are opened. The thirty-two-plot layout, inward-facing gate arrangement, and asphalt corridor network are covered by the company-campus smoke test.

The old ten-level headquarters showroom, its building tiers, office purchase/downgrade flow, and monthly headquarters rent system have been removed. Hiring is no longer locked behind owning or upgrading a headquarters building.

## Game timeline

Every new career begins on **1 January 2020**. The in-game calendar advances as the company operates; loading an existing career preserves its saved date. The campus Pause/Play control is connected to the career clock.

## Research and development

The company R&D centre uses funded engineering projects rather than Research Points or department percentage allocations.

- The CEO commissions a project against one or more of the phone technology components.
- Company funds are reserved for the approved project budget.
- Research department employees are assigned to projects; an employee cannot be allocated to multiple active projects.
- Project progress is based on productive engineering hours contributed by the assigned team's combined efficiency.
- Completed projects move to technical validation. Recorded findings must be approved before they are stored as company technology results.
- Project records and approved technology findings are saved with the company career.

The R&D workflow is an active foundation. Automatic technical-result generation and the integration of approved discoveries into phone-creation specifications are still in development.

## Native project structure

- **scenes/main.tscn** — Godot startup scene.
- **scenes/company_campus.tscn** — generated career home world.
- **scripts/digitalworld_game.gd** — main menu, founder setup, online account flow and cloud career loading/saving, campus generation, phone routing, worksite and staff/research integration.
- **scripts/core/digital_world_cache.gd** — device-persistent career recovery, durable save outbox, generated-world snapshots, validated CDN asset downloads, and change-aware runtime refresh signatures. Authored TSCN files load directly through Godot's ResourceLoader.
- **scripts/world/company_campus.gd** — campus world, first-person controls, career HUD, and in-phone app system.
- **scripts/world/digitalworld_staff_market.gd** — staff recruitment and management scenes.
- **scripts/digitalworld_research_manager.gd** — project funding, research staffing, engineering-work progress, and technical validation records.
- **scripts/research_allocation_dashboard.gd** — the R&D management centre interface (the filename is retained for scene compatibility).
- **assets/** — locally bundled image, insignia, font, and PBR texture resources.

## Online accounts and career data

Players create an account or sign in using email and password, or use Google sign-in. A signed-in player can also link a Google identity from the account screen. Supabase Auth issues the player session; API-GODOT verifies the session before loading or writing the player's career in Supabase PostgreSQL. The cloud remains authoritative for career records; the device cache is a recovery/performance layer, not a replacement cloud database. The client keeps the Supabase refresh token and account metadata in its private session file, while a separate versioned career snapshot is stored under the app's private data directory. During a transient service outage, a recent snapshot can be opened in read-only mode. Career writes are committed to a durable local outbox before the network request begins, and the outbox is cleared only after cloud confirmation. On reconnect, queued data is replayed only when the cloud record timestamp proves the queued snapshot is newer; ambiguous ordering remains read-only rather than risking an overwrite. Device sessions last up to seven days; access tokens are refreshed from the saved device token on launch. Temporary API cold starts, rate limits, and server errors do not erase the saved login or trigger a password prompt.

## Smart caching and refresh

Digital World stores genuinely generated Processor, Camera, OS, Staff, and Company Campus scenes as compressed PackedScene snapshots in private device storage. These snapshots survive app closure and relaunch. A normal launch restores those generated scene trees rather than repeating their original geometry or world construction. The live campus Node tree may be released when the player returns to the landing page to protect low-memory Android devices, but its saved scene is restored on Continue rather than rebuilt.

The Phone Creation Worksite is not a generated-scene snapshot. Its fixed interface hierarchy, reusable feature panels, and preview rig are authored in TSCN files and loaded directly through Godot's ResourceLoader. Runtime code connects signals, applies current research and selection data, prepares the live phone preview, and instantiates the relevant authored panel when a wizard step is entered. The active panel is released when the player leaves that step; no navigation panel-instance cache is retained. Legacy per-career Phone Worksite snapshots from older builds are removed during Worksite preparation and are never written again.

Generated-scene signatures describe structural layout and schema only. Career values such as research levels, branding, staff records, land ownership, upgrades, construction schedules, and game dates are refreshed separately. Refresh signatures persist across app restarts, so unchanged values are skipped. Changed values update only their owning controls, staff data panels, or construction managers. A legacy snapshot can migrate from its old data-dependent signature when its structural cache version still matches; a real structural/schema change still requires a new snapshot.

Only HTTPS remote assets should use the downloadable asset cache. Downloads are SHA-256 checked, atomically committed and managed under a 96 MiB least-recently-used storage budget, with a 24 MiB per-asset limit. Bundled res:// assets are not duplicated into user:// because they are already packaged in the APK.

## Build and validation

Open this repository's project.godot in Godot 4.8.0. The project is configured for the Compatibility renderer to support a broad range of mobile devices.

The DigitalWorld Godot Checks GitHub Actions workflow imports the project and smoke-tests the company campus career home, phone navigation, and the other major workspaces. Android APK builds are handled by the separate android-debug-apk.yml workflow.

## Implementation notes

The ten-level headquarters progression and its associated building/rent economy are no longer part of the career. The campus is now the single career home; the former bottom navigation destinations are available from its phone launcher. Products, Marketing, Media, and Statistics have phone entry screens ready for their future feature implementations.

The R&D workflow uses the existing technology components as its research catalogue. The 3D campus and other workspaces are built with Godot-native nodes and materials.
