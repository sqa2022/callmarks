///|
test "human point labels appear once when a file is cut in two" {
  let m = @callmarks.read_audacity(
    "\u{FEFF}0\t1\r\n1\t1\tstart\r\n0.7\t1.2\t鸟声\n",
  )
  assert_eq(m.length(), 3)
  assert_eq(
    @callmarks.excerpt(m, from_us=0L, to_us=1000000L),
    "0.000000\t1.000000\t\n0.700000\t1.000000\t鸟声\n",
  )
  assert_eq(
    @callmarks.excerpt(m, from_us=1000000L, to_us=2000000L),
    "0.000000\t0.000000\tstart\n0.000000\t0.200000\t鸟声\n",
  )
}

///|
test "round-trip generated labels through the editor reader" {
  let clips = @callmarks.review([detect(2L, 1234567L)])
  let text = @callmarks.audacity(clips, recording="dawn.wav")
  let marks = @callmarks.read_audacity(text)
  assert_eq(@callmarks.excerpt(marks, from_us=0L, to_us=2000000L), text)
  for bad in ["-1\t2", "3\t0\tx", "x", "1\t2\tx\tbad", "\\\t400\t600"] {
    let r = Ok(@callmarks.read_audacity("\n" + bad)) catch { e => Err(e) }
    assert_true(r is Err(@callmarks.BadTable(2, _)))
  }
}
