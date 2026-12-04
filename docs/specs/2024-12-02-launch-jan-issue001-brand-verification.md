# ISSUE-001: Verify & Reserve Brand Assets

## Decision

- **App name**: `hadir` — confirmed in pubspec.yaml, MaterialApp.title, AndroidManifest label.
- **Package name**: `id.hadir.app` — confirmed in pubspec.yaml, build.gradle.kts namespace/applicationId, AndroidManifest package attribute.
- **Version**: `1.0.0+1` — confirmed.
- **Domain status** (all three candidates already registered/resolving):
  - `hadir.id` → resolves (103.167.34.28), parked "Domain welcome page for" page active. Not available for fresh registration in current state.
  - `hadir.app` → resolves (192.64.119.237). Not available for fresh registration.
  - `hadir.com` → resolves, active content. Already taken.
- **Play Store search**: Could not execute via Ollama web_search; requires manual verification. TODO.
- **DJKI trademark search (class 9, 42)**: Attempted via PDKI (pdki.kemhukam.go.id) — site returned 000/no content. Attempted WIPO brand database — accessible but requires manual search. Result: Not completed in this session; needs manual follow-up.

## Actions taken

- Created `launch-jan` branch from `main`.
- Verified pubspec.yaml: `name: hadir`, `package: id.hadir.app`, `version: 1.0.0+1`.
- Verified android/app/build.gradle.kts: `namespace = "id.hadir.app"`, `applicationId = "id.hadir.app"`.
- Verified android/app/src/main/AndroidManifest.xml: `android:label="Hadir"`, `android:package="id.hadir.app"`.
- Checked DNS resolution for hadir.id / hadir.app / hadir.com — all resolve to IPs (already registered).
- Attempted PDKI trademark search — site accessible but no search results returned in automated check.
- Attempted WIPO brand database — accessible at wipo.int/branddb, requires manual search.

## Follow-up (not completed in this session)

- [ ] Manual Play Store search for "Hadir" in Tools/Events category — confirm no identical app.
- [ ] DJKI trademark search (class 9, 42) for "Hadir" via PDKI website — manual search required.
- [ ] Domain registration strategy: if fresh .id/.app domains needed, research PANDI registrar or alternative TLDs.
- [ ] Decide whether to use existing domains, attempt acquisition, or choose different names.
- [ ] Produce final decision doc with chosen name + package name + domain list for stakeholder approval.

## Acceptance criteria (per ISSUE-001)

Decision doc with chosen name + package name + domain list.