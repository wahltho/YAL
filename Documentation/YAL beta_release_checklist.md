# YAL Beta Release Checklist

Use the existing release workflow and separate beta depot. Publishing a beta
must not promote it to Stable or change installed user/provider preferences.

## 1. Prepare and Verify

1. Confirm the current `beta` branch, changes since the last release, and an
   unused prerelease version. Do not recreate or reset the branch.
2. Keep the release version consistent in `definitions.lua`, `version.ini`,
   `README.md`, the manual source/PDF and `skunkcrafts_updater_beta.cfg`.
   Leave `skunkcrafts_updater.cfg` at the current Stable version. `version.txt`
   identifies native SASL, not YAL.
3. Update release notes under `.github/releases/` and regenerate/check the PDF.
4. Run Lua syntax checks, relevant regression suites, the release-packaging
   tests, SASL-limit guard and `git diff --check`.
5. Build the exact beta package with `.github/scripts/package_yal_release.py`.
   Verify all payload hashes and both updater configs. Exclude Git internals,
   `Documentation`, `tools`, credentials and user output from the install ZIP.
6. Commit and push the verified release preparation on `beta`.

## 2. Publish GitHub Prerelease

1. Manually dispatch `.github/workflows/github-release.yml` on `beta` with
   `channel=beta`, the prepared version, `draft=false` and the release notes.
2. Wait for successful completion. Verify the `v<version>` tag targets the
   intended commit, the release is public and marked as a prerelease, and
   Stable remains GitHub's latest normal release.
3. Download and archive the official ZIP, TXT file list and Toolkit JSON
   manifest. Verify the downloaded archive size, SHA-256 and every payload.

## 3. Publish SkunkCrafts/Bunny Beta

1. Preview and run the existing Syncovery profile
   `YAL Sync with Skunk Depot Beta` to synchronize the project into the local
   beta depot. Check the preview and verify its payload against the release.
2. Set `version|<version>` in the beta depot's
   `skunkcrafts_updater_config.txt`. Do not change the Stable depot.
3. From `/Users/wahltho/Documents/Projects/Skunk_Depot`, run:
   ```bash
   python3 /Users/wahltho/Documents/Projects/Scripts/xpdepot.py custom "YAL Beta" update
   ```
4. Purge Bunny's beta metadata and pull-zone cache with the existing private
   admin tooling. Never put its credentials in the repository.
5. Verify the unlocked public config, version feed, whitelist and payload
   checksums. Compare local and remote depot inventories for missing/obsolete
   files; uploads alone do not prove obsolete remote files were removed.
6. Confirm Stable still reports its previous version. The GitHub ZIP includes
   both client configs; depot metadata/config generation is handled separately
   by `xpdepot.py`, not by uploading the ZIP to Bunny.

## 4. Verify Toolkit Availability

1. Use the actual released MTK with the live trusted catalog and production
   GitHub release resolver. Check Beta selects the new prerelease for Zibo and
   LevelUp while Stable continues to select the normal release.
2. Verify artifact identity, hashes, protected configuration/output paths and
   restart metadata. Exercise install/update/repair/backup/restore only in a
   disposable installation; never touch a running simulator for release tests.
3. Archive the verification receipt. A local catalog edit or a GitHub release
   alone is not proof of actual Toolkit availability.

## 5. Close Out

1. Update the local handoff with commit/tag, release URL, channel checks and
   verification limits. Distinguish source checks from simulator acceptance.
2. Leave the branch on `beta`. Do not bump the next development version or
   publish forum/Discord posts without the maintainer's instruction.
