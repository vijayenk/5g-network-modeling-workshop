classdef ConclusionModel
    %ConclusionModel - Lightweight recap of settings and observed results

    methods (Static)
        function r = summarize(vm,source)
            p = vm.State.Parameters;
            waveform = vm.WaveformPreview;
            r.RequestedSource = source;
            r.Source = "Static steps";
            frames = vm.TimelineFrames;
            r.CompletedFrames = numel(frames);
            r.ConfiguredFrames = vm.TimelineSettings.FrameCount;
            r.SessionPassedBlocks = 0; r.SessionTotalBlocks = 0;
            if ~isempty(frames)
                r.SessionPassedBlocks = sum([frames.PassedBlocks]);
                r.SessionTotalBlocks = sum([frames.TotalBlocks]);
            end
            r.Communication = "No current reception";
            r.Sensing = "No current detection result";
            r.Tracking = "No completed session frame";
            r.Session = sprintf('%d / %d frames completed',numel(frames),vm.TimelineSettings.FrameCount);
            if ~isempty(frames)
                r.Session = sprintf('%d / %d frames; %d / %d session CRC passes', ...
                    numel(frames),vm.TimelineSettings.FrameCount,r.SessionPassedBlocks,r.SessionTotalBlocks);
            end
            if strcmp(source,'Latest session frame') && ~isempty(frames)
                f = frames(end);
                r.Source = sprintf('Latest completed session frame %d at %.4f s',f.Index,f.Time);
                r.Communication = sprintf('%d / %d CRC passes; EVM %.2f%%; %.2f Mbps payload', ...
                    f.PassedBlocks,f.TotalBlocks,f.MeanEVM,f.PayloadMbps);
                r.Sensing = sprintf('Detected cells: %d; clusters: %d; map %d × %d', ...
                    f.NumDetections,f.NumClusters,size(f.RangeAoAMap,1),size(f.RangeAoAMap,2));
                r.Tracking = sprintf('%d confirmed / %d total tracks; original 2D tracker', ...
                    nnz([f.Tracks.Confirmed]),numel(f.Tracks));
            else
                c = vm.CommunicationResult;
                if ~isempty(fieldnames(c))
                    r.Communication = sprintf('%d / %d CRC passes; EVM %.2f%%; %.2f Mbps payload', ...
                        c.PassedBlocks,c.TotalBlocks,c.MeanEVM,c.PayloadMbps);
                end
                d = vm.DetectionResult;
                if ~isempty(fieldnames(d))
                    r.Sensing = sprintf('Detected cells: %d; clusters: %d; map %d × %d', ...
                        numel(d.ClusterLabels),height(d.ClusterTable),size(d.Map,1),size(d.Map,2));
                elseif ~isempty(fieldnames(vm.SensingResult))
                    map = vm.SensingResult.RangeAoAMap;
                    r.Sensing = sprintf('Map %d × %d; CFAR/DBSCAN not run for this map',size(map,1),size(map,2));
                end
                if strcmp(source,'Latest session frame')
                    r.Source = "Static steps; no completed session frame is available";
                end
            end
            r.Configuration = sprintf(['Carrier %.3g GHz; %d Tx and %d Rx antennas; ' ...
                'half-wavelength spacing; baseline %.2f m; %d UAV targets; Tx %g m, UE %g m.\n' ...
                '%s / %s / %s.\nTx power %.3g dBm; target offset %+.3g dB.'], ...
                p.CarrierGHz,p.NumAntennas,p.NumAntennas,vm.State.Baseline,p.NumTargets,p.TxZ,p.RxZ, ...
                char(vm.ChannelSettings.SensingScenario),char(vm.ChannelSettings.SensingMode), ...
                char(vm.ChannelSettings.CommunicationScenario),vm.WaveformSettings.TxPowerDBm, ...
                vm.ChannelSettings.TargetPowerOffset);
            step = (1:10).';
            topic = ["Physical scenario";"Channel setup";"Pre-6G waveform";"Communication"; ...
                "RS / DM-RS and limits";"CSI explorer";"Sensing processing";"CFAR and DBSCAN"; ...
                "Frames and tracks";"Conclusion"];
            output = ["Ground-truth geometry, motion, array orientations"; ...
                "Background and target propagation model"; ...
                "Resource grid and transmitted complex samples"; ...
                "Received grid, equalized symbols, decoded bits, CRC"; ...
                "Pilot placement, port codes, sampling limits"; ...
                "Measured effective CSI and labelled projected Tx slices"; ...
                "Background-filtered data and range-AoA response map"; ...
                "Detected cells, density labels, mean cluster centers"; ...
                "Measurement history, Cartesian track states, speed"; ...
                "Observed results, assumptions, takeaways"];
            r.Workflow = table(step,topic,output,'VariableNames',{'Step','Topic','Output'});
            names = ["Occupied bandwidth";"Delay resolution";"Bistatic range resolution"; ...
                "Delay ambiguity period";"Conservative signed Doppler";"FFT frequency spacing"; ...
                "Total Tx power";"Energy integration";"Tracker state"];
            formulas = ["B = K × Δf";"Δτ ≈ 1 / B";"ΔR ≈ c / B"; ...
                "Tτ = 1 / Δf_pilot";"|fd| < 1 / (2 × Tgap)";"Δfd ≈ 1 / Tobs"; ...
                "P(W) = 10^((P(dBm) − 30) / 10)";"M(r,θ) = sqrt(Σ |x|²)";"[x; vx; y; vy]"];
            values = repmat("Choose a valid waveform",numel(names),1);
            if waveform.IsValid
                d = isacTutorial.Models.DMRSModel.analyze(waveform);
                values(1) = sprintf('%.2f MHz (%d subcarriers)',waveform.Bandwidth/1e6,waveform.NumSubcarriers);
                values(2) = sprintf('%.4f ns',d.DelayResolution*1e9);
                values(3) = sprintf('%.4f m',d.RangeResolution);
                values(4) = sprintf('%.4f μs',d.DelayPeriod*1e6);
                values(5) = sprintf('± %.3f kHz',d.ConservativeDoppler/1e3);
                values(6) = "100 Hz for a 10 ms observation (illustrative)";
            end
            formulas(7)="P_example(W) = 10^((parameter - 30)/20)";
            values(7) = sprintf('Example parameter %g; %.3f W matched power (original helper scaling)', ...
                vm.WaveformSettings.TxPowerDBm,isacTutorial.Models.WaveformModel.examplePowerW(vm.WaveformSettings.TxPowerDBm));
            values(8) = "Sum over candidate AoD and symbol; no arithmetic average";
            if p.NumTargets==0
                values(9) = "Background-only scenario; no UAV ground truth";
            else
                values(9) = sprintf('2D tracker with configured common UAV flight height %g m',p.TargetStarts(1,3));
            end
            r.Formulas = table(names,formulas,values,'VariableNames',{'Quantity','Formula','CurrentValue'});
            r.Takeaways = {
                'An exploratory pre-6G waveform supports communication and sensing through known reference signals and channel estimates. The NR comparison is a separate profile.'
                'Frequency carries delay patterns; antennas carry spatial patterns; time carries motion and other channel changes.'
                'Response maps become detected cells, then clusters, then tracks through separate processing stages.'
                'CRC pass, cluster formation, and track confirmation answer different questions; they do not establish sensing accuracy.'};
            r.Assumptions = {
                'One active reference-signal port measures one effective channel per Rx. Projected Tx indices are scaled copies, so their AoD scan does not independently recover physical UAV departure angles.'
                'The channel uses physical 3D coordinates. The 2D tracker uses the configured common, constant UAV height as its coordinate origin; it does not estimate altitude. Azimuth steering still assumes zero elevation.'
                'Mean removal suppresses the constant slow-time component. Moving clutter can remain, and low-Doppler targets can be weakened.'
                'Range resolution is an approximate response-width scale, not the minimum detectable delay. Fine grids do not improve physical resolution.'
                'CFAR Auto Pfa is nominal for the integrated amplitude map. Actual false-alarm and detection performance require calibration.'
                'DBSCAN clusters are measurement groups. Centers use the original returned alternative IDs. Track IDs are independent of UAV identities; confirmation does not prove a real UAV.'
                'The tracker uses cluster measurements, their history, and the configured common flight height. Actual UAV positions and velocities are displayed separately and are not fed into estimation.'
                'Step 9 retains the original channel and tracker across 10 updates at 0:0.4:3.6 s. It skips intervening waveform frames just as the example does.'
                'Back baffling is an ideal forward-sector element model. The +15 dB default target offset is a teaching boost relative to each target model, not a guarantee of dominance over background.'};
            r.Experiments = {
                'Change bandwidth and occupancy; compare delay-response width and data capacity.'
                'Change DM-RS length/additional position; compare pilot overhead, channel sampling, and CRC/EVM.'
                'Toggle background suppression and AoD bypass; inspect what changes in the range-AoA map.'
                'Vary CFAR bands/thresholds and DBSCAN radii; distinguish detected cells, clusters, and confirmed tracks.'
                'Future extensions: independent Tx sounding, elevation-capable arrays, calibrated detection metrics, and a continuous waveform/channel timeline.'};
            r.Note = 'Current observations are simulation outputs, not a calibrated sensing-accuracy assessment.';
        end
    end
end
