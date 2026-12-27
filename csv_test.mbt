///|
let csv_head = "Start (s),End (s),Scientific name,Common name,Confidence,File\n"

///|
test "BirdNET CSV keeps local offsets and quoted UTF-8 filenames" {
  let table = "\u{FEFF}" +
    csv_head +
    "1.125,3,Parus major,\"Great, Tit\",0.82,\"林地, \"\"north\"\".wav\"\r\n"
  let records = @callmarks.read_table(table)
  assert_eq(records.length(), 1)
  assert_eq(records[0].recording, "林地, \"north\".wav")
  assert_eq(records[0].start_us, 1125000L)
  assert_eq(@callmarks.read_csv(table, channel=2)[0].channel, 2)
}

///|
test "CSV accepts additional metadata columns and an explicit channel" {
  let t = "File,Start (s),Channel,End (s),Confidence,Scientific name,Latitude\nx,1,2,3,0.5,finch,42"
  let rows = @callmarks.read_table(t)
  assert_eq(rows[0].channel, 2)
  assert_eq(rows[0].species, "finch")
  assert_eq(rows[0].end_us, 3000000L)
  let raven = "Scientific Name\tChannel\tBegin Path\tFile Offset (s)\tEnd Time (s)\tBegin Time (s)\tConfidence\nfinch\t2\tx\t1\t93\t91\t0.5"
  assert_eq(@callmarks.read_table(raven), rows)
}

///|
test "CSV rejects malformed input with its physical line number" {
  for
    line in [
      "0,3,jay,Jay,1,\"open", "0,3,jay,Jay,1,a\"x", "0,3,jay,Jay,1,\"x\"y", "1,1,jay,Jay,1,a",
      "0,3,jay,Jay,NaN,a", "0,3,jay,Jay,1,", "0,3,jay,Jay,1",
    ] {
    let r = Ok(@callmarks.read_csv(csv_head + "\n" + line)) catch {
      e => Err(e)
    }
    assert_true(r is Err(@callmarks.BadTable(3, _)))
  }
}
