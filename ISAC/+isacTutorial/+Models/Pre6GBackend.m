classdef Pre6GBackend
    %Pre6GBackend - Native exploration-library waveform and ISAC processing
    methods (Static)
        function p = preview(s,parameters)
            assert(exist('pre6GPhysicalChannelConfig','class')==8, ...
                'isacTutorial:Pre6GLibrary','Install the 6G Exploration Library for 5G Toolbox (R2026a or later).');
            rb = floor(s.ChannelBandwidth*1e6*s.Occupancy/(12*s.SCS*1e3));
            assert(rb>=1,'isacTutorial:Pre6GGrid','The allocation must contain at least one resource block.');
            h = helperGet5GWaveformConfiguration(1,0.9,60);
            h.PDSCH.Modulation=char(s.Modulation); h.PDSCH.MappingType=char(s.MappingType);
            h.PDSCH.SymbolAllocation=[s.SymbolStart s.SymbolCount];
            h.PDSCH.DMRS.DMRSConfigurationType=s.DMRSType;
            h.PDSCH.DMRS.DMRSLength=s.DMRSLength;
            h.PDSCH.DMRS.DMRSAdditionalPosition=s.DMRSAdditional;
            h.PDSCH.DMRS.DMRSTypeAPosition=s.DMRSFirst;
            h.PDSCH.DMRS.DMRSPortSet=s.DMRSPort;
            h.PDSCH.DMRS.NumCDMGroupsWithoutData=s.DMRSGroups;
            smallCarrier=nrCarrierConfig(NSizeGrid=1,SubcarrierSpacing=s.SCS,NCellID=1);
            [dataSmall,infoSmall]=nrPDSCHIndices(smallCarrier,h.PDSCH);
            pilotsSmall=nrPDSCHDMRSIndices(smallCarrier,h.PDSCH);
            maskSmall=zeros(12,14,'uint8'); maskSmall(dataSmall)=1; maskSmall(pilotsSmall)=2;
            h.Carrier=pre6GCarrierConfig(NSizeGrid=rb,SubcarrierSpacing=s.SCS,NCellID=1);
            h.ReferenceSignal=isacTutorial.Models.Pre6GBackend.referenceConfig(s,rb,infoSmall.DMRSSymbolSet);
            h.PhysicalChannel=pre6GPhysicalChannelConfig(PRBSet=0:rb-1, ...
                Modulation=char(s.Modulation),SymbolAllocation=[s.SymbolStart s.SymbolCount]);
            mask=repmat(maskSmall,rb,1);
            h.PhysicalChannel.ReservedRE=double(find(mask~=1))-1;
            h.ReferenceIndices=pre6GReferenceSignalIndices(h.Carrier,h.ReferenceSignal);
            [h.DataIndices,h.PhysicalInfo]=pre6GPhysicalChannelIndices(h.Carrier,h.PhysicalChannel);
            assert(isempty(intersect(h.DataIndices,h.ReferenceIndices)), ...
                'isacTutorial:Pre6GOverlap','Reference and data allocations overlap.');
            h.PDSCHExtension.EnableHARQ=false;
            h.Profile="Pre-6G"; h.Settings=s; h.Parameters=parameters;
            ofdm=pre6GOFDMInfo(h.Carrier);
            p=struct('IsValid',true,'Error',"",'Settings',s, ...
                'Context',isacTutorial.Models.WaveformModel.context(parameters), ...
                'FrequencyRange',"Pre-6G exploration",'MaxRB',Inf,'NumRB',rb, ...
                'NumSubcarriers',rb*12,'Bandwidth',rb*12*s.SCS*1e3, ...
                'ActualOccupancy',rb*12*s.SCS*1e3/(s.ChannelBandwidth*1e6), ...
                'HelperConfig',h,'OFDM',ofdm,'Mask',mask,'DMRSSymbols',infoSmall.DMRSSymbolSet, ...
                'SymbolsPerFrame',14*ofdm.SlotsPerFrame,'SampleRate',ofdm.SampleRate, ...
                'RequestedPowerW',isacTutorial.Models.WaveformModel.examplePowerW(s.TxPowerDBm));
            p.Metrics=table(["Waveform profile";"Allocated RBs";"Active subcarriers"; ...
                "Occupied bandwidth";"Sample rate";"FFT size";"Symbols / slot"; ...
                "Slots / frame";"Reference symbols (zero-based)";"Transmit weights";"Coding"], ...
                ["6G Exploration Library";string(rb);string(rb*12); ...
                sprintf('%.2f MHz',p.Bandwidth/1e6);sprintf('%.2f MHz',p.SampleRate/1e6); ...
                string(ofdm.Nfft);"14";string(ofdm.SlotsPerFrame);string(mat2str(p.DMRSSymbols)); ...
                "Initial equal weights; per-slot projected-channel SVD feedback";"LDPC, independent RV-0 transport blocks"], ...
                'VariableNames',{'Setting','Value'});
            p.Metrics=[p.Metrics;table("Matched active-slot power", ...
                string(sprintf('Example parameter %g: %.4f W (original helper scaling)', ...
                s.TxPowerDBm,p.RequestedPowerW)),'VariableNames',{'Setting','Value'})];
        end

        function rs = referenceConfig(s,rb,symbols)
            if s.DMRSType==1
                frequencies=[(0:2:10).' (1:2:11).'];
            else
                frequencies=[0 2 4;1 3 5;6 8 10;7 9 11];
            end
            rs=pre6GReferenceSignalConfig(PRBSet=0:rb-1, ...
                SubcarrierLocations=frequencies,SymbolLocations=symbols(:), ...
                FrequencyDomainCDM=2,TimeDomainCDM=s.DMRSLength,PortSet=s.DMRSPort);
        end

        function r = generate(s,parameters,progress)
            saved=rng; cleanup=onCleanup(@() rng(saved)); rng('default');
            r=isacTutorial.Models.Pre6GBackend.buildFrame(s,parameters,progress);
            clear cleanup;
        end

        function [csi,trace] = simulateFrame(channel,h,txPower,noiseFigure,targets,startTime,progress)
            p=h.Parameters; p.Time=startTime; s=h.Settings; s.TxPowerDBm=txPower;
            iterations=h.PDSCHExtension.MaximumLDPCIterationCount;
            wave=isacTutorial.Models.Pre6GBackend.buildFrame(s,p,@(~) []);
            h=wave.HelperConfig; h.PDSCHExtension.MaximumLDPCIterationCount=iterations;
            carrier=h.Carrier; K=carrier.NSizeGrid*12;
            N=14*carrier.SlotsPerFrame; R=getNumElements(channel.SRX.ReceiveAntennaArray);
            if channel.SampleRate~=wave.OFDM.SampleRate, channel.SampleRate=wave.OFDM.SampleRate; end
            channel.InitialTime=startTime;
            details=info(channel); filterDelay=details.ChannelFilterDelay;
            delays=cellfun(@(v)max([0;v(:)]),details.PathDelays);
            tail=max(64,ceil(max(delays)*wave.OFDM.SampleRate)+filterDelay+32);
            received=complex(zeros(size(wave.Waveform,1)+tail,R,'single'));
            noisePower=physconst('Boltzmann')*290*wave.OFDM.SampleRate*db2pow(noiseFigure);
            starts=[0 cumsum(wave.FrameSymbolLengths)];
            trace.ReceivedGrid=complex(zeros(K,N,R,'single'));
            trace.AlignedCSI=complex(zeros(K,N,R,'single')); trace.EffectiveCSI=trace.AlignedCSI;
            trace.TxWeights=complex(zeros(p.NumAntennas,N,'single'));
            trace.NextSlotWeights=complex(zeros(p.NumAntennas,carrier.SlotsPerFrame,'single'));
            trace.SlotMeanChannels=complex(zeros(R,p.NumAntennas,carrier.SlotsPerFrame,'single'));
            trace.SlotTxPowerW=zeros(1,carrier.SlotsPerFrame);
            trace.SlotMetrics=zeros(carrier.SlotsPerFrame,9);
            trace.Slots=repmat(struct('RawSymbols',[],'EqualizedSymbols',[],'ReferenceSymbols',[], ...
                'TransmittedBits',[],'DecodedBits',[],'TimingMagnitude',[],'CaptureMagnitude',[]),1,carrier.SlotsPerFrame);
            frequencies=(-K/2:K/2-1).'*carrier.SubcarrierSpacing*1e3;
            weights=wave.PrecodingMatrix(:,1);
            for slot=1:carrier.SlotsPerFrame
                carrier.NSlot=slot-1; symbols=(slot-1)*14+(1:14);
                applied=weights/norm(weights);
                signal=pre6GOFDMModulate(carrier,wave.LayerGrid(:,symbols));
                signal=signal*sqrt(isacTutorial.Models.WaveformModel.examplePowerW(txPower)/mean(abs(signal).^2,'all'));
                slotIndices=wave.SlotSampleStarts(slot)+(0:size(signal,1)-1);
                wave.Waveform(slotIndices,:)=signal*applied.';
                trace.TxWeights(:,symbols)=repmat(applied,1,14);
                trace.SlotTxPowerW(slot)=mean(sum(abs(wave.Waveform(slotIndices,:)).^2,2));
                for symbol=symbols
                    time=startTime+starts(symbol)/wave.OFDM.SampleRate;
                    for target=1:numel(targets.Trajectories)
                        [position,~,velocity]=lookupPose(targets.Trajectories{target},time);
                        channel.STs(target).Position=position; channel.STs(target).Velocity=velocity;
                    end
                    indices=starts(symbol)+(1:wave.FrameSymbolLengths(symbol));
                    y=channel(wave.Waveform(indices,:));
                    received(indices,:)=single(y)+sqrt(noisePower/2)* ...
                        complex(randn(size(y),'single'),randn(size(y),'single'));
                end
                pilotGrid=pre6GResourceGrid(carrier,1);
                pilotGrid(h.ReferenceIndices)=pre6GReferenceSignal(carrier,h.ReferenceSignal);
                referenceWave=pre6GOFDMModulate(carrier,pilotGrid);
                capture=received(slotIndices,:);
                nfft=2^nextpow2(size(capture,1)+size(referenceWave,1)-1);
                correlation=ifft(fft(capture,nfft).*conj(fft(referenceWave,nfft)));
                magnitude=sqrt(sum(abs(correlation(1:tail+1,:)).^2,2));
                [~,peak]=max(magnitude); offset=peak-1;
                aligned=capture(1+offset:end,:);
                slotGrid=pre6GOFDMDemodulate(carrier,aligned); slotGrid=slotGrid(:,1:14,:);
                phase=single(exp(-2i*pi*frequencies*(offset-filterDelay)/wave.OFDM.SampleRate));
                [estimate,nvar]=pre6GChannelEstimate(carrier,h.ReferenceSignal,slotGrid);
                estimate=reshape(estimate,K,14,R); nvar=max(double(nvar),realmin('single'));
                raw=reshape(slotGrid,K*14,R); raw=raw(h.DataIndices,:);
                est=reshape(estimate,K*14,R); est=reshape(est(h.DataIndices,:),[],R,1);
                [eq,quality]=pre6GEqualizeMMSE(raw,est,nvar);
                [llr,~]=pre6GPhysicalChannelDecode(carrier,h.PhysicalChannel,eq,nvar);
                hard=llr<0;
                llr=llr.*reshape(repmat(quality(:).',h.PhysicalChannel.Qm,1),[],1);
                block=wave.TransportBlocks{slot};
                [decoded,failed]=pre6GTransportChannelDecode(h.PhysicalChannel,numel(block),490/1024,0,llr,[], ...
                    MaximumLDPCIterationCount=h.PDSCHExtension.MaximumLDPCIterationCount);
                reference=wave.ChannelSymbols{slot};
                errors=nnz(decoded~=block); codedBER=mean(hard~=wave.Codewords{slot});
                evm=100*sqrt(mean(abs(eq-reference).^2)/mean(abs(reference).^2));
                trace.SlotMetrics(slot,:)=[slot-1 ~failed errors numel(block) codedBER evm offset offset nvar];
                trace.ReceivedGrid(:,symbols,:)=single(slotGrid);
                trace.AlignedCSI(:,symbols,:)=single(estimate);
                trace.EffectiveCSI(:,symbols,:)=single(estimate).*phase;
                [weights,projectedMean]=isacTutorial.Models.Pre6GBackend.svdWeights(estimate,applied);
                trace.NextSlotWeights(:,slot)=weights;
                trace.SlotMeanChannels(:,:,slot)=single(projectedMean);
                keep=1:min(4096,size(raw,1)); bits=1:min(128,numel(block));
                trace.Slots(slot).RawSymbols=raw(keep,:); trace.Slots(slot).EqualizedSymbols=eq(keep);
                trace.Slots(slot).ReferenceSymbols=reference(keep);
                trace.Slots(slot).TransmittedBits=block(bits); trace.Slots(slot).DecodedBits=decoded(bits);
                trace.Slots(slot).TimingMagnitude=magnitude;
                a=wave.SlotSampleStarts(slot); b=a+sum(wave.FrameSymbolLengths(symbols))-1;
                trace.Slots(slot).CaptureMagnitude=sqrt(sum(abs(received(a:b,:)).^2,2));
                progress(struct('Phase',sprintf('Simulating and decoding slot %d of %d',slot,carrier.SlotsPerFrame), ...
                    'Fraction',slot/carrier.SlotsPerFrame));
            end
            received(size(wave.Waveform,1)+(1:tail),:)=single(channel(zeros(tail,p.NumAntennas,'single')));
            trace.ChannelFilterDelay=filterDelay; trace.NoisePower=noisePower;
            csi=trace.EffectiveCSI;
            wave.TxWeightsPerSymbol=trace.TxWeights; wave.NextSlotWeights=trace.NextSlotWeights;
            wave.PrecodingPolicy="Adaptive SVD (projected channel estimate)";
            wave.Note='Native pre-6G transmission with per-slot projected-channel SVD feedback.';
            wave.SlotMeanChannels=trace.SlotMeanChannels; wave.SlotTxPowerW=trace.SlotTxPowerW;
            wave.AveragePowerW=mean(sum(abs(wave.Waveform).^2,2));
            wave.AntennaPowerW=mean(abs(wave.Waveform).^2,1);
            [power,frequency]=pwelch(wave.Waveform(:,1),hann(2048,'periodic'),1024,4096,wave.OFDM.SampleRate,'centered');
            wave.Frequency=frequency; wave.SpectrumDB=10*log10(max(power,realmin('single'))/max(power));
            trace.ReceivedWaveform=received;
            trace.GeneratedWaveform=rmfield(wave,{'TransportBlocks','Codewords','ChannelSymbols'});
        end

        function [weights,H] = svdWeights(estimate,applied)
            effective=reshape(mean(estimate,[1 2]),[],1);
            H=double(effective)*double(applied(:))';
            weights=applied(:);
            if norm(H,'fro')>0
                [~,~,V]=svd(H,'econ'); weights=single(V(:,1)); weights=weights/norm(weights);
            end
        end

        function r = receive(wave,parameters,channelSettings,settings,progress)
            saved=rng; cleanup=onCleanup(@() rng(saved)); rng('default');
            if settings.NoiseSeed~=0, rng(settings.NoiseSeed); end
            model=isacTutorial.Models.ScenarioModel; model.configure(parameters);
            modelCleanup=onCleanup(@() delete(model));
            scenario=isacTutorial.Models.ChannelModel.applySettings(model.exportScenario(),channelSettings);
            h=wave.HelperConfig; h.Parameters=parameters;
            h.PDSCHExtension.MaximumLDPCIterationCount=settings.LDPCIterations;
            nf=settings.NoiseFigure; if ~settings.NoiseEnabled, nf=-Inf; end
            [~,trace]=isacTutorial.Models.Pre6GBackend.simulateFrame(scenario.Channel,h, ...
                wave.Settings.TxPowerDBm,nf,scenario.Targets,parameters.Time,progress);
            r=struct('Backend',"pre6g",'Settings',settings,'Parameters',parameters, ...
                'ChannelSettings',channelSettings,'WaveformSettings',wave.Settings, ...
                'WaveformContext',wave.Context,'FrameSamples',size(trace.GeneratedWaveform.Waveform,1), ...
                'SampleRate',wave.OFDM.SampleRate,'ReceivedWaveform',trace.ReceivedWaveform, ...
                'ReceivedGrid',trace.ReceivedGrid,'EstimatedCSI',trace.AlignedCSI, ...
                'EffectiveCSI',trace.EffectiveCSI,'TxWeightsPerSymbol',trace.TxWeights,'Slots',trace.Slots, ...
                'GeneratedWaveform',trace.GeneratedWaveform,'Capture',struct(),'ReusedCapture',false, ...
                'FilterDelay',trace.ChannelFilterDelay,'NoisePower',trace.NoisePower);
            r.GeneratedWaveform.IsStandaloneTransmit=false;
            r.SlotTable=array2table(trace.SlotMetrics,'VariableNames',{'Slot','CRCPass','BitErrors','PayloadBits', ...
                'CodedBER','EVM_percent','EstimatedOffset','AppliedOffset','GridNoiseVariance'});
            r.SlotTable.CRCPass=logical(r.SlotTable.CRCPass);
            r.TotalBlocks=height(r.SlotTable); r.PassedBlocks=nnz(r.SlotTable.CRCPass);
            r.MeanEVM=mean(trace.SlotMetrics(:,6)); r.MeanCodedBER=mean(trace.SlotMetrics(:,5));
            r.PayloadMbps=sum(trace.SlotMetrics(:,4).*trace.SlotMetrics(:,2))/0.01/1e6;
            clear modelCleanup cleanup;
        end

        function [map,g] = map(csi,p,s,weights)
            defaults=isacTutorial.Models.SensingModel.defaults();
            for name=string(fieldnames(defaults)).'
                if ~isfield(s,name), s.(name)=defaults.(name); end
            end
            K=size(csi,1); N=size(csi,2); R=size(csi,3); T=size(weights,1);
            if size(weights,2)==1, weights=repmat(weights,1,N); end
            assert(size(weights,2)==N,'isacTutorial:PrecodingSymbols','Supply one Tx weight vector per symbol.');
            lambda=physconst('LightSpeed')/(p.CarrierGHz*1e9);
            resolution=physconst('LightSpeed')/(K*s.SCS*1e3);
            A=ceil(2*pi*T); Q=ceil(2*pi*R);
            if s.NumAoD>0, A=s.NumAoD; end
            if s.NumAoA>0, Q=s.NumAoA; end
            if ~s.UseAoD, A=1; end
            aod=linspace(-90,90,A); aoa=linspace(-90,90,Q);
            if A==1, aod=0; end
            ranges=s.MinimumRange:resolution/s.RangeOversampling:s.MaximumRange; M=numel(ranges);
            baseline=norm([p.TxXY p.TxZ]-[p.RxXY p.RxZ]);
            element=phased.IsotropicAntennaElement('BackBaffled',p.BackBaffled);
            tx=phased.SteeringVector('SensorArray',phased.ULA(T,lambda/2,'Element',element));
            rx=phased.SteeringVector('SensorArray',phased.ULA(R,lambda/2,'Element',element));
            txsv=tx(p.CarrierGHz*1e9,aod); rxsv=rx(p.CarrierGHz*1e9,aoa);
            bins=(ranges+baseline)/resolution;
            rngsv=exp(2i*pi*(0:K-1).'*bins/K)/K;
            factors=txsv'*conj(double(weights)); if ~s.UseAoD, factors=ones(1,N); end
            meanTx=complex(zeros(K,R,T));
            for rxIndex=1:R
                meanTx(:,rxIndex,:)=reshape(double(csi(:,:,rxIndex))*conj(double(weights)).'/N,K,1,T);
            end
            filtered=csi.*reshape(conj(weights(1,:)),1,N,1);
            if s.SuppressBackground, filtered=filtered-reshape(meanTx(:,:,1),K,1,R); end
            inputEnergy=sum(sum(sum(double(abs(csi).^2),3),1).*sum(abs(double(weights)).^2,1));
            filteredEnergy=inputEnergy;
            if s.SuppressBackground, filteredEnergy=max(0,inputEnergy-N*sum(abs(meanTx).^2,'all')); end
            if ~s.UseAoD
                filtered=csi; if s.SuppressBackground, filtered=csi-mean(csi,2); end
                inputEnergy=sum(double(abs(csi).^2),'all'); filteredEnergy=sum(double(abs(filtered).^2),'all');
            end
            energy=zeros(M,Q);
            beamSum=complex(zeros(Q*M,A));
            for start=1:16:N
                symbols=start:min(N,start+15); n=numel(symbols);
                ranged=rngsv.'*double(reshape(csi(:,symbols,:),K,[]));
                ranged=permute(reshape(ranged,M,n,R),[3 1 2]);
                angled=rxsv'*reshape(ranged,R,[]);
                beams=reshape(angled,Q*M,n);
                energy=energy+reshape(sum(abs(beams).^2.*sum(abs(factors(:,symbols)).^2,1),2),Q,M).';
                if s.SuppressBackground, beamSum=beamSum+beams*factors(:,symbols).'; end
            end
            if s.SuppressBackground, energy=energy-reshape(sum(abs(beamSum).^2,2)/N,Q,M).'; end
            map=sqrt(max(energy,0));
            g=struct('RangeGrid',ranges,'AoAGrid',aoa,'AoDGrid',aod,'RangeResolution',resolution, ...
                'Baseline',baseline,'TxSV',txsv,'RxSV',rxsv,'RangeSV',rngsv,'RangeFFTBins',bins, ...
                'Dimensions',[K N R T A M Q],'FilteredCSI',filtered,'AoDFactors',factors, ...
                'MeanProjectedTx',meanTx,'InputEnergy',inputEnergy,'FilteredEnergy',filteredEnergy);
        end

        function s = slice(r,selection)
            K=r.Dimensions(1); N=r.Dimensions(2); R=r.Dimensions(3);
            sym=selection.Symbol+1; rx=selection.Rx;
            [~,aod]=min(abs(r.AoDGrid-selection.AoD)); [~,aoa]=min(abs(r.AoAGrid-selection.AoA));
            [~,range]=min(abs(r.RangeGrid-selection.Range)); symbols=1:N;
            if ~selection.FullFrame, symbols=floor((sym-1)/14)*14+(1:14); end
            s.SelectedIndices=[aod aoa range]; s.SelectedValues=[r.AoDGrid(aod) r.AoAGrid(aoa) r.RangeGrid(range)];
            switch selection.Stage
                case 'Background suppression'
                    s.Matrix=r.FilteredCSI(:,symbols,rx);
                    s.Before=r.InputCSI(:,symbols,rx).*conj(r.TxWeights(1,symbols));
                    if ~r.Settings.UseAoD, s.Before=r.InputCSI(:,symbols,rx); end
                    s.X=symbols-1; s.Y=0:K-1; s.XLabel='Frame symbol'; s.YLabel='Subcarrier';
                    s.Fixed=sprintf('Rx %d, projected Tx index 1',rx);
                case 'AoD'
                    s.Matrix=r.AoDFactors(:,sym)*reshape(r.InputCSI(:,sym,rx),1,K);
                    if r.Settings.SuppressBackground
                        meanBeam=reshape(r.MeanProjectedTx(:,rx,:),K,[])*conj(r.TxSV);
                        s.Matrix=s.Matrix-meanBeam.';
                    end
                    s.X=0:K-1; s.Y=r.AoDGrid; s.XLabel='Subcarrier'; s.YLabel='Candidate AoD (degrees)';
                    s.Fixed=sprintf('Rx %d, symbol %d; projected Tx pattern',rx,sym-1);
                    if selection.Weights
                        s.Matrix=r.TxSV; s.X=r.AoDGrid; s.Y=1:r.Dimensions(4);
                        s.XLabel='Candidate AoD (degrees)'; s.YLabel='Tx index';
                    end
                case {'Range','AoA'}
                    data=reshape(r.InputCSI(:,sym,:),K,R)*r.AoDFactors(aod,sym);
                    if r.Settings.SuppressBackground
                        if r.Settings.UseAoD
                            meanBeam=reshape(reshape(r.MeanProjectedTx,K*R,[])*conj(r.TxSV(:,aod)),K,R);
                        else
                            meanBeam=reshape(mean(r.InputCSI,2),K,R);
                        end
                        data=data-meanBeam;
                    end
                    ranged=r.RangeSV.'*data;
                    s.Fixed=sprintf('AoD %.2f degrees, symbol %d',r.AoDGrid(aod),sym-1);
                    if strcmp(selection.Stage,'Range')
                        s.Matrix=ranged; s.X=1:R; s.Y=r.RangeGrid; s.XLabel='Rx antenna'; s.YLabel='Excess range (m)';
                        if selection.Weights
                            s.Matrix=r.RangeSV; s.X=r.RangeGrid; s.Y=0:K-1;
                            s.XLabel='Candidate excess range (m)'; s.YLabel='Subcarrier';
                        end
                    else
                        s.Matrix=r.RxSV'*ranged.'; s.X=r.RangeGrid; s.Y=r.AoAGrid;
                        s.XLabel='Excess range (m)'; s.YLabel='Candidate AoA (degrees)';
                        if selection.Weights
                            s.Matrix=r.RxSV; s.X=r.AoAGrid; s.Y=1:R;
                            s.XLabel='Candidate AoA (degrees)'; s.YLabel='Rx index';
                        end
                    end
                case 'Energy integration'
                    s.Matrix=r.RangeAoAMap; s.X=r.AoAGrid; s.Y=r.RangeGrid;
                    s.XLabel='Candidate AoA (degrees)'; s.YLabel='Excess range (m)';
                    data=r.RangeSV(:,range).'*reshape(r.InputCSI(:,symbols,:),K,[]);
                    data=reshape(data,numel(symbols),R).';
                    s.Contributions=r.AoDFactors(:,symbols).*(r.RxSV(:,aoa)'*data);
                    if r.Settings.SuppressBackground
                        if r.Settings.UseAoD
                            reduced=r.RangeSV(:,range).'*reshape(r.MeanProjectedTx,K,[]);
                            meanBeam=(r.RxSV(:,aoa)'*reshape(reduced,R,[])*conj(r.TxSV)).';
                        else
                            meanBeam=r.RxSV(:,aoa)'*(r.RangeSV(:,range).'*reshape(mean(r.InputCSI,2),K,R)).';
                        end
                        s.Contributions=s.Contributions-meanBeam;
                    end
                    s.ContributionSymbols=symbols-1; s.Fixed='Batched per-slot-weight energy integration';
            end
            s.Shape=size(s.Matrix); rows=1:min(8,s.Shape(1)); cols=1:min(8,s.Shape(2));
            z=s.Matrix(rows,cols); s.Table=reshape(cellstr(compose('%+.4g%+.4gi',real(z(:)),imag(z(:)))),size(z));
            s.TableRows=cellstr(compose('%.3g',s.Y(rows).')); s.TableColumns=cellstr(compose('%.3g',s.X(cols).'));
        end
    end

    methods (Static, Access=private)
        function r = buildFrame(s,p,progress)
            preview=isacTutorial.Models.Pre6GBackend.preview(s,p); h=preview.HelperConfig; c=h.Carrier;
            S=c.SlotsPerFrame; K=c.NSizeGrid*12; T=p.NumAntennas;
            r=struct('Backend',"pre6g",'IsConfigurationOnly',false,'IsStandaloneTransmit',true, ...
                'Settings',s,'Context',preview.Context,'HelperConfig',h,'Configuration',h, ...
                'OFDM',preview.OFDM,'FrameDuration',0.01,'PrecodingMatrix',ones(T,1,'single')/sqrt(T));
            lengths=repmat(r.OFDM.SymbolLengths,1,10); r.FrameSymbolLengths=lengths(1:14*S);
            r.SlotSampleStarts=1+[0 cumsum(sum(reshape(r.FrameSymbolLengths,14,[]),1))];
            r.SlotSampleStarts=r.SlotSampleStarts(1:S);
            r.Waveform=complex(zeros(sum(r.FrameSymbolLengths),T,'single'));
            r.LayerGrid=complex(zeros(K,14*S,'single'));
            r.TransportBlocks=cell(1,S); r.Codewords=cell(1,S); r.ChannelSymbols=cell(1,S);
            tbs=pre6GTBS(h.PhysicalChannel,490/1024,h.PhysicalInfo.NREPrime);
            for slot=1:S
                c.NSlot=slot-1; block=int8(randi([0 1],tbs,1));
                coded=pre6GTransportChannel(h.PhysicalChannel,h.PhysicalInfo.G,490/1024,0,block);
                symbols=pre6GPhysicalChannel(c,h.PhysicalChannel,coded);
                grid=pre6GResourceGrid(c,1); grid(h.DataIndices)=symbols;
                grid(h.ReferenceIndices)=pre6GReferenceSignal(c,h.ReferenceSignal);
                signal=pre6GOFDMModulate(c,grid);
                signal=signal*sqrt(isacTutorial.Models.WaveformModel.examplePowerW(s.TxPowerDBm)/mean(abs(signal).^2,'all'));
                indices=r.SlotSampleStarts(slot)+(0:size(signal,1)-1);
                r.Waveform(indices,:)=signal*r.PrecodingMatrix.';
                r.LayerGrid(:,(slot-1)*14+(1:14))=grid;
                r.TransportBlocks{slot}=block; r.Codewords{slot}=coded; r.ChannelSymbols{slot}=symbols;
                progress(struct('Phase',sprintf('Generating pre-6G slot %d of %d',slot,S),'Fraction',slot/S));
            end
            r.AveragePowerW=mean(sum(abs(r.Waveform).^2,2)); r.AntennaPowerW=mean(abs(r.Waveform).^2,1);
            r.AmplitudeGain=sqrt(isacTutorial.Models.WaveformModel.examplePowerW(s.TxPowerDBm)); r.CodingResources=struct();
            [power,frequency]=pwelch(r.Waveform(:,1),hann(2048,'periodic'),1024,4096,r.OFDM.SampleRate,'centered');
            r.Frequency=frequency; r.SpectrumDB=10*log10(max(power,realmin('single'))/max(power));
            r.Note='Pre-6G exploration waveform; native library encoding, RS and OFDM; fixed equal Tx weights.';
        end
    end
end
