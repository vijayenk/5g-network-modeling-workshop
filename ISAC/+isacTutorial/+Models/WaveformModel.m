classdef WaveformModel < handle
    %WaveformModel - NR waveform configuration and transmitted frame data

    properties (SetObservable, SetAccess = private)
        Settings struct
        Preview struct
        Generated struct = struct()
    end

    methods
        function obj = WaveformModel(parameters)
            arguments
                parameters (1,1) struct
            end
            obj.configure(obj.defaults(),parameters);
        end

        function configure(obj,settings,parameters)
            arguments
                obj
                settings (1,1) struct
                parameters (1,1) struct
            end
            settings = obj.withDefaults(settings);
            obj.validateSettings(settings);
            obj.Generated = struct();
            obj.Settings = settings;
            obj.Preview = obj.calculatePreview(settings,parameters);
        end

        function refreshContext(obj,parameters)
            arguments
                obj
                parameters (1,1) struct
            end
            context = obj.context(parameters);
            if ~isequal(context,obj.Preview.Context)
                obj.configure(obj.Settings,parameters);
            end
        end

        function setGenerated(obj,result)
            arguments
                obj
                result (1,1) struct
            end
            obj.Generated = result;
        end

        function invalidate(obj)
            obj.Generated = struct();
        end
    end

    methods (Static)
        function powerW = examplePowerW(parameter)
            % Match the original example helper's db2mag-based scaling.
            % This intentionally is not a physical dBm-to-watts conversion.
            powerW=db2mag(parameter-30);
        end

        function settings = withDefaults(settings)
            baseline = isacTutorial.Models.WaveformModel.defaults();
            names = fieldnames(baseline);
            for n = 1:numel(names)
                if ~isfield(settings,names{n})
                    settings.(names{n}) = baseline.(names{n});
                end
            end
        end

        function settings = defaults()
            settings = struct('Profile',"Pre-6G",'ChannelBandwidth',50,'Occupancy',0.9, ...
                'SCS',60,'Modulation',"16QAM",'TxPowerDBm',46, ...
                'WindowingPercent',0,'MappingType',"A", ...
                'SymbolStart',0,'SymbolCount',14,'DMRSType',1, ...
                'DMRSLength',1,'DMRSAdditional',2,'DMRSFirst',2, ...
                'DMRSPort',0,'DMRSGroups',1);
        end

        function value = context(parameters)
            value = struct('CarrierGHz',parameters.CarrierGHz, ...
                'NumAntennas',parameters.NumAntennas);
        end

        function preview = calculatePreview(settings,parameters)
            arguments
                settings (1,1) struct
                parameters (1,1) struct
            end
            settings = isacTutorial.Models.WaveformModel.withDefaults(settings);
            preview = struct('IsValid',false,'Error',"", ...
                'Settings',settings,'Context',isacTutorial.Models.WaveformModel.context(parameters));
            try
                isacTutorial.Models.WaveformModel.validateSettings(settings);
                if settings.Profile=="Pre-6G"
                    preview=isacTutorial.Models.Pre6GBackend.preview(settings,parameters);
                    return;
                end
                assert(parameters.CarrierGHz<=7.125 ...
                    || (parameters.CarrierGHz>=24.25 && parameters.CarrierGHz<=52.6), ...
                    'isacTutorial:RFFrequencyRange', ...
                    ['For this tutorial waveform, choose an RF carrier up to 7.125 GHz ' ...
                     'or from 24.25 to 52.6 GHz in Tab 1. Other bands are not configured here.']);
                if parameters.CarrierGHz >= 24.25
                    frequencyRange = "FR2";
                    bandwidthTable = nrDLCarrierConfig.FR2BandwidthTable;
                else
                    frequencyRange = "FR1";
                    bandwidthTable = nrDLCarrierConfig.FR1BandwidthTable;
                end
                row = sprintf('%gkHz',settings.SCS);
                column = sprintf('%gMHz',settings.ChannelBandwidth);
                assert(ismember(row,bandwidthTable.Properties.RowNames) ...
                    && ismember(column,bandwidthTable.Properties.VariableNames), ...
                    'isacTutorial:UnsupportedNumerology', ...
                    'This bandwidth/SCS combination is not supported in %s. Choose another combination.', ...
                    char(frequencyRange));
                maxRB = bandwidthTable{row,column};
                assert(~isnan(maxRB),'isacTutorial:UnsupportedBandwidth', ...
                    'This bandwidth/SCS combination is not supported in %s.',char(frequencyRange));
                numRB = floor(settings.ChannelBandwidth*1e6*settings.Occupancy ...
                    /(12*settings.SCS*1e3));
                assert(numRB>=1 && numRB<=maxRB, ...
                    'isacTutorial:ResourceGridTooWide', ...
                    'Occupancy requests %d RBs; this NR configuration supports at most %d. Reduce occupancy.',numRB,maxRB);
                helper = helperGet5GWaveformConfiguration(settings.ChannelBandwidth, ...
                    settings.Occupancy,settings.SCS);
                helper.PDSCH.Modulation = char(settings.Modulation);
                helper.PDSCH.MappingType = char(settings.MappingType);
                helper.PDSCH.SymbolAllocation = [settings.SymbolStart settings.SymbolCount];
                helper.PDSCH.DMRS.DMRSConfigurationType = settings.DMRSType;
                helper.PDSCH.DMRS.DMRSLength = settings.DMRSLength;
                helper.PDSCH.DMRS.DMRSAdditionalPosition = settings.DMRSAdditional;
                helper.PDSCH.DMRS.DMRSTypeAPosition = settings.DMRSFirst;
                helper.PDSCH.DMRS.DMRSPortSet = settings.DMRSPort;
                helper.PDSCH.DMRS.NumCDMGroupsWithoutData = settings.DMRSGroups;
                carrier = helper.Carrier;
                pdsch = helper.PDSCH;
                ofdm = nrOFDMInfo(carrier);
                [dataIndices,dataInfo] = nrPDSCHIndices(carrier,pdsch);
                dmrsIndices = nrPDSCHDMRSIndices(carrier,pdsch);
                assert(~isempty(dmrsIndices),'isacTutorial:NoDMRS', ...
                    'No DM-RS for this allocation. Choose a valid mapping, duration, and additional position.');
                mask = zeros(numRB*12,ofdm.SymbolsPerSlot,'uint8');
                mask(dataIndices) = 1;
                mask(dmrsIndices) = 2;
                preview.IsValid = true;
                preview.FrequencyRange = frequencyRange;
                preview.MaxRB = maxRB;
                preview.NumRB = numRB;
                preview.NumSubcarriers = numRB*12;
                preview.Bandwidth = numRB*12*settings.SCS*1e3;
                preview.ActualOccupancy = preview.Bandwidth/(settings.ChannelBandwidth*1e6);
                preview.HelperConfig = helper;
                preview.OFDM = ofdm;
                preview.Mask = mask;
                preview.DMRSSymbols = dataInfo.DMRSSymbolSet;
                preview.SymbolsPerFrame = ofdm.SymbolsPerSlot*ofdm.SlotsPerFrame;
                preview.SampleRate = ofdm.SampleRate;
                preview.RequestedPowerW = isacTutorial.Models.WaveformModel.examplePowerW(settings.TxPowerDBm);
                metrics = ["Frequency range";"Allocated RBs";"Active subcarriers"; ...
                    "Occupied bandwidth";"Actual occupancy";"FFT size"; ...
                    "Sample rate";"Symbols per slot";"Slots per frame"; ...
                    "Symbols per 10 ms frame";"CP samples";"Layers / DM-RS port"; ...
                    "DM-RS symbols (zero-based)";"Coding / rate";"Tx antennas"; ...
                    "Total active transmit power"];
                values = [frequencyRange;string(numRB);string(numRB*12); ...
                    sprintf('%.2f MHz',preview.Bandwidth/1e6); ...
                    sprintf('%.2f %%',100*preview.ActualOccupancy); ...
                    string(ofdm.Nfft);sprintf('%.2f MHz',ofdm.SampleRate/1e6); ...
                    string(ofdm.SymbolsPerSlot);string(ofdm.SlotsPerFrame); ...
                    string(preview.SymbolsPerFrame); ...
                    sprintf('%d regular / %d long',min(ofdm.CyclicPrefixLengths),max(ofdm.CyclicPrefixLengths)); ...
                    sprintf('1 layer / port %d',settings.DMRSPort);string(mat2str(preview.DMRSSymbols)); ...
                    "LDPC / 490/1024";string(parameters.NumAntennas); ...
                    sprintf('Example parameter %g; %.4f W (original helper scaling)',settings.TxPowerDBm,preview.RequestedPowerW)];
                preview.Metrics = table(metrics,values,'VariableNames',{'Setting','Value'});
            catch exception
                preview.Error = string(exception.message);
            end
        end

        function result = generate(settings,parameters,sendProgress)
            arguments
                settings (1,1) struct
                parameters (1,1) struct
                sendProgress (1,1) function_handle = @(~) []
            end
            settings = isacTutorial.Models.WaveformModel.withDefaults(settings);
            isacTutorial.Models.WaveformModel.validateSettings(settings);
            if settings.Profile=="Pre-6G"
                result=isacTutorial.Models.Pre6GBackend.generate(settings,parameters,sendProgress);
                return;
            end
            result = isacTutorial.Models.ShippedBackend.prepare(settings,parameters);
            preview = isacTutorial.Models.WaveformModel.calculatePreview(settings,parameters);
            helper = result.HelperConfig;
            sendProgress(struct('Phase',"Building the NR transmit configuration",'Fraction',0.1));
            config = nrDLCarrierConfig;
            config.FrequencyRange = char(preview.FrequencyRange);
            config.ChannelBandwidth = settings.ChannelBandwidth;
            config.NCellID = helper.Carrier.NCellID;
            config.NumSubframes = 10;
            config.SCSCarriers = {nrSCSCarrierConfig( ...
                'SubcarrierSpacing',settings.SCS,'NSizeGrid',preview.NumRB, ...
                'NStartGrid',helper.Carrier.NStartGrid)};
            config.BandwidthParts = {nrWavegenBWPConfig( ...
                'SubcarrierSpacing',settings.SCS,'NSizeBWP',preview.NumRB, ...
                'NStartBWP',helper.Carrier.NStartGrid)};
            config.SSBurst.Enable = false;
            config.PDCCH = {}; config.CSIRS = {};
            config.WindowingPercent = 100*preview.OFDM.Windowing/preview.OFDM.Nfft;
            pdsch = nrWavegenPDSCHConfig;
            pdsch.Modulation = helper.PDSCH.Modulation;
            pdsch.MappingType = helper.PDSCH.MappingType;
            pdsch.SymbolAllocation = helper.PDSCH.SymbolAllocation;
            pdsch.PRBSet = helper.PDSCH.PRBSet;
            pdsch.ReservedPRB = helper.PDSCH.ReservedPRB;
            pdsch.NumLayers = 1;
            pdsch.NID = helper.PDSCH.NID; pdsch.RNTI = helper.PDSCH.RNTI;
            pdsch.DMRS = helper.PDSCH.DMRS;
            pdsch.TargetCodeRate = helper.PDSCHExtension.TargetCodeRate;
            pdsch.SlotAllocation = 0:preview.OFDM.SlotsPerFrame-1;
            pdsch.Period = preview.OFDM.SlotsPerFrame;
            config.PDSCH = {pdsch};
            savedRng = rng; cleanup = onCleanup(@() rng(savedRng));
            rng('default');
            sendProgress(struct('Phase',"Generating the 10 ms NR signal",'Fraction',0.25));
            [signal,details] = nrWaveformGenerator(config);
            sendProgress(struct('Phase',"Preparing waveform and spectrum views",'Fraction',0.8));
            % Match the helper's power parameter while using fixed Tx weights.
            signal = signal*sqrt(isacTutorial.Models.WaveformModel.examplePowerW(settings.TxPowerDBm)/mean(abs(signal).^2,'all'));
            result.Waveform = signal*result.PrecodingMatrix.';
            result.LayerGrid = details.ResourceGrids(1).ResourceGridBWP;
            result.OFDM = details.ResourceGrids(1).Info;
            lengths = repmat(result.OFDM.SymbolLengths,1,10);
            result.FrameSymbolLengths = lengths(1:preview.SymbolsPerFrame);
            result.SlotSampleStarts = 1+[0 cumsum( ...
                sum(reshape(result.FrameSymbolLengths,14,[]),1))];
            result.SlotSampleStarts = result.SlotSampleStarts(1:end-1);
            result.AveragePowerW = mean(sum(abs(result.Waveform).^2,2));
            result.AntennaPowerW = mean(abs(result.Waveform).^2,1);
            [power,frequency] = pwelch(result.Waveform(:,1), ...
                hann(2048,'periodic'),1024,4096,result.OFDM.SampleRate,'centered');
            result.Frequency = frequency;
            result.SpectrumDB = 10*log10(max(power,realmin)/max(power));
            result.CodingResources = details.WaveformResources.PDSCH(1);
            result.Configuration = config;
            result.IsConfigurationOnly = false;
            result.IsStandaloneTransmit = true;
            result.Note = 'Standalone NR transmit frame with fixed equal antenna weights.';
            clear cleanup;
            sendProgress(struct('Phase',"NR signal generated",'Fraction',1));
        end
    end
    methods (Static, Access = private)
        function validateSettings(s)
            assert(ismember(s.Profile,["Pre-6G","5G NR"]),'isacTutorial:Profile','Choose Pre-6G or 5G NR.');
            maxBandwidth=400; if s.Profile=="5G NR", maxBandwidth=100; end
            validateattributes(s.ChannelBandwidth,{'numeric'}, ...
                {'scalar','integer','>=',5,'<=',maxBandwidth});
            validateattributes(s.Occupancy,{'numeric'}, ...
                {'scalar','real','finite','>=',0.3,'<=',0.95});
            assert(ismember(s.SCS,[15 30 60 120]), ...
                'isacTutorial:SCS','Choose SCS 15, 30, 60, or 120 kHz.');
            assert(ismember(string(s.Modulation),["QPSK","16QAM","64QAM","256QAM"]), ...
                'isacTutorial:Modulation','Choose QPSK, 16QAM, 64QAM, or 256QAM.');
            validateattributes(s.TxPowerDBm,{'numeric'}, ...
                {'scalar','real','finite','>=',0,'<=',60});
            validateattributes(s.WindowingPercent,{'numeric'}, ...
                {'scalar','real','finite','>=',0,'<=',2});
            assert(ismember(string(s.MappingType),["A","B"]), ...
                'isacTutorial:Mapping','Choose mapping A or B.');
            validateattributes(s.SymbolStart,{'numeric'}, {'scalar','integer','>=',0,'<=',13});
            validateattributes(s.SymbolCount,{'numeric'}, {'scalar','integer','>=',1,'<=',14});
            assert(s.SymbolStart+s.SymbolCount<=14, ...
                'isacTutorial:Allocation','PDSCH start + duration must not exceed 14 symbols.');
            assert(ismember(s.DMRSType,[1 2]) && ismember(s.DMRSLength,[1 2]) ...
                && ismember(s.DMRSFirst,[2 3]),'isacTutorial:DMRS','Choose supported DM-RS type, length, and first position.');
            validateattributes(s.DMRSAdditional,{'numeric'}, {'scalar','integer','>=',0,'<=',3});
            assert(s.DMRSLength==1 || s.DMRSAdditional<=1, ...
                'isacTutorial:DoubleDMRS','Double-symbol DM-RS supports additional positions 0 or 1 here.');
            maxGroups = s.DMRSType+1;
            validateattributes(s.DMRSGroups,{'numeric'}, {'scalar','integer','>=',1,'<=',maxGroups});
            validateattributes(s.DMRSPort,{'numeric'}, ...
                {'scalar','integer','>=',0,'<',2*maxGroups*s.DMRSLength});
            group = mod(floor(s.DMRSPort/2),maxGroups);
            assert(group<s.DMRSGroups,'isacTutorial:DMRSGroup', ...
                'The selected port requires at least %d CDM groups without data.',group+1);
        end
    end
end
