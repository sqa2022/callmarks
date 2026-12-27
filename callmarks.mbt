///|
/// A detector window on one recording, with time in microseconds.
/// Channels start at 1. The end of a window is exclusive.
#derive(Eq, Debug)
pub(all) struct Detection {
  recording : String
  channel : Int32
  species : String
  start_us : Int64
  end_us : Int64
  confidence : Double
}

///|
/// A listening interval. Rows are zero-based positions in the original input.
/// covered_us counts the union of windows, excluding bridged silent gaps.
#derive(Eq, Debug)
pub(all) struct Clip {
  recording : String
  channel : Int32
  species : String
  start_us : Int64
  end_us : Int64
  peak : Double
  covered_us : Int64
  rows : Array[Int32]
}

///|
#derive(Debug)
pub(all) suberror InvalidData {
  BadWindow(Int32)
  BadOption(String)
  BadTable(Int32, String)
}

///|
fn valid_name(s : String) -> Bool {
  !s.trim().is_empty() && !s.contains_any(chars="\t\r\n")
}

///|
fn probability(v : Double) -> Bool {
  v.is_finite() && v >= 0.0 && v <= 1.0
}

///|
fn key_cmp(a : Detection, b : Detection) -> Int32 {
  if a.recording != b.recording {
    a.recording.compare(b.recording)
  } else if a.channel != b.channel {
    a.channel.compare(b.channel)
  } else if a.species != b.species {
    a.species.compare(b.species)
  } else {
    a.start_us.compare(b.start_us)
  }
}

///|
fn validate_detection(d : Detection, i : Int32) -> Unit raise InvalidData {
  guard valid_name(d.recording) &&
    valid_name(d.species) &&
    d.channel > 0 &&
    d.start_us >= 0L &&
    d.end_us > d.start_us &&
    probability(d.confidence) else {
    raise BadWindow(i)
  }
}

///|
/// Group by recording, channel and species before joining windows.
/// min_confidence is inclusive. gap_us=0 also joins touching windows.
/// Invalid windows raise an error even when below the confidence cutoff.
pub fn review(
  detections : Array[Detection],
  min_confidence~ : Double = 0.0,
  gap_us~ : Int64 = 0L,
) -> Array[Clip] raise InvalidData {
  guard probability(min_confidence) else { raise BadOption("min_confidence") }
  guard gap_us >= 0L else { raise BadOption("gap_us") }
  let order : Array[Int32] = []
  for i, d in detections {
    validate_detection(d, i)
    if d.confidence >= min_confidence {
      order.push(i)
    }
  }
  order.sort_by(fn(i, j) {
    let cmp = key_cmp(detections[i], detections[j])
    if cmp == 0 {
      i.compare(j)
    } else {
      cmp
    }
  })
  let clips : Array[Clip] = []
  for i in order {
    let d = detections[i]
    let last = clips.length() - 1
    if last >= 0 {
      let c = clips[last]
      if c.recording == d.recording &&
        c.channel == d.channel &&
        c.species == d.species &&
        d.start_us - c.end_us <= gap_us {
        // Count only the previously uncovered tail. The subtraction avoids
        // adding a gap to an endpoint near the limit of Int64.
        let tail = if d.end_us > c.end_us {
          d.end_us - (if d.start_us > c.end_us { d.start_us } else { c.end_us })
        } else {
          0L
        }
        c.rows.push(i)
        clips[last] = {
          ..c,
          end_us: if d.end_us > c.end_us {
            d.end_us
          } else {
            c.end_us
          },
          peak: if d.confidence > c.peak {
            d.confidence
          } else {
            c.peak
          },
          covered_us: c.covered_us + tail,
        }
        continue
      }
    }
    clips.push({
      recording: d.recording,
      channel: d.channel,
      species: d.species,
      start_us: d.start_us,
      end_us: d.end_us,
      peak: d.confidence,
      covered_us: d.end_us - d.start_us,
      rows: [i],
    })
  }
  clips
}
