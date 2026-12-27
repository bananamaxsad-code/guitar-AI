---
name: mobile-performance-testing
description: Use when profiling a release build, changing buffers or validating latency on a phone.
---
# mobile performance testing

Record device, build identifier, ABI, sample rate, route and thermal state. Compare 60 seconds each of mic only, camera only and combined activity. Collect at least 100 monotonic intervals per scenario. Example metrics include arrival-to-YIN, receipt-to-landmarks, and confirmed-event-to-frame. Give sample count, p50, p95, max and dropped observations.

Run a 15 minute sustained session, pause and verify AppOps stops both sensors. Use profile or release mode. Keep emulator, generated signals and physical glass-to-speaker latency in separate tables. Do not claim sensor capture latency from Dart callback timestamps.
