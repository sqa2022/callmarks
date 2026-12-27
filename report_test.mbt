///|
test "report preserves input provenance despite filtering and playback order" {
  let data = [
    detect(8L, 10L),
    detect(0L, 3L),
    detect(4L, 9L, score=0.1),
    detect(2L, 6L),
  ]
  let report = @callmarks.review_log(data, min_confidence=0.5, gap_us=2L)
  assert_true(
    report.contains(
      "dawn.wav\t1\tTurdus merula\t0.000000\t0.000010\t0.000008\t0.000002\t0.75\t3\t2,4,1\n",
    ),
  )
  assert_eq(report.split("\n").to_array().length(), 3)
}

///|
test "spreadsheet safeguards are confined to the exported report" {
  let data = [detect(0L, 1L, file="=10+5", name="@jay")]
  let log = @callmarks.review_log(data)
  assert_true(log.contains("'=10+5\t1\t'@jay\t"))
  assert_eq(data[0].species, "@jay")
  assert_eq(
    @callmarks.review_log([], min_confidence=1.0)
    .split("\n")
    .to_array()
    .length(),
    2,
  )
}
