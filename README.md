# Callmarks

[![MoonBit checks](https://github.com/sqa2022/callmarks/actions/workflows/stable_check.yml/badge.svg)](https://github.com/sqa2022/callmarks/actions/workflows/stable_check.yml)

**Review bird sound detections on the right recording and the right clock.**

BirdNET Analyzer’s combined Raven table uses one clock across recordings. An observation at 62 seconds can belong at second 2 of the next file. Callmarks reads the per-file offset, coalesces overlapping windows and exports a label track for a single recording and channel.

## Try it

With a [MoonBit toolchain](https://www.moonbitlang.com/download), run these commands from the repository root.

```sh
moon check --deny-warn
moon build
moon test
moon run cmd/main
```

The [example](cmd/main/main.mbt) uses invented rows in the BirdNET Raven format. The second recording starts a minute into the combined timeline. Its two high-scoring great tit windows start at seconds 62 and 64. Run the demo to get the following tab-separated line for `pond.wav`.

```text
2.000000	7.000000	Parus major
```

The two three-second windows overlap by one second, so the listener reviews five seconds. A low-confidence blackbird window is excluded. The first recording is left on its own timeline.

## Offline browser tool

Run the following from the checkout root with Node.js 20 or later. If the toolchain lives in a custom directory, pass its core library directory to the second command.

```sh
moon build --target js --release bridge
node tools/build-web.mjs
node tools/test-wav.mjs
```

Open `_build/Callmarks.html` in a browser. The Chinese interface accepts a file or pasted table, lists recording/channel pairs and previews the first 200 labels. Use the time-budget control to set a threshold for the whole batch. Download a full Audacity track for the selected recording or one TSV log for all recordings. All processing runs locally. The generated file embeds the converter, example and license notices.

### Hear a detection

Select a track and choose **打开本地 WAV**. Check the directory if several recordings share the same filename. The browser can only verify the base name, channel and time bounds. Click **波形** on a row to see its peak-scaled waveform, then **播放片段** to hear just that channel. Choose **停止** to stop. The label export works with or without audio.

The player reads the RIFF headers and the selected byte range from a local file. It accepts 16- and 24-bit integer PCM WAV (format code 1, 8–96 kHz). Each preview is limited to 32 MiB of interleaved data and 8,388,608 frames. For longer selections, use the exported labels in Audacity. The tests generate short multichannel buffers in memory and require no sound device.

### Check the original samples

After building the HTML, save [BirdNET Analyzer's example recording](https://github.com/birdnet-team/BirdNET-Analyzer/blob/c9f99fa4e0f9bcaf4db7b55a1907e11e85013737/example/soundscape.wav) outside the checkout. Run the following optional check with Python 3 and Node.js.

```sh
python tools/verify-soundscape.py /path/to/soundscape.wav
```

The test constructs a Raven table with 120 one-second selections on a clock starting at second 60. It converts them to local labels, reads each excerpt through the bundled player and compares the concatenated PCM bytes with Python's `wave` reader. All 5,760,000 samples matched on this 48 kHz mono file. The recording is real. The test labels are synthetic and measure timing only. No audio is bundled or uploaded.

## Convert a local file

The command-line tool uses Node.js 20 or later and the MoonBit JS backend. It has no npm dependencies.

```sh
moon build --target js --release bridge
node tools/callmarks.mjs tracks examples/pond.tsv
node tools/callmarks.mjs labels examples/pond.tsv --recording pond.wav --cutoff 0.5
node tools/callmarks.mjs log examples/pond.tsv --gap-ms 250
node tools/callmarks.mjs budget examples/pond.tsv --seconds 5
node tools/test-cli.mjs
```

Use a UTF-8 terminal or redirect stdout to a UTF-8 file. A dash as the input path reads stdin. A missing recording, invalid option or malformed table writes diagnostics to stderr and exits with status 1. A valid track whose detections fall below the cutoff yields an empty label file.

## Library

Use `sqa2022/callmarks` in a source checkout. The example package shows the import. The library works on tables and times. The browser handles local audio access.

```moonbit
let rows = @callmarks.read_birdnet(table)
let clips = @callmarks.review(rows, min_confidence=0.5, gap_us=250000L)
let text = @callmarks.audacity(clips, recording="pond.wav", channel=1)
```

The caller supplies a table string and handles `InvalidData`. Write the resulting string as UTF-8 and import it as a standard label track in Audacity.

| Field | Meaning |
| --- | --- |
| Begin Path | Recording key, matched literally after trimming |
| Channel | Positive channel number, starting at one |
| Scientific Name | Exact species key and output text |
| Begin Time (s), End Time (s) | Their difference gives the duration |
| File Offset (s) | Start time within the recording |
| Confidence | Finite score between zero and one, inclusive |

The reader accepts a TSV header, reordered and extra columns, a leading BOM and LF or CRLF endings. It decodes doubled quotes in quoted cells, including recording paths. A quoted metadata field may contain a tab. Recording and species keys cannot contain tabs because they are written to tab-separated output. Each record must fit on a single line. Use decimal seconds with up to six fractional digits. Malformed input raises a line-numbered error.

## Counting time

`review` validates every window and filters on an inclusive score cutoff. It groups by recording, channel and exact species name, sorting an array of indices in O(n log n) time with O(n) memory. The original rows stay in place. Each clip retains zero-based row indices in chronological order and its peak score.

A gap tolerance allows short pauses inside one review clip. Only the union of the detection windows contributes to `covered_us`. That duration measures coverage by the detector. It cannot tell you how long the bird sang.

## BirdNET CSV

Use `read_csv(text)` for `BirdNET_CombinedTable.csv` and individual CSV exports. The reader accepts Start (s), End (s), Scientific name, Confidence and File in any order. File-relative times are preserved. A Channel column takes precedence over the optional `channel` argument (default 1). Commas and doubled quotes are supported inside quoted fields. Each record must fit on one physical line.

`read_table(text)` selects the Raven reader for a tab-separated header and CSV otherwise. Both readers reject malformed rows with a physical line number.

## Listen once across species

`listen(clips, recording="pond.wav", length_us=60000000L, before_us=500000L, after_us=1000000L)` produces a playback queue. It adds context within the file bounds and combines passages that overlap or touch, even for different species. Each passage keeps indices into the original clips for display. An event extending beyond the known recording length is reported as an error.

`frame_range(start_us=2000000L, end_us=7000000L, sample_rate=48000, frames=480000)` returns `(96000, 336000)`. The start frame is included and the stop frame is excluded. To keep every intersecting frame, fractional starts round down and fractional ends round up.

## Reuse manual annotations

Read standard Audacity time labels via `read_audacity(text)`, including unlabelled regions and points. `excerpt(marks, from_us=1000000L, to_us=4000000L)` returns a label track aligned to a three-second audio cut. It clips regions at the boundaries and assigns points on the cut to the following excerpt. Spectral frequency rows are outside this format.

## Check a detector against a labelled recording

`agreement(rows, marks, recording="pond.wav", species="Parus major", min_confidence=0.5)` compares time covered by detections and manual regions, taking the union on each side to avoid double counting. Bridged gaps and playback padding never count as detections. A separate pair of counts tracks manual points inside and outside detections. Only interpret unmatched detector time as error if the recording was exhaustively annotated for that species.

## Trace decisions back to the detector

`review_log(rows, min_confidence=0.5, gap_us=250000L)` returns a tab-separated log of every surviving clip. The covered and gap columns separate evidence from the intervening silence. The last column lists one-based positions in the input detection array in playback order, excluding headers and blank lines. Recording and species strings starting with a spreadsheet formula marker or apostrophe get a leading apostrophe in this report only.

## Work within a listening budget

For ten minutes of review, call `fit_budget(rows, limit_us=600000000L)`. The result gives the lowest observed confidence threshold that fits, the time to play the raw windows and the count retained. Playback counts overlapping species once on each recording and channel and excludes padding and silent gaps. Equal scores stay together. If the highest score group is already too long, the result is `None`.

## Format references

- [BirdNET Analyzer’s description of the combined Raven table](https://github.com/birdnet-team/BirdNET-Analyzer/blob/6c58a8607f79b2af3e1e78c5966ae1a8148a7c7b/docs/usage/gui.rst)
- [BirdNET Analyzer’s Raven export columns and writer](https://github.com/birdnet-team/BirdNET-Analyzer/blob/6c58a8607f79b2af3e1e78c5966ae1a8148a7c7b/birdnet_analyzer/analyze/core.py#L1204-L1244)
- [Audacity standard text labels](https://manual.audacityteam.org/man/importing_and_exporting_labels.html)

[MIT license](LICENSE)
