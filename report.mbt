///|
/// Keep formula-like names inert if the report is opened in a spreadsheet.
fn report_text(s : String) -> String {
  let t = s.trim_start()
  if t.has_prefix("=") ||
    t.has_prefix("@") ||
    t.has_prefix("+") ||
    t.has_prefix("-") ||
    t.has_prefix("'") {
    "'" + s
  } else {
    s
  }
}

///|
/// Produce a review log with source provenance and measured gap time.
/// Positions count detection records from one, not physical lines of a file.
pub fn review_log(
  detections : Array[Detection],
  min_confidence~ : Double = 0.0,
  gap_us~ : Int64 = 0L,
) -> String raise InvalidData {
  let clips = review(detections, min_confidence~, gap_us~)
  let log = StringBuilder()
  log.write_string(
    "recording\tchannel\tspecies\tstart_s\tend_s\tcovered_s\tgap_s\tpeak\twindows\tsource_records\n",
  )
  for c in clips {
    let gap = c.end_us - c.start_us - c.covered_us
    log.write_string(
      "\{report_text(c.recording)}\t\{c.channel}\t\{report_text(c.species)}\t",
    )
    log.write_string(
      "\{seconds(c.start_us)}\t\{seconds(c.end_us)}\t\{seconds(c.covered_us)}\t\{seconds(gap)}\t",
    )
    log.write_string("\{c.peak}\t\{c.rows.length()}\t")
    for j, id in c.rows {
      if j > 0 {
        log.write_string(",")
      }
      log.write_string((id + 1).to_string())
    }
    log.write_string("\n")
  }
  log.to_string()
}
