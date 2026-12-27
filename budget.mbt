///|
/// Lowest observed inclusive score cutoff that fits the requested playback time.
#derive(Eq, Debug)
pub(all) struct Budget {
  cutoff : Double
  playback_us : Int64
  windows : Int32
}

///|
/// Overlapping detections across species cost only one listen per track.
/// Track changes reset the clock. Returning None early avoids overflowing a
/// cross-file sum even when individual timestamps approach Int64 limits.
fn estimate(
  sorted : Array[Detection],
  cutoff : Double,
  limit : Int64,
) -> Budget? {
  let mut used = 0L
  let mut recording = ""
  let mut channel = 0
  let mut stop = 0L
  let mut windows = 0
  for d in sorted {
    if d.confidence < cutoff {
      continue
    }
    if recording != d.recording || channel != d.channel {
      recording = d.recording
      channel = d.channel
      stop = 0L
    }
    let extra = (d.end_us - stop.max(d.start_us)).max(0L)
    if extra > limit - used {
      return None
    }
    used += extra
    windows += 1
    stop = stop.max(d.end_us)
  }
  Some({ cutoff, playback_us: used, windows, })
}

///|
/// Select a cutoff for unpadded playback. Equal scores always stay together.
/// No result means that no nonempty cutoff fits. Complexity O(n log n).
pub fn fit_budget(
  detections : Array[Detection],
  limit_us~ : Int64,
) -> Budget? raise InvalidData {
  guard limit_us >= 0L else { raise BadOption("limit_us") }
  let sorted = detections.copy()
  let scores : Array[Double] = []
  for i, d in detections {
    validate_detection(d, i)
    scores.push(d.confidence)
  }
  scores.sort()
  sorted.sort_by(fn(a, b) {
    if a.recording != b.recording {
      a.recording.compare(b.recording)
    } else if a.channel != b.channel {
      a.channel.compare(b.channel)
    } else {
      a.start_us.compare(b.start_us)
    }
  })
  let mut lo = 0
  let mut hi = scores.length()
  let mut best = None
  while lo < hi {
    let m = lo + (hi - lo) / 2
    match estimate(sorted, scores[m], limit_us) {
      None => lo = m + 1
      Some(found) => {
        best = Some(found)
        hi = m
      }
    }
  }
  best
}
