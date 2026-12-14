classdef CommunicationModel < handle
    %CommunicationModel - ISAC propagation and NR data recovery

    properties (SetObservable, SetAccess = private)
        Settings struct
        Result struct = struct()
    end

    properties (SetAccess = private)
        Capture struct = struct()
    end

    methods
        function obj = CommunicationModel()
            obj.Settings = obj.defaults();
        end

        function configure(obj,settings)
            arguments
                obj
                settings (1,1) struct
            end
            obj.validateSettings(settings);
            obj.Result = struct();
            obj.Settings = settings;
        end

        function setResult(obj,result)
            arguments
                obj
                result (1,1) struct
            end
            obj.Result = result;
            if isfield(result,'Capture')
                obj.Capture = result.Capture;
            end
        end

        function invalidate(obj)
            obj.Result = struct();
        end
    end

    methods (Static)
        function settings = defaults()
            settings = struct('NoiseEnabled',true,'NoiseFigure',5, ...
                'NoiseSeed',103,'CaptureOffset',0,'Synchronize',true, ...
                'Equalize',true,'LDPCIterations',12);
        end

        function result = receive(waveform,parameters,channelSettings,settings,cachedCapture,sendProgress)
            arguments
                waveform (1,1) struct
                parameters (1,1) struct
                channelSettings (1,1) struct
                settings (1,1) struct
                cachedCapture (1,1) struct = struct()
                sendProgress (1,1) function_handle = @(~) []
            end
            isacTutorial.Models.CommunicationModel.validateSettings(settings);
            assert(isequal(waveform.Context, ...
                isacTutorial.Models.WaveformModel.context(parameters)), ...
                'isacTutorial:StaleWaveform','Generate a waveform matching the current Tx array and carrier.');
            sampleRate = waveform.OFDM.SampleRate;
            samples = waveform.Waveform;
            lengths = waveform.FrameSymbolLengths;
            numSymbols = numel(lengths);
            numRx = parameters.NumAntennas;
            reuseCapture = isfield(cachedCapture,'CleanReceive') ...
                && isequal(cachedCapture.Parameters,parameters) ...
                && isequal(cachedCapture.ChannelSettings,channelSettings) ...
                && isequal(cachedCapture.WaveformSettings,waveform.Settings) ...
                && isequal(cachedCapture.WaveformContext,waveform.Context) ...
                && cachedCapture.FrameSamples==size(samples,1);
            if reuseCapture
                cleanReceive = cachedCapture.CleanReceive;
                filterDelay = cachedCapture.FilterDelay;
                flushLength = cachedCapture.FlushLength;
                pathDelays = cachedCapture.PathDelays;
                sendProgress(struct('Phase',"Reusing the clean channel capture",'Fraction',0.55));
            else
                model = isacTutorial.Models.ScenarioModel;
                modelCleanup = onCleanup(@() delete(model));
                model.configure(parameters);
                scenario = isacTutorial.Models.ChannelModel.applySettings( ...
                    model.exportScenario(),channelSettings);
                channel = scenario.Channel;
                channel.SampleRate = sampleRate;
                channel.ChannelFiltering = true;
                channelInfo = info(channel);
                filterDelay = channelInfo.ChannelFilterDelay;
                flushLength = ceil(max(channelInfo.UniquePathDelays)*sampleRate) ...
                    +filterDelay+waveform.OFDM.Nfft;
                pathDelays = channelInfo.PathDelays;
                cleanReceive = zeros(size(samples,1)+flushLength,numRx,'like',samples);
                cursor = 1;
                for symbol = 1:numSymbols
                    currentTime = parameters.Time+(cursor-1)/sampleRate;
                    poseTime = min(currentTime,parameters.Duration);
                    for target = 1:2
                        [position,~,velocity] = lookupPose(scenario.Targets.Trajectories{target},poseTime);
                        if currentTime>parameters.Duration
                            velocity = zeros(1,3);
                        end
                        channel.STs(target).Position = position;
                        channel.STs(target).Velocity = velocity;
                    end
                    indices = cursor:cursor+lengths(symbol)-1;
                    cleanReceive(indices,:) = channel(samples(indices,:));
                    cursor = indices(end)+1;
                    if mod(symbol,14)==0 || symbol==numSymbols
                        sendProgress(struct('Phase',"Propagating the frame", ...
                            'Fraction',0.55*symbol/numSymbols));
                    end
                end
                cleanReceive(cursor:end,:) = channel(zeros(flushLength,size(samples,2),'like',samples));
                clear modelCleanup;
            end
            captureData = struct('CleanReceive',cleanReceive,'FilterDelay',filterDelay, ...
                'FlushLength',flushLength,'PathDelays',{pathDelays}, ...
                'Parameters',parameters,'ChannelSettings',channelSettings, ...
                'WaveformSettings',waveform.Settings,'WaveformContext',waveform.Context, ...
                'FrameSamples',size(samples,1));
            cleanReceive = [zeros(settings.CaptureOffset,numRx,'like',samples);cleanReceive];
            noisePower = physconst('Boltzmann')*290*sampleRate*db2pow(settings.NoiseFigure);
            if settings.NoiseEnabled
                noiseChannel = comm.AWGNChannel('NoiseMethod','Variance', ...
                    'Variance',noisePower,'RandomStream','mt19937ar with seed', ...
                    'Seed',settings.NoiseSeed);
                received = noiseChannel(cleanReceive);
            else
                noisePower = 0;
                received = cleanReceive;
            end
            carrier = waveform.CodingResources.Carrier;
            resources = waveform.CodingResources.Resources;
            numSlots = numel(resources);
            K = carrier.NSizeGrid*12;
            rxGridFrame = complex(zeros(K,numSlots*14,numRx,'single'));
            channelFrame = complex(zeros(K,numSlots*14,numRx,'single'));
            sensingFrame = complex(zeros(K,numSlots*14,numRx,'single'));
            slotResults = repmat(struct('RawSymbols',[],'EqualizedSymbols',[], ...
                'ReferenceSymbols',[],'TransmittedBits',[],'DecodedBits',[], ...
                'TimingMagnitude',[],'CaptureMagnitude',[]),1,numSlots);
            crcError = false(numSlots,1);
            bitErrors = zeros(numSlots,1);
            blockLength = zeros(numSlots,1);
            codedBER = zeros(numSlots,1);
            evm = zeros(numSlots,1);
            estimatedOffsets = zeros(numSlots,1);
            appliedOffsets = zeros(numSlots,1);
            estimatedNoise = zeros(numSlots,1);
            decoder = nrDLSCHDecoder('TargetCodeRate',waveform.Configuration.PDSCH{1}.TargetCodeRate, ...
                'LDPCDecodingAlgorithm','Normalized min-sum', ...
                'MaximumLDPCIterationCount',settings.LDPCIterations, ...
                'LimitedBufferSize',max(1,resources(1).NRef));
            cursor = 1;
            for slot = 1:numSlots
                reference = resources(slot);
                carrier.NSlot = reference.NSlot;
                pdsch = reference.Config;
                slotLength = sum(lengths((slot-1)*14+(1:14)));
                captureEnd = min(size(received,1),cursor+slotLength ...
                    +flushLength+settings.CaptureOffset-1);
                capture = received(cursor:captureEnd,:);
                [timingOffset,timingMagnitude] = nrTimingEstimate(carrier,capture, ...
                    reference.DMRSIndices,reference.DMRSSymbols);
                estimatedOffsets(slot) = timingOffset;
                if settings.Synchronize
                    offset = timingOffset;
                else
                    offset = 0;
                end
                appliedOffsets(slot) = offset;
                aligned = capture(1+offset:end,:);
                demodulated = nrOFDMDemodulate(carrier,aligned);
                rxGrid = complex(zeros(K,14,numRx,'like',demodulated));
                availableSymbols = min(14,size(demodulated,2));
                rxGrid(:,1:availableSymbols,:) = demodulated(:,1:availableSymbols,:);
                [estimate,noiseEstimate] = nrChannelEstimate(carrier,rxGrid, ...
                    reference.DMRSIndices,reference.DMRSSymbols, ...
                    'CDMLengths',pdsch.DMRS.CDMLengths);
                noiseEstimate = max(mean(noiseEstimate,'all'),realmin('single'));
                estimatedNoise(slot) = noiseEstimate;
                [rawSymbols,dataChannel] = nrExtractResources( ...
                    reference.ChannelIndices,rxGrid,estimate);
                if settings.Equalize
                    [equalized,reliability] = nrEqualizeMMSE(rawSymbols,dataChannel,noiseEstimate);
                else
                    equalized = rawSymbols(:,1);
                    reliability = ones(size(equalized),'like',real(equalized));
                end
                [llrs,decodedSymbols] = nrPDSCHDecode(carrier,pdsch,equalized,noiseEstimate);
                codeword = llrs{1};
                reliability = nrLayerDemap(reliability);
                Qm = numel(codeword)/numel(decodedSymbols{1});
                bitReliability = repmat(reliability{1}.',Qm,1);
                codeword = codeword.*bitReliability(:);
                if decoder.LimitedBufferSize~=max(1,reference.NRef)
                    release(decoder);
                    decoder.LimitedBufferSize = max(1,reference.NRef);
                end
                decoder.TransportBlockLength = reference.TransportBlockSize;
                reset(decoder);
                [bits,error] = decoder(codeword,pdsch.Modulation,pdsch.NumLayers,reference.RV);
                crcError(slot) = logical(error);
                bitErrors(slot) = nnz(double(bits)~=double(reference.TransportBlock));
                blockLength(slot) = reference.TransportBlockSize;
                codedBER(slot) = nnz((codeword<0)~=logical(reference.Codeword))/numel(codeword);
                evm(slot) = 100*sqrt(mean(abs(double(equalized)-double(reference.ChannelSymbols)).^2) ...
                    /mean(abs(double(reference.ChannelSymbols)).^2));
                symbols = (slot-1)*14+(1:14);
                rxGridFrame(:,symbols,:) = rxGrid;
                channelFrame(:,symbols,:) = reshape(estimate,K,14,numRx);
                k = (1:K).'+waveform.OFDM.Nfft/2-K/2;
                physicalOffset = offset-filterDelay-settings.CaptureOffset;
                restorePhase = exp(-1i*2*pi*k*physicalOffset/waveform.OFDM.Nfft);
                sensingFrame(:,symbols,:) = reshape(estimate,K,14,numRx).*restorePhase;
                slotResults(slot).RawSymbols = single(rawSymbols);
                slotResults(slot).EqualizedSymbols = single(equalized);
                slotResults(slot).ReferenceSymbols = single(reference.ChannelSymbols);
                slotResults(slot).TransmittedBits = logical(reference.TransportBlock);
                slotResults(slot).DecodedBits = logical(bits);
                slotResults(slot).TimingMagnitude = single(sum(abs(timingMagnitude),2));
                slotResults(slot).CaptureMagnitude = single(sqrt(sum(abs(capture).^2,2)));
                cursor = cursor+slotLength;
                sendProgress(struct('Phase',sprintf('Decoding slot %d of %d',slot,numSlots), ...
                    'Fraction',0.55+0.45*slot/numSlots));
            end
            result.Settings = settings;
            result.Parameters = parameters;
            result.ChannelSettings = channelSettings;
            result.WaveformSettings = waveform.Settings;
            result.WaveformContext = waveform.Context;
            result.FrameSamples = size(samples,1);
            result.SampleRate = sampleRate;
            result.ReceivedWaveform = received;
            result.ReceivedGrid = rxGridFrame;
            result.EstimatedCSI = channelFrame;
            result.EffectiveCSI = sensingFrame;
            result.Slots = slotResults;
            result.NoisePower = noisePower;
            result.CleanReceivePower = mean(abs(double(cleanReceive)).^2,'all');
            result.FilterDelay = filterDelay;
            result.SlotTable = table((0:numSlots-1).',~crcError,bitErrors,blockLength, ...
                codedBER,evm,estimatedOffsets,appliedOffsets,estimatedNoise, ...
                'VariableNames',{'Slot','CRCPass','BitErrors','PayloadBits', ...
                'CodedBER','EVM_percent','EstimatedOffset','AppliedOffset','GridNoiseVariance'});
            result.PassedBlocks = nnz(~crcError);
            result.TotalBlocks = numSlots;
            result.PayloadMbps = sum(blockLength(~crcError))/(size(samples,1)/sampleRate)/1e6;
            result.MeanEVM = mean(evm);
            result.MeanCodedBER = mean(codedBER);
            result.InitialPathDelays = pathDelays;
            result.Capture = captureData;
            result.ReusedCapture = reuseCapture;
        end
    end

    methods (Static, Access = private)
        function validateSettings(s)
            validateattributes(s.NoiseEnabled,{'logical'},{'scalar'});
            validateattributes(s.NoiseFigure,{'numeric'},{'scalar','real','finite','>=',0,'<=',30});
            validateattributes(s.NoiseSeed,{'numeric'},{'scalar','integer','>=',0,'<=',999999});
            validateattributes(s.CaptureOffset,{'numeric'},{'scalar','integer','>=',0,'<=',2048});
            validateattributes(s.Synchronize,{'logical'},{'scalar'});
            validateattributes(s.Equalize,{'logical'},{'scalar'});
            validateattributes(s.LDPCIterations,{'numeric'},{'scalar','integer','>=',1,'<=',25});
        end
    end
end
