///|
/// One pass through the recording, possibly covering several species.
/// clip_ids index the supplied clips, in playback order.
#derive(Eq, Debug)
pub(all) struct Passage {
  start_us : Int64
  end_us : Int64
  clip_ids : Array[Int32]
}

///|
/// Plan playback for a single recording and channel. Overlapping context
/// windows share a passage. The original event bounds stay unchanged.
pub fn listen(
  clips : Array[Clip],
  recording~ : String,
  length_us~ : Int64,
  channel~ : Int32 = 1,
  before_us~ : Int64 = 0L,
  after_us~ : Int64 = 0L,
) -> Array[Passage] raise InvalidData {
  guard valid_name(recording) && channel > 0 else { raise BadOption("track") }
  guard length_us > 0L else { raise BadOption("length_us") }
  guard before_us >= 0L && after_us >= 0L else { raise BadOption("padding") }
  let ids : Array[Int32] = []
  for i, c in clips {
    if c.recording != recording || c.channel != channel {
      continue
    }
    guard c.start_us >= 0L && c.end_us > c.start_us && c.end_us <= length_us else {
      raise BadWindow(i)
    }
    ids.push(i)
  }
  ids.sort_by(fn(a, b) {
    let cmp = clips[a].start_us.compare(clips[b].start_us)
    if cmp == 0 {
      a.compare(b)
    } else {
      cmp
    }
  })
  let out : Array[Passage] = []
  for id in ids {
    let c = clips[id]
    let left = c.start_us - before_us.min(c.start_us)
    let right = c.end_us + after_us.min(length_us - c.end_us)
    if out.last() is Some(prev) && prev.end_us >= left {
      prev.clip_ids.push(id)
      out[out.length() - 1] = { ..prev, end_us: prev.end_us.max(right), }
    } else {
      out.push({ start_us: left, end_us: right, clip_ids: [id], })
    }
  }
  out
}
