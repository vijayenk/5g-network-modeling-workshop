# ISAC tutorial app implementation plan

## Current delivery: conclusion and complete ten-step navigation

### MATLAB Online execution compatibility

Auto execution is the default in both launcher and view constructor.
MW_DDUX_APP_NAME=MATLAB_ONLINE selects client execution immediately;
desktop selects process workers with the existing client fallback.
Explicit client/process modes override environment-based selection.

Keep process-worker execution on supported desktop installations. In Auto
mode, fall back to main-session execution if process-pool creation is not
supported (including MATLAB Online), without switching this channel to
unsupported thread workers. Provide an explicit client mode for testing
and deployment. Reuse the compute functions and completion callbacks;
yield through progress callbacks and check cooperative cancellation.
Use an iterative task queue for timeline playback to avoid recursive
client calls. Document that individual library calls finish before a
cancel request can be observed. Preserve the existing layout update.

### MATLAB Online layout update

Enable native horizontal/vertical scrolling on each lesson's outer grid
and on the Introduction. Keep minimum lesson dimensions of 760 pixels
for plots and 560 pixels for height, with responsive growth on larger
windows. Keep navigation fixed and preserve all simulation state.

Open in a browser-friendly 1100 x 600 window, with optional caller-supplied
size. Do not assume MATLAB's server ScreenSize matches the browser viewport.
Use resize callbacks to switch to a compact step selector at narrower
widths, reduce sidebar width, and allow controls to be hidden for larger
plots. Preserve all tab controls and simulation state while changing only
layout. Keep numeric toolbars compact and retain the existing scrollable
control panels. Verify wide/compact navigation, resizing, control-panel
visibility, and tab access without rerunning simulations.

### Step 10 delivery: summary and conclusion

Complete the final lesson and Introduction link. Use a compact two-row
header so all ten step shortcuts fit without truncation. Present the
workflow recap, readable equations with current numeric values, current
observations from static results or the latest completed session frame,
assumptions/interpretation, and optional next experiments. Export a
lightweight conclusion structure to the workspace. Refresh summary
readouts on result/settings changes without triggering computation.
Preserve the full completed session and existing tab results on refresh.
Do not describe CRC success or track confirmation as sensing accuracy.

### Step 9 delivery: communication, sensing, and tracking timeline

Add Step 9 navigation, single-frame advance, automatic playback, pause
after the current frame, cancellation, reset, review, and export. Reuse
the generated waveform and settings from Steps 1-8. Each job processes
one 10 ms channel snapshot at its scenario timestamp, then sensing,
CFAR/DBSCAN, and the example's task-oriented bistatic JIPDA tracker.
Replay the accumulated lightweight detection history for deterministic
tracker state across independent jobs. Gaps between snapshots are not
simulated; channel state is continuous within each frame, not retained
between jobs. Use a translated coordinate plane at physical z=10 m.
Display raw/equalized constellations, range-AoA map, ground truth,
Cartesian cluster measurements, tentative/confirmed tracks, and a
frame/track table. Never feed truth into estimation or associate track
IDs with UAV identities. Limit tracker inputs to the strongest configured
number of clusters and show the count. Preserve existing tab results,
invalidate sessions when processing inputs change, reject stale jobs,
and keep completed frames when a job is cancelled.

### Step 8 delivery: CFAR and DBSCAN

Add Step 8 navigation and an explorer driven by Step 7's current range-AoA
map. Use phased.CFARDetector2D with CA/GOCA/SOCA/OS, resolution-derived or
manual guards, training bands, custom or nominal Auto threshold, and
optional nonnegative CUT selection. Retain threshold/noise/CUT maps and
indices. Run clusterDBSCAN on range/angle values with separate epsilon
radii, classify core/border/noise points, and exclude noise labels from
cluster centers. Show map/detections, threshold comparison, a selected
CFAR window, clusters, and an epsilon-neighborhood. Preserve inputs,
reuse process-task infrastructure, revision checks, and cancellation.
Explain nominal Pfa limitations for the integrated map. Cluster centers
are unweighted detection-feature means, not tracks or confirmed UAVs.

### Step 7 delivery: sensing processing stages

Add Step 7 navigation and a five-stage explorer: background suppression,
AoD, range, AoA, and energy integration. Process current timing-restored
effective CSI on the existing process pool. Preserve the exact rank-one
Tx projection algebra while retaining factored arrays rather than the
full AoD-expanded cubes. Show stage dimensions, data and steering slices,
selected angle/range/symbol/Rx controls, and readable code explanations.
Allow background filtering, AoD inclusion, grid spacing and angle-count
experiments. Export the range-AoA map for later CFAR. Integrate progress,
cancellation, input revision checks, and invalidation with the ViewModel.
Use actual steering vectors, zero elevation, and range compensation with
baseline + excess range. Label local angles, negative grid candidates,
single-port AoD limitations, and optional geometric truth markers.
Do not implement CFAR, clustering, or tracking in this delivery.

### Step 6 delivery: CSI explorer

Add Step 6 to the top navigation, tab group, and Introduction. Read current
CommunicationResult.EstimatedCSI / EffectiveCSI and the real generated
precoding weights. Present 2D slices with symbol, subcarrier, Rx, and
optional projected Tx-index selectors. Show magnitude/phase, a selected
complex sample, dimension descriptions, optional small numeric tables,
and frequency/time phase traces with actual pilot markers. Project only
selected slices using H_eff * w' to avoid allocating the full 4D cube.
Explain rank-one projected Tx indices and effective-channel estimation;
do not imply independent physical Tx channels or identified paths.
Reuse receiver execution/cancellation and show an empty state until a
current reception exists. Preserve app settings/results on refresh.

### Step 5 delivery: DM-RS experiments

Add a fifth workflow tab after Communication. Reuse WaveformModel settings
and the existing generation/cancellation pipeline. Expose mapping A/B,
PDSCH start/length, type 1/2, single/double DM-RS, additional position,
type-A first position, one active port, and CDM groups without data.
Preview actual nrPDSCHDMRSIndices and DM-RS configuration code weights.
Show pilot timing, range/Doppler limits, and delay/Doppler phase examples.
Keep the communication link single-layer; multiport codes are educational.
Changing pilot settings invalidates transmitted frames and reception.
Use existing grids, default chart colors, and inline validation. No later
processing tabs are included in this delivery.

Channel setup update: expose all supported SensingMode, SensingScenario,
and CommunicationScenario values as dropdowns. Keep ISAC-UAV, TRP-TRP
Bistatic, and UMi defaults. Connect selections to preview, export, and
communication propagation using existing invalidation. Explain monostatic
colocation and AGV factory requirements. AGV/Automotive use RCS Model 2.

The standalone MATLAB UIFigure app now includes the Introduction and all ten interactive lessons, ending with Summary/conclusion. The Introduction lists each lesson with an icon and short explanation, without durations. All steps have header shortcuts and Introduction links; the two-row header preserves readability.

| Step | Lesson |
|---|---|
| 1 | Physical scenario setup |
| 2 | Channel setup |
| 3 | 5G waveform setup and necessary pilot basics |
| 4 | Communication first: synchronization, OFDM, estimation, equalization, decoding |
| 5 | Detailed DM-RS configurations and sensing limits |
| 6 | CSI for sensing and selectable matrix slices |
| 7 | Background suppression, AoD, range, AoA, and energy integration |
| 8 | CFAR detection and DBSCAN clustering |
| 9 | Frame-by-frame communication results, sensing maps, and UAV tracking |
| 10 | Summary and conclusion |

The detailed DM-RS lesson follows successful communication, before sensing. Keep the original single-port approach for now and explicitly explain the constructed Tx-index limitation; independent CSI-RS sounding is an optional future extension.

## Scenario requirements

- Two base stations: sensing transmitter and sensing receiver, both fixed at 10 m altitude.
- Use TRP-TRP Bistatic mode, rather than the original TRP-UE mode.
- Initial horizontal positions match the example: Tx (0,0), Rx (50,60).
- Preserve the two original straight UAV paths at 10 m altitude.
- Experiment controls: station horizontal positions, UAV start/end coordinates, travel duration, observation time, Tx/Rx bearing, carrier frequency, antenna count, and back baffling.
- Show a 3D scene or top-down view; distinctly label ground-truth UAVs, stations, trajectories, propagation routes, and boresight arrows.
- Display total path, excess range, delay, local azimuth/elevation, speed, and instantaneous direct-path Doppler.
- Add an antenna-element view showing the forward/backward hemispheres, driven by the actual IsotropicAntennaElement response.
- Export a configured h38901ISACChannel and trajectories to a named MATLAB workspace structure; do not run the full link or modify the original example.
- Later tracking uses a coordinate origin at physical altitude 10 m, so its zero-height state represents the correct flight plane.

## Architecture and layout

### Communication delivery

Tab 4 consumes the actual generated frame from Tab 3 and the scene/channel settings from Tabs 1/2. A process-worker task propagates the continuous frame through h38901ISACChannel, updating UAV poses before each OFDM symbol and flushing only the end of the frame. Receiver experiments control thermal noise enable/NF, an independent noise seed, capture-only leading-sample offset, DM-RS synchronization, MMSE equalization, and LDPC iteration count.

Thermal noise variance is k*T*Fs*noiseFactor at 290 K and is applied with comm.AWGNChannel in fixed-variance mode. Decode each slot using the waveform generator's real reference resources: timing estimation, CP/FFT demodulation, DM-RS estimation, resource extraction, MMSE equalization, PDSCH soft demodulation, and DL-SCH decoding. Match the generator's rate-matching buffer, reset soft buffers between independent RV-0 blocks, and compare decoded bits against the actual generated transport blocks. This lesson does not model HARQ retransmissions.

Display received and equalized constellations, timing correlation, received grids, effective-channel estimates, and transmitted/decoded bit sequences. Normalize the received constellation only for plotting; never use that normalization as receiver processing. Show per-slot CRC, true bit mismatches, coded BER, EVM, and successful payload rate. Retain raw receive samples and effective CSI, including timing-restored CSI for later range processing; do not claim independent Tx channels. Reject stale results after scene, channel, waveform, or receiver settings change. Progress/cancellation use the existing task templates. Validate ideal/codeword decoding, actual ISAC reception, noise/synchronization experiments, UI views, and previous-tab behavior.

### Waveform setup delivery

Tab 3 exposes channel bandwidth, requested occupancy, SCS, modulation, average total Tx power, and OFDM windowing percentage. Frequency range is derived from the RF carrier selected in Tab 1. Validate combinations against MATLAB's NR bandwidth tables, limiting this teaching UI to at most 100 MHz. Calculate allocated whole RBs using the original example's occupancy formula. Keep one layer, full-slot PDSCH, mapping A, type-1 single-symbol DM-RS at positions 2/7/11, PN9-ITU data, and rate 490/1024. Detailed DM-RS controls remain in the later lesson.

Show resource allocation and OFDM lengths immediately. A Generate waveform task uses nrDLCarrierConfig and nrWaveformGenerator, with disabled SSB/PDCCH/CSI-RS to isolate PDSCH. Equal normalized antenna precoding maps one port to the Tab 1 antenna count. Scale the generated frame to its requested average total conducted power using db2pow and a single square root. Retain the waveform, layer grid, actual OFDM information, coding resources, and gain for later reception/decoding. Display one slot's samples, resource-grid magnitude, transmit constellation, and a Welch spectrum. No channel propagation or received constellation is claimed at this stage.

Use the existing process-worker task infrastructure for waveform generation. Discard stale results if waveform settings, carrier frequency, or antenna count change. Scenario time/position changes alone need not invalidate a transmit waveform. Update the channel sample rate from valid waveform settings and invalidate channel previews when that rate changes. Preserve previous steps' inputs when reopening the app. Validate actual generation, RB/FFT/sample-rate calculations, power allocation, deterministic source data, cancellation, stale results, and UI views before requesting review.

### Channel setup delivery

Tab 2 controls UMi/UMa environment, LOS probability, target/background power offsets, seed, and target-path pruning threshold. UAV sensing and TRP-TRP bistatic mode stay fixed to match the two-base-station geometry. Applied power-offset plots are mathematical scale factors, not measured received powers. A Generate realization action runs the actual h38901ISACChannel info method and plots its model delay entries by background/UAV channel. It does not transmit a PDSCH frame or report detected paths.

Channel generation uses a process-based parallel worker because nrCDLChannel.swapTransmitAndReceive is unsupported on thread workers. The background-task templates are used with one documented backend substitution: parfeval targets a process pool instead of backgroundPool. Starting a process pool is performed once with visible progress, and the app never shuts down an existing user pool. Changing the scenario invalidates the preview; results from stale requests are discarded. Task futures are cancelled when the app closes.

Programmatic .m serialization; Model, ViewModel, and View in separate MATLAB package classes. Standard MATLAB controls and default plot palette. Structural layout uses uigridlayout only. Introduction is a stable landing tab; the first lesson has a left experiment panel and a right plot with numerical readouts. Future processing runs will need background tasks; the current geometry calculations are short synchronous operations.

## Internal references applied

- matlab-build-app/references/archetypes/tabbed.md: tab navigation; user-requested workflow tabs take precedence over the generic six-tab recommendation.
- matlab-build-app/references/uifigure/guide.md and containers.md: nested grids, panels, tabs, controls.
- matlab-build-app/references/uifigure/callbacks.md: committed changes and optional light slider preview.
- matlab-build-app/references/uifigure/mvvm-guide.md: separation of computation, observable state, and UI.
- matlab-build-chart/references/axes-config.md and interactive-plots.md: explicit axes handles, labels, legends, 3D views.

## Validation

Check Model geometry against the original endpoints, 3D distance formulas, and finite-difference Doppler. Verify both stations and UAVs stay at 10 m, the exported mode is TRP-TRP Bistatic, and the tracker-frame heights are zero. Compare back-baffled and unbaffled element responses. Run Code Analyzer and exercise UI callbacks, navigation, resets, resize, export, and close cleanup. Request user review of the first lesson before adding the next.
