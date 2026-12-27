///|
fn main {
  let raw : Array[@callmarks.Detection] = [
    {
      recording: "dawn.wav",
      channel: 1,
      species: "Parus major",
      start_us: 0L,
      end_us: 3000000L,
      confidence: 0.79,
    },
    {
      recording: "dawn.wav",
      channel: 1,
      species: "Parus major",
      start_us: 2000000L,
      end_us: 5000000L,
      confidence: 0.92,
    },
  ]
  let clips = @callmarks.review(raw) catch { _ => abort("invalid example") }
  for c in clips {
    println(
      "\{c.species}  \{c.rows.length()} windows  \{c.covered_us} us covered",
    )
  }
}
