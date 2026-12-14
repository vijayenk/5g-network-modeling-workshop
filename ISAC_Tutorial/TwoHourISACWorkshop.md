# Two-hour workshop: sensing UAVs with a 5G NR waveform

## Purpose and audience

Use the supplied ISAC example to explain how a communication waveform can also locate and track moving UAVs. Participants should know basic MATLAB indexing, complex numbers, and the idea of an OFDM resource grid. They do not need to implement an NR receiver or LDPC decoder.

By the end, participants should be able to:

- Trace received antenna samples through synchronization, OFDM demodulation, and DM-RS channel estimation.
- Explain how channel variation across frequency, antennas, and time provides sensing information.
- Interpret a range–AoA map, detections, and tracked position and velocity.
- Explain the difference between pilot spacing, observation duration, bandwidth, and search-grid spacing.

## Agenda: exactly 120 minutes

| Time | Duration | Topic and activity |
|---|---:|---|
| 0–10 min | 10 min | Show the scenario and final results. Identify Tx, Rx, two UAVs, direct paths, and target reflections. Establish the learning goal. |
| 10–25 min | 15 min | Explain the 5G waveform: 60 kHz spacing, 40 slots/frame, 14 symbols/slot, 744 active subcarriers, 1024-point FFT, and DM-RS. Exercise: inspect `waveformInfo`. |
| 25–45 min | 20 min | Follow the receiver: captured samples, timing alignment, CP/FFT processing, channel estimation, and the communication/sensing split. Exercise: interpret array entries and shapes. |
| 45–65 min | 20 min | Examine `sensingCSI` and remove the constant component across symbols. Exercise: compare a complex time sequence before and after mean subtraction. Explain the zero-bistatic-Doppler limitation. |
| 65–90 min | 25 min | Follow AoD, range, and AoA processing. Explain steering as phase compensation and summation, then energy integration. Exercise: annotate each changing dimension and identify a target peak in a prepared map. |
| 90–105 min | 15 min | Explain CFAR, clustering, and tracking. Compare raw detections with tracks. Show that velocity is estimated from successive range–angle measurements. |
| 105–115 min | 10 min | Guided experiment: change bandwidth in the configuration helper, calculate the new occupied bandwidth and approximate delay resolution, and predict the sensing effect without rerunning the complete simulation. |
| 115–120 min | 5 min | Questions and an exit check: identify what changes when pilot spacing, bandwidth, or observation duration changes. |

## Preparation

1. Confirm the example runs in the workshop MATLAB environment and that the required products and helper files are available. Use the same release for the instructor and participants where possible.
2. Run the unchanged baseline before the session. Keep its scenario figure, range–AoA output, tracks, and speed/heading comparison ready. The workshop must not depend on completing a full simulation during class.
3. Have `ISACUsing5GWaveformExample.m`, `helperGet5GWaveformConfiguration.m`, and `helperSimulateLinkSingleFrame.m` open at the relevant sections.
4. Provide a worksheet with the dimension table below and leave the explanation column blank for participants.
5. If participants cannot run the required toolboxes, use instructor demonstrations and the same dimension/interpretation exercises. Do not spend workshop time installing products.

## Teaching sequence and exercises

### 0–10 minutes: start with the result

Show the geometry and final tracks before showing implementation details.

Explain:

```text
Transmitted 5G waveform
    → Direct and reflected propagation paths
    → Received antenna samples
    → Channel estimates
    → Range–angle detections
    → Target tracks
```

Ask participants why range alone cannot identify one target position. Explain that bistatic excess range describes an ellipse, while arrival angle supplies a receiver direction. The tracker uses the known geometry and measurements over time.

### 10–25 minutes: inspect the waveform

Use new variable names so the exercise does not change the baseline configuration:

```matlab
workshopConfig = helperGet5GWaveformConfiguration(50,0.9,60);
workshopInfo = nrOFDMInfo(workshopConfig.Carrier);
disp(workshopInfo)
```

Have participants calculate:

```text
Active subcarriers = 62 RBs × 12 = 744
Sampling rate = 1024 × 60,000 = 61.44 MHz
Symbols per frame = 40 × 14 = 560
```

Explain the two normal-CP lengths briefly. Avoid a lengthy standards derivation. State that DM-RS supplies known pilot values for both timing estimation and channel estimation.

### 25–45 minutes: trace the receiver

Show these actual operations in `helperSimulateLinkSingleFrame.m`:

```matlab
nrTimingEstimate(...)
nrOFDMDemodulate(...)
nrChannelEstimate(...)
nrEqualizeMMSE(...)
nrPDSCHDecode(...)
decodeDLSCH(...)
```

Spend most of this section on the first three. Explain equalization and decoding at the block-diagram level; detailed LLR, LDPC, and HARQ derivations are outside the two-hour scope.

Exercise: explain the meaning of `rxGrid(100,3,2)` and distinguish it from a raw I/Q sample and a channel estimate.

### 45–65 minutes: background suppression

Explain that the channel estimates retain the information that equalization uses to recover data. Sensing examines that same information instead of discarding it.

Run this small independent demonstration:

```matlab
workshopEcho = [1 1j -1 -1j];
workshopObserved = 2 + workshopEcho;
workshopSpectrum = fft(workshopObserved);
workshopSpectrum(1) = 0;
workshopFiltered = ifft(workshopSpectrum);
disp([workshopObserved; workshopFiltered])
```

Expected filtered result: approximately `[1 1j -1 -1j]`. The constant `2` is removed. Connect this to the main example:

```matlab
X = fft(sensingCSI,[],2);
X(:,1,:,:) = 0;
x = ifft(X,[],2);
```

Explain that only dimension 2 is transformed. This is equivalent to subtracting the mean across symbol observations. It is not general noise removal, and a moving target with near-zero bistatic Doppler can also be suppressed.

### 65–90 minutes: form the range–AoA map

Start with phase compensation for a candidate direction. Explain why matching antenna phases reinforce after correction. Then use the same idea across subcarriers to test candidate delays.

Trace the actual multiplications:

```matlab
txsv' * reshape(x,numTxAntennas,[])
rngsv.' * reshape(x,numSubcarriers,[])
rxsv' * reshape(x,numRxAntennas,[])
```

The transpose choices follow how each steering matrix is constructed; do not imply that `'` and `.'` are interchangeable.

| Stage | Conceptual dimensions | Explanation |
|---|---|---|
| Input channel cube | 744 × 560 × 8 Rx × 8 Tx indices | Subcarrier, symbol time, receive index, transmit index |
| After background suppression | Same dimensions | Constant symbol-time component removed |
| After AoD processing | 51 AoDs × 744 × 8 Rx × 560 | Tx-index dimension replaced by candidate departure responses |
| After range processing | Candidate ranges × 8 Rx × 51 AoDs × 560 | Subcarrier dimension replaced by candidate range responses |
| After AoA processing | 51 AoAs × candidate ranges × 51 AoDs × 560 | Rx dimension replaced by candidate arrival responses |
| After energy integration | Candidate ranges × 51 AoAs | Sum squared magnitudes over AoD and symbol observations, then take the square root |

Explain that `permute` and `reshape` arrange dimensions for multiplication; they do not estimate additional information.

Exercise: choose one range–AoA cell. Identify its `51 × 560` remaining observations and explain why summing energy prevents their phases from cancelling. The result is one map value.

Distinguish the grid from resolution: a 3.6-degree angular search step or a fine range step does not independently improve physical resolution.

### 90–105 minutes: detections and tracks

Show a prepared range–AoA map and explain:

```text
CFAR: compare cells with thresholds based on nearby background
Clustering: group neighboring detections into one measurement
Tracking: associate measurements over time and estimate motion
```

Use the actual range convention:

```text
Bistatic excess range = Tx–target distance + target–Rx distance − Tx–Rx baseline
```

The tracker receives range and azimuth, knows the emitter/receiver geometry, and estimates `[x; vx; y; vy]`. It has no range-rate measurement enabled and is configured for two-dimensional motion.

### 105–115 minutes: predict a bandwidth change

Have participants compare 50 MHz and 25 MHz channel-bandwidth configurations while keeping occupancy 0.9 and spacing 60 kHz:

```matlab
workshopNarrowConfig = helperGet5GWaveformConfiguration(25,0.9,60);
workshopWideBW = workshopConfig.Carrier.NSizeGrid * 12 * 60e3;
workshopNarrowBW = workshopNarrowConfig.Carrier.NSizeGrid * 12 * 60e3;
workshopWideDelayResolution = 1/workshopWideBW;
workshopNarrowDelayResolution = 1/workshopNarrowBW;
```

Expected results:

- Wide configuration: 62 RBs, 44.64 MHz occupied bandwidth, approximately 22.4 ns delay resolution.
- Narrow configuration: 31 RBs, 22.32 MHz occupied bandwidth, approximately 44.8 ns delay resolution.
- Predict poorer separation of nearby echoes with the narrower occupied bandwidth.

An instructor may show separately prepared full-simulation comparisons, but should not promise a visibly different detection result for every scenario.

### 115–120 minutes: exit check

Ask participants to explain:

1. Why the receiver estimates a channel before equalization.
2. Which dimension supplies range, AoA, and Doppler information.
3. Why more bandwidth improves delay resolution but does not change the ambiguity period set by uniformly spaced pilots.
4. Why the tracker needs multiple observations to estimate velocity.

## Implementation details to disclose

- The narrative states no transmit beamforming, but the helper initializes equal precoding weights, precodes data and DM-RS, and updates weights using `hSVDPrecoders`. Describe the code accurately.
- With one layer and eight Tx antennas, DM-RS estimates one effective port channel per Rx antenna. Multiplication by conjugated weights produces an antenna-index projection, not eight independently measured physical Tx channels. The output's dimensions alone do not establish full physical AoD observability. Do not present this as a validated full-MIMO channel recovery demonstration.
- The helper pads individual slot buffers with zeros to collect delayed channel output. Padding is a simulation implementation detail, not a required inter-slot gap in NR.
- `TargetPowerOffset = 15` boosts simulated target-channel power. It is not a receiver gain that selectively amplifies only target echoes.
- Symbol-channel estimates include interpolation between pilots. The FFT length does not independently extend the pilot-limited Doppler ambiguity range.
- The tracker estimates velocity from successive range–angle detections; it does not directly convert measured Doppler into target speed.

## Keep outside the two-hour session

Detailed LDPC decoding, HARQ state-machine tracing, exact LLR derivations, all 3GPP sensing modes, symbol-phase compensation derivations, and implementing an eight-layer variant. Provide these as optional follow-up topics.
