# Callmarks

**Turn overlapping wildlife detections into listening intervals.**

A detector flags a great tit at 0–3 s and again at 2–5 s. A reviewer can listen once, for five seconds. Callmarks keeps both row indices, the highest score and the time covered by at least one window.

## Run the example

Install [MoonBit](https://www.moonbitlang.com/download), clone this repository and run from its root.

```sh
moon check
moon build
moon test
moon run cmd/main
```

The demo prints `Parus major  2 windows  5000000 us covered`. The example uses invented detection rows. No recording or model is required.

## Interval semantics

The library groups by recording, channel and exact species name. It sorts a separate array of indices, then merges overlapping or touching windows in each group. The cost is O(n log n) time and O(n) memory. Input order is preserved in the original array. The output carries the indices in chronological order, with ties resolved by input position.

Times are integer microseconds. An optional gap allows silent pauses inside a listening interval. These pauses are excluded from `covered_us`. A detection window describes a region worth reviewing. Its length says nothing about how long the bird actually sang.

MIT licensed.
