classdef DMRSModel
    %DMRSModel - Pilot timing, port codes, and illustrative sensing limits

    methods (Static)
        function r = delayPhase(preview,delaysUs)
            % Calculate known single-path phase slopes relative to subcarrier 0.
            validateattributes(delaysUs,{'numeric'}, ...
                {'real','finite','size',[1 2],'>=',0,'<=',10});
            assert(preview.IsValid,'isacTutorial:DelayPhaseWaveform', ...
                'Choose a valid waveform configuration first.');
            r.DelaysUs = delaysUs;
            r.Subcarriers = (0:preview.NumSubcarriers-1).';
            spacing = preview.Settings.SCS*1e3;
            r.FrequencyMHz = r.Subcarriers*spacing/1e6;
            r.SlopeDegreesPerMHz = -360*delaysUs;
            r.PhaseDegrees = r.FrequencyMHz*r.SlopeDegreesPerMHz;
            r.StepDegrees = -360*spacing*delaysUs*1e-6;
        end

        function r = analyze(p)
            r = struct('IsValid',p.IsValid,'Error',p.Error);
            if ~p.IsValid
                return;
            end
            c = p.HelperConfig.Carrier;
            d = p.HelperConfig.PDSCH;
            if isfield(p.HelperConfig,'ReferenceIndices'), idx=p.HelperConfig.ReferenceIndices;
            else, idx = nrPDSCHDMRSIndices(c,d); end
            [k,l] = ind2sub([p.NumSubcarriers 14],double(idx));
            r.Subcarriers = unique(k)-1;
            r.Symbols = unique(l)-1;
            steps = diff(r.Subcarriers);
            stride = steps(1);
            for n = 2:numel(steps)
                stride = gcd(stride,steps(n));
            end
            r.PilotFrequencySpacing = stride*c.SubcarrierSpacing*1e3;
            r.DelayPeriod = 1/r.PilotFrequencySpacing;
            r.CenteredMaxDelay = r.DelayPeriod/2;
            r.DelayResolution = 1/p.Bandwidth;
            r.RangeResolution = physconst('LightSpeed')/p.Bandwidth;
            lengths = repmat(p.OFDM.SymbolLengths,1, ...
                ceil(p.SymbolsPerFrame/numel(p.OFDM.SymbolLengths)));
            lengths = lengths(1:p.SymbolsPerFrame);
            startTimes = [0 cumsum(lengths(1:end-1))]/p.SampleRate;
            r.SymbolTimes = startTimes(1:14);
            r.PilotTimes = r.SymbolTimes(r.Symbols+1);
            % Treat each double-symbol block as one observation for the
            % conservative limit, since time CDM assumes one channel/block.
            blockSymbols = r.Symbols(1:p.Settings.DMRSLength:end);
            frameSymbols = reshape(blockSymbols(:) + 14*(0:p.OFDM.SlotsPerFrame-1),[],1);
            frameTimes = startTimes(frameSymbols+1);
            r.MaxPilotGap = max(diff([frameTimes(:);frameTimes(1)+0.01]));
            r.ConservativeDoppler = 1/(2*r.MaxPilotGap);
            r.FFTSpacing = 1/0.01;
            r.PilotRE = numel(idx);
            r.ReservedRE = nnz(p.Mask==0 & ...
                repmat(ismember(0:13,p.Settings.SymbolStart + (0:p.Settings.SymbolCount-1)),p.NumSubcarriers,1));
            r.DataRE = nnz(p.Mask==1);
            r.PilotTable = table(r.Symbols(:),r.PilotTimes(:)*1e6, ...
                (r.PilotTimes(:)-r.PilotTimes(1))*1e6, ...
                'VariableNames',{'Symbol_0based','FrameTime_us','SinceFirstPilot_us'});
            names = ["Occupied bandwidth B";"Delay resolution ~ 1/B"; ...
                "Bistatic range resolution ~ c/B";"Pilot frequency lattice spacing"; ...
                "Delay ambiguity period";"Centered half-period limit"; ...
                "Total path-length ambiguity period";"Centered total path-length bound"; ...
                "Largest pilot-block gap";"Conservative signed Doppler bound"; ...
                "10 ms FFT-bin spacing";"DM-RS RE / slot (one port)"; ...
                "PDSCH data RE / slot";"Other reserved RE in allocation"];
            values = [sprintf('%.2f MHz',p.Bandwidth/1e6); ...
                sprintf('%.4f ns',r.DelayResolution*1e9); ...
                sprintf('%.4f m',r.RangeResolution); ...
                sprintf('%.2f kHz',r.PilotFrequencySpacing/1e3); ...
                sprintf('%.4f us',r.DelayPeriod*1e6); ...
                sprintf('+/- %.4f us',r.CenteredMaxDelay*1e6); ...
                sprintf('%.2f m = c/DeltaF',physconst('LightSpeed')*r.DelayPeriod); ...
                sprintf('%.2f m = c/(2*DeltaF)',physconst('LightSpeed')*r.CenteredMaxDelay); ...
                sprintf('%.4f us',r.MaxPilotGap*1e6); ...
                sprintf('|fd| < %.3f kHz',r.ConservativeDoppler/1e3); ...
                "100 Hz (illustrative uniform slow-time FFT)"; ...
                string(r.PilotRE);string(r.DataRE);string(r.ReservedRE)];
            r.Metrics = table(names,values,'VariableNames',{'Quantity','Value'});
        end

        function r = portCodes(settings)
            if isfield(settings,'Profile') && settings.Profile=="Pre-6G"
                symbols=0:settings.DMRSLength-1;
                rs=isacTutorial.Models.Pre6GBackend.referenceConfig(settings,1,symbols);
                t=rs.CDMTable; r.Ports=t.p.'; r.Groups=t.("FD-CDM group").';
                fw=t.w_f; tw=t.w_t;
                r.Codes=zeros(height(t),2*settings.DMRSLength);
                for n=1:height(t)
                    r.Codes(n,:)=reshape(fw(n,:).'*tw(n,:),1,[]);
                end
                if size(tw,2)==1, tw(:,2)=1; end
                r.Table=table(t.p,r.Groups.',fw(:,1),fw(:,2),tw(:,1),tw(:,2), ...
                    'VariableNames',{'Port','CDMGroup','FreqChip1','FreqChip2','TimeChip1','TimeChip2'});
                return;
            end
            groups = settings.DMRSType+1;
            ports = 0:2*groups*settings.DMRSLength-1;
            d = nrPDSCHDMRSConfig('DMRSConfigurationType',settings.DMRSType, ...
                'DMRSLength',settings.DMRSLength,'DMRSPortSet',ports);
            fw = d.FrequencyWeights;
            tw = d.TimeWeights;
            r.Ports = ports;
            r.Groups = d.CDMGroups;
            r.Codes = zeros(numel(ports),2*settings.DMRSLength);
            for n = 1:numel(ports)
                r.Codes(n,:) = reshape(fw(:,n)*tw(1:settings.DMRSLength,n).',1,[]);
            end
            r.Table = table(ports(:),r.Groups(:),fw(1,:).',fw(2,:).', ...
                tw(1,:).',tw(2,:).', ...
                'VariableNames',{'Port','CDMGroup','FreqChip1','FreqChip2','TimeChip1','TimeChip2'});
        end
    end
end
