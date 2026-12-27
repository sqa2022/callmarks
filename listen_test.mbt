///|
test "listen to simultaneous species once and clamp context at both ends" {
  let clips = @callmarks.review([
    detect(10L, 14L, name="a"),
    detect(3L, 7L, name="b"),
    detect(28L, 30L, name="c"),
    detect(4L, 6L, channel=2),
    detect(55L, 64L, file="elsewhere.wav"),
  ])
  let plan = @callmarks.listen(
    clips,
    recording="dawn.wav",
    length_us=30L,
    before_us=3L,
    after_us=2L,
  )
  assert_eq(plan.length(), 2)
  assert_eq(plan[0].start_us, 0L)
  assert_eq(plan[0].end_us, 16L)
  assert_eq(plan[0].clip_ids, [1, 0])
  assert_eq(plan[1].start_us, 25L)
  assert_eq(plan[1].end_us, 30L)
  assert_eq(clips[0].start_us, 10L)
}

///|
test "reject impossible timestamps and saturate very large padding" {
  let clips = @callmarks.review([detect(3L, 10L)])
  let r = Ok(@callmarks.listen(clips, recording="dawn.wav", length_us=9L)) catch {
    e => Err(e)
  }
  assert_true(r is Err(@callmarks.BadWindow(0)))
  let huge = 9223372036854775807L
  let p = @callmarks.listen(
    clips,
    recording="dawn.wav",
    length_us=huge,
    before_us=huge,
    after_us=huge,
  )
  assert_eq(p[0].start_us, 0L)
  assert_eq(p[0].end_us, huge)
}
