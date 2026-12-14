# ISAC and 5G tutorial app

Run `app = runISACTutorial;` from this example folder in MATLAB.

**Automatic execution is the default:** `app = runISACTutorial;` checks
`getenv('MW_DDUX_APP_NAME')`. When it equals `MATLAB_ONLINE`, tasks run in
the main MATLAB session without attempting pool creation. Otherwise the
app uses a desktop process pool, with client fallback if it is unavailable.
Explicit `ExecutionMode="client"` or `ExecutionMode="process"` overrides
automatic selection; process mode requires a process pool.

Main-session execution uses the same algorithms and results, with progress
updates and cooperative cancellation between processing blocks. An
individual channel/waveform library call must return before a cancel
request can be handled. Timeline playback uses an iterative task queue.
Thread workers are not used for this channel because its CDL operations
are not thread compatible.

The default window is **1100 × 600 pixels** to fit more comfortably in
MATLAB Online. You can request a smaller initial size, for example
`app = runISACTutorial([1000 580]);`. Resizing below 1050 pixels wide switches
the header to a step dropdown; all ten lessons remain available. The
**Controls** switch shows/hides the side panels to give plots more room.
Smaller requested windows start with those panels hidden. Resizing or
toggling panels preserves settings and simulation results.

The Introduction and every lesson have **horizontal and vertical
scrollbars** when content exceeds the visible area. Lesson content keeps
a readable minimum size instead of squeezing plots and controls. The
navigation header remains fixed while the lesson scrolls. Side panels
and data tables retain their own scrolling where needed.

The app includes the Introduction and all ten workflow tabs: Physical scenario, Channel setup, 5G waveform setup, Communication first, DM-RS with sensing limits, CSI exploration, sensing processing, CFAR/DBSCAN, frame-by-frame tracking, and Summary/conclusion. The Introduction lists the lessons with icons and short descriptions, without timings. It opens first when the app launches. The two-row header provides a readable shortcut for every step.

## Tutorial sequence

| Tab | Topic |
|---|---|
| 1 | Physical scenario setup |
| 2 | Channel setup |
| 3 | 5G waveform setup |
| 4 | Communication first: receive a frame, recover data, compare constellations |
| 5 | Detailed DM-RS configuration and sensing limits |
| 6 | CSI exploration with selectable matrix slices |
| 7 | Background suppression, AoD, range, AoA, and energy integration |
| 8 | CFAR detection and DBSCAN clustering |
| 9 | Frame-by-frame communication, sensing maps, and UAV track updates |
| 10 | Summary and conclusion |

Introduce only the pilot basics necessary for communication in Tab 3. Keep the detailed DM-RS lesson after the first successful data recovery, then transition to sensing.

## Step 1

- Tx and Rx are both base stations, configured for **TRP-TRP Bistatic** sensing.
- Both base stations and both UAVs stay at **10 m altitude**.
- Station and UAV horizontal positions initially match the original example. Changing travel duration changes the speed required to reach each endpoint.
- Move the time slider, edit the x/y tables, or change carrier frequency, array count, bearings, or back baffling.
- Switch among 3D scene, top-down view, and the actual isotropic antenna-element power response.
- The scene receives most of the vertical space by default. Select **Detailed readouts** to reveal the position and path tables below it.
- Station arrows represent forward boresight. Dashed lines are predefined UAV paths; triangle markers are current ground-truth UAV positions. There are no estimated detections or tracks in this step.
- Readouts show direct Tx-UAV-Rx geometry: total path, excess range, delay, arrival azimuth/elevation, path-length rate, and instantaneous Doppler. They are not measurements from the multipath receiver.
- The element-response view distinguishes element back baffling from array beamforming. The element response itself does not depend on array count.

**Export to workspace** creates `isacTutorialScenario`, including a configured `h38901ISACChannel`, the UAV trajectories, parameters, ground-truth state, and height-shifted sensor positions for a later consistent 2D tracker. It does not generate a waveform or run the link. The target power offset remains the original demonstration value of 15 dB and is not a claim of realistic detectability.

## Step 2: Channel setup

- Choose **Sensing mode**, **Sensing scenario**, and **Communication scenario** from all supported channel values. Defaults remain TRP-TRP Bistatic, ISAC-UAV, and UMi.
- Selections configure preview, scenario export, and communication propagation. Changing them invalidates previous channel/reception results. Target trajectories and station positions remain as configured in Tab 1; changing the target model does not create new trajectories.
- Monostatic modes require colocated Tx/Rx. ISAC-AGV requires an InF communication scenario. AGV/Automotive select RCS Model 2, as required by the channel. The channel reports incompatible configurations when generating a realization.
- Also choose LOS probability, target/background power offsets, seed, and target-path pruning threshold.
- **Applied power offsets** shows the configured dB adjustments and corresponding power multipliers. It does not show actual received powers.
- **Generate realization** calls the actual TR 38.901 ISAC channel model and plots its delay entries by background, UAV 1, and UAV 2 contribution. The summary table reports entry counts and delay bounds. Delay entries may combine multiple rays; they are not automatically resolvable targets or receiver detections.
- **Cancel generation** stops the current job. Changing scene geometry or channel settings invalidates the preview; late results for old parameters are discarded.
- Export uses the current channel settings, including the selected offsets, environment, and seed.
- This step does not yet generate or decode a PDSCH frame.

On supported desktops, generation uses a process-based pool because the
channel model's `nrCDLChannel.swapTransmitAndReceive` operation is not
supported on thread workers. The first Generate action tries to start a
process worker. If pool creation is unavailable, including in MATLAB
Online, Auto mode uses the main MATLAB session. An existing thread pool
is left unchanged and main-session execution is used. Closing the app
cancels outstanding work; an existing MATLAB pool remains available for reuse.

Model delay generation starts with a 61.44 MHz preview sample rate. Valid waveform changes in Step 3 update that rate and invalidate existing channel realizations. Path counts depend on the seed and current geometry. For the initial coplanar scene at time zero and default settings, the generated counts are 17 background entries, 4 UAV 1 entries, and 4 UAV 2 entries, combined into 23 unique filter delays.

## Step 3: 5G waveform setup

- Configure bandwidth, requested occupancy, SCS, modulation, total average Tx power, and OFDM windowing percentage. This teaching UI supports bandwidths up to 100 MHz and SCS values 15/30/60/120 kHz. Valid combinations depend on the NR frequency range derived from the carrier in Step 1. The waveform lesson supports the classic FR1 range up to 7.125 GHz and FR2-1 from 24.25 to 52.6 GHz; other RF bands remain geometry-only experiments in Step 1.
- Whole-RB allocation follows the example's occupancy calculation. The baseline is 50 MHz, occupancy 0.9, and SCS 60 kHz: 62 RBs, 744 active subcarriers, 44.64 MHz occupied bandwidth, 1024-point FFT, and 61.44 MHz sampling.
- Resource allocation and CP-length views are available before generation. Choose One RB or Full grid. A Settings table checkbox reveals all calculated values while preserving plot space by default.
- **Generate transmitted frame** uses `nrDLCarrierConfig` and `nrWaveformGenerator` using the selected execution mode. It generates one 10 ms PDSCH frame and maps one layer to the Step 1 antenna count with equal normalized weights. SSB, PDCCH, and CSI-RS are disabled to isolate PDSCH.
- Baseline DM-RS is type 1, mapping A, single-symbol, additional position 2, one CDM group without data, port 0. Tab 5 changes these settings after communication recovery and updates this tab's preview and generated configuration.
- Data is deterministic PN9-ITU, with LDPC coding at target rate 490/1024 and RV 0. The generated result retains actual transport blocks, codewords, resource indices, and reference symbols for later decoding.
- Power is normalized using the generated frame's total average power and `sqrt(db2pow(TxPowerDBm-30)/rawAveragePower)`. At 46 dBm the total is 39.81 W; eight equal antenna outputs each carry about 4.98 W. This uses the intended power conversion and does not reproduce the original helper's extra-square-root conversion.
- Windowing percentage is relative to FFT length, not CP length. Baseline 0 makes the initial lesson simple; the UI allows 0–2% and displays the actual returned windowing sample count after generation.
- Generated views include layer-grid magnitude, one OFDM symbol's I/Q samples, a Welch spectrum, and the transmitted layer constellation. Slot and antenna selectors do not regenerate data. Spectrum is relative to its peak, not a calibrated received-power measurement.
- **Export waveform** creates `isacTutorialWaveform`, containing samples, layer grid, configurations, actual OFDM settings, coding resources, antenna weights, and amplitude gain. The baseline samples are 614400 × 8; its layer grid is 744 × 560.
- This tab generates complex baseband transmit samples. It does not yet apply the ISAC propagation channel, estimate received CSI, or decode data. Those operations belong to Tab 4.
- Changing waveform settings, carrier frequency, or antenna count invalidates generated data. Changing only scenario position or observation time does not change the transmit waveform. Late results from outdated requests are discarded.

The tutorial changes are confined to the app and its documentation. The Introduction is a landing tab in addition to the eventual ten workflow tabs. Close the window or call `delete(app)` to release the view, model, and event listeners.

## Step 4: Communication first

- Generate a transmitted frame in Tab 3, then choose **Transmit and decode frame** in Tab 4. The actual h38901ISACChannel propagates the continuous frame with target-pose updates before every OFDM symbol. Only the end of the frame is flushed; there are no artificial gaps between slots.
- The receiver estimates timing from the known DM-RS, removes CP/FFT-demodulates with `nrOFDMDemodulate`, estimates the effective channel using `nrChannelEstimate`, extracts data, applies MMSE equalization, soft-demodulates PDSCH, and LDPC-decodes DL-SCH.
- Decoding uses the real reference resources retained from `nrWaveformGenerator`: transport blocks, codewords, RV, modulation, and rate-matching buffer. Each block is decoded independently with reset soft buffers. HARQ retransmissions are not modeled in this lesson.
- Choose Constellations, Synchronization, Received grid, Channel estimate, or Decoded bits. Slot and Rx-antenna selectors change the displayed result without rerunning the model. MMSE uses all Rx antennas even when the raw constellation shows one selected antenna.
- **Normalize received display** applies only to the raw constellation plot. It does not change synchronization, channel estimation, equalization, or decoding. The equalized plot overlays the transmitted constellation reference.
- **Slot results** reveals per-slot CRC pass/fail, actual payload-bit mismatches, payload size, raw coded BER, EVM, estimated/applied timing, and estimated grid-noise variance. Successful payload rate counts CRC-passing bits per frame duration; it is not an application/network throughput measurement.
- Receiver experiments control thermal-noise enable, noise figure, noise seed, capture-leading samples, synchronization, equalization, and LDPC iterations. Thermal noise variance is `k * 290 K * sampleRate * db2pow(noiseFigure)` and is added with `comm.AWGNChannel` in fixed-variance mode. Oscillator phase noise and frequency offsets are not modeled here.
- Capture-leading samples represent an artificial capture timing offset, not extra physical propagation distance. Disabling synchronization need not cause failure if the remaining delay fits inside the CP; larger capture offsets demonstrate the effect more clearly.
- The clean channel capture is cached. Changing only receiver settings reuses it and reruns noise/receiver processing. Changing geometry, channel settings, or the transmitted waveform requires new propagation. Outdated results are rejected; cancellation and close cleanup stop the active future.
- The exported `isacTutorialReception` contains received samples, received grids, estimated effective CSI, timing-restored effective CSI for later sensing, slot-level symbols/bits, and results. It does not contain independently estimated physical Tx channels or UAV detections/tracks.
- Generation/processing uses the execution mode described in Step 2. The first actual channel propagation can take longer than a receiver-only replay; progress is displayed while it runs.

## Step 5: DM-RS and sensing limits

- Select a preset: Baseline, Sparse pilots, Double-symbol, Type 2, or Mini-slot B. Configure mapping A/B, PDSCH start/count, DM-RS type 1/2, single/double length, additional position, type-A first position, active port, and CDM groups without data. The link continues to transmit one layer through equal antenna weights.
- **Pilot resource grid** uses actual `nrPDSCHDMRSIndices` and `nrPDSCHIndices`. Inspect one RB or the full grid and compare data, pilot, and other reserved RE counts. Double-symbol additional position is limited to 0/1. Changing type/length clamps incompatible port choices and ensures enough reserved CDM groups for the chosen port. Unsupported mapping/allocation combinations display the returned configuration error.
- **Pilot timing and Doppler** shows synthetic unwrapped and wrapped phase at the actual OFDM/DM-RS times: `phase change = 360 * fd * elapsed time`. It calculates a conservative bound `|fd| < 1/(2*Tmax)` from the largest gap between pilot blocks, including slot boundaries and the long CP. Double-symbol blocks count as one observation for this bound. The 100 Hz spacing is an illustrative uniform FFT over 10 ms, not an FFT performed on irregular pilot times.
- **Port codes** reads actual `FrequencyWeights`, `TimeWeights`, and `CDMGroups` from `nrPDSCHDMRSConfig`. It shows code chips and correlation within the active port's CDM group. Type 1 frequency-code chips can use subcarriers 0/2; type 2 can use 0/1. Double-symbol codes use adjacent symbols. Orthogonality requires a sufficiently similar channel over coded REs. This is a multiport teaching view; it does not make the single active port into independently estimated physical Tx channels.
- **Delay separation** plots ideal full-band response magnitudes for two echoes separately, alongside the residual subcarrier phase. Change the echo delay difference and compare it with `1/B`. Resolution is approximately `1/B` in delay or `c/B` in bistatic excess range; it is not the smallest detectable delay or a hard separation threshold.
- Delay ambiguity is calculated from the greatest common divisor of the selected port's pilot subcarrier differences: `Tdelay = 1/DeltaF`. The baseline type 1 pattern gives 8.3333 us, while type 2's adjacent pilot pairs give 16.6667 us at 60 kHz SCS. The original centered-grid half-period is displayed separately. Practical interpolation, noise, multipath, coding averages, and windowing can affect sensing.
- **Detailed tables** reveals the limit/readout table and pilot timing table; in Port codes it shows the actual port weights. Tables are hidden initially to enlarge the plots.
- Pilot changes invalidate generated waveform and reception data. **Generate updated frame** uses the existing waveform generator in the selected execution mode and real reference metadata. **Open Communication** returns to Tab 4 to rerun decoding with those pilots. Cancellation and stale-result handling use the existing pipeline. Doppler/delay example controls and display selectors do not invalidate the waveform.

## Step 6: CSI explorer

- Open Step 6 from the top navigation, the tab strip, or Introduction. The explorer reads the **current reception** from Step 4; it shows instructions until a frame has been received. **Receive current frame** and **Cancel receiver run** reuse the existing communication pipeline and progress updates.
- Choose **Receiver aligned** (`EstimatedCSI`) or **Timing restored** (`EffectiveCSI`). The former is estimated after synchronization for decoding; the latter restores the subcarrier phase associated with physical timing, excluding artificial capture-leading samples.
- The measured cube is **subcarrier × symbol × Rx × one effective port**: normally 744 × 560 × 8 × 1. One-layer DM-RS sounding does not independently measure eight physical Tx channels.
- Choose **Effective port** for measured CSI or **Projected Tx** for `Hproj = Heff * w^H`, using the actual generated precoding weights. A fixed-subcarrier/fixed-symbol projected matrix is Rx × Tx, normally 8 × 8, but its Tx columns are scaled copies. With normalized weights, `Hproj * w = Heff`. The app projects selected slices instead of allocating the whole 4D array.
- Select **Rx by Tx indices**, **Subcarrier by symbol**, **Subcarrier by Rx**, or **Rx by symbol**. The selectors fix the remaining dimensions. Symbol indices are zero-based within the entire frame; the selected-sample readout also gives slot and local symbol. Rx/Tx selectors are one-based. Time views can show the selected slot or full frame.
- Matrix plots show linear magnitude or `20*log10(abs(H))`, alongside wrapped phase in degrees. A selected-cell readout shows its real/imaginary parts, magnitude, and phase. Magnitude is not received power, and each value includes multiple propagation paths and estimation/interpolation effects.
- **Frequency and time phase** shows unwrapped phase across subcarriers at the selected symbol and across symbols at the selected subcarrier. Dots mark actual DM-RS REs. Some selections have no pilot dots; the remaining grid values are interpolated estimates. Unwrapping uses a small-jump assumption and cannot recover unobserved cycles. These traces do not identify an individual UAV delay or speed.
- **Numeric preview** shows the first up-to-8 rows and columns of the selected slice with actual axis indices. **Export displayed slice** creates `isacTutorialCSISlice` with complex values, selector metadata, dimensions, and interpretation notes. Changing selectors does not rerun the channel or invalidate reception.
- Changing waveform, pilots, geometry, channel, or receiver settings invalidates old results through the existing ViewModel. Step 6 then clears its plots until a new matching reception exists.

## Step 7: Sensing processing

- Open Step 7 from the top navigation, tab strip, or Introduction. **Process CSI** consumes the current timing-restored CSI from Step 4/6 and uses the selected execution mode. It reports progress and supports cancellation. Changed inputs invalidate results; late results for an earlier reception or processing settings are discarded.
- Explore five stages: **Background suppression**, **AoD**, **Range**, **AoA**, and **Energy integration**. Choose a frame symbol, Rx antenna, AoD/AoA candidate angle, and range. The nearest actual grid point is used and reported. Selected-slot/full-frame scope changes displayed slow-time slices; processing and the integrated map use the full frame.
- **Suppress background** removes the mean across symbols separately for each subcarrier/Rx. This equals an FFT along the symbol dimension, setting the first bin to zero, and inverse FFT, up to numerical rounding. Before/after panels share an amplitude reference and report retained energy. The filter removes constant components; time-varying clutter remains, and low-Doppler targets can also be attenuated.
- **AoD** scans the projected Tx indices using `txsv'`. With one pilot port, `Hproj = Heff*w^H`, so the AoD factor is `g = txsv^H*conj(w)`. It does not independently establish physical UAV AoD. **Include projected AoD scan** can be disabled, replacing this stage with one identity factor.
- **Range** uses `rngsv.'` to sum over subcarriers after positive phase compensation. Candidate total path is excess range plus Tx–Rx baseline; delay is total path divided by propagation speed. `rangeFFTBins = totalPath/rangeResolution` and `rngsv(k,r) = exp(j*2*pi*k*SCS*delay)/K`. Negative excess-range scan points are mathematical candidates, not physical direct target paths.
- **AoA** uses `rxsv'` to combine Rx antennas for each candidate local arrival angle. Angles are relative to the arrays and use zero elevation, consistent with the coplanar tutorial scene. Multipath can create several angular/range peaks, and an arrival angle may point toward a reflector.
- **Steering weights** shows the predetermined complex Tx, range, or Rx steering matrix for the selected stage. **Data slice** shows measured/processed responses. Magnitude and phase panels identify row/column meanings; a detailed table lists the conceptual size and order before/after each operation.
- **Energy integration** calculates `sqrt(sum(abs(x).^2,3)).'` after collapsing AoD and symbol into one dimension. It sums squared magnitudes and takes a square root; it does not average. The left panel is range × AoA; the right panel shows AoD × symbol contributions to the selected map cell. These are responses, not CFAR detections.
- Optional **Geometric truth on map** marks the UAVs' direct-geometry range/AoA. These are ground truth, not estimated detections; reflected paths need not peak there. **Detailed tables** reveals stage dimensions and a small complex-value preview. **Export sensing** creates `isacTutorialSensing` with the map, grids, steering matrices, and compact stage data for the next lesson.
- Change range bounds, grid samples per resolution, or AoD/AoA counts, then process again. Automatic angle counts use `ceil(2*pi*numAntennas)`. Finer grids change sampling, not physical resolution. Linear magnitude and relative dB are display options. The baseline gives 72 range × 51 AoA cells at approximately 6.7158 m range resolution.
- The app stores the exact rank-one factorization instead of allocating the full AoD-expanded arrays. Conceptually the baseline is AoD `[51,744,8,560]`, range `[72,8,51,560]`, AoA `[51,72,51,560]`, and integrated `[72,51]`. Stored arrays retain all symbol-dependent data needed to reconstruct any selected slice. CFAR, clustering, and tracking are not included in this step.

## Step 8: CFAR and DBSCAN

- Open Step 8 from the top navigation, tab strip, or Introduction. **Detect and cluster** uses the current Step 7 range-AoA map in the selected execution mode. Input/settings changes clear results; cancellation, restart, and revision checks prevent old jobs from replacing current results.
- Choose CA, GOCA, SOCA, or OS CFAR. **Auto** starts at nominal `ProbabilityFalseAlarm = 0.001`, matching the example. **Custom** starts with factor 1.5 and computes `threshold = factor * localEstimate`. Auto/Custom enables the relevant control; Pfa is unused in Custom mode. OS uses the selected fraction of the available ordered training values.
- The input remains Step 7's **integrated amplitude**, not a single-pulse square-law power image. Auto's requested Pfa is nominal and has not been calibrated for these integrated/correlated cells. Pfa means `P(detection | no target)`, not `P(no target | detection)`. Custom factors require empirical tuning.
- **Guards from resolution** calculates `ceil(resolution/gridStep)+1` independently for range and AoA, using `ap2beamwidth` as the approximate broadside angular resolution. You can switch to manual guards and edit training bands. All band widths are per side. The baseline has range/angle guards `[5,6]`, training `[4,6]`, and 332 training cells.
- Only CUTs whose complete neighborhood fits the map are tested. The baseline 72 × 51 map supports 1458 CUTs across approximately −46.8° to +46.8°. **Exclude negative-range CUTs**, enabled initially, reduces this to 1377; negative-range map cells can still be training cells. No edge padding or truncated training windows are used.
- **Detections** overlays detected cells on the map and distinguishes untested cells, tested misses, and hits. **Threshold comparison** shows the threshold map and the input/threshold/local estimate along the selected range row. **CFAR window** identifies training cells, guard cells, and the CUT, alongside actual local amplitudes. The requested range/angle snaps to the nearest eligible CUT; the readout reports its actual coordinates and decision.
- `CUTIndices` is 2 × number-of-tested-cells, with range rows and angle columns. `CUTResults` is a logical result for each supplied CUT. `DetectionIndices` identifies hit cells, while `DetectionValues` contains range in metres and local AoA in degrees. Strengths are retained separately and are not DBSCAN feature dimensions.
- DBSCAN uses `Epsilon = [rangeRadius, angleRadius]` and the chosen `MinNumPoints`. Its ellipse satisfies `(deltaRange/epsilonRange)^2 + (deltaAngle/epsilonAngle)^2 <= 1`. The point itself counts in the neighborhood. **DBSCAN neighborhood** displays the physical ellipse and normalized unit circle for a selected detection.
- **Clusters** shows core points filled, border points hollow, noise as crosses, and cluster centers as diamonds. Connected core neighborhoods form a cluster; border points do not extend it. The app uses the first `clusterDBSCAN` output, where noise is −1. Only positive labels contribute to the unweighted mean range/angle centers. Alternative cluster IDs are not used to treat noise as a target.
- **Detailed tables** shows detected points, cluster labels, neighborhood counts, point types, and cluster centers. **Export results** creates `isacTutorialDetections` with map, tested mask, thresholds, local estimates, CUT indices/results, detected features/strengths, labels, and representative centers. These are not tracks or confirmed target identities.
- Actual detection/cluster counts depend on waveform, channel, geometry, map settings, and thresholds. The current tutorial map gave 30 hits and two clusters with Auto CA/Pfa 0.001; Custom factor 1.5 gave 142 hits, seven clusters, and four noise points. These counts are verification observations, not fixed expectations or accuracy claims.

## Step 9: Frames and tracks

- **Next frame** computes one timestamped 10 ms snapshot using the waveform from Step 3/5 and processing settings from Steps 1–8. It performs full PDSCH reception/decoding, background suppression, spatial/range processing, CFAR, DBSCAN, and the example's task-oriented bistatic JIPDA tracker. Static tab results are preserved separately.
- Configure first/last frame time and number of frames. Defaults are 21 frames evenly spanning the configured trajectory duration; for 4 s this is 0.2 s between frame starts. Each waveform lasts 10 ms. The measurement/plot timestamp is the frame midpoint. Poses evolve within the frame; after trajectory end they hold at the endpoint with zero velocity.
- This is a **snapshot sequence**, not a continuously transmitted waveform across the gaps. Each frame uses a newly configured channel at its scenario timestamp with the same channel seed; gaps are unsimulated and channel filter state is not retained across jobs. The noise seed advances by frame index. Reusing the same waveform keeps data/pilot configuration fixed while geometry and noise change.
- **Play** advances automatically through remaining frames. **Pause after frame** lets the current frame finish and prevents the next one from starting. **Cancel current** discards the pending frame and retains completed frames. **Reset session** clears frame history. Changing scene, waveform, channel, receiver, sensing/detection settings, or session parameters invalidates the session; stale jobs are discarded.
- **Review frame** selects a completed frame; manual selection turns off **Follow latest**. Slot and Rx selectors change the constellation display. No old frame is recomputed for review.
- **View** shows the four-chart Dashboard or enlarges Communication, Range-AoA, Cartesian tracks, or Speed to fill the plot area. Individual views include legends; the dashboard's readout identifies markers, line styles, and constellation series.
- The dashboard shows raw/equalized constellations with Tx reference points, the range-AoA map with cluster measurements and geometric truth, Cartesian cluster measurements/tracks with true UAV trajectories, and true/estimated horizontal speeds. Raw constellation normalization is display-only. Triangles/U1/U2 are truth, crosses are Cartesian measurements, T labels identify tracks, dashed trails are tentative, and solid trails are confirmed.
- Tracking uses the original bistatic sensor specification, a two-dimensional constant-velocity state `[x;vx;y;vy]`, and JIPDA association. Tx/Rx coordinates are translated into the plane at physical altitude 10 m. Ground truth is never passed into the tracker. Velocity comes from measurement history, not Doppler-to-speed conversion.
- Each frame job recreates the tracker and replays the accumulated lightweight range/AoA history. This produces deterministic sequential tracker updates without depending on worker affinity or serializing live tracker state between jobs. The session retains compact plots/measurements/track states rather than all raw CSI arrays.
- If more clusters exist than **Max clusters / update**, the strongest by summed CFAR map amplitude are supplied to tracking; the readout reports total and supplied counts. Confirmation probability, association gate, and acceleration standard deviation control the tracker. These are tutorial tuning parameters, not validated performance specifications.
- Cartesian measurement markers intersect the bistatic-range ellipse with the measured arrival ray in the known-height plane. Invalid intersections remain omitted/NaN. Cluster/track IDs do not identify UAV 1 or UAV 2; multipath and false detections can produce additional tracks. Early velocities and tentative tracks can be inaccurate.
- **Detailed tables** shows frame-level CRC/EVM/payload/detection/cluster counts and the selected frame's track state and speed. **Export session** creates `isacTutorialSession` with settings, completed frame plots, truth, measurements, and track histories. The next lesson is the conclusion, not additional sensing algorithms.

## Step 10: Summary and conclusion

- Open the final tab from **Step 10: Conclusion**, the tab strip, or Introduction. The two-row header keeps all ten step shortcuts visible. **Revisit selected step** returns to any lesson without changing settings or results.
- Four cards summarize communication, sensing, tracking, and session completion. Choose **Latest session frame** or **Static steps** to make the result source explicit. The latest source uses the last completed frame, not a pending frame; without a session it falls back to available static results. Counts are read from current data rather than hard-coded expectations.
- **Workflow recap** lists each step and its output. **Key formulas** shows occupied bandwidth, delay/range resolution, delay ambiguity, the conservative pilot-based Doppler bound, illustrative FFT spacing, Tx power, energy integration, and the Cartesian tracker state, with current numeric values where applicable.
- **Key takeaways** gives the closing messages in a separate readable view, preserving space for the full workflow table.
- **Assumptions and interpretation** summarizes the single-port/projected-Tx limitation, zero-elevation/known-height plane, incomplete background removal, resolution versus ambiguity, nominal CFAR Pfa, noise exclusion from DBSCAN centers, independent track IDs, separate ground truth, and the snapshot timeline. It distinguishes CRC success and track confirmation from calibrated sensing accuracy.
- **Try next** suggests parameter experiments in the existing tabs and identifies future extensions such as independent Tx sounding, elevation-capable arrays, calibrated sensing metrics, and continuous channel simulation. These extensions are not presented as implemented features.
- Summary readouts update on result/settings changes and **Refresh summary**. Refreshing, selecting a topic/source, revisiting, and exporting do not rerun any simulation. Invalid waveforms and missing results show explanatory placeholders.
- **Export conclusion** creates the lightweight `isacTutorialConclusion` workspace structure containing configuration text, source-labelled observations, session counts, workflow/formula tables, takeaways, assumptions, and suggested experiments. The completed session and static outputs remain available in their original tabs.

## Review prompts

1. Are the node positions, all-10-m flight plane, and two-base-station roles clear?
2. Does moving time and editing the trajectory endpoints explain how speed and bistatic range differ?
3. Do you prefer the 3D or top-down view for the main lesson?
4. Is the Introduction wording and communication -> detailed DM-RS -> sensing sequence right?

All ten tutorial steps are implemented and available for review.
