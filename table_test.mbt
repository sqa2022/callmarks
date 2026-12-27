///|
let head = "Scientific Name\tChannel\tBegin Path\tFile Offset (s)\tEnd Time (s)\tBegin Time (s)\tConfidence\n"

///|
test "combined Raven table uses the local file clock without merging across recorders" {
  let text = "\u{FEFF}" +
    head +
    "Parus major\t1\ta.wav\t2\t5\t2\t0.81\r\n" +
    "Parus major\t1\tb.wav\t2.010001\t65.010001\t62.010001\t0.72\r\n" +
    "Parus major\t1\tb.wav\t4\t67\t64\t0.83\r\n" +
    "Parus major\t2\tb.wav\t0\t63\t60\t0.95\r\n"
  let events = @callmarks.read_birdnet(text)
  let clips = @callmarks.review(events)
  assert_eq(clips.length(), 3)
  assert_eq(
    @callmarks.audacity(clips, recording="b.wav"),
    "2.010001\t7.000000\tParus major\n",
  )
  assert_eq(
    @callmarks.audacity(clips, recording="b.wav", channel=2),
    "0.000000\t3.000000\tParus major\n",
  )
  assert_eq(@callmarks.audacity(clips, recording="absent.wav"), "")
}

///|
test "bad header never falls back to concatenated time" {
  let x = Ok(@callmarks.read_birdnet("Begin Time (s)\tEnd Time (s)")) catch {
    e => Err(e)
  }
  assert_true(x is Err(@callmarks.BadTable(1, _)))
}

///|
test "reject invalid inputs at their source line" {
  for
    row in [
      "jay\t0\ta\t0\t1\t0\t1", "jay\t1\ta\t0\t0\t0\t1", "jay\t1\ta\t-2\t1\t0\t1",
      "jay\t1\ta\t0\t1\t0\t1.01", "jay\t1\ta\t0\t1\t0\tNaN", "jay\t1\ta\t1.0000001\t1\t0\t1",
      "jay\t1\ta\t9223372036854.775807\t1\t0\t1", "jay\t1\ta\t9223372036854.775808\t1\t0\t1",
      "jay\t1\ta\t0\t1\t0", "jay\t1\t\t0\t1\t0\t1",
    ] {
    let x = Ok(@callmarks.read_birdnet(head + "\n" + row)) catch { e => Err(e) }
    assert_true(x is Err(@callmarks.BadTable(3, _)))
  }
}

///|
test "output sorted by time across species" {
  let text = head +
    "Parus major\t1\t林地.wav\t5\t28\t25\t0.85\n" +
    "Turdus merula\t1\t林地.wav\t0.000001\t21\t20\t0.6"
  let clips = @callmarks.review(@callmarks.read_birdnet(text))
  assert_eq(
    @callmarks.audacity(clips, recording="林地.wav"),
    "0.000001\t1.000001\tTurdus merula\n5.000000\t8.000000\tParus major\n",
  )
}
