///|
/// A human annotation in file-local time. A point has equal endpoints.
#derive(Eq, Debug)
pub(all) struct Mark {
  start_us : Int64
  end_us : Int64
  text : String
}

///|
/// Import a standard (non-spectral) Audacity label track in file order.
pub fn read_audacity(labels : String) -> Array[Mark] raise InvalidData {
  let marks : Array[Mark] = []
  let mut row = 0
  for raw in labels.trim_start(chars="\u{FEFF}").split("\n") {
    row += 1
    let line = raw.trim_end(chars="\r")
    if line.is_empty() {
      continue
    }
    let cells = line.split("\t").to_array()
    guard cells.length() == 2 || cells.length() == 3 else {
      raise BadTable(row, "expected two times and optional label text")
    }
    let a = parse_time(cells[0], row)
    let b = parse_time(cells[1], row)
    guard b >= a else { raise BadTable(row, "reversed label") }
    let text = if cells.length() == 3 { cells[2].to_owned() } else { "" }
    guard !text.contains("\r") else {
      raise BadTable(row, "unexpected line break")
    }
    marks.push({ start_us: a, end_us: b, text, })
  }
  marks
}

///|
/// Crop annotations to a half-open excerpt. Times become relative to the cut.
/// Points on the boundary belong to the following excerpt only.
pub fn excerpt(
  marks : Array[Mark],
  from_us~ : Int64,
  to_us~ : Int64,
) -> String raise InvalidData {
  guard from_us >= 0L && from_us < to_us else { raise BadOption("excerpt") }
  let output = StringBuilder()
  for i, m in marks {
    guard m.start_us >= 0L &&
      m.end_us >= m.start_us &&
      !m.text.contains_any(chars="\t\r\n") else {
      raise BadWindow(i)
    }
    if m.start_us >= to_us ||
      (if m.start_us == m.end_us {
        m.start_us < from_us
      } else {
        m.end_us <= from_us
      }) {
      continue
    }
    let start = m.start_us.max(from_us) - from_us
    let end = m.end_us.min(to_us) - from_us
    output.write_string("\{seconds(start)}\t\{seconds(end)}\t\{m.text}\n")
  }
  output.to_string()
}
