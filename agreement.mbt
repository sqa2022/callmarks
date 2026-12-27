///|
/// Amount of time covered in a single species and track, in microseconds.
#derive(Eq, Debug)
pub(all) struct Agreement {
  shared_us : Int64
  detected_only_us : Int64
  marked_only_us : Int64
  points_covered : Int32
  points_missed : Int32
}

///|
fn merged_spans(regions : Array[(Int64, Int64)]) -> Array[(Int64, Int64)] {
  regions.sort_by(fn(a, b) { a.0.compare(b.0) })
  let out : Array[(Int64, Int64)] = []
  for (a, b) in regions {
    if out.last() is Some((x, y)) && y >= a {
      out[out.length() - 1] = (x, y.max(b))
    } else {
      out.push((a, b))
    }
  }
  out
}

///|
/// Compare the union of actual detector windows with a fully labelled track.
/// Match the species literally. Points contribute counts only.
pub fn agreement(
  detections : Array[Detection],
  marks : Array[Mark],
  recording~ : String,
  species~ : String,
  channel~ : Int32 = 1,
  min_confidence~ : Double = 0.0,
) -> Agreement raise InvalidData {
  guard valid_name(recording) && valid_name(species) && channel > 0 else {
    raise BadOption("track or species")
  }
  let windows = review(detections, min_confidence~)
  let pred : Array[(Int64, Int64)] = []
  let labels : Array[(Int64, Int64)] = []
  let points : Array[Int64] = []
  for w in windows {
    if w.recording == recording && w.channel == channel && w.species == species {
      pred.push((w.start_us, w.end_us))
    }
  }
  for i, m in marks {
    guard m.start_us >= 0L && m.end_us >= m.start_us else { raise BadWindow(i) }
    if m.text != species {
      continue
    }
    if m.start_us == m.end_us {
      points.push(m.start_us)
    } else {
      labels.push((m.start_us, m.end_us))
    }
  }
  let regions = merged_spans(labels)
  let mut shared = 0L
  let mut j = 0
  for (a, b) in pred {
    while j < regions.length() && regions[j].1 <= a {
      j += 1
    }
    let mut k = j
    while k < regions.length() && regions[k].0 < b {
      let (x, y) = regions[k]
      shared += b.min(y) - a.max(x)
      k += 1
    }
  }
  points.sort()
  j = 0
  let mut hits = 0
  for t in points {
    while j < pred.length() && pred[j].1 <= t {
      j += 1
    }
    if j < pred.length() && pred[j].0 <= t {
      hits += 1
    }
  }
  let total = fn(spans : Array[(Int64, Int64)]) {
    spans.fold(init=0L, fn(sum, p) { sum + (p.1 - p.0) })
  }
  {
    shared_us: shared,
    detected_only_us: total(pred) - shared,
    marked_only_us: total(regions) - shared,
    points_covered: hits,
    points_missed: points.length() - hits,
  }
}
