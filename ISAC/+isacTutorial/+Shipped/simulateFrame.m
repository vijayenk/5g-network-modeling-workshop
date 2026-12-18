function [timeSynchronizedChannelMatrix,trace] = simulateFrame(channel, waveformConfig, txPower, rxNoiseFigure, targets, currentTime,sendProgress)

%   Copyright 2025-2026 The MathWorks, Inc.

    % Tutorial-only observations. Original signal-processing statements
    % remain unchanged; these outputs do not feed back into the helper.
    if nargin<7, sendProgress = @(~) []; end

    waveformInfo = nrOFDMInfo(waveformConfig.Carrier); % Get information about the baseband waveform after OFDM modulation step

    % Maximum expected channel delay in samples after which we discard frames
    maxChDelay = 1e3;

    % Set up redundancy version (RV) sequence for all HARQ processes
    if waveformConfig.PDSCHExtension.EnableHARQ
        % In the final report of RAN WG1 meeting #91 (R1-1719301), it was
        % observed in R1-1717405 that if performance is the priority, [0 2 3 1]
        % should be used. If self-decodability is the priority, it should be
        % taken into account that the upper limit of the code rate at which
        % each RV is self-decodable is in the following order: 0>3>2>1
        rvSeq = [0 2 3 1];
    else
        % HARQ disabled - single transmission with RV=0, no retransmissions
        rvSeq = 0;
    end

    % Set up maximum number of CBGs in retransmissions
    if waveformConfig.PDSCHExtension.EnableCBGTransmission
        maxNumCBG = waveformConfig.PDSCHExtension.MaxNumCBG;
    else
        maxNumCBG = 1;
    end

    % Create DL-SCH encoder system object to perform transport channel encoding
    encodeDLSCH = nrDLSCH;
    encodeDLSCH.MultipleHARQProcesses = true;
    encodeDLSCH.CBGTransmission = true;
    encodeDLSCH.TargetCodeRate = waveformConfig.PDSCHExtension.TargetCodeRate;

    % Create DL-SCH decoder system object to perform transport channel decoding
    % Use layered belief propagation for LDPC decoding, with half the number of
    % iterations as compared to the default for belief propagation decoding
    decodeDLSCH = nrDLSCHDecoder;
    decodeDLSCH.MultipleHARQProcesses = true;
    decodeDLSCH.CBGTransmission = true;
    decodeDLSCH.TargetCodeRate = waveformConfig.PDSCHExtension.TargetCodeRate;
    decodeDLSCH.LDPCDecodingAlgorithm = waveformConfig.PDSCHExtension.LDPCDecodingAlgorithm;
    decodeDLSCH.MaximumLDPCIterationCount = waveformConfig.PDSCHExtension.MaximumLDPCIterationCount;

    % Take copies of channel-level parameters to simplify subsequent parameter referencing
    carrier = waveformConfig.Carrier;
    pdsch = waveformConfig.PDSCH;
    pdschextra = waveformConfig.PDSCHExtension;
    decodeDLSCH.reset();

    numTxAntennas = getNumElements(channel.STX.TransmitAntennaArray);
    numRxAntennas = getNumElements(channel.SRX.ReceiveAntennaArray);

    validateNumLayers(pdsch.NumLayers, numTxAntennas, numRxAntennas);

    % Specify the fixed order in which we cycle through the HARQ process IDs
    harqSequence = 0:pdschextra.NHARQProcesses-1;

    % Initialize the state of all HARQ processes
    harqEntity = HARQEntity(harqSequence,rvSeq,pdsch.NumCodewords,maxNumCBG);

    % Total number of slots in the simulation period
    NSlots = waveformConfig.NFrames * carrier.SlotsPerFrame;

    % Use a simple initial precoding matrix
    newWtx = 1/sqrt(numTxAntennas) * ones(pdsch.NumLayers,numTxAntennas);

    % Set up initial time
    channel.InitialTime = currentTime;

    % Timing offset, updated in every slot for perfect synchronization and
    % when the correlation is strong for practical synchronization
    offset = 0;

    numSubcarriers = waveformConfig.Carrier.NSizeGrid*12;
    numSymbolsPerFrame = waveformInfo.SlotsPerFrame*waveformInfo.SymbolsPerSlot;
    timeSynchronizedChannelMatrix = zeros(numSubcarriers, numSymbolsPerFrame, numRxAntennas, numTxAntennas);

    % Number of samples in every OFDM symbol in every slot simulated. We
    % pass an extra OFDM symbol worth of data through the channel for each
    % slot, hence append a symbol length to Ns to deal with the last slot.
    Ns = [repmat(waveformInfo.SymbolLengths,1,NSlots/waveformInfo.SlotsPerSubframe) waveformInfo.SymbolLengths(1)];

    s = 1; % OFDM symbol index

    isacInfo = info(channel);
    channelFilterDelay = isacInfo.ChannelFilterDelay;

    % Noise spectral density 
    kBoltz = physconst('Boltzmann');
    rxRefTemp = 290; % K
    NF = 10^(rxNoiseFigure/10);
    Teq = rxRefTemp + 290*(NF-1); % K
    N0 = sqrt(kBoltz*waveformInfo.SampleRate*Teq/2.0);
    trace.TxSlots = cell(1,NSlots); trace.RxSlots = cell(1,NSlots);
    trace.ActiveSlotSamples=zeros(1,NSlots);
    trace.SlotTxPowerW=zeros(1,NSlots); trace.SlotAntennaPowerW=zeros(NSlots,numTxAntennas);
    trace.LayerGrid = complex(zeros(numSubcarriers,numSymbolsPerFrame));
    trace.ReceivedGrid = complex(zeros(numSubcarriers,numSymbolsPerFrame,numRxAntennas,'single'));
    trace.AlignedCSI = trace.ReceivedGrid; trace.EffectiveCSI = trace.ReceivedGrid;
    trace.TxWeights = complex(zeros(numTxAntennas,numSymbolsPerFrame));
    trace.Slots = repmat(struct('RawSymbols',[],'EqualizedSymbols',[],'ReferenceSymbols',[], ...
        'TransmittedBits',[],'DecodedBits',[],'TimingMagnitude',[],'CaptureMagnitude',[]),1,NSlots);
    trace.SlotMetrics = zeros(NSlots,9); transportBlocks = cell(1,pdschextra.NHARQProcesses);

    % Loop over the entire waveform lengths
    for nslot = 0:NSlots-1
        carrier.NSlot = nslot;

        % Calculate the transport block sizes for the transmission in the slot
        [pdschIndices,pdschIndicesInfo] = nrPDSCHIndices(carrier,pdsch);
        trBlkSizes = nrTBS(pdsch.Modulation,pdsch.NumLayers,numel(pdsch.PRBSet),pdschIndicesInfo.NREPerPRB,pdschextra.TargetCodeRate,pdschextra.XOverhead);

        % HARQ processing
        for cwIdx = 1:pdsch.NumCodewords
            % If new data for current process and codeword then create a new DL-SCH transport block
            if harqEntity.NewData(cwIdx)
                trBlk = randi([0 1],trBlkSizes(cwIdx),1);
                setTransportBlock(encodeDLSCH,double(trBlk),cwIdx-1,harqEntity.HARQProcessID);
                transportBlocks{harqEntity.HARQProcessID+1} = trBlk;
                % If new data because of previous RV sequence time out then flush decoder soft buffer explicitly
                if harqEntity.SequenceTimeout(cwIdx)
                    resetSoftBuffer(decodeDLSCH,cwIdx-1,harqEntity.HARQProcessID);
                end
            end
        end

        % Encode the DL-SCH transport blocks
        codedTrBlocks = encodeDLSCH(pdsch.Modulation,pdsch.NumLayers, ...
            pdschIndicesInfo.G,harqEntity.RedundancyVersion, ...
            harqEntity.HARQProcessID,harqEntity.CBGTI);

        % Get precoding matrix (wtx) calculated in previous slot
        wtx = newWtx;
        trace.TxWeights(:,nslot*waveformInfo.SymbolsPerSlot+(1:waveformInfo.SymbolsPerSlot)) = ...
            repmat(reshape(wtx(1,:),numTxAntennas,1),1,waveformInfo.SymbolsPerSlot);

        % Create resource grid for a slot
        pdschGrid = nrResourceGrid(carrier,numTxAntennas,OutputDataType=waveformConfig.DataType);

        % PDSCH modulation and precoding
        pdschSymbols = nrPDSCH(carrier,pdsch,codedTrBlocks);
        [pdschAntSymbols,pdschAntIndices] = nrPDSCHPrecode(carrier,pdschSymbols,pdschIndices,wtx);

        % PDSCH mapping in grid associated with PDSCH transmission period
        pdschGrid(pdschAntIndices) = pdschAntSymbols;

        % PDSCH DM-RS precoding and mapping
        dmrsSymbols = nrPDSCHDMRS(carrier,pdsch);
        dmrsIndices = nrPDSCHDMRSIndices(carrier,pdsch);
        [dmrsAntSymbols,dmrsAntIndices] = nrPDSCHPrecode(carrier,dmrsSymbols,dmrsIndices,wtx);
        pdschGrid(dmrsAntIndices) = dmrsAntSymbols;
        layer = nrResourceGrid(carrier,pdsch.NumLayers);
        layer(pdschIndices) = pdschSymbols; layer(dmrsIndices) = dmrsSymbols;
        trace.LayerGrid(:,nslot*waveformInfo.SymbolsPerSlot+(1:waveformInfo.SymbolsPerSlot)) = layer(:,:,1);

        % PDSCH PT-RS precoding and mapping
        ptrsSymbols = nrPDSCHPTRS(carrier,pdsch);
        ptrsIndices = nrPDSCHPTRSIndices(carrier,pdsch);
        [ptrsAntSymbols,ptrsAntIndices] = nrPDSCHPrecode(carrier,ptrsSymbols,ptrsIndices,wtx);
        pdschGrid(ptrsAntIndices) = ptrsAntSymbols;

        % OFDM modulation
        [txWaveform,ofdmInfo] = nrOFDMModulate(carrier,pdschGrid);

        % Scale signal amplitude to account for FFT occupancy factor such
        % that the total power is 1W
        powerScalingFactor = sqrt(ofdmInfo.Nfft^2/(12*carrier.NSizeGrid));
        txWaveform = txWaveform*powerScalingFactor;

        % Scale signal amplitude to account for transmit peak power 
        txPowerW = isacTutorial.Models.WaveformModel.examplePowerW(txPower);
        txWaveform = txWaveform*sqrt(txPowerW/mean(sum(abs(txWaveform).^2,2)));
        trace.ActiveSlotSamples(nslot+1)=size(txWaveform,1);
        trace.SlotTxPowerW(nslot+1)=mean(sum(abs(txWaveform).^2,2));
        trace.SlotAntennaPowerW(nslot+1,:)=mean(abs(txWaveform).^2,1);

        % Pass data through channel model. Append zeros at the end of the
        % transmitted waveform to flush channel content. These zeros take
        % into account any delay introduced in the channel. This is a mix
        % of multipath delay and implementation delay. This value may
        % change depending on the sampling rate, delay profile and delay
        % spread
        txWaveform = [txWaveform; zeros(maxChDelay,size(txWaveform,2))]; %#ok<AGROW>
        numSamples = height(txWaveform);
        rxWaveform = zeros(numSamples,numRxAntennas,"like",txWaveform);
        trace.TxSlots{nslot+1} = txWaveform;

        % Pass an extra OFDM symbol worth of data through the channel for
        % each slot. The extra symbol corresponds to the first symbol of
        % the next slot, hence append a symbol length to Ns to deal with the
        % last slot.
        numTargets = numel(targets.Trajectories);
        for j = 1:waveformInfo.SymbolsPerSlot+1

            % Update all sensing target positions and velocities
            targetPositions = zeros(numTargets, 3);
            targetVelocities = zeros(numTargets, 3);
            for k = 1:numTargets
                [targetPositions(k, :), ~, targetVelocities(k, :)] = lookupPose(targets.Trajectories{k},currentTime);
                channel.STs(k) = updateTargetPose(channel.STs(k),targetPositions(k,:),targetVelocities(k,:));
            end

            % Extract samples for the OFDM symbol of interest from
            % txWaveform. txWaveform is a slot worth of samples and Ns
            % contains the samples per symbol for all slots therefore,
            % extract appropriate elements for the current slot.
            slotStartIdx = nslot*waveformInfo.SymbolsPerSlot+1; % Starting OFDM symbol index of slot. nSlot is 0-based.
            symIdx = sum(Ns(slotStartIdx:s-1))+(1:Ns(s));
            symIdx(symIdx>numSamples) = []; % If not enough samples just use what we can
            symtxWaveform = txWaveform(symIdx, :);

            % Run the channel
            symrxWaveform = channel(symtxWaveform);

            % Add AWGN
            noise = N0*complex(randn(size(symrxWaveform)),randn(size(symrxWaveform)));
            rxWaveform(symIdx,:) = symrxWaveform + noise;

            % Increment OFDM symbol number and current time
            symDuration = Ns(s)/ofdmInfo.SampleRate;
            currentTime = currentTime+symDuration;
            s = s+1;

        end

        % The for loop above iterates over an extra symbol in each slot.
        % Remove additions to ensure the next slot processed starts with
        % the correct symbol index and time.
        s = s-1;
        currentTime = currentTime-symDuration;
        trace.RxSlots{nslot+1} = rxWaveform;

        % Practical synchronization. Correlate the received waveform
        % with the PDSCH DM-RS to give timing offset estimate 't' and
        % correlation magnitude 'mag'. The function
        % hSkipWeakTimingOffset is used to update the receiver timing
        % offset. If the correlation peak in 'mag' is weak, the current
        % timing estimate 't' is ignored and the previous estimate
        % 'offset' is used
        [t,mag] = nrTimingEstimate(carrier,rxWaveform,dmrsIndices,dmrsSymbols);
        offset = hSkipWeakTimingOffset(offset,t,mag);
        % Display a warning if the estimated timing offset exceeds the
        % maximum channel delay
        if offset > maxChDelay
            warning(['Estimated timing offset (%d) is greater than the maximum channel delay (%d).' ...
                ' This will result in a decoding failure. This may be caused by low SNR,' ...
                ' or not enough DM-RS symbols to synchronize successfully.'],offset,maxChDelay);
        end
        rxWaveform = rxWaveform(1+offset:end,:);

        % Perform OFDM demodulation on the received data to recreate the
        % resource grid, including padding in the event that practical
        % synchronization results in an incomplete slot being demodulated
        rxGrid = nrOFDMDemodulate(carrier,rxWaveform);
        [K,~,R] = size(rxGrid);
        rxGrid = resize(rxGrid,[K carrier.SymbolsPerSlot R]);

        % Practical channel estimation between the received grid and
        % each transmission layer, using the PDSCH DM-RS for each
        % layer. This channel estimate includes the effect of
        % transmitter precoding
        [estChannelGridPorts,noiseEst] = nrChannelEstimate(carrier,rxGrid,dmrsIndices,dmrsSymbols,'PRGBundleSize',pdschextra.PRGBundleSize,'CDMLengths',pdsch.DMRS.CDMLengths);

        % Average noise estimate across PRGs and layers
        noiseEst = mean(noiseEst,'all');

        % Get PDSCH resource elements from the received grid and
        % channel estimate
        [pdschRx,pdschHest] = nrExtractResources(pdschIndices,rxGrid,estChannelGridPorts);

        % Remove precoding from estChannelGridPorts to get channel
        % estimate w.r.t. antennas
        estChannelGridAnts = precodeChannelEstimate(carrier,estChannelGridPorts,conj(wtx));

        % Equalization
        [pdschEq,csi] = nrEqualizeMMSE(pdschRx,pdschHest,noiseEst);

        % Decode PDSCH physical channel
        [dlschLLRs,rxSymbols] = nrPDSCHDecode(carrier,pdsch,pdschEq,noiseEst);

        % Scale LLRs by CSI
        csi = nrLayerDemap(csi); % CSI layer demapping
        for cwIdx = 1:pdsch.NumCodewords
            Qm = length(dlschLLRs{cwIdx})/length(rxSymbols{cwIdx}); % bits per symbol
            csi{cwIdx} = repmat(csi{cwIdx}.',Qm,1);                 % expand by each bit per symbol
            dlschLLRs{cwIdx} = dlschLLRs{cwIdx} .* csi{cwIdx}(:);   % scale by CSI
        end

        % Decode the DL-SCH transport channel
        decodeDLSCH.TransportBlockLength = trBlkSizes;
        [decodedBlocks,blkerr,cbgerr] = decodeDLSCH(dlschLLRs, ...
            pdsch.Modulation,pdsch.NumLayers,harqEntity.RedundancyVersion, ...
            harqEntity.HARQProcessID,harqEntity.CBGTI);

        % Store values to calculate throughput
        simThroughput = sum(~blkerr .* trBlkSizes);
        maxThroughput = sum(trBlkSizes);
        bits = decodedBlocks; if iscell(bits), bits = bits{1}; end
        transmitted = transportBlocks{harqEntity.HARQProcessID+1};
        encoded = codedTrBlocks; if iscell(encoded), encoded = encoded{1}; end
        trace.Slots(nslot+1).RawSymbols = single(pdschRx);
        trace.Slots(nslot+1).EqualizedSymbols = single(pdschEq);
        trace.Slots(nslot+1).ReferenceSymbols = single(pdschSymbols);
        trace.Slots(nslot+1).TransmittedBits = transmitted;
        trace.Slots(nslot+1).DecodedBits = bits;
        trace.Slots(nslot+1).TimingMagnitude = single(sqrt(sum(abs(mag).^2,2)));
        trace.Slots(nslot+1).CaptureMagnitude = single(sqrt(sum(abs(trace.RxSlots{nslot+1}).^2,2)));
        evm = 100*sqrt(mean(abs(pdschEq-pdschSymbols).^2,'all')/mean(abs(pdschSymbols).^2,'all'));
        ber = mean((dlschLLRs{1}<0)~=logical(encoded),'all');
        trace.SlotMetrics(nslot+1,:) = [nslot all(~blkerr) nnz(double(bits)~=double(transmitted)) ...
            trBlkSizes(1) ber evm offset offset noiseEst];

        % Update current process with CRC error and advance to next process
        procstatus = updateAndAdvance(harqEntity,blkerr,trBlkSizes,pdschIndicesInfo.G,cbgerr);
        if (waveformConfig.DisplaySimulationInformation)
            fprintf('\n(%3.2f%%) NSlot=%d, %s',100*(nslot+1)/NSlots,nslot,procstatus);
        end

        % Get precoding matrix for next slot
        newWtx = hSVDPrecoders(carrier,pdsch,estChannelGridAnts,pdschextra.PRGBundleSize);

        % Adjust channel estimate for each slot to account for synchronized
        % integer number of samples. Also account for any channel filter
        % implementation delay that is not part of the true channel
        k = (1:numSubcarriers)'+(waveformInfo.Nfft/2) - (numSubcarriers/2);
        a = exp(-1i*-2*pi*k*-(offset-channelFilterDelay)/(waveformInfo.Nfft));
        timeSynchronizedChannelMatrix(:, nslot*waveformInfo.SymbolsPerSlot+1:(nslot+1)*waveformInfo.SymbolsPerSlot, :, :) = estChannelGridAnts .*a;
        symbols = nslot*waveformInfo.SymbolsPerSlot+(1:waveformInfo.SymbolsPerSlot);
        trace.ReceivedGrid(:,symbols,:) = single(rxGrid);
        trace.AlignedCSI(:,symbols,:) = single(reshape(estChannelGridPorts,numSubcarriers,waveformInfo.SymbolsPerSlot,numRxAntennas));
        trace.EffectiveCSI(:,symbols,:) = single(reshape(estChannelGridPorts,numSubcarriers,waveformInfo.SymbolsPerSlot,numRxAntennas).*a);
        sendProgress(struct('Phase',sprintf('Simulating slot %d of %d',nslot+1,NSlots),'Fraction',(nslot+1)/NSlots));
    end

    % Display the results dynamically in the command window
    if (waveformConfig.DisplaySimulationInformation)
        fprintf('\n');
    end
    fprintf('\nThroughput(Mbps) for %d frame(s) = %.4f\n',waveformConfig.NFrames,1e-6*simThroughput/(waveformConfig.NFrames*10e-3));
    fprintf('Throughput(%%) for %d frame(s) = %.4f\n',waveformConfig.NFrames,simThroughput*100/maxThroughput);
end

function validateNumLayers(numLayers, numTxAntennas, numRxAntennas)
% Validate the number of layers, relative to the antenna geometry
    antennaDescription = sprintf('min(NTxAnts,NRxAnts) = min(%d,%d) = %d',numTxAntennas,numRxAntennas,min(numTxAntennas,numRxAntennas));
    if numLayers > min(numTxAntennas,numRxAntennas)
        error('The number of layers (%d) must satisfy NumLayers <= %s', ...
            numLayers,antennaDescription);
    end

    % Display a warning if the maximum possible rank of the channel equals
    % the number of layers
    if (numLayers > 2) && (numLayers == min(numTxAntennas,numRxAntennas))
        warning(['The maximum possible rank of the channel, given by %s, is equal to NumLayers (%d).' ...
            ' This may result in a decoding failure under some channel conditions.' ...
            ' Try decreasing the number of layers or increasing the channel rank' ...
            ' (use more transmit or receive antennas).'],antennaDescription,numLayers); %#ok<SPWRN>
    end
end

function estChannelGrid = precodeChannelEstimate(carrier,estChannelGrid,W)
% Apply precoding matrix W to the last dimension of the channel estimate

    [K,L,R,P] = size(estChannelGrid);
    estChannelGrid = reshape(estChannelGrid,[K*L R P]);
    estChannelGrid = nrPDSCHPrecode(carrier,estChannelGrid,reshape(1:numel(estChannelGrid),[K*L R P]),W);
    estChannelGrid = reshape(estChannelGrid,K,L,R,[]);

end

function ST = updateTargetPose(ST,position,velocity)

    ST.Position = position; 
    ST.Velocity = velocity;
    ST.RotationVelocity = [0 0 0];

end
