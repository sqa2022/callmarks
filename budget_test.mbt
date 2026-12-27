///|
test "take the lowest affordable score and share overlapping time across species" {
  let data = [
    detect(6L, 10L, score=0.7),
    detect(0L, 7L, name="sparrow", score=0.9),
    detect(0L, 1L, score=0.6, channel=2),
    detect(0L, 1L, file="b", score=0.3),
  ]
  let ten = @callmarks.fit_budget(data, limit_us=10L)
  assert_eq(ten, Some({ cutoff: 0.7, playback_us: 10L, windows: 2, }))
  assert_eq(
    @callmarks.fit_budget(data, limit_us=11L),
    Some({ cutoff: 0.6, playback_us: 11L, windows: 3, }),
  )
  assert_eq(
    @callmarks.fit_budget(data, limit_us=12L),
    Some({ cutoff: 0.3, playback_us: 12L, windows: 4, }),
  )
  assert_eq(data[0].start_us, 6L)
}

///|
test "a cutoff cannot split ties or overflow when summing separate recordings" {
  let maximum = 9223372036854775807L
  assert_eq(
    @callmarks.fit_budget(
      [detect(0L, maximum), detect(0L, 1L, file="b")],
      limit_us=maximum,
    ),
    None,
  )
  assert_eq(@callmarks.fit_budget([], limit_us=1L), None)
  assert_eq(
    @callmarks.fit_budget([detect(0L, 3L), detect(0L, 3L)], limit_us=3L),
    Some({ cutoff: 0.75, playback_us: 3L, windows: 2, }),
  )
}
