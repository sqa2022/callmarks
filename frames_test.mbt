///|
test "frame ranges contain exactly the intersecting samples" {
  assert_eq(
    @callmarks.frame_range(
      start_us=2000000L,
      end_us=7000000L,
      sample_rate=48000,
      frames=336000,
    ),
    (96000, 336000),
  )
  assert_eq(
    @callmarks.frame_range(
      start_us=23L,
      end_us=24L,
      sample_rate=44100,
      frames=2,
    ),
    (1, 2),
  )
  assert_eq(
    @callmarks.frame_range(
      start_us=999999L,
      end_us=1000001L,
      sample_rate=44100,
      frames=88200,
    ),
    (44099, 44101),
  )
  assert_eq(
    @callmarks.frame_range(
      start_us=2147483646000000L,
      end_us=2147483647000000L,
      sample_rate=1,
      frames=2147483647,
    ),
    (2147483646, 2147483647),
  )
}

///|
test "invalid or out of bounds intervals fail before frame conversion" {
  for
    (a, b, rate, count) in [
      (0L, 1L, 0, 10),
      (0L, 1L, 48000, 0),
      (-1L, 1L, 48000, 2),
      (10L, 10L, 48000, 1),
      (10L, 9L, 48000, 1),
      (0L, 1000001L, 44100, 44100),
      (0L, 9223372036854775807L, 2147483647, 2147483647),
    ] {
    let result = Ok(
      @callmarks.frame_range(
        start_us=a,
        end_us=b,
        sample_rate=rate,
        frames=count,
      ),
    ) catch {
      e => Err(e)
    }
    assert_true(result is Err(@callmarks.BadOption(_)))
  }
}
