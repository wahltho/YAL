# Optional Helper Provider Integration

Source implementation: beta 4.9b1, 2026-12-14. No Helper installation or
SayIntentions activation is assumed. The installed local/remote Hoppie settings
are not changed by this source work.

Credential follow-up: 2026-12-16, unreleased source change after 4.9b1.

## Credential Length And Save Verification

Both masked credential fields accept empty input or up to 256 printable ASCII
bytes, excluding whitespace, backslash and both quote characters. One shared
limit covers the setting definitions and setup controls. Typing and clipboard
input are validated in full, never silently filtered or truncated. Entering
257 bytes is explicitly rejected without changing accepted memory, preferences
or the published configuration. Accepted Hoppie codes are published unchanged.

The same validation runs before settings repair and persistence. Valid older
settings migrate without losing either provider's credential. Invalid persisted
input is retained for explicit correction, not replaced with an empty default;
publication remains blocked until correction. No Helper is required to save
Hoppie settings or use unrelated YAL features.

Staged-file verification remains a strict comparison of the complete settings,
including both credentials. A mismatch now identifies a known setting name and
the expected/read types and string byte lengths. Raw values, unknown setting
names and exception payloads are not logged. Equal lengths do not establish
equality. Only the existing save-slot numeric/string normalization is allowed.

The reported `unable to verify saved settings` is a separate investigation:
credential length alone did not reproduce it in the offline fixture. The new
diagnostic does not establish its cause or prove that extending the length
resolves it. An invalid-code server response also does not prove which value
the customer's installation transmitted.

`tools/probe_hoppie_sasl_roundtrip.lua` is an explicit host-only probe using
the production settings module and actual SASL `info` read/write functions.
It uses uniquely named temporary files and synthetic credentials only, never
live preferences, Helper configuration or network requests. Run it with
`dofile("/absolute/checkout/tools/probe_hoppie_sasl_roundtrip.lua")` from a
SASL Lua context. It covers both providers, empty/16/17/32/256-byte mixed and
numeric-only strings, restart reads and 257-byte rejection, then removes its
temporary files. It is not automatically loaded or included in release ZIPs.
Without SASL it reports SKIP, not PASS. Native SASL execution remains pending:
standalone native loading is not a valid replacement for the X-Plane host and
was unsuccessful. No simulator action was performed for this source change.

## Ownership And Lifecycle

The existing settings/setup/yal paths own `HOPPIENETWORK` (default `HOPPIE`),
`HOPPIEID` and separate `HOPPIESIID`. There is no YAL HTTP client or FMC change.
Only Helper configuration API version 1 enables the SI selector. Its capability
is independent of communication readiness and disabled state. Optional status
refs are rediscovered at most once per second in the existing YAL tick;
missing/old/unknown/wrong-type surfaces
do not block ordinary YAL use. Helper preferences can override the YAL selector.

YAL owns `YAL/hoppie/config_seq`, `network`, `si_logon` and legacy `logon`.
Initialization registers/resets sequence 0 first, then clears any retained legacy
logon without yielding. The desired snapshot is committed in one callback:
sequence 0, all three strings, positive sequence last (INT_MAX wraps to 1).
SI always projects an empty legacy logon, including with no compatible Helper.
The stored Hoppie key is retained. Identical ordinary settings reads do not
publish another commit. Recreated configuration refs can restart at sequence 1.

The existing writer now validates before persistence, stages through SASL,
checks readback and replaces the preferences before adopting/publishing. On
Windows, where rename does not replace an existing file, the original is held
in `.previous` until replacement succeeds and is restored on failure. If even
restoration fails, the error explicitly identifies the recovery file. This is
not a claim of crash-consistent or power-loss-safe multi-file transactions.
Read/repair failures preserve the accepted settings and signal no successful
change. Invalid explicit provider or nonempty SI input cannot silently become
Hoppie. An explicit active-key clear is saved and committed as blocked, with
visible feedback. Keys are masked even while editing and never put in logs.

Full X-Plane restart remains necessary for pinned provider/active-key/source
changes. Publishing is immediate after save, even in RESTART_REQUIRED. YAL
finds but never creates/writes `helper_api_version`, `active_network`,
`config_source`, or `config_state`.

## Voice Scope

Only sequence-backed Hoppie voice events receive a typed local event identity
and per-event speech key. They bypass text/packet time dedupe and pending queue
same-text merging. Re-observing the same sequence produces no second event;
binding/rebinding/reload baselines the current counter instead of replaying it.
Legacy poll-count suppression, including secondary-ATIS handling, and ordinary
procedure/taxi speech dedupe remain unchanged. For sequence-backed publications
the Helper owns duplicate-response/poll-echo suppression, not YAL text matching.

The Helper's text-before-sequence mailbox has no ACK: rapid overwrites can be
missed. Weather voice does not prove that the FMC accepted/stored the weather.
No lossless delivery or exactly-once claim is made. Native speech backend and
provider activation are not qualified by these Lua tests.

## Verification

`lua tools/test_hoppie_integration.lua` exercises actual production functions
and the complete settings/setup modules using credential-free SDK/file mocks:

- Old settings migration; no Helper/no keys; unrelated settings changes.
- Interleaved registration for saved SI with absent/retained legacy refs;
  incomplete sequence 0, positive commit, wrap and reload reuse.
- Immediate desired publication, Hoppie key restoration, active-key clear.
- Write/throw/readback/replace/read/repair failure and Windows rollback.
- Initial repair failure preserves saved OFF switches and the original key;
  an invalid stored provider cannot erase the stored Hoppie key on correction.
- Strict provider/credential validation; 16/17/32/256 bytes through both real UI
  event paths, settings save/reload/migration and exact DataRef publication.
- 257-byte typing/paste/save rejection; invalid persisted input on startup and
  later reload; explicit correction, active-key clear and credential masking.
- Safe readback diagnostics for missing, truncated, changed-same-length and
  wrong-type fields, extra unknown fields, non-table reads and exceptions;
  failed writes do not adopt, publish or replace the accepted configuration.
- Missing/old/v1/unknown/disabled Helper, wrong types, delayed rediscovery,
  Helper-owned ref non-ownership, PREFS override status.
- Auto/readback and Voice Advice modes; distinct same-text events before
  queue execution, same-event suppression, rebind baseline, counter wrap,
  post-bind/pre-first-tick delivery, unchanged legacy and general speech dedupe.

These are source/offline regression results, not native SASL settings-I/O,
Helper transport, LevelUp/upstream in-simulator, or authenticated SI evidence.
No build, deployment, preference activation, simulator reload or live traffic
is part of this verification. Real Helper pin/restart/invalidation behavior is
owned and tested in the Helper project, not reimplemented in YAL fixtures.

Final source verification (2026-12-16): 38 Lua test invocations passed (36 scripts plus both
Auto-Unicom review-boundary modes). Modified Lua syntax and diff checks passed.
The SASL limits guard passed with the already-known warnings in unchanged
procedure/taxi code. No Helper API extension was needed for this YAL scope.
