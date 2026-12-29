# Vendored Terminus

- Upstream: <https://github.com/Revealer-team/Terminus>
- Commit: `ab98ffe002422df52f26d3480f6e839ac982f51f` (main, 2026-12-28)
- KASLR memory-pressure fix: `413245efd3ffce3d4d91f711784503b4417673a4`
  (`Bound KASLR memory pressure dynamically`, #60, 2026-12-28)
- License: GNU GPL v3 (see `LICENSE.txt`)

The upstream kernel engine is vendored from `ab98ffe`, with
`sources/kaslr/kaslr_slide.c` synced from the upstream #60 fix (`413245e`) plus
a local high-memory reserve floor for devices reporting 5–6.5 GiB available:

- `sources/kaslr` — freed-stack KASLR disclosure and exact-kernelcache layout parser
- `sources/krw` — ANE/socket carrier, MTE-tagged pointer handling, dynamic target selection
- `third_party/libgrabkernel2`, `third_party/partial`
- `resources/*.hwx` — all sealed carrier models named by `target.m`

Previous Facet-local modifications (`target_profile.*`, lara bridge/vendor files,
the old XPF dynamic-profile handoff, and per-device profile rows) were removed.
Kernel addresses, KASLR, carrier selection, MTE pointer handling and pointer
lifetime rules now come exclusively from upstream Terminus.

## Additive RemoteCall integration

`Sources/RemoteCall/demo_target.{h,m}` and
`Sources/RemoteCall/remotecall/{layout.h,duo_milestone.*,duo_worker_io.*}` are
copied from upstream `demo/app/`. The only local change is an additive
operation-callback API in `duo_milestone.h/.m`
(`krw_duo_perform_operation` and `RCDuoRemote*` helpers) so Facet can run
SpringBoard actions inside the same verified socket-only Duo session without
altering the upstream carrier, KASLR or restore logic.

`sources/krw/krw_socket.m` / `krw_internal.h` also carry a local socket
carrier safety change: the fake receive queue is now armed only for the
duration of a public read/write operation and parked (original six queue
words restored, byte count zero) on every exit path. This keeps the socket in
a kernel-safe state between operations so a jetsam kill / socket close cannot
walk app-page pointers. `pageAlias` and `scratchAddress` are retained in the
carrier state for re-arming.

`sources/krw/krw_ane_write.m` carries one legacy-S9 completion fix: between
`053b9a1` and `ab98ffe`, subtype 9 + legacy plane geometry selects the native
one-map `zero_s9_template`, whose ANE load completes successfully
(`loaded=1`, handle nonzero, no error) instead of hitting the legacy pinned
post-store reject. Accept that completion only when the template shape is the
proven `numInputs=10 / numOutputs=1` (same shape as `zero_s6_template`) and
`zeroMapCount=1`. The failure message now also prints inputs/outputs/exception
for future diagnostics.

Follow-up from the A18 Pro device panic (`AppleH16ANEInterface.populateBindIO`
`brk #0x800` during `programLoadFromMachoFile`): a completed one-shot ANE
primitive was left live until the delayed unload timer ran, so the next model
program creation ran with that live malformed program state. `KRWContext` now
acknowledges and synchronously drains the unload of completed results whenever
the caller does not retain the result ticket (`zero64`, `write64_max`,
`aneRead64`). H17 legacy also uses the transient-zero plan
(`transientZeroWrite=YES`), matching the earlier H17 legacy profile capability
set, so init skips the 1,056-field exact-scratch warmup and goes straight to
the socket carrier. `write64_max` also accepts the H17 completed shape
(`numInputs=7 / numOutputs=1`).

Validation boundary:

- Upstream Terminus `main-latest` Demo reached `READY` and its socket-only
  RemoteCall was validated on the user's `iPhone19,7 / 24A446` in an earlier
  offline-kernelcache run.
- Facet's new build has only been host-built in this environment; it has not
  been installed or run on a physical device.
