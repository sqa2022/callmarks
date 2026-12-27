///|
test "overlapping human marks and detections each count once, points are separate" {
  let data = [
    detect(0L, 5L),
    detect(2L, 6L),
    detect(8L, 10L),
    detect(6L, 8L, score=0.3),
    detect(6L, 8L, channel=2),
  ]
  let marks = @callmarks.read_audacity(
    "0.000004\t0.000011\tTurdus merula\n0.000003\t0.000005\tTurdus merula\n0.000006\t0.000006\tTurdus merula\n0.000008\t0.000008\tTurdus merula\n0\t1\tother",
  )
  let score = @callmarks.agreement(
    data,
    marks,
    recording="dawn.wav",
    species="Turdus merula",
    min_confidence=0.5,
  )
  assert_eq(score.shared_us, 5L)
  assert_eq(score.detected_only_us, 3L)
  assert_eq(score.marked_only_us, 3L)
  assert_eq(score.points_covered, 1)
  assert_eq(score.points_missed, 1)
}

///|
test "exhaustive 5-tick agreement agrees with a per-tick oracle" {
  for i in 0..<32 {
    for j in 0..<32 {
      let data : Array[@callmarks.Detection] = []
      let marks : Array[@callmarks.Mark] = []
      let mut both = 0L
      let mut pred = 0L
      let mut manual = 0L
      for t in 0..<5 {
        let a = t.to_int64()
        let x = (i & (1 << t)) != 0
        let y = (j & (1 << t)) != 0
        if x {
          data.push(detect(a, a + 1L))
        }
        if y {
          marks.push({ start_us: a, end_us: a + 1L, text: "Turdus merula", })
        }
        if x && y {
          both += 1L
        } else if x {
          pred += 1L
        } else if y {
          manual += 1L
        }
      }
      let s = @callmarks.agreement(
        data,
        marks,
        recording="dawn.wav",
        species="Turdus merula",
      )
      assert_eq(
        (s.shared_us, s.detected_only_us, s.marked_only_us),
        (both, pred, manual),
      )
    }
  }
}
