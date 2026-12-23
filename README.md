# Stage Light Cue Duration Check

Audit synthetic lighting cues for overlaps within a fixture group and report cue time totals.

![Output from the bundled sample run](docs/demo.webp)

## Run

Use PowerShell 7 or newer.

```sh
pwsh -NoProfile -File app.ps1 sample.json
```

Give each cue a unique ID, fixture group, start time in seconds, and positive duration. The report shows the sum of programmed durations, the union of active intervals, and each overlapping cue pair within a group. Cues that meet at an endpoint have zero overlap.

Run `python check.py` with Python 3.11 or newer to verify the sample and validation behavior.

## Report field `peakConcurrentCues`

Maximum simultaneous cue count within any one group. A cue ending at another's start does not overlap.

Supply a single JSON object. A surrounding array is rejected even if it contains just one object.
