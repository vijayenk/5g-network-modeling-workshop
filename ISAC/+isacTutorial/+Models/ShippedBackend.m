classdef ShippedBackend
    %ShippedBackend - Original example algorithms with tutorial observations
    methods (Static)
        function r = prepare(settings,parameters)
            p = isacTutorial.Models.WaveformModel.calculatePreview(settings,parameters);
            assert(p.IsValid,'isacTutorial:InvalidWaveform',char(p.Error));
            r.Backend = "shipped"; r.IsConfigurationOnly = true;
            r.Settings = settings; r.Context = p.Context;
            r.HelperConfig = p.HelperConfig; r.Configuration = p.HelperConfig;
            r.Waveform = complex(zeros(0,parameters.NumAntennas));
            r.LayerGrid = complex(zeros(p.NumSubcarriers,0));
            r.OFDM = p.OFDM; r.FrameDuration = 0.01;
            lengths = repmat(p.OFDM.SymbolLengths,1,ceil(p.SymbolsPerFrame/numel(p.OFDM.SymbolLengths)));
            r.FrameSymbolLengths = lengths(1:p.SymbolsPerFrame);
            r.PrecodingMatrix = ones(parameters.NumAntennas,1)/sqrt(parameters.NumAntennas);
            r.AveragePowerW = NaN; r.AntennaPowerW = nan(1,parameters.NumAntennas);
            r.AmplitudeGain = sqrt(isacTutorial.Models.WaveformModel.examplePowerW(settings.TxPowerDBm));
            r.Frequency = []; r.SpectrumDB = []; r.CodingResources = struct();
            r.Note = 'Configuration prepared. The shipped helper generates adaptive-precoded slots during reception.';
        end

        function r = receive(waveform,parameters,channelSettings,settings,sendProgress)
            simulationRng = rng; cleanup = onCleanup(@() rng(simulationRng));
            rng('default'); if settings.NoiseSeed~=0, rng(settings.NoiseSeed); end
            model = isacTutorial.Models.ScenarioModel; model.configure(parameters);
            modelCleanup = onCleanup(@() delete(model));
            scenario = isacTutorial.Models.ChannelModel.applySettings(model.exportScenario(),channelSettings);
            helper = waveform.HelperConfig;
            helper.PDSCHExtension.MaximumLDPCIterationCount = settings.LDPCIterations;
            noiseFigure = settings.NoiseFigure; if ~settings.NoiseEnabled, noiseFigure = -Inf; end
            [originalCSI,trace] = isacTutorial.Shipped.simulateFrame(scenario.Channel,helper, ...
                waveform.Settings.TxPowerDBm,noiseFigure,scenario.Targets,parameters.Time,sendProgress);
            r = isacTutorial.Models.ShippedBackend.reception(originalCSI,trace,waveform,parameters,channelSettings,settings);
            clear modelCleanup cleanup;
        end

        function r = reception(originalCSI,trace,waveform,parameters,channelSettings,settings)
            tx = cat(1,trace.TxSlots{:}); rx = cat(1,trace.RxSlots{:});
            generated = waveform; generated.IsConfigurationOnly = false;
            generated.IsStandaloneTransmit = false;
            generated.Waveform = tx; generated.LayerGrid = trace.LayerGrid;
            generated.PrecodingMatrix = trace.TxWeights(:,1);
            generated.FrameAveragePowerIncludingFlushW = mean(sum(abs(tx).^2,2));
            generated.AveragePowerW = sum(trace.SlotTxPowerW.*trace.ActiveSlotSamples)/sum(trace.ActiveSlotSamples);
            generated.AntennaPowerW = sum(trace.SlotAntennaPowerW.*trace.ActiveSlotSamples.',1)/sum(trace.ActiveSlotSamples);
            generated.SlotTxPowerW=trace.SlotTxPowerW;
            generated.TxWeightsPerSymbol=trace.TxWeights;
            generated.PrecodingPolicy="Adaptive SVD (projected channel estimate)";
            generated.SlotSampleStarts = [1 1+cumsum(cellfun(@(x)size(x,1),trace.TxSlots(1:end-1)))];
            [power,frequency] = pwelch(tx(:,1),hann(2048,'periodic'),1024,4096,waveform.OFDM.SampleRate,'centered');
            generated.Frequency = frequency;
            generated.SpectrumDB = 10*log10(max(power,realmin)/max(power));
            metrics = trace.SlotMetrics;
            r.Backend = "shipped"; r.Settings = settings; r.Parameters = parameters;
            r.ChannelSettings = channelSettings; r.WaveformSettings = waveform.Settings;
            r.WaveformContext = waveform.Context; r.FrameSamples = size(tx,1);
            r.SampleRate = waveform.OFDM.SampleRate; r.ReceivedWaveform = rx;
            r.ReceivedGrid = trace.ReceivedGrid; r.EstimatedCSI = trace.AlignedCSI;
            r.EffectiveCSI = trace.EffectiveCSI; r.OriginalCSI = originalCSI;
            r.TxWeightsPerSymbol = trace.TxWeights; r.Slots = trace.Slots;
            r.SlotTable = array2table(metrics,'VariableNames',{'Slot','CRCPass','BitErrors','PayloadBits', ...
                'CodedBER','EVM_percent','EstimatedOffset','AppliedOffset','GridNoiseVariance'});
            r.SlotTable.CRCPass = logical(r.SlotTable.CRCPass);
            r.TotalBlocks = height(r.SlotTable); r.PassedBlocks = nnz(r.SlotTable.CRCPass);
            r.MeanEVM = mean(metrics(:,6)); r.MeanCodedBER = mean(metrics(:,5));
            r.PayloadMbps = sum(metrics(:,4).*metrics(:,2))/0.01/1e6;
            r.NoisePower = physconst('Boltzmann')*290*r.SampleRate*db2pow(settings.NoiseFigure)*settings.NoiseEnabled;
            r.FilterDelay = 7; r.Capture = struct(); r.ReusedCapture = false;
            r.GeneratedWaveform = generated;
        end

        function [map,grids] = map(csi,parameters,settings)
            K = size(csi,1); N = size(csi,2); R = size(csi,3); T = size(csi,4);
            c = physconst('LightSpeed'); fc = parameters.CarrierGHz*1e9;
            lambda = freq2wavelen(fc);
            baseline = vecnorm([parameters.TxXY parameters.TxZ].'-[parameters.RxXY parameters.RxZ].');
            resolution = c/(K*settings.SCS*1e3);
            A = ceil(2*pi*T); Q = ceil(2*pi*R);
            aod = linspace(-90,90,A); aoa = linspace(-90,90,Q);
            ranges = -20:resolution/4:100; M = numel(ranges);
            element = phased.IsotropicAntennaElement('BackBaffled',parameters.BackBaffled);
            txArray = phased.ULA(T,lambda/2,'Element',element);
            rxArray = phased.ULA(R,lambda/2,'Element',element);
            txSteering = phased.SteeringVector('SensorArray',txArray);
            rxSteering = phased.SteeringVector('SensorArray',rxArray);
            txsv = txSteering(fc,aod); rxsv = rxSteering(fc,aoa);
            bins = (ranges+baseline)/resolution;
            k = (0:K-1).'; rngsv = exp(2*pi*1i*k*bins/K)/K;
            x = csi;
            if ~isfield(settings,'SuppressBackground') || settings.SuppressBackground
                X = fft(csi,[],2); X(:,1,:,:) = 0; x = ifft(X,[],2); clear X;
            end
            filtered = x;
            x = permute(x,[4 1 3 2]);
            x = txsv'*reshape(x,T,[]);
            x = permute(reshape(x,A,K,R,N),[2 3 1 4]);
            x = rngsv.'*reshape(x,K,[]);
            x = permute(reshape(x,M,R,A,N),[2 1 3 4]);
            x = rxsv'*reshape(x,R,[]);
            x = reshape(x,Q,M,[]);
            map = sqrt(sum(abs(x).^2,3)).';
            grids = struct('RangeGrid',ranges,'AoAGrid',aoa,'AoDGrid',aod, ...
                'RangeResolution',resolution,'Baseline',baseline,'TxSV',txsv,'RxSV',rxsv, ...
                'RangeSV',rngsv,'RangeFFTBins',bins,'Dimensions',[K N R T A M Q]);
            grids.FilteredCSI = filtered;
        end

        function s = slice(r,selection)
            K=r.Dimensions(1); N=r.Dimensions(2); R=r.Dimensions(3); T=r.Dimensions(4);
            A=r.Dimensions(5); M=r.Dimensions(6); Q=r.Dimensions(7);
            sym=selection.Symbol+1; rx=selection.Rx;
            [~,aod]=min(abs(r.AoDGrid-selection.AoD)); [~,aoa]=min(abs(r.AoAGrid-selection.AoA));
            [~,range]=min(abs(r.RangeGrid-selection.Range)); symbols=1:N;
            if ~selection.FullFrame, symbols=floor((sym-1)/14)*14+(1:14); end
            s.SelectedIndices=[aod aoa range];
            s.SelectedValues=[r.AoDGrid(aod) r.AoAGrid(aoa) r.RangeGrid(range)];
            switch selection.Stage
                case 'Background suppression'
                    s.Matrix=r.FilteredCSI(:,symbols,rx,1); s.Before=r.InputCSI(:,symbols,rx,1);
                    s.X=symbols-1; s.Y=0:K-1; s.XLabel='Frame symbol (zero-based)'; s.YLabel='Subcarrier (zero-based)';
                    s.Fixed=sprintf('Rx %d, original Tx index 1',rx);
                case 'AoD'
                    h=permute(r.FilteredCSI(:,sym,rx,:),[4 1 3 2]);
                    s.Matrix=r.TxSV'*reshape(h,T,[]); s.X=0:K-1; s.Y=r.AoDGrid;
                    s.XLabel='Subcarrier (zero-based)'; s.YLabel='Candidate local AoD (degrees)';
                    s.Fixed=sprintf('Rx %d, symbol %d',rx,sym-1);
                    if selection.Weights, s.Matrix=r.TxSV; s.X=r.AoDGrid; s.Y=1:T; s.XLabel='Candidate AoD (degrees)'; s.YLabel='Tx index'; end
                case {'Range','AoA'}
                    h=permute(r.FilteredCSI(:,sym,:,:),[4 1 3 2]);
                    x=r.TxSV'*reshape(h,T,[]);
                    x=permute(reshape(x,A,K,R,1),[2 3 1 4]);
                    x=r.RangeSV.'*reshape(x,K,[]); rangeData=reshape(x,M,R,A);
                    s.Fixed=sprintf('AoD %.2f degrees, symbol %d',r.AoDGrid(aod),sym-1);
                    if strcmp(selection.Stage,'Range')
                        s.Matrix=rangeData(:,:,aod); s.X=1:R; s.Y=r.RangeGrid;
                        s.XLabel='Rx antenna'; s.YLabel='Bistatic excess range (m)';
                        if selection.Weights, s.Matrix=r.RangeSV; s.X=r.RangeGrid; s.Y=0:K-1; s.XLabel='Candidate excess range (m)'; s.YLabel='Subcarrier'; end
                    else
                        x=permute(rangeData,[2 1 3]); x=r.RxSV'*reshape(x,R,[]);
                        angleData=reshape(x,Q,M,A); s.Matrix=angleData(:,:,aod);
                        s.X=r.RangeGrid; s.Y=r.AoAGrid; s.XLabel='Bistatic excess range (m)'; s.YLabel='Candidate local AoA (degrees)';
                        if selection.Weights, s.Matrix=r.RxSV; s.X=r.AoAGrid; s.Y=1:R; s.XLabel='Candidate AoA (degrees)'; s.YLabel='Rx index'; end
                    end
                case 'Energy integration'
                    s.Matrix=r.RangeAoAMap; s.X=r.AoAGrid; s.Y=r.RangeGrid;
                    s.XLabel='Candidate local AoA (degrees)'; s.YLabel='Bistatic excess range (m)';
                    data=r.FilteredCSI(:,symbols,:,:);
                    reduced=r.RangeSV(:,range).'*reshape(data,K,[]);
                    reduced=permute(reshape(reduced,numel(symbols),R,T),[2 3 1]);
                    reduced=r.RxSV(:,aoa)'*reshape(reduced,R,[]);
                    s.Contributions=r.TxSV'*reshape(reduced,T,[]);
                    s.ContributionSymbols=symbols-1;
                    s.Fixed=sprintf('Original map integrated across %d AoDs and %d symbols',A,N);
            end
            s.Shape=size(s.Matrix); rows=1:min(8,s.Shape(1)); cols=1:min(8,s.Shape(2));
            z=s.Matrix(rows,cols); s.Table=reshape(cellstr(compose('%+.4g%+.4gi',real(z(:)),imag(z(:)))),size(z));
            s.TableRows=cellstr(compose('%.3g',s.Y(rows).')); s.TableColumns=cellstr(compose('%.3g',s.X(cols).'));
        end

        function f = advance(request,sendProgress)
            persistent session sessionKey;
            key = string(request.SessionID);
            if isempty(session) || ~isvalid(session) || isempty(sessionKey) || sessionKey~=key
                if ~isempty(session) && isvalid(session), delete(session); end
                session = isacTutorial.Models.ShippedSession(request); sessionKey = key;
            end
            try
                while session.Count<request.Index
                    session.next(sendProgress);
                end
            catch exception
                delete(session); session=[]; sessionKey="";
                rethrow(exception);
            end
            f = session.Frames(request.Index); f.Revision = request.Revision;
        end
    end
end
