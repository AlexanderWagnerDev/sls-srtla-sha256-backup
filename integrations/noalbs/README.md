<!-- SPDX-License-Identifier: MIT -->
<!-- SPDX-FileCopyrightText: 2026 Alexander Wagner -->
# Native NOALBS adapter (`SlsSrtla`)

A stream server type for [NOALBS](https://github.com/NOALBS/nginx-obs-automatic-low-bitrate-switching)
that reads this server's native `stats.v1` format. It is kept here as a patch
against a pinned upstream commit until upstream NOALBS takes it; released NOALBS
versions do **not** know the `SlsSrtla` type. Until then, use the
`&slsstats` / `&openirlstats` fallbacks with stock NOALBS
(see [`docs/API.md`](../../docs/API.md)).

| | |
|---|---|
| Patch | [`0001-add-sls-srtla-stream-server.patch`](0001-add-sls-srtla-stream-server.patch) (`git format-patch`, applies with `git am` or `git apply`) |
| Upstream base | `0202a7fb015c3f9de757757b976ed8e91685cd81` (v2.21.3 plus one commit) |
| Adds | `src/stream_servers/sls_srtla.rs`, the module registration in `mod.rs`, a README section |
| Build | `scripts/noalbs-native-build.sh [dir]`: fetch, apply, run the adapter tests, build |
| Live check | `NOALBS_NATIVE_BIN=… scripts/noalbs-live-check.sh …`, CI job `noalbs-native` |

## Configuration

```json
{
  "streamServer": {
    "type": "SlsSrtla",
    "statsUrl": "https://relay.example/stats?key=sts_REPLACE_ME"
  },
  "name": "sls-srtla",
  "priority": 0,
  "enabled": true
}
```

No format flag: the adapter reads the default `stats.v1` body. Plain SRT and
SRTLA publishers work the same way.

## Behaviour

| Stats | Decision |
|---|---|
| HTTP error (404 for a wrong key or unknown stream, 429, 5xx), timeout (5 s), unreachable, malformed JSON, body over 256 KiB | Offline |
| `schema` other than `stats.v1` | Offline, with a warning naming the schema |
| `publisher_connected: false` (`gone`, `draining`, `reserved`) | Offline |
| connected, `bitrate_kbps: null` (first window not closed yet) | Previous scene |
| connected, `bitrate_kbps: 0` (no media for three windows) | Offline |
| otherwise | NOALBS' usual triggers in its usual order: offline, RTT offline, low, RTT low, normal |

- `rtt_ms` is used only when it is a finite, non-negative number. `null` never
  triggers. For SRTLA it covers the mobile path (see
  [`STATISTICS.md`](../../docs/STATISTICS.md#rtt)).
- `bitrate_kbps` above `u32::MAX` saturates instead of wrapping.
- Unknown fields are ignored: `stats.v1` only gains fields.
- The stats key never reaches a log line: URLs are logged without query,
  fragment and credentials, and reqwest errors are logged without their URL.
- `!bitrate` answers `1699 Kbps, 41 ms`; `!sourceinfo` adds latency, loss rate,
  dropped packets and, for SRTLA, active/total links.

## Tests

The patch carries 25 unit tests in `sls_srtla.rs`: parsing live, bonded and
offline bodies; every trigger at and next to its threshold; null and negative
RTT; saturation; unknown fields; other schemas and the compatibility shapes
rejected; URL redaction; the config round trip; and over a local HTTP server
200, 404, 429, 500, 503, malformed body, refused connection and timeout.

`scripts/noalbs-live-check.sh` with `NOALBS_NATIVE_BIN` runs the patched binary
against a live sls-srtla with real SRT media and an obs-websocket mock: it must
decide `Normal`, must not log the stats key, and must decide `Offline` within
20 s after the publisher stops.

## Updating the patch

```bash
bash scripts/noalbs-native-build.sh /tmp/noalbs-native
cd /tmp/noalbs-native
# edit src/stream_servers/sls_srtla.rs, then
cargo test --release sls_srtla && cargo fmt --check
git add -A src README.md && git commit -m "feat: add native sls-srtla stream server (SlsSrtla)"
git format-patch -1 --stdout > <repo>/integrations/noalbs/0001-add-sls-srtla-stream-server.patch
```

For a new upstream base, change `NOALBS_REF` in the script and in the
`noalbs-native` CI job together.

## Licensing

NOALBS is MIT. The patch is MIT; its context lines are upstream NOALBS
(copyright Brian Spit and contributors), the added code is new.
