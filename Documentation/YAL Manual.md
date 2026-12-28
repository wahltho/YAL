# Yet Another Linda (YAL) for Zibo Mod - User Manual
Version 4.9b5 (beta; latest stable: 4.8)
(C) WAHLTHO 2023-2026
VIRTUAL COPILOT PLUGIN FOR ZIBO MOD 738

## 1. Installation & Requirements
**Installation**
1. Install through the X-Plane 737NG Maintenance Toolkit or SkunkCrafts Updater, or copy the YAL folder from the official full-install ZIP into your X-Plane 12 `Resources/plugins` folder.
2. Launch X-Plane and configure YAL via the settings window at `Plugins -> Yet Another Linda -> Settings`.

Install native SASL plugin updates with X-Plane closed, then restart X-Plane.
The internal YAL updater does not install native plugin changes.
YAL 4.9b5 includes SASL Free 3.23.4. To update from 4.9b2 or earlier, use
MTK, standalone SkunkCrafts or the complete ZIP with X-Plane closed.
Preserve your existing configuration and `data/output` user data.

**Support**
- Open `Plugins -> Yet Another Linda -> Support` to copy the official X-Plane.org support-page link or the YAL Discord invite to the clipboard.
- X-Plane.org: https://forums.x-plane.org/files/file/91049-yet-another-linda-yal-for-zibo-mod-level-up/
- Discord: https://discord.gg/FGAyes97M
- For technical issues, include X-Plane `Log.txt` and YAL `SASLLog.txt`.

**Requirements**
- X-Plane 12 (Windows, Mac/Intel/Arm, Linux). X-Plane 11 users must remain on legacy YAL 2.5.
- Primary support target: B737-800 by Zibo
- Linux: the bundled SASL runtime requires the system `libX11.so.6` library.
- Optional: X-Camera plugin (will be detected automatically)

**Optional Integrations**
- YANSH (SimBrief import and auto-fueling).
- BetterPushback (pushback planning and plan hints). Full plan detection requires a BPB build exposing `bp/plan_complete`.
- X-Camera (view switching).
- Tobii eye tracker (supported; view changes are suppressed while active to avoid conflicts).
- YAL Hoppie Helper (optional CPDLC/Hoppie bridge).

**Please Note**
- YAL has virtually no FPS impact as its main functions run once per second, not every frame.
- When flying aircraft other than the supported Zibo aircraft, YAL remains idle and all its menus are inactive.
- LevelUp 737 variants based on the Zibo systems should generally work in principle, but they are not part of the regular test scope.
- All custom commands for key/joystick assignment can be found in the X-Plane keyboard/joystick settings under the `YAL/...` group.

## 2. Custom Commands
These commands can be assigned to keyboard keys or joystick buttons in the X-Plane settings menu.

### Core Functions
- Reset: Resynchronizes YAL's internal state with the current aircraft state.
- Reset for New Flight: Resets procedure progress, PREFLIGHT state and departure taxi/pushback routing for the next leg.
- Cycle Through Procedures: Manually triggers the next logical uncompleted procedure.
- Step Once (Advice Only): In Voice Advice Only mode, executes the current step exactly once, then returns to advice-only behavior.
- Skip Procedure Step: Skips the current active step in a running procedure.
- Skip Procedure: Marks the whole current procedure as complete.
- Abort Procedure: Immediately stops the currently active procedure.

### General Aircraft Control
- Toggle Sim Freeze: Freezes aircraft motion while allowing cockpit interaction.
- Master Caution + FMS CLR: Acknowledges Master Caution, clears FMC messages, and silences the altitude alert horn.
- Sync AP Heading with Ground Track: Sets the MCP heading dial to the aircraft's current ground track.
- Copy NAV1/MMR1 to NAV2/MMR2: Copies active frequency/channel and course from the captain's side to the FO side.

### Lights & Wipers
- Both Wipers Up / Down: Moves both wipers one step up or down.
- Toggle Taxi Lights: Toggles the taxi lights on/off.
- Toggle Collision Lights: Toggles the beacon lights on/off.
- Toggle Landing Lights: Toggles all landing lights on/off.
- Toggle Logo Light: Toggles the logo light on/off.
- Toggle Runway Lights: Toggles the runway turnoff lights on/off.
- Toggle Position Lights: Cycles the position lights between STEADY and STROBE & STEADY.

### Systems
- Toggle Transponder: Toggles the transponder between STANDBY and TA/RA.
- Toggle Both Flight Directors: Toggles both FDs on/off.
- Toggle Both Weather Radars: Toggles both WXR displays on/off.
- Toggle Both Terrain Radars: Toggles both TERR displays on/off.
- Toggle Window Heat: Toggles all four window heat switches on/off.
- Toggle Probe Heat: Toggles both probe heat switches on/off.
- Toggle Ice Protection: Toggles wing and engine anti-ice systems on/off.

### Plugin / Taxi Control
- Toggle Auto Functions: Master switch for automatic YAL procedures and background tasks.
- Toggle Voice Readback: Enables or disables voice confirmations for actions.
- Toggle Voice Advice Only: Switches YAL between automatic execution and spoken guidance only.
- Toggle View Changes: Enables/disables automatic cockpit view changes during procedures.
- Toggle Auto Taxiing: Enables/disables auto taxiing.
- Toggle Auto Taxi Pause: Temporarily pauses/resumes auto taxiing.
- Toggle Trim Advice Window: Shows or hides the trim popup while a valid takeoff-trim target exists.
- Speak Departure METAR / Speak Destination METAR: Reads the currently loaded METAR aloud.

## 3. Procedures
### Manually Triggered Procedures
These checklists can be started at any time via the `Plugins -> Yet Another Linda` menu or by assigning their corresponding `YAL/...` command to a key.

- Cold and Dark Startup: Full procedure from a powered-down aircraft to a turnaround-ready state.
- Cockpit Initialization: Prepares the cockpit for a new flight, resets the FMC, applies selected preferences, and can trigger a flight-plan import if YANSH is installed.
- APU Startup: Starts the APU and configures electrical and bleed air systems.
- Engine Startup: Performs the full two-engine start sequence.
- Engine Shutdown: Flexible procedure for turnaround or final shutdown.
- Shutdown: Returns the aircraft to a cold-and-dark state.
- Tests: Executes a sequence of system tests.
- Set ILS/GLS Freq/Course: Can be run manually and is also called automatically during approach setup. When NAV2 is tuned to a supporting VOR, VOR/DME or standalone DME, YAL checks the Copilot MMR's VOR reception mode when installed, then VOR2 on both Captain and FO EFIS panels. Automatic Functions selects the mode and switches; Voice Advice Only requests them without changing any settings. A standalone DME remains identified as DME and does not provide a VOR bearing. TACAN support, primary ILS tuning with its own DME and informational navaid announcements do not force these selectors. The other bearing selectors and ND mode remain unchanged.
- RNAV/IAN preparation: For a suitable RNAV approach with IAN installed, Set ILS/GLS checks only the NAV/MMR receiver used for approach guidance before Captain Course. VHF source BOTH ON 1/BOTH ON 2 selects NAV1/NAV2; in NORMAL, the active CMD or unique FD master determines the side. With neither CMD nor FD master active, YAL retains its Captain-side policy. Unavailable or ambiguous routing does not cause either receiver to be retuned. The other receiver and its supporting-VOR tuning remain unchanged by this IAN check. Existing non-ILS VOR frequencies are retained; otherwise YAL uses 108.00 as a non-ILS parking frequency and selects VOR mode when MMR is installed. Previous active tuning is preserved in standby. Automatic Functions performs the changes; Voice Advice Only requests them. A routing change withdraws stale advice and rechecks the now-relevant receiver before continuing. A selected FMC ILS-disable state already satisfies this source check and is not changed by YAL. ILS, GLS, LPV/LP and API-classified RNP AR approaches are not reconfigured as IAN. Without the optional Approach-Ref API, existing FAC/GP evidence is required. APP selection and capture monitoring remain the pilot's responsibility.
- FMC-generated finals: With the custom port's optional Approach-Ref API v4, Set ILS/GLS also prepares a proven runway-extension final. This is identified as an FMC-generated final, not as a published RNAV procedure. Its valid IAN plan capability permits preparation of the relevant NAV/MMR receiver even before deviation diamonds are offered. Captain Course waits for the API's separately valid current magnetic MCP target, including 000; YAL never substitutes the plan's TRUE axis or runway heading. MOD/EXEC, selection, final-identity or source changes withdraw stale instructions and re-resolve through the same procedure. FAC/GP display masks do not imply arming or capture. Automatic Functions and Voice Advice Only retain their normal roles. Published approaches, older APIs and Upstream Zibo keep their existing paths.
- Set Landing Flaps/VREF: Sets or verifies landing flap, VREF and autobrake targets.
- Set Takeoff Flaps: Sets or verifies takeoff flap setting.

### Automatically Triggered Procedures
#### Before Taxi Procedure
Trigger: Taxi lights ON and both engines running.
Actions: Probe/window heat, starter mode, flight directors, and other standard taxi configuration.

#### Before Takeoff Procedure
Trigger: Aircraft is on the departure runway, aligned, and stopped.
Actions: Position lights to STROBE, landing lights ON, taxi lights OFF, autobrake to RTO, final takeoff-trim check, MCP speed/heading checks, LNAV/VNAV/A/T checks, and wind report. MCP speed normally uses V2; a deliberate pilot selection above V2 is retained for the departure, while a value below V2 is still corrected.

#### After Takeoff Procedure
Trigger: Automatically after liftoff.
Actions: Retracts gear above 200 ft RA and disarms autobrake.

#### During Climb Procedure
Trigger: During climb.
Actions: Standard climb housekeeping, baro to standard above transition altitude, flap handling according to FMC speeds.

#### Cruise Altitude Reminder
With Automatic Functions or Voice Advice Only enabled, YAL advises checking MCP altitude after a stable level-off below the FMC cruise altitude. Above the configured lower-airspace altitude, the MCP target must be at least 100 feet below FMC cruise, the aircraft within 200 feet of the MCP target, and vertical speed within 100 feet per minute for 15 seconds. FMC, MCP and actual altitude are compared at 100-foot resolution; actual altitude must still be below cruise, but does not need to retain the full target discrepancy through small holding fluctuations. Nonstandard flight levels used with metric clearances are retained, not rounded to whole thousands of feet. It repeats no more often than every five minutes and never changes MCP altitude. Climb resumption, descent, a corrected target or disabled background functions clear the warning and queued speech. A deliberate ATC intermediate level can also produce this check reminder; YAL does not know the clearance.

#### Above 10,000 Feet Procedure
Trigger: Climbing through the configured lower-airspace altitude.
Actions: Retracts landing lights, turns off seatbelt sign, sets starters to AUTO.

#### During Descent Procedure
Trigger: During descent.
Actions: Descent housekeeping, speed restrictions/FMC support, local QNH below transition level, flap handling.

#### Below 10,000 Feet Procedure
Trigger: Descending through the configured lower-airspace altitude.
Actions: Landing lights, seatbelt sign, autobrake, and approach setup including `SET ILS` / `SET VREF` / wind-correction logic as configured.

#### Below 2,500 Feet / 1,000 Feet Procedures
Trigger: Height above the destination airfield, using indicated altitude and known airfield elevation. Only when airfield elevation is unavailable, radio altitude with runway proximity/alignment checks is used as a fallback. Radio-altitude callouts and minima are unchanged.
Actions: Landing gear, starter CONT, final landing configuration, lights and speedbrake checks.

#### After Landing Procedure
Trigger: On the ground below 45 knots, after runway vacate, when stopped, or when position lights are set to Steady. Selecting Steady during a faster landing rollout does not start the procedure.
Actions: Taxi configuration, arrival taxi guidance/routing preparation, and post-landing cleanup.
After an Abort, the procedure can start again automatically when its trigger is met or be restarted manually in Taxi to Gate. Skip and normal completion prevent further automatic starts.

#### At Parking Position Procedure
Trigger: Parking brake set near the gate/parking position.
Actions: Turns off taxi lights and seatbelt signs and prepares for engine shutdown.

#### EEC/FADEC Check (Cockpit Init + Engine Start)
If EEC/FADEC is OFF while engines are running, YAL prompts a check (voice-only unless Auto Functions are enabled). In Auto mode YAL sets both EECs ON. If EECs are already ON, the step is skipped.

### Cabin Landing Altitude
Before approach, YAL sets or advises the cabin landing altitude only when a valid airport elevation or usable FMS fallback is available. Missing airport-height metadata is not interpreted as sea level. Confirmed zero and negative airport elevations remain valid; the existing 50-foot rounding and minimum cabin setting of zero are unchanged. If the height is unknown, YAL leaves the setting unchanged and gives no altitude instruction.

## 4. Settings
The settings window allows detailed customization of all automatic features.

### General
- Use Ground Power when available instead APU: Prefer GPU over APU when available.
- Command Voice Readback: Voice confirmations for actions performed by YAL.
- Automatic Functions: Master switch for automatic procedures and background tasks.
- FMC Automation: Allows YAL to automate FMC page changes and FMC data entries when a procedure supports it.
- Voice Advice Only: YAL gives spoken guidance but does not perform cockpit actions automatically.
- Departure NAV Setup: Optional and disabled by default. During Cockpit Init, YAL may set or advise a single unambiguous captain-side VOR/course assignment for a conventional SID. After confirming the NAV1 tuning, it also sets or requests Captain EFIS VOR1; the other bearing selectors and ND mode remain unchanged. If the departure setup is not yet available, YAL checks it again during Before Taxi. RNAV/FMS/vector departures and ambiguous data remain unchanged and silent. A later departure runway or SID change can be evaluated again before Before Takeoff starts; an ordinary FMC Legs refresh does not restart the setup. Skipping Before Taxi or its NAV child suppresses another automatic run for the same departure selection.
- Voice Advice Repeat Skip (cycles): Only repeats the same advice every Nth cycle.
- Voice Advice Max Repeats (0/99=off): Limits identical repeated advice for one step. When the limit is reached, the step is skipped automatically.
- Voice Advice Trim Popup: Enables the trim popup during the takeoff trim advice step.
- Auto Taxi Guidance (voice): Enables spoken taxi guidance.
- Auto Taxi Guidance (Visual): Enables the independent taxi popup.
- Auto Taxiing (Experimental): Enables YAL auto taxiing on supported routes.
- ATIS/CPDLC to Voice: Speaks supported Helper publications. Different voice sequences remain separate events even with identical text; legacy poll-count deduplication is unchanged. The mailbox is best-effort, not a lossless queue or an FMC-storage acknowledgement.
- BetterPushback Integration: Enables BPB plan detection and pushback-aware taxi routing logic. In Voice Advice Only, Cockpit Init announces pushback planning once when opening the planner, with a suggested nose direction when available.
- YANSH Integration / YANSH Automatic Fueling: Enables YANSH integration and optional auto-fueling.
- Transport: Hoppie is the default. SayIntentions requires optional YAL Hoppie Helper configuration API v1; older, absent or unsupported Helpers leave SayIntentions unavailable, without preventing normal YAL use or legacy Hoppie integration.
- Empty credentials do not prevent saving other settings, including Voice Advice Only. YAL preserves leading zeros in numeric codes. It keeps an invalid stored credential but blocks publication of the Helper configuration until the entry is corrected.
- Hoppie logon / SI pilot API key: Separate masked credentials. Both fields accept up to 256 printable ASCII bytes, excluding whitespace, backslash and both quote characters. Use the SI pilot API key, not a Hoppie logon or developer key. Invalid or overlong input is explicitly rejected without truncating it or replacing the previous setting. Empty credentials are allowed; clearing the active key saves a blocked configuration. Stored Hoppie credentials remain intact when selecting SI, but are never published as the SI legacy logon.
- Helper status: The selector is the desired configuration, not confirmation of the active network. Active provider, configuration source and state are shown separately. Helper preferences may override YAL. Provider, active-key and source changes require a full X-Plane restart; YAL publishes saved changes immediately so the Helper can block obsolete work, but does not switch providers live or fall back automatically. YAL remains usable without Helper or credentials.
- Show beta updates: Uses the prerelease update feed for beta/RC builds. Keep it off for the stable channel.
- Check YAL/Zibo updates on startup: Checks for new YAL and Zibo versions during X-Plane startup and shows a popup if an update is available.
- Sim exit after Pause at TOD (0-9999 sec): Delay before auto-save/quit after TOD pause.
- Auto Flight Save Time (0 or 9999 = off): Periodic YAL flight save interval. Autosave is skipped after an aircraft crash state is reported by X-Plane.
- Auto Flight Save EFB Position(s) (ignored if save is off): Save slot/EFB target used by periodic YAL flight saves.
- Disable XP Wake Effects: Suppresses X-Plane wake effects from other aircraft.
- XP Runway Friction Clamp: Enables runway-friction clamp logic.
- Automatic Anti Icing: Manages engine and wing anti-ice separately. Ground engine protection uses actual OAT/SAT and moisture once both engines are running; cold dry weather alone does not require anti-ice. Rain, snow and hail have independent ground hysteresis: ON from 0.01, clear at 0.003 or below, followed by the existing ground clear timers. Liftoff preserves the engine demand; shutdown, disable and new-flight reset discard it. Ground engine protection never starts wing anti-ice and does not invent a future climb trajectory. Shutdown procedures defer to the active ground protection owner rather than ordering a conflicting OFF from a dry METAR.
  Airborne engine protection uses stable TAT/visible-moisture conditions and either-side ice evidence, with the existing climb/cruise SAT exception below -40 C. A local vertical cloud/temperature projection can anticipate a sustained layer up to two minutes ahead in descent. Once protection is required, qualifying layers within the five-minute horizon keep the episode active. Their accepted end times survive empty, revised or unavailable profiles and level-offs; a failed/cached forecast cannot extend them. Normal airborne Engine OFF additionally requires 180 seconds of confirmed dryness after the moisture-clear filter (30 seconds for actual moisture). Wing ON still requires confirmed structural ice on either side, not forecast alone. Wing OFF requires 120 continuous clear seconds and expiration of any retained corridor. Existing wing inhibits below 400 feet AGL, above 10 C TAT and from FL350, and engine temperature limits, override the retained demand. Missing temperature cannot confirm a clear interval. A reload adopts already-selected protection and assesses it through these same release rules, rather than treating an ice-free protected aircraft as immediate proof for OFF.
  Voice Advice Only shares the Auto demand without moving switches. Routine Engine/Wing clear-OFF advice is issued once per episode; ON and temperature-limit reminders retain their existing repetition. The existing wet-climb temperature-OFF advice deferral remains bounded at 30 seconds; outside the landing quiet phase it does not delay automatic switching. From 1,000 feet radio altitude on final through touchdown and rollout, both anti-ice speech and routine automatic switch commands are deferred until the After Landing procedure is successfully started, automatically or manually. Low ground speed or stopping alone does not release this gate. Once After Landing starts, YAL handles only the current demand, including an airborne Wing OFF deferred during landing; it does not replay old advice. Actual go-around releases the landing quiet gate. The weather/ice assessment continues throughout. The projection is local and vertical, not a prediction of future horizontal weather, and does not require the custom Zibo port.
- Automatic Wipers: Controls wiper speed based on rain intensity.
- Automatic Baro Settings: Sets local QNH or standard baro where appropriate.
- Automatic Center Tank Handling: Manages center tank pumps automatically.
- Automatic Chocks and Parking Brake: Applies automatic chocks/parking brake handling where supported.
- Automatic Flap Handling: Enables automatic flap handling features.
- View Changes during Procedures: Allows automatic cockpit view switching.

### Customising
- Set Speed Restriction 250: Applies the standard restriction below 10,000 ft.
- Set Approach Flaps, Vref, Autobrake: Enables automatic landing flap/VREF/autobrake handling.
- Lower Airspace Altitude (feet): Threshold used for above/below 10,000 procedures.
- Maximum Bank Angle (1-4): Desired bank angle selector setting.
- Packs Restore Altitude (ft AGL): Altitude gate for restoring packs after takeoff.
- Set Lower Display Unit: Lower DU selection used during cockpit initialization.
- Default Transponder Code: Default squawk used during initialization.
- Gear Down Flaps: Flap setting that allows YAL to extend the landing gear automatically in final approach logic.
- Hide Captain/FO EFBs: Hides the EFBs during cockpit initialization.

### Views
- Main Panel / Pedestal / Overhead / FMS / Throttle / Upper Overhead View: Quick Look or X-Camera view numbers used by procedure view changes.
- Apply QV0 to Default View and CG-related quick-view tools remain available where supported.
- When Tobii eye tracking is active, automatic view changes are suppressed.

### Instrument Panel Brightness
- Allows you to pre-configure panel/display brightness values used during cockpit initialization.
- Ignore All Brightness Settings: Prevents YAL from changing panel lighting.

### Misc
- Debug mode log: Enables verbose logging for troubleshooting.

## 5. Taxi Map, Routing and Guidance
### Overview
The Taxi Map shows the airport layout, the aircraft position and the active taxi route. It can be used both on the ground and in flight to prepare a departure or arrival taxi plan.

### Opening the Taxi Map
Open the map via `Plugins -> Yet Another Linda -> Taxi Map` or an assigned command. The map can remain closed while taxi guidance continues through the popup and voice callouts.

### Toolbar and Controls
- ARR / DEP: Switch between arrival and departure mode.
- SRC AUTO / SRC SCN / SRC GLB: Choose which taxi data source should be used.
  - `AUTO`: lets YAL decide between scenery and global data.
  - `SCN`: use scenery/add-on airport data.
  - `GLB`: use global airport data.
- NORTH UP / HDG UP: Change map orientation.
- ZOOM - / ZOOM +: Change zoom level.
- FIT: Fit the route or airport into the window.
- CENTER / FOLLOW: Center once on the aircraft or follow it on the ground.
- AUTO: Return to automatic routing and clear manual route edits.
- MANUAL: Keep the current route and prevent automatic replacement.
- EDIT / EDIT ON: Edit the current route.
- DRAW NEW / DRAWING: Draw a new custom route.
- UNDO: Undo the last edit or draw action.
- A- / A+: Change taxiway label size.

### Automatic Routing
For departure, YAL routes from the current stand or pushback end position to the selected runway entry or hold-short point. For arrival, YAL routes from the runway exit area to the selected gate or another suitable nearby gate.

If the aircraft deviates far enough from the planned route, YAL can recalculate from the current position. With BetterPushback installed, YAL can also use the pushback plan to improve the initial departure route. In `AUTO` source mode, YAL may also fall back between scenery/add-on and global airport data if one source produces an invalid route.

### Manual Routing
#### EDIT
Use EDIT to adjust an automatically generated or already existing route.
- Drag handles to reshape the route.
- Drag the start or end handle to change the route start or destination.
- Right-click a point to delete it.
- Turn EDIT off to resume normal guidance.

#### DRAW NEW
Use DRAW NEW to create a custom freehand route.
- Click to add points in the order of the route.
- The first point becomes the route start, each further click extends the route, and the last point is the current route end.
- If the last click hits a ramp/gate marker, YAL treats it as the route end ramp/gate.
- Drag a waypoint to move it.
- Right-click a waypoint to delete it.
- Use MANUAL if you want to keep the custom route.
- Use AUTO to return to automatic routing.

### Taxi Guidance
Taxi guidance can be spoken, shown in the taxi popup, or both. Typical guidance includes:
- Turn left/right on Taxiway ...
- Continue straight on Taxiway ...
- Taxi via Taxiway ...
- Leave RWY ... to left/right on Taxiway ...
- Runway crossing warnings
- Enter departure runway ...
- Turn to backtrack on Runway ...
- Backtrack on Runway ...
- Align with departure Runway ...
- Threshold ahead in ... meters
- Taxi to Gate ...
- Gate in ... meters / Stop
- Taxi complete

Taxiway letters are spoken using NATO spelling where appropriate. The taxi popup can be moved and its position is saved.

### Auto Taxiing (Experimental)
Auto Taxiing uses the active taxi route to steer and control taxi speed.
- Enable it with the setting `Auto Taxiing (Experimental)` or the `Toggle Auto Taxiing` command.
- Use `Toggle Auto Taxi Pause` to pause or resume it.
- Voice and visual taxi guidance can be used together with Auto Taxiing.
- Auto Taxiing should always be monitored by the pilot.

### Arrival Gate Guidance
When taxiing to the gate, YAL can provide an initial `Taxi to Gate ...` call, later turn/distance callouts and stop guidance. Taxiing is considered complete when the aircraft reaches the parking position and/or the parking brake is set near the destination ramp. If the planned stand is clearly wrong and another nearby stand is obviously the one being used, YAL may retarget to the nearer stand.

## 6. Navigation, Weather and Approach Handling
### SET ILS / Approach Setup
YAL supports ILS, LOC, LDA, IGS, GLS, LPV and RNAV approach setup.

In Auto mode, YAL can set the relevant frequencies, channels and courses automatically. In Voice Advice Only mode, YAL announces the targets for manual entry. A one-time FMC page reminder may still be given where useful, but the procedure no longer depends on the FMC page staying open.

The optional custom-port SCAT-I simulation is supported only when its Approach Ref API reports the selected procedure as available. This requires both the SCAT-I tablet option and valid approach data. Preparation follows the LPV-style receiver/course policy: YAL sets/checks the Captain channel and course, and uses the FO receiver only for a suitable supporting navaid when available. It does not require the FO course to match and does not treat SCAT-I as an autoland procedure. YAL preserves the five-digit channel, including its leading zero (for example, `08870`), and Auto mode enters it through the Captain MMR keypad and ACT/STBY. The course comes from the dedicated SCAT-I snapshot. The technical SCAT-I receiver mode remains GLS, but readbacks identify SCAT-I and do not announce Autoland Armed for SCAT-I. Auto-Unicom reports established SCAT-I only after actual lateral GLS-family capture on the routed receiver, not from static availability. Upstream Zibo and older APIs retain their existing behavior.

Approach Ref identifiers retain their meaningful punctuation, including `SCAT-I`, `J22-Z` and `LOC_GS`. If a recognized SCAT-I selection has invalid or mismatched API data, YAL reports it unavailable instead of substituting a different LPV or GLS approach on the same runway.

Not every approach has a tunable frequency or channel. For RNAV approaches, YAL may explicitly report that no tunable approach frequency/channel exists and then announce the final approach course instead.

### Approach Course Handling
YAL announces and sets approach courses according to the selected approach and runway. It correctly distinguishes between magnetic and true-course cases where required and supports non-ILS approach families such as LOC, LDA, IGS, GLS, LPV and RNAV.

### Weather / METAR Handling
YAL uses METAR data for weather reports, visibility and runway-related RVR where available. Weather callouts identify the reported QNH and, for the nearest airport, also the simulated QNH if it differs or no pressure is reported. For altimeter setting and local QNH advice, YAL uses only the QNH actually simulated at the aircraft. The first valid reading is used immediately. A changed reading must remain stable for six seconds before YAL uses it. If simulated QNH is unavailable, no local pressure setting or advice is issued. Departure and nearest-airport METAR refreshes are limited to preflight. Destination METAR remains available for descent and arrival weather logic.

### Update Check
If enabled, YAL checks at startup whether newer YAL or Zibo versions are available and shows an update popup if appropriate. Stable builds use the stable YAL feed by default; the `Show beta updates` setting switches YAL to the prerelease feed used for beta/RC builds.

## 7. Trim Advice Popup and Voice Advice Controls
### Trim Advice Popup
The trim popup is intended to make manual takeoff-trim setting easier in Voice Advice Only mode.
- It shows the current trim, the target trim and an up/down direction arrow.
- It opens automatically with the Before Takeoff takeoff-trim advice in Voice Advice Only mode.
- It closes about 5 seconds after the target is reached or after the last trim input.
- Its position is saved.
- The `Toggle Trim Advice Window` command can open it manually while a valid takeoff-trim target exists. In that case it remains open until toggled off or until the trim context ends.

### Voice Advice Repeat Controls
- `Voice Advice Repeat Skip (cycles)` reduces how often the same advice is repeated.
- `Voice Advice Max Repeats` can stop endless repetition by automatically skipping a step after the configured number of identical repeats. Use `0` or `99` to disable this limit.
- `Step Once (Advice Only)` executes exactly the current requested step once and is intended for use in Voice Advice Only mode.
