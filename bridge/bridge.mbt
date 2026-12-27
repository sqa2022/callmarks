///|
fn failure(e : @callmarks.InvalidData) -> String {
  match e {
    @callmarks.BadTable(row, message) => "!\{row} \{message}"
    @callmarks.BadOption(message) => "!0 \{message}"
    @callmarks.BadWindow(row) => "!\{row} invalid window"
  }
}

///|
#export_name("recordings")
pub fn recordings(table : String) -> String {
  let rows = @callmarks.read_table(table) catch { e => return failure(e) }
  let out = StringBuilder()
  let seen : Map[String, Bool] = Map([])
  for row in rows {
    let key = "\{row.channel}\t\{row.recording}"
    if !seen.contains(key) {
      seen[key] = true
      out.write_string("\{key}\n")
    }
  }
  out.to_string()
}

///|
#export_name("render")
pub fn render(
  table : String,
  recording : String,
  channel : Int32,
  cutoff : Double,
  pause_ms : Int32,
) -> String {
  try {
    let rows = @callmarks.read_table(table)
    let clips = @callmarks.review(
      rows,
      min_confidence=cutoff,
      gap_us=pause_ms.to_int64() * 1000L,
    )
    @callmarks.audacity(clips, recording~, channel~)
  } catch {
    e => failure(e)
  }
}

///|
#export_name("logbook")
pub fn logbook(table : String, cutoff : Double, pause_ms : Int32) -> String {
  @callmarks.review_log(
    @callmarks.read_table(table),
    min_confidence=cutoff,
    gap_us=pause_ms.to_int64() * 1000L,
  ) catch {
    e => failure(e)
  }
}

///|
#export_name("budget")
pub fn budget(table : String, seconds : Int32) -> String {
  try {
    match
      @callmarks.fit_budget(
        @callmarks.read_table(table),
        limit_us=seconds.to_int64() * 1000000L,
      ) {
      None => ""
      Some(q) => "\{q.cutoff}\t\{q.playback_us}\t\{q.windows}\n"
    }
  } catch {
    e => failure(e)
  }
}

///|
#export_name("frames")
pub fn frames(label : String, rate : Int32, count : Int32) -> String {
  try {
    let marks = @callmarks.read_audacity(label)
    guard marks.length() == 1 else { return "!0 select one label" }
    let (first, stop) = @callmarks.frame_range(
      start_us=marks[0].start_us,
      end_us=marks[0].end_us,
      sample_rate=rate,
      frames=count,
    )
    "\{first}\t\{stop}"
  } catch {
    e => failure(e)
  }
}
