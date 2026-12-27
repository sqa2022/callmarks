///|
/// Parse nonnegative decimal seconds without passing through floating point.
/// Six digits after the point give microsecond resolution.
fn parse_time(field : StringView, row : Int32) -> Int64 raise InvalidData {
  let (whole, frac) = match field.trim().split_once(".") {
    Some((a, b)) => (a.to_owned(), b.to_owned())
    None => (field.trim().to_owned(), "")
  }
  guard !whole.is_empty() && frac.length() <= 6 else {
    raise BadTable(
      row, "expected decimal seconds with up to six fractional digits",
    )
  }
  let digits = whole + frac.pad_end(6, '0')
  let mut value = 0L
  for ch in digits {
    guard ch >= '0' && ch <= '9' else { raise BadTable(row, "invalid time") }
    let d = (ch.to_int() - '0'.to_int()).to_int64()
    guard value <= (9223372036854775807L - d) / 10L else {
      raise BadTable(row, "time out of range")
    }
    value = value * 10L + d
  }
  value
}

///|
fn seconds(t : Int64) -> String {
  (t / 1000000L).to_string() +
  "." +
  (t % 1000000L).to_string().pad_start(6, '0')
}

///|
/// Read a BirdNET Analyzer Raven selection table. Each input row must name
/// its recording. Begin/End Time are global. File Offset is the local start.
/// Header names are case sensitive. Lines are numbered from 1.
pub fn read_birdnet(table : String) -> Array[Detection] raise InvalidData {
  let out : Array[Detection] = []
  let headers : Map[String, Int32] = Map([])
  let mut width = 0
  let mut row = 0
  let required = [
    "Begin Time (s)", "End Time (s)", "File Offset (s)", "Begin Path", "Channel",
    "Scientific Name", "Confidence",
  ]
  for raw in table.split("\n") {
    row += 1
    let line = raw.trim(chars="\r")
    if line.trim().is_empty() {
      continue
    }
    let record = if width == 0 {
      line.trim_start(chars="\u{FEFF}")
    } else {
      line
    }
    let fields = delimited_fields(record, row, '\t')
    if width == 0 {
      width = fields.length()
      for i, name in fields {
        let key = name.trim(chars=" \u{FEFF}").to_owned()
        if headers.contains(key) {
          raise BadTable(row, "duplicate column \{key}")
        }
        headers[key] = i
      }
      for name in required {
        if !headers.contains(name) {
          raise BadTable(row, "missing column \{name}")
        }
      }
      continue
    }
    guard fields.length() == width else {
      raise BadTable(row, "wrong number of fields")
    }
    let start = parse_time(fields[headers["File Offset (s)"]][:], row)
    let a = parse_time(fields[headers["Begin Time (s)"]][:], row)
    let b = parse_time(fields[headers["End Time (s)"]][:], row)
    guard b > a && start <= 9223372036854775807L - (b - a) else {
      raise BadTable(row, "invalid duration")
    }
    let file = fields[headers["Begin Path"]].trim().to_owned()
    let name = fields[headers["Scientific Name"]].trim().to_owned()
    guard valid_name(file) && valid_name(name) else {
      raise BadTable(row, "empty or invalid recording or species")
    }
    let channel = @string.parse_int(fields[headers["Channel"]].trim(), radix=10) catch {
      _ => raise BadTable(row, "invalid channel")
    }
    guard channel > 0 else {
      raise BadTable(row, "expected a positive channel")
    }
    let score = @string.parse_double(fields[headers["Confidence"]].trim()) catch {
      _ => raise BadTable(row, "invalid confidence")
    }
    guard probability(score) else {
      raise BadTable(row, "confidence must be in [0,1]")
    }
    out.push({
      recording: file,
      species: name,
      channel,
      start_us: start,
      end_us: start + (b - a),
      confidence: score,
    })
  }
  guard width != 0 else { raise BadTable(1, "missing header") }
  out
}

///|
/// Emit Audacity standard labels in chronological order, one track per
/// recording and channel. Label text is the scientific name.
pub fn audacity(
  clips : Array[Clip],
  recording~ : String,
  channel~ : Int32 = 1,
) -> String raise InvalidData {
  guard valid_name(recording) && channel > 0 else { raise BadOption("track") }
  let selected : Array[Clip] = []
  for i, c in clips {
    if c.recording != recording || c.channel != channel {
      continue
    }
    guard valid_name(c.species) && c.start_us >= 0L && c.end_us > c.start_us else {
      raise BadWindow(i)
    }
    selected.push(c)
  }
  selected.sort_by(fn(a, b) {
    if a.start_us != b.start_us {
      a.start_us.compare(b.start_us)
    } else if a.end_us != b.end_us {
      a.end_us.compare(b.end_us)
    } else {
      a.species.compare(b.species)
    }
  })
  let text = StringBuilder()
  for c in selected {
    text.write_string(
      "\{seconds(c.start_us)}\t\{seconds(c.end_us)}\t\{c.species}\n",
    )
  }
  text.to_string()
}
