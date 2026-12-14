# QuickPad profiling on synthetic fixtures

Run on macOS with Xcode and Python 3. The script compiles an optimized probe from a disposable source copy and uses a separate settings and recovery directory under `/tmp`. The output prints the evidence directory. An optional second argument selects a local Git revision as the baseline.

```bash
./perf/refinement/run.sh edit 5f32948
./perf/refinement/run.sh large
./perf/refinement/run.sh visual
./perf/refinement/run.sh cycles
./perf/refinement/run.sh retry
./perf/refinement/run.sh interruption
```

The `large` case uses a 1.5 MiB Unicode text document. The `edit` and `large` cases insert twelve characters using NSTextView, verify session output and exercise undo and redo when available. The comparison measures synchronous action latency. It does not measure keyboard-to-screen latency. The `cycles` case follows 300 document lifetimes during 100 cycles. The `retry` case injects one failed recovery write in the disposable probe. The `interruption` case kills only its child probe after a persisted edit and verifies recovery in another process.

Each stage lists elapsed milliseconds, physical footprint in bytes, current and peak RSS in bytes, and cumulative CPU seconds. The recovery write counters include encoded JSON bytes. They do not measure physical device traffic or prove data reached stable storage.

To inspect a live process, set `QUICKPAD_PROBE_READY` to an unused path to pause at the end of the document cycles. Set `QUICKPAD_PROBE_TEARDOWN_READY` to sample after the owner has been released. Sign a disposable probe with debugging entitlements if your host requires them for attachment. The distributed app signature stays untouched.
