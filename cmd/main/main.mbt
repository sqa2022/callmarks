///|
/// The second recording starts a minute into BirdNET's combined timeline.
fn main {
  let table = "Begin Path\tChannel\tScientific Name\tBegin Time (s)\tEnd Time (s)\tFile Offset (s)\tConfidence\n" +
    "dawn.wav\t1\tParus major\t1\t4\t1\t0.94\n" +
    "pond.wav\t1\tParus major\t62\t65\t2\t0.77\n" +
    "pond.wav\t1\tParus major\t64\t67\t4\t0.91\n" +
    "pond.wav\t1\tTurdus merula\t67\t70\t7\t0.33\n"
  try {
    let raw = @callmarks.read_birdnet(table)
    let intervals = @callmarks.review(raw, min_confidence=0.5)
    println(
      @callmarks.audacity(intervals, recording="pond.wav").trim_end(chars="\n"),
    )
  } catch {
    _ => abort("invalid example")
  }
}
