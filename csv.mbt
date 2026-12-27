///|
/// A record must occupy one physical line. Double quotes inside a quoted
/// field are escaped by doubling them. Preserve literal spaces inside paths.
fn delimited_fields(
  line : StringView,
  row : Int32,
  separator : Char,
) -> Array[String] raise InvalidData {
  let fields : Array[String] = []
  let field = StringBuilder()
  let mut quoted = false
  let mut closed = false
  for ch in line {
    if quoted {
      if ch == '"' {
        quoted = false
        closed = true
      } else {
        field.write_char(ch)
      }
    } else if ch == separator {
      fields.push(field.to_string())
      field.reset()
      closed = false
    } else if ch == '"' {
      if closed {
        field.write_char('"')
        closed = false
      } else if !field.is_empty() {
        raise BadTable(row, "unexpected quote")
      }
      quoted = true
    } else if closed {
      raise BadTable(row, "unexpected text after closing quote")
    } else {
      field.write_char(ch)
    }
  }
  guard !quoted else { raise BadTable(row, "unterminated quoted cell") }
  fields.push(field.to_string())
  fields
}

///|
/// Read the CSV export of BirdNET Analyzer. Its times are already local.
/// Supply the channel explicitly for an export without a Channel column.
pub fn read_csv(
  table : String,
  channel~ : Int32 = 1,
) -> Array[Detection] raise InvalidData {
  guard channel > 0 else { raise BadOption("channel") }
  let events : Array[Detection] = []
  let header : Map[String, Int32] = Map([])
  let mut row = 0
  for raw in table.split("\n") {
    row += 1
    let line = raw.trim_end(chars="\r")
    if line.trim().is_empty() {
      continue
    }
    if header.is_empty() {
      for
        i, key in delimited_fields(line.trim_start(chars="\u{FEFF}"), row, ',') {
        let k = key.trim().to_owned()
        if header.contains(k) {
          raise BadTable(row, "duplicate column \{k}")
        }
        header[k] = i
      }
      for
        name in [
          "Start (s)", "End (s)", "Scientific name", "File", "Confidence",
        ] {
        if !header.contains(name) {
          raise BadTable(row, "missing column \{name}")
        }
      }
      continue
    }
    let f = delimited_fields(line, row, ',')
    guard f.length() == header.length() else {
      raise BadTable(row, "wrong number of fields")
    }
    let a = parse_time(f[header["Start (s)"]][:], row)
    let b = parse_time(f[header["End (s)"]][:], row)
    guard b > a else { raise BadTable(row, "invalid duration") }
    let file = f[header["File"]].trim().to_owned()
    let species = f[header["Scientific name"]].trim().to_owned()
    guard valid_name(file) && valid_name(species) else {
      raise BadTable(row, "empty or invalid recording or species")
    }
    let track = match header.get("Channel") {
      None => channel
      Some(i) =>
        @string.parse_int(f[i].trim(), radix=10) catch {
          _ => raise BadTable(row, "invalid channel")
        }
    }
    guard track > 0 else { raise BadTable(row, "invalid channel") }
    let score = @string.parse_double(f[header["Confidence"]].trim()) catch {
      _ => raise BadTable(row, "invalid confidence")
    }
    guard probability(score) else {
      raise BadTable(row, "confidence must be in [0,1]")
    }
    events.push({
      recording: file,
      channel: track,
      species,
      start_us: a,
      end_us: b,
      confidence: score,
    })
  }
  guard !header.is_empty() else { raise BadTable(1, "missing header") }
  events
}

///|
/// Infer one of the two supported formats from the first nonblank header.
pub fn read_table(table : String) -> Array[Detection] raise InvalidData {
  for raw in table.split("\n") {
    if raw.trim().is_empty() {
      continue
    }
    return if raw.contains("\t") {
      read_birdnet(table)
    } else {
      read_csv(table)
    }
  }
  raise BadTable(1, "missing header")
}
