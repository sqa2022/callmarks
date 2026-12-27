///|
fn detect(
  a : Int64,
  b : Int64,
  file~ : String = "dawn.wav",
  channel~ : Int32 = 1,
  name~ : String = "Turdus merula",
  score~ : Double = 0.75,
) -> @callmarks.Detection {
  {
    recording: file,
    start_us: a,
    end_us: b,
    species: name,
    channel,
    confidence: score,
  }
}

///|
test "overlapping and nested windows retain original input positions" {
  let raw = [detect(3L, 8L), detect(1L, 5L), detect(2L, 3L, score=0.9)]
  let cc = @callmarks.review(raw)
  assert_eq(cc.length(), 1)
  assert_eq(cc[0].covered_us, 7L)
  assert_eq(cc[0].rows, [1, 2, 0])
  assert_eq(cc[0].peak, 0.9)
  assert_eq(raw[0].start_us, 3L)
}

///|
test "only bridge within a group and keep silent time out of coverage" {
  let raw = [
    detect(0L, 5L),
    detect(7L, 10L),
    detect(0L, 4L, channel=2),
    detect(2L, 9L, name="Parus major"),
    detect(1L, 2L, file="rain.wav"),
  ]
  assert_eq(@callmarks.review(raw, gap_us=1L).length(), 5)
  let cc = @callmarks.review(raw, gap_us=2L)
  assert_eq(cc.length(), 4)
  assert_eq(cc[1].covered_us, 8L)
  assert_eq(cc[1].rows, [0, 1])
}

///|
test "threshold is inclusive and precedes merging" {
  let raw = [detect(0L, 2L), detect(2L, 4L, score=0.1), detect(4L, 6L)]
  assert_eq(@callmarks.review(raw).length(), 1)
  assert_eq(@callmarks.review(raw, min_confidence=0.75).length(), 2)
  assert_eq(@callmarks.review(raw, min_confidence=1.0).length(), 0)
}

///|
test "reject even a filtered invalid window" {
  let result = Ok(
    @callmarks.review([detect(2L, 2L, score=0.1)], min_confidence=0.9),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(@callmarks.BadWindow(0)))
}
