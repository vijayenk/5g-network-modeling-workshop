# ISAC and 5G tutorial — shipped-example baseline

Run `app = runISACTutorial;` from this example folder. The app now defaults
to the original example's simulation algorithms, with the receiving UE
height set to 10 m for this tutorial. MATLAB
Online selects client execution through `MW_DDUX_APP_NAME`; desktop uses
process workers when available. `ExecutionMode="client"` and
`ExecutionMode="process"` remain explicit overrides.

The initial window is 1100 × 600 pixels. A custom size can be supplied with
`runISACTutorial([1000 580])`. Controls can be hidden, all steps remain
accessible through compact/full navigation, and each lesson scrolls in
both directions. Focused timeline charts have independent panels.

In Step 1, select **Number of UAV targets** from 1 to 10 at the top of the
controls. Tx, Rx, and each UAV start/end waypoint have editable x/y/z
coordinates. Different start/end heights create vertical motion. The default
two paths match the shipped example; extra UAVs receive deterministic
starting waypoints that you can edit. The channel and truth plots use the
selected count. Changing the count clears prior results and tracking
history. More targets can overlap in range/angle, so ten configured UAVs
do not guarantee ten detections or tracks. There is still one receiving UE.
Edited heights are used in propagation geometry and the range baseline.
Step 9 uses the configured common UAV flight height as the tracker origin:
subtract `[0;0;height]` from Tx/Rx coordinates for tracking while retaining
their physical heights in the channel. All UAV start/end heights must match
for this 2D tracker; varying/unequal heights are rejected before simulation.
Steering remains azimuth-only, and the tracker estimates horizontal
position/velocity; it does not estimate UAV altitude.

## Tutorial defaults

| Setting | Value |
|---|---|
| Tx | [0;0;10] m, eight half-wave ULA elements, bearing 0° |
| Receiving UE | [50;60;10] m, eight half-wave ULA elements, bearing 270° |
| Targets | Original two straight UAV trajectories at 10 m, duration 4 s |
| RF/channel | 30 GHz, ISAC-UAV, TRP-UE Bistatic, UMi |
| Channel | Original h38901ISACChannel; LOS probability 1, target offset 15 dB, seed 4 |
| NR configuration | 50 MHz, occupancy 0.9, SCS 60 kHz; 62 RBs, 744 subcarriers |
| PDSCH | One layer, 16QAM, target rate 490/1024 |
| DM-RS | Mapping A, type 1, length 1, additional position 2, port 0, one CDM group |
| OFDM | Original automatic windowing (36 samples for the baseline) |
| Link simulation | Original per-slot generation, SVD updates, HARQ, and slot flushing |
| Power/noise | Original helper conversion for txPower=46; noise figure 5 dB |
| RNG | Original rng('default'); simulation seed control defaults to 0 |
| Sensing | Original FFT/DC suppression and full-cube AoD/range/AoA operations |
| CFAR | CA, Auto Pfa 0.001, training [4 6], original guard formula, all valid CUTs |
| Clustering | Original second clusterDBSCAN output and mean of every returned group |
| Tracking | Original JIPDA sensor/target specifications, confirmation 0.98, gate 10 |
| Frame times | 10 updates at 0:0.4:3.6 s; timestamps use the frame start |

The original helper's power conversion and zero-elevation sensing
approximation are deliberately preserved. The former is
`sqrt(db2mag(txPower-30))`; this is not the app's previous corrected total
power normalization. The tracker now uses the known common UAV flight plane
to correct the 2D height-reference bias. The original channel is retained.

## Tutorial tabs

1. **Physical scenario:** original Tx/UE geometry and UAV trajectories.
2. **Channel:** configure the original channel and inspect its delay entries.
3. **NR waveform:** click **Generate NR signal** to create a standalone
   10 ms transmit frame using `nrWaveformGenerator`. Inspect resource
   allocation, grid magnitude, CP lengths, I/Q waveform, spectrum, and
   constellation directly with the dropdowns; select a slot and antenna.
   This frame uses fixed equal antenna weights and the helper's power
   convention. The original adaptive link simulation generates its own
   slots; after reception, Step 3 can also display those actual Tx samples.
4. **Communication:** original link helper with added observation outputs
   for constellations, received grid, CSI, coding metrics, and waveform.
5. **DM-RS:** configure original pilot properties and inspect code weights
   and sensing limits. Changes invalidate the previous configuration.
6. **CSI:** inspect the original helper's Tx-index array or effective port
   estimates, with per-slot precoding retained.
7. **Sensing:** original FFT/DC filter and original matrix operations.
   Selected stage slices are calculated on demand for display; the map
   uses the original full-array order of operations.
8. **CFAR/DBSCAN:** original defaults and CUT ordering. Primary DBSCAN
   labels are shown for density/noise inspection, while centers use the
   original alternative IDs, including any returned noise groups.
9. **Frames/tracks:** one persistent original channel, tracker, and RNG
   stream per session. Worker changes restore missing prefixes by replay.
   The tracker and Cartesian measurements use the common UAV flight plane;
   frame metadata records `TrackerOrigin`. Playback, pause, cancellation,
   review, and export remain available.
10. **Conclusion:** source-labelled observations, equations, assumptions,
    takeaways, and links back to the lessons.

The app's diagnostic communication metrics aggregate slot observations;
the original helper's own console throughput output is preserved. Extra
views do not feed back into the original signal processing.

## Source parity and validation

The original example and its helpers remain unchanged. Supporting local
functions were copied unchanged into `+isacTutorial/+Shipped`. The
single-frame helper there adds observation outputs and progress callbacks;
its signal-processing statements are unchanged.

Baseline verification before the tutorial height changes compared the
unmodified and instrumented helper: CSI and final
RNG state were bit-for-bit identical. The first-frame map gave two
clusters near the original targets. Two sequential frames were compared
against the original helper/CFAR/DBSCAN/tracker chain: maps, cluster
centers, and confirmed track IDs/states were identical.

The current tutorial changes the receiving UE default to 10 m and uses
the configured common UAV flight height in the 2D tracker. With ideal
range/AoA measurements over ten updates, the corrected estimates are
9.48 and 5.58 m/s versus true speeds 9.52 and 5.59 m/s. The same check
passes for common plane heights 0, 10, and 35 m. These tracking changes
intentionally differ from the original example's absolute sensor coordinates.

A full ten-frame default physical run with the correction produced two
confirmed tracks at 3.6 s. Final estimated speeds were 9.62 and 5.54 m/s,
versus true speeds 9.52 and 5.59 m/s; both errors were below 0.2 m/s.

Install the update into the original example folder, close the old app,
and relaunch. Regenerate configuration/reception/session results; earlier
adapted runs used different geometry, power conversion, and channel logic.
