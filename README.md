# Yet Another Linda (YAL)
**Version 4.9b5** (beta; latest stable: 4.8)

*(C) WAHLTHO 2023-2026*

Virtual copilot plugin for the Zibo Mod 737 in X-Plane.

## License and Official Distribution
YAL is source-available software and is not distributed as an open-source
project. Personal, non-commercial use of official YAL releases is permitted
under the terms in `LICENSE`.

Only releases published by the copyright holder through this repository or the
official YAL update channels are official and supported YAL releases.
Publishing or redistributing modified or unmodified YAL versions requires prior
written permission. Bundled third-party components remain subject to their own
licenses, including `SASL-LICENSE.txt`.

## Installation
1. Install through the X-Plane 737NG Maintenance Toolkit or SkunkCrafts Updater, or copy the `YAL` folder from the official full-install ZIP into `X-Plane/Resources/plugins/`.
2. Start X-Plane.
3. Configure YAL via `Plugins -> Yet Another Linda -> Settings`.

Install native SASL plugin updates with X-Plane closed, then restart X-Plane.
The internal YAL updater does not install native plugin changes.

## Support
Open `Plugins -> Yet Another Linda -> Support` to copy the official
X-Plane.org support-page link or the YAL Discord invite to the clipboard.
- X-Plane.org: https://forums.x-plane.org/files/file/91049-yet-another-linda-yal-for-zibo-mod-level-up/
- Discord: https://discord.gg/FGAyes97M

For technical issues, include X-Plane `Log.txt` and YAL `SASLLog.txt`.

## Optional: Skunkcrafts Beta Channel
1. Keep both supplied updater configs in `X-Plane/Resources/plugins/YAL/`.
2. In the YAL settings window enable `Show beta updates` for prerelease notifications.
3. Close X-Plane and refresh the standalone SkunkCrafts Updater.
4. Run the `YAL Beta` updater entry, then restart X-Plane.
5. To return to stable builds, disable `Show beta updates` and use the normal updater entry again.

## Requirements
- X-Plane 12 (Windows, macOS Intel/Apple Silicon, Linux)
- Zibo B737-800 or LevelUp 737NG
- X-Plane 11 users must remain on the legacy YAL 2.5 release.
- Linux: the bundled SASL runtime requires the system `libX11.so.6` library.
- Optional: X-Camera
- Optional: BetterPushback
- Optional: YANSH
- Optional: YAL Hoppie Helper

## What YAL Does
YAL automates or advises normal cockpit flows for the Zibo 737 and provides additional support features such as:
- Procedure automation from cold and dark through turnaround/shutdown
- Voice Advice Only mode for manual operation with spoken guidance
- FMC-related assistance for descent, approach and landing setup
- Taxi map, taxi routing, taxi guidance and experimental auto taxiing
- Weather, METAR and runway/RVR related assistance
- Optional update checks for YAL and Zibo

## Changes in 4.9b5
- Fixed settings persistence when SASL reads empty text fields as tables. Voice Advice Only and other settings now save even with blank Hoppie or SayIntentions credentials.
- YAL preserves numeric-looking codes, including leading zeros, and ignores SASL type annotations during save verification. No native SASL change.

## Changes in 4.9b4
- Fixed a settings save failure: an invalid Hoppie or SayIntentions credential already in the preferences no longer prevents saving unrelated changes such as Voice Advice Only.
- YAL preserves the stored value, blocks Helper configuration until corrected and rejects new invalid entries. SASL Free remains at 3.23.4.

## Changes in 4.9b3
- Local altimeter settings and advice now use X-Plane's simulated QNH at departure and arrival, including after an in-flight restore. A changed value must remain stable for six seconds; the first valid reading is immediate.
- The nearest-airport weather report distinguishes simulated QNH from reported METAR pressure when they differ or the report lacks pressure.
- Cockpit Init in Voice Advice Only now announces pushback planning once when opening BetterPushback, including the suggested nose direction when available.
- Updated SASL Free to 3.23.4 for Windows, macOS and Linux. Close X-Plane and use MTK, SkunkCrafts Beta or the full ZIP. The internal updater cannot install native binaries.

## Changes in 4.9b2
- Hoppie logon codes now support up to 256 characters throughout typing, pasting, saving, loading and Helper configuration publication.
- Overlong or invalid credentials are explicitly rejected without silently truncating them or clearing the previous setting.
- Failed settings readback verification now reports the affected setting and its types/lengths without exposing credentials. The separate reported save warning is not presumed fixed by the length change.
- Existing Hoppie/SayIntentions settings, upstream Zibo and operation without Helper remain supported. Native SASL remains at 3.23.3.
- Updated the included PDF manual.

## Changes in 4.9b1
- Added optional Hoppie/SayIntentions provider settings with separate masked credentials and visible Helper status. SayIntentions requires a compatible YAL Hoppie Helper configuration API v1; Hoppie remains the default.
- Hardened settings saves and provider publication so failed saves cannot activate an incomplete configuration. Provider changes require a full X-Plane restart.
- Fixed distinct Helper voice events being suppressed when their texts are identical; legacy Hoppie and normal speech deduplication remain unchanged.
- Upstream Zibo, older Helpers and YAL without Helper remain supported.
- Updated the included PDF manual.

## Changes in 4.8
- Stable release incorporating the 4.8 beta series and subsequent fixes.
- Bundled SASL Free runtime updated to 3.23.3.
- Fixed XPLM library loading on hardened macOS hosts, including X-Plane 12.4.4 beta.
- Improved approach preparation, IAN receiver selection, supporting VOR/DME and EFIS checks, and approach-course handling.
- Improved takeoff-data rechecks, transition-altitude/level checks, APU startup advice, turnaround flows and procedure lifecycle handling.
- Stabilized engine/wing anti-ice episodes and deferred routine landing-phase actions until After Landing starts.
- Fixed competing procedure views that could repeatedly switch between MCP/EFIS and overhead.
- Hardened Pause-at-TOD monitoring, route warnings, cruise-altitude reminders and inflight reload recovery.
- Improved taxi guidance and optional Auto-Unicom integration, including hold, arrival and altitude-milestone handling.
- Added optional Departure NAV Setup, VNAV descent-table maintenance, update/maintenance and support windows.
- Removed the optional custom performance calculation; flap/VREF/autobrake preparation uses the standard path.
- Added full-install release manifests for the X-Plane 737NG Maintenance Toolkit.

**Updating from 4.7 or an older 4.8 beta:** this release includes native SASL
plugin changes. Use MTK, SkunkCrafts or the complete ZIP and restart X-Plane.
The running in-plugin updater cannot install these native changes. Keep your
existing configuration and `data/output` user data.

## Main Features in 4.8
- Extended taxi map and taxi routing:
  - ARR/DEP planning
  - scenery/global apt source switching
  - manual route locking
  - improved rerouting and source failover from the current aircraft position
  - runway entry, backtrack, align and threshold guidance
  - gate guidance, gate switching and routeable end-ramp validation
- Manual route drawing/editing now follows route order more naturally:
  - start first
  - then point-by-point along the route
  - optional gate/ramp selection as the final point
- Expanded taxi guidance and Auto Taxiing with voice and visual guidance support
- `SET ILS` / approach setup no longer depends on parsing the FMC `APPROACH REF` page
- More consistent approach handling for ILS / LOC / LDA / IGS / GLS / LPV / RNAV, including non-tunable RNAV cases
- New trim advice popup for manual takeoff-trim setting in Voice Advice Only mode
- Startup update check for both YAL and Zibo versions
- Voice advice repeat throttling and optional maximum repeat protection
- Periodic YAL autosave now accepts `0` or `9999` as `off`

## Procedure Overview
YAL supports both manually triggered and automatically triggered procedures.

Typical manually triggered procedures:
- Cold and Dark Startup
- Cockpit Initialization
- APU Startup
- Engine Startup
- Engine Shutdown / Shutdown
- Set ILS / GLS Freq/Course
- Set Landing Flaps / VREF
- Set Takeoff Flaps
- Tests

Typical automatic procedures:
- Before Taxi
- Before Takeoff
- After Takeoff
- During Climb
- Above 10,000 Feet
- During Descent
- Below 10,000 Feet
- Final approach gates
- After Landing
- At Parking Position

## Taxi Map, Taxi Guidance and Auto Taxiing
The taxi system is one of the major YAL feature areas.

Key capabilities:
- Automatic departure and arrival taxi routing
- Manual route drawing and route editing
- Locking a manual route against automatic recompute
- Spoken taxi guidance
- Independent visual taxi guidance popup
- Experimental Auto Taxiing following the active taxi route
- Source switching between scenery and global `apt.dat`, with `AUTO` fallback when one source is invalid

Useful commands:
- `YAL/toggleautotaxiing`
- `YAL/toggleautotaxipause`

## Approach Setup / SET ILS
`SET ILS` now resolves the selected approach internally.

This means:
- YAL no longer needs to parse the FMC `APPROACH REF` page to determine the selected approach
- YAL resolves the required tuning/channel/course targets internally
- Auto mode still sets frequencies/channels and courses
- Voice Advice Only mode still announces the same targets for manual entry
- For RNAV approaches without a tunable frequency/channel, YAL announces that explicitly and then provides the final approach course

Supported approach families include:
- ILS / LOC
- LDA / IGS
- GLS / LPV
- RNAV, including LP differentiation where supported by navdata

## Voice Advice Tools
If you prefer manual flying and cockpit operation, YAL can run in `Voice Advice Only` mode.

Useful related features:
- `YAL/step_once`: execute exactly the current requested step once
- `YAL/toggletrimpopup`: toggle the trim advice popup while a valid takeoff-trim target exists
- `Voice Advice Repeat Skip (cycles)` setting
- `Voice Advice Max Repeats (0/99=off)` setting

## Update Check and Save Notes
- YAL can check for both YAL and Zibo updates during X-Plane startup
- Stable builds use the stable YAL update feed by default
- `Show beta updates` switches the YAL update check to the prerelease beta/RC feed
- Periodic YAL flight save uses:
  - `Auto Flight Save Time`
  - `Auto Flight Save EFB Position(s)`
- To disable periodic YAL autosave, use `0` or `9999` for `Auto Flight Save Time`
- Autosave is skipped when X-Plane reports that the aircraft has crashed

## Useful Commands
Commonly used assignable commands include:
- `YAL/step_once`
- `YAL/toggleautofunctions`
- `YAL/toggleadviceonly`
- `YAL/toggleviewchanges`
- `YAL/toggleautotaxiing`
- `YAL/toggleautotaxipause`
- `YAL/toggletrimpopup`
- `YAL/setils`
- `YAL/setvref`
- `YAL/cycleprocedures`
- `YAL/skipprocedurestep`

All assignable commands are available in the X-Plane keyboard/joystick settings under the `YAL/...` group.

## Documentation
The full user manual is included as:
- `YAL Manual.pdf`

Use the PDF for the complete reference, including:
- all procedures
- all settings
- taxi map usage details
- taxi guidance and auto taxiing details
- SET ILS / approach handling details
- trim popup details

## Notes
- YAL remains largely idle when no supported aircraft is loaded.
- LevelUp 737 variants based on the Zibo systems should generally work in principle, but they are not part of the regular test scope.
- The plugin is designed to have very low FPS impact because the main logic runs on a timed loop rather than every frame.
