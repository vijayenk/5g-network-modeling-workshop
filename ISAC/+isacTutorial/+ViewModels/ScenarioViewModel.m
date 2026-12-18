classdef ScenarioViewModel < handle
    %ScenarioViewModel - Observable scenario state for the tutorial view

    properties (SetObservable, SetAccess = private)
        State struct
        Status string = "Step 1 ready for review"
        ChannelSettings struct
        ChannelPreview struct = struct()
        ChannelStatus string = "Choose channel settings, then generate a realization."
        ChannelBusy logical = false
        WaveformSettings struct
        WaveformPreview struct
        WaveformGenerated struct = struct()
        WaveformStatus string = "Choose waveform settings, then generate a frame."
        WaveformBusy logical = false
        CommunicationSettings struct
        CommunicationResult struct = struct()
        CommunicationStatus string = "Generate a waveform in Tab 3, then run the receiver."
        CommunicationBusy logical = false
        SensingSettings struct
        SensingResult struct = struct()
        SensingStatus string = "Receive a frame, then process the sensing stages."
        SensingBusy logical = false
        DetectionSettings struct
        DetectionResult struct = struct()
        DetectionStatus string = "Process Step 7, then run CFAR and DBSCAN."
        DetectionBusy logical = false
        TimelineSettings struct
        TimelineFrames struct = struct([])
        TimelineStatus string = "Generate a waveform, then advance the first frame."
        TimelineBusy logical = false
    end

    properties (Access = private)
        Model
        ModelListener
        ChannelModel
        ChannelListeners = event.listener.empty
        WaveformModel
        WaveformListeners = event.listener.empty
        CommunicationModel
        CommunicationListeners = event.listener.empty
        SensingRevision double = 0
        DetectionRevision double = 0
        TimelineRevision double = 0
        TimelineInputSignature struct = struct()
        ShippedSessionID string = ""
    end

    methods
        function obj = ScenarioViewModel(model)
            arguments
                model (1,1) isacTutorial.Models.ScenarioModel
            end
            obj.Model = model;
            obj.ChannelModel = isacTutorial.Models.ChannelModel;
            obj.WaveformModel = isacTutorial.Models.WaveformModel(model.State.Parameters);
            obj.CommunicationModel = isacTutorial.Models.CommunicationModel;
            obj.SensingSettings = isacTutorial.Models.SensingModel.defaults();
            obj.DetectionSettings = isacTutorial.Models.DetectionModel.defaults();
            obj.TimelineSettings = isacTutorial.Models.TimelineModel.defaults(model.State.Parameters.Duration);
            obj.ModelListener = addlistener(model,'State','PostSet', ...
                @(~,~) obj.synchronize());
            obj.ChannelListeners(1) = addlistener(obj.ChannelModel, ...
                'Settings','PostSet',@(~,~) obj.synchronizeChannel());
            obj.ChannelListeners(2) = addlistener(obj.ChannelModel, ...
                'Preview','PostSet',@(~,~) obj.synchronizeChannel());
            obj.WaveformListeners(1) = addlistener(obj.WaveformModel, ...
                'Settings','PostSet',@(~,~) obj.synchronizeWaveform());
            obj.WaveformListeners(2) = addlistener(obj.WaveformModel, ...
                'Preview','PostSet',@(~,~) obj.synchronizeWaveform());
            obj.WaveformListeners(3) = addlistener(obj.WaveformModel, ...
                'Generated','PostSet',@(~,~) obj.synchronizeWaveform());
            obj.CommunicationListeners(1) = addlistener(obj.CommunicationModel, ...
                'Settings','PostSet',@(~,~) obj.synchronizeCommunication());
            obj.CommunicationListeners(2) = addlistener(obj.CommunicationModel, ...
                'Result','PostSet',@(~,~) obj.synchronizeCommunication());
            obj.synchronize();
            obj.synchronizeChannel();
            obj.synchronizeWaveform();
            obj.synchronizeCommunication();
        end

        function update(obj,p)
            arguments
                obj
                p (1,1) struct
            end
            obj.Model.configure(p);
        end

        function setTime(obj,value)
            arguments
                obj
                value (1,1) double {mustBeFinite,mustBeNonnegative}
            end
            p = obj.State.Parameters;
            p.Time = min(value,p.Duration);
            obj.Model.configure(p);
        end

        function reset(obj)
            obj.Model.reset();
        end

        function resetAll(obj)
            obj.ChannelBusy=false; obj.WaveformBusy=false; obj.CommunicationBusy=false;
            obj.SensingBusy=false; obj.DetectionBusy=false; obj.TimelineBusy=false;
            obj.SensingSettings=isacTutorial.Models.SensingModel.defaults();
            obj.DetectionSettings=isacTutorial.Models.DetectionModel.defaults();
            obj.TimelineSettings=isacTutorial.Models.TimelineModel.defaults(4);
            obj.Model.reset();
            obj.ChannelModel.configure(isacTutorial.Models.ChannelModel.defaults());
            obj.WaveformModel.configure(isacTutorial.Models.WaveformModel.defaults(),obj.Model.State.Parameters);
            obj.CommunicationModel.reset();
            obj.invalidateSensing(); obj.invalidateTimeline(true);
            obj.ChannelStatus="Default channel settings restored. Generate a realization.";
            obj.WaveformStatus="Default Pre-6G settings restored. Generate a signal.";
            obj.CommunicationStatus="Generate a signal, then transmit and decode the frame.";
            obj.SensingStatus="Receive a frame, then process sensing CSI.";
            obj.DetectionStatus="Process sensing CSI, then run CFAR and DBSCAN.";
            obj.TimelineStatus="Tracking session cleared. Generate a signal to start again.";
            obj.Status="All tab settings restored to defaults; generated results and tracks cleared.";
        end

        function resetTabSettings(obj,index)
            defaults = isacTutorial.Models.WaveformModel.defaults();
            switch index
                case 1
                    obj.ChannelBusy=false; obj.WaveformBusy=false; obj.CommunicationBusy=false;
                    obj.SensingBusy=false; obj.DetectionBusy=false; obj.TimelineBusy=false;
                    obj.Model.reset(); obj.ChannelModel.invalidate();
                    obj.WaveformModel.invalidate(); obj.CommunicationModel.invalidate();
                    obj.invalidateSensing(); obj.invalidateTimeline(true);
                case 2
                    obj.ChannelBusy=false; obj.CommunicationBusy=false;
                    obj.SensingBusy=false; obj.DetectionBusy=false; obj.TimelineBusy=false;
                    channel=isacTutorial.Models.ChannelModel.defaults();
                    if obj.WaveformPreview.IsValid, channel.SampleRate=obj.WaveformPreview.SampleRate; end
                    obj.ChannelModel.configure(channel); obj.CommunicationModel.invalidate();
                    obj.invalidateSensing(); obj.invalidateTimeline(true);
                case {3,5}
                    obj.WaveformBusy=false; obj.CommunicationBusy=false;
                    obj.SensingBusy=false; obj.DetectionBusy=false; obj.TimelineBusy=false;
                    settings=defaults;
                    if index==5
                        settings=obj.WaveformSettings;
                        names={'MappingType','SymbolStart','SymbolCount','DMRSType', ...
                            'DMRSLength','DMRSAdditional','DMRSFirst','DMRSPort','DMRSGroups'};
                        for n=1:numel(names), settings.(names{n})=defaults.(names{n}); end
                    end
                    obj.WaveformModel.configure(settings,obj.State.Parameters);
                    obj.CommunicationModel.invalidate();
                    obj.invalidateSensing(); obj.invalidateTimeline(true);
                case 4
                    obj.CommunicationBusy=false; obj.SensingBusy=false;
                    obj.DetectionBusy=false; obj.TimelineBusy=false;
                    obj.CommunicationModel.reset(); obj.invalidateTimeline(true);
                case 7
                    obj.SensingBusy=false; obj.DetectionBusy=false; obj.TimelineBusy=false;
                    obj.updateSensing(isacTutorial.Models.SensingModel.defaults());
                    obj.invalidateTimeline(true);
                case 8
                    obj.DetectionBusy=false; obj.TimelineBusy=false;
                    obj.updateDetection(isacTutorial.Models.DetectionModel.defaults());
                    obj.invalidateTimeline(true);
                case 9
                    obj.TimelineBusy=false;
                    obj.TimelineSettings=isacTutorial.Models.TimelineModel.defaults(obj.State.Parameters.Duration);
                    obj.invalidateTimeline(true);
                case {6,10}
                    % These tabs select views of existing results only.
                otherwise
                    error('isacTutorial:ResetTab','Choose a tutorial tab from 1 to 10.');
            end
            obj.Status=sprintf('Step %d settings restored.',index);
        end

        function scenario = exportScenario(obj)
            scenario = obj.Model.exportScenario();
            scenario = isacTutorial.Models.ChannelModel.applySettings( ...
                scenario,obj.ChannelSettings);
            scenario.ChannelPreview=obj.ChannelPreview;
            if obj.WaveformPreview.IsValid
                scenario.WaveformConfig = obj.WaveformPreview.HelperConfig;
                scenario.WaveformSettings = obj.WaveformSettings;
            end
            obj.Status = "Scenario exported as isacTutorialScenario";
        end

        function updateChannel(obj,settings)
            arguments
                obj
                settings (1,1) struct
            end
            obj.ChannelModel.configure(settings);
        end

        function resetChannel(obj)
            obj.ChannelModel.configure(isacTutorial.Models.ChannelModel.defaults());
        end

        function request = beginChannelGeneration(obj)
            request.Parameters = obj.State.Parameters;
            request.Settings = obj.ChannelSettings;
            obj.ChannelModel.invalidate();
            obj.ChannelBusy = true;
            obj.ChannelStatus = "Generating a channel realization...";
        end

        function finishChannelGeneration(obj,result)
            obj.ChannelBusy = false;
            if ~isequal(result.Parameters,obj.State.Parameters) ...
                    || ~isequal(result.Settings,obj.ChannelSettings)
                obj.ChannelStatus = "The scene changed during generation. Generate again.";
                return;
            end
            obj.ChannelModel.setPreview(result);
        end

        function channelProgress(obj,progress)
            if obj.ChannelBusy
                obj.ChannelStatus = sprintf('%s (%.0f%%)',char(progress.Phase),100*progress.Fraction);
            end
        end

        function failChannelGeneration(obj,message)
            obj.ChannelBusy = false;
            obj.ChannelStatus = string(message);
        end

        function updateWaveform(obj,settings)
            arguments
                obj
                settings (1,1) struct
            end
            obj.WaveformModel.configure(settings,obj.State.Parameters);
        end

        function resetWaveform(obj)
            settings=isacTutorial.Models.WaveformModel.defaults();
            settings.Profile=obj.WaveformSettings.Profile;
            if settings.Profile=="5G NR", settings.ChannelBandwidth=50; end
            obj.updateWaveform(settings);
        end

        function request = beginWaveformGeneration(obj)
            assert(obj.WaveformPreview.IsValid, ...
                'isacTutorial:InvalidWaveform',char(obj.WaveformPreview.Error));
            request.Settings = obj.WaveformSettings;
            request.Parameters = obj.State.Parameters;
            obj.WaveformModel.invalidate();
            obj.WaveformBusy = true;
            obj.WaveformStatus = "Generating one 10 ms NR frame...";
        end

        function finishWaveformGeneration(obj,result)
            obj.WaveformBusy = false;
            context = isacTutorial.Models.WaveformModel.context(obj.State.Parameters);
            if ~isequal(result.Settings,obj.WaveformSettings) ...
                    || ~isequal(result.Context,context)
                obj.WaveformStatus = "Waveform settings or Tx array changed. Generate again.";
                return;
            end
            obj.WaveformModel.setGenerated(result);
        end

        function waveformProgress(obj,progress)
            if obj.WaveformBusy
                obj.WaveformStatus = sprintf('%s (%.0f%%)',char(progress.Phase),100*progress.Fraction);
            end
        end

        function failWaveformGeneration(obj,message)
            obj.WaveformBusy = false;
            obj.WaveformStatus = string(message);
        end

        function result = exportWaveform(obj)
            assert(~isempty(fieldnames(obj.WaveformGenerated)), ...
                'isacTutorial:NoWaveform','Generate a waveform before exporting.');
            result = obj.WaveformGenerated;
            obj.Status = "Transmitted waveform exported as isacTutorialWaveform";
        end

        function updateCommunication(obj,settings)
            arguments
                obj
                settings (1,1) struct
            end
            obj.CommunicationModel.configure(settings);
        end

        function resetCommunication(obj)
            obj.CommunicationModel.configure(isacTutorial.Models.CommunicationModel.defaults());
        end

        function request = beginCommunication(obj)
            assert(~isempty(fieldnames(obj.WaveformGenerated)), ...
                'isacTutorial:NoWaveform','Generate a transmitted frame in Tab 3 first.');
            request.Waveform = obj.WaveformGenerated;
            request.Parameters = obj.State.Parameters;
            request.ChannelSettings = obj.ChannelSettings;
            request.Settings = obj.CommunicationSettings;
            request.Capture = obj.CommunicationModel.Capture;
            obj.CommunicationModel.invalidate();
            obj.CommunicationBusy = true;
            obj.CommunicationStatus = "Propagating the generated frame and decoding PDSCH...";
        end

        function finishCommunication(obj,result)
            obj.CommunicationBusy = false;
            if isfield(result,'GeneratedWaveform')
                if ~isequal(result.WaveformSettings,obj.WaveformSettings) ...
                        || ~isequal(result.Parameters,obj.State.Parameters) ...
                        || ~isequal(result.ChannelSettings,obj.ChannelSettings) ...
                        || ~isequal(result.Settings,obj.CommunicationSettings)
                    obj.CommunicationStatus="Inputs changed during reception. Run the receiver again.";
                    return;
                end
                obj.WaveformModel.setGenerated(result.GeneratedWaveform);
            end
            if ~obj.communicationMatches(result) ...
                    || ~isequal(result.Settings,obj.CommunicationSettings)
                obj.CommunicationStatus = "Inputs changed during reception. Run the receiver again.";
                return;
            end
            obj.CommunicationModel.setResult(result);
        end

        function failCommunication(obj,message)
            obj.CommunicationBusy = false;
            obj.CommunicationStatus = string(message);
        end

        function communicationProgress(obj,progress)
            if obj.CommunicationBusy
                obj.CommunicationStatus = sprintf('%s (%.0f%%)', ...
                    char(progress.Phase),100*progress.Fraction);
            end
        end

        function result = exportCommunication(obj)
            assert(~isempty(fieldnames(obj.CommunicationResult)), ...
                'isacTutorial:NoReception','Run the receiver before exporting its results.');
            result = obj.CommunicationResult;
            obj.Status = "Receiver results exported as isacTutorialReception";
        end

        function updateSensing(obj,settings)
            isacTutorial.Models.SensingModel.validate(settings);
            obj.SensingSettings = settings;
            obj.invalidateTimeline();
            obj.invalidateSensing();
        end

        function request = beginSensing(obj)
            obj.invalidateDetection();
            assert(~isempty(fieldnames(obj.CommunicationResult)) ...
                && ~isempty(fieldnames(obj.WaveformGenerated)), ...
                'isacTutorial:NoSensingCSI','Receive the current frame in Step 4 or 6 first.');
            request.CSI = obj.CommunicationResult.EffectiveCSI;
            if isfield(obj.CommunicationResult,'OriginalCSI'), request.CSI=obj.CommunicationResult.OriginalCSI; end
            request.Parameters = obj.State.Parameters;
            request.Waveform = struct('HelperConfig',obj.WaveformGenerated.HelperConfig, ...
                'PrecodingMatrix',obj.WaveformGenerated.PrecodingMatrix);
            if isfield(obj.WaveformGenerated,'Backend'), request.Waveform.Backend=obj.WaveformGenerated.Backend; end
            if isfield(obj.CommunicationResult,'TxWeightsPerSymbol')
                request.Waveform.TxWeightsPerSymbol=obj.CommunicationResult.TxWeightsPerSymbol;
            end
            request.Settings = obj.SensingSettings;
            r = obj.CommunicationResult;
            request.Signature = struct('Parameters',r.Parameters, ...
                'ChannelSettings',r.ChannelSettings,'WaveformSettings',r.WaveformSettings, ...
                'CommunicationSettings',r.Settings,'FrameSamples',r.FrameSamples);
            request.Revision = obj.SensingRevision;
            obj.SensingResult = struct();
            obj.SensingBusy = true;
            obj.SensingStatus = "Processing sensing CSI...";
        end

        function finishSensing(obj,result)
            obj.SensingBusy = false;
            if result.Revision~=obj.SensingRevision ...
                    || ~isequal(result.Settings,obj.SensingSettings) ...
                    || isempty(fieldnames(obj.CommunicationResult))
                obj.SensingStatus = "Inputs changed during processing. Process the current CSI again.";
                return;
            end
            obj.invalidateDetection();
            obj.SensingResult = result;
            obj.SensingStatus = sprintf('%d range candidates x %d AoAs; %.4f m range resolution; projected Tx processing.', ...
                numel(result.RangeGrid),numel(result.AoAGrid),result.RangeResolution);
        end

        function failSensing(obj,message)
            obj.SensingBusy = false;
            obj.SensingStatus = string(message);
        end

        function sensingProgress(obj,progress)
            if obj.SensingBusy
                obj.SensingStatus = sprintf('%s (%.0f%%)',char(progress.Phase),100*progress.Fraction);
            end
        end

        function updateDetection(obj,settings)
            isacTutorial.Models.DetectionModel.validate(settings);
            obj.DetectionSettings = settings;
            obj.invalidateTimeline();
            obj.invalidateDetection();
        end

        function request = beginDetection(obj)
            assert(~isempty(fieldnames(obj.SensingResult)), ...
                'isacTutorial:NoDetectionMap','Process the current CSI in Step 7 first.');
            r = obj.SensingResult;
            request.Input = struct('Map',r.RangeAoAMap,'RangeGrid',r.RangeGrid, ...
                'AoAGrid',r.AoAGrid,'RangeResolution',r.RangeResolution, ...
                'NumRx',r.Dimensions(3),'Parameters',r.Parameters, ...
                'SensingSettings',r.Settings,'Signature',r.Signature);
            request.Settings = obj.DetectionSettings;
            request.Revision = obj.DetectionRevision;
            obj.DetectionResult = struct();
            obj.DetectionBusy = true;
            obj.DetectionStatus = "Running CFAR and DBSCAN...";
        end

        function finishDetection(obj,result)
            obj.DetectionBusy = false;
            if result.Revision~=obj.DetectionRevision ...
                    || ~isequal(result.Settings,obj.DetectionSettings) ...
                    || isempty(fieldnames(obj.SensingResult))
                obj.DetectionStatus = "Inputs changed during detection. Run the current map again.";
                return;
            end
            obj.DetectionResult = result;
            noiseLabels=result.ClusterLabels; if isfield(result,'PrimaryLabels'), noiseLabels=result.PrimaryLabels; end
            obj.DetectionStatus = sprintf('%d tested cells; %d detections; %d clusters; %d noise points.', ...
                nnz(result.TestedMap),numel(result.ClusterLabels),height(result.ClusterTable), ...
                nnz(noiseLabels<=0));
            obj.Status = "Step 8: " + obj.DetectionStatus;
        end

        function failDetection(obj,message)
            obj.DetectionBusy = false; obj.DetectionStatus = string(message);
        end

        function detectionProgress(obj,progress)
            if obj.DetectionBusy
                obj.DetectionStatus = sprintf('%s (%.0f%%)',char(progress.Phase),100*progress.Fraction);
            end
        end

        function updateTimeline(obj,settings)
            isacTutorial.Models.TimelineModel.validate(settings,obj.State.Parameters.Duration);
            obj.TimelineSettings = settings; obj.invalidateTimeline();
        end

        function resetTimeline(obj)
            obj.invalidateTimeline(true); obj.TimelineBusy = false;
            obj.TimelineStatus = "Session reset. Advance the first frame.";
        end

        function request = beginTimeline(obj)
            assert(~isempty(fieldnames(obj.WaveformGenerated)), ...
                'isacTutorial:NoTimelineWaveform','Generate a waveform in Step 3 or 5 first.');
            isacTutorial.Models.TimelineModel.validate(obj.TimelineSettings,obj.State.Parameters.Duration);
            isacTutorial.Models.TimelineModel.trackingGeometry(obj.State.Parameters);
            index = numel(obj.TimelineFrames)+1;
            assert(index<=obj.TimelineSettings.FrameCount, ...
                'isacTutorial:TimelineComplete','All configured frames are complete. Reset to start again.');
            request.Index = index; request.Revision = obj.TimelineRevision;
            if obj.ShippedSessionID=="", obj.ShippedSessionID=string(tempname); end
            request.SessionID=obj.ShippedSessionID;
            request.Settings = obj.TimelineSettings; request.Parameters = obj.State.Parameters;
            request.Waveform = obj.WaveformGenerated; request.ChannelSettings = obj.ChannelSettings;
            request.CommunicationSettings = obj.CommunicationSettings;
            request.SensingSettings = obj.SensingSettings; request.DetectionSettings = obj.DetectionSettings;
            request.History = repmat(struct('Time',0,'Centers',zeros(0,2)),1,numel(obj.TimelineFrames));
            for n = 1:numel(obj.TimelineFrames)
                request.History(n).Time = obj.TimelineFrames(n).Time;
                request.History(n).Centers = obj.TimelineFrames(n).TrackingCenters;
            end
            obj.TimelineBusy = true;
            obj.TimelineStatus = sprintf('Computing frame %d of %d...',index,obj.TimelineSettings.FrameCount);
        end

        function accepted = finishTimeline(obj,frame)
            obj.TimelineBusy = false;
            accepted = frame.Revision==obj.TimelineRevision ...
                && frame.Index==numel(obj.TimelineFrames)+1;
            if ~accepted
                obj.TimelineStatus = "Inputs changed during the frame. Reset or advance with the current settings.";
                return;
            end
            if isempty(obj.TimelineFrames)
                obj.TimelineFrames = frame;
            else
                obj.TimelineFrames = [obj.TimelineFrames frame];
            end
            obj.TimelineStatus = sprintf('Frame %d/%d at %.3f s: %d/%d CRC, %d clusters, %d confirmed tracks.', ...
                frame.Index,obj.TimelineSettings.FrameCount,frame.Time,frame.PassedBlocks,frame.TotalBlocks, ...
                frame.NumClusters,nnz([frame.Tracks.Confirmed]));
            obj.Status = "Step 9: " + obj.TimelineStatus;
        end

        function failTimeline(obj,message)
            obj.TimelineBusy = false; obj.TimelineStatus = string(message);
        end

        function timelineProgress(obj,progress)
            if obj.TimelineBusy
                obj.TimelineStatus = sprintf('Frame %d: %s (%.0f%%)',numel(obj.TimelineFrames)+1, ...
                    char(progress.Phase),100*progress.Fraction);
            end
        end

        function delete(obj)
            if ~isempty(obj.ModelListener)
                delete(obj.ModelListener);
            end
            delete(obj.ChannelListeners);
            delete(obj.WaveformListeners);
            delete(obj.CommunicationListeners);
            if ~isempty(obj.CommunicationModel) && isvalid(obj.CommunicationModel)
                delete(obj.CommunicationModel);
            end
            if ~isempty(obj.WaveformModel) && isvalid(obj.WaveformModel)
                delete(obj.WaveformModel);
            end
            if ~isempty(obj.ChannelModel) && isvalid(obj.ChannelModel)
                delete(obj.ChannelModel);
            end
            if ~isempty(obj.Model) && isvalid(obj.Model)
                delete(obj.Model);
            end
        end
    end

    methods (Access = private)
        function synchronize(obj)
            obj.State = obj.Model.State;
            if obj.TimelineSettings.EndTime>obj.State.Parameters.Duration
                s = obj.TimelineSettings; s.EndTime = obj.State.Parameters.Duration;
                if s.StartTime>=s.EndTime, s.StartTime = 0; end
                obj.TimelineSettings = s;
            end
            obj.invalidateTimeline();
            obj.ChannelModel.invalidate();
            obj.WaveformModel.refreshContext(obj.State.Parameters);
            obj.invalidateCommunicationIfStale();
            obj.Status = sprintf( ...
                'Ground-truth geometry at %.2f s. No detections or tracks yet.', ...
                obj.State.Parameters.Time);
        end

        function synchronizeChannel(obj)
            obj.ChannelSettings = obj.ChannelModel.Settings;
            obj.ChannelPreview = obj.ChannelModel.Preview;
            obj.invalidateTimeline();
            obj.invalidateCommunicationIfStale();
            if ~isempty(fieldnames(obj.ChannelPreview))
                obj.ChannelStatus = sprintf( ...
                    '%d model delay entries, combined into %d unique filter delays.', ...
                    sum(obj.ChannelPreview.Summary.DelayEntries), ...
                    obj.ChannelPreview.UniqueDelayCount);
            elseif ~obj.ChannelBusy
                obj.ChannelStatus = "Settings or geometry changed. Generate a realization.";
            end
        end

        function synchronizeWaveform(obj)
            obj.WaveformSettings = obj.WaveformModel.Settings;
            obj.WaveformPreview = obj.WaveformModel.Preview;
            obj.WaveformGenerated = obj.WaveformModel.Generated;
            obj.invalidateTimeline();
            obj.invalidateCommunicationIfStale();
            if ~obj.WaveformPreview.IsValid
                obj.WaveformStatus = obj.WaveformPreview.Error;
            elseif ~isempty(fieldnames(obj.WaveformGenerated)) && isfield(obj.WaveformGenerated,'IsConfigurationOnly') && obj.WaveformGenerated.IsConfigurationOnly
                obj.WaveformStatus = "NR configuration ready. Click Generate NR signal to inspect a transmit frame.";
            elseif ~isempty(fieldnames(obj.WaveformGenerated))
                obj.WaveformStatus = sprintf( ...
                    '%d samples x %d Tx antennas; %.2f MHz sampling; %.3f W total average.', ...
                    size(obj.WaveformGenerated.Waveform,1), ...
                    size(obj.WaveformGenerated.Waveform,2), ...
                    obj.WaveformGenerated.OFDM.SampleRate/1e6, ...
                    obj.WaveformGenerated.AveragePowerW);
            elseif ~obj.WaveformBusy
                obj.WaveformStatus = "Configuration ready. Generate a transmitted frame.";
            end
            if obj.WaveformPreview.IsValid ...
                    && obj.ChannelModel.Settings.SampleRate~=obj.WaveformPreview.SampleRate
                settings = obj.ChannelModel.Settings;
                settings.SampleRate = obj.WaveformPreview.SampleRate;
                obj.ChannelModel.configure(settings);
            end
        end

        function synchronizeCommunication(obj)
            obj.invalidateSensing();
            obj.CommunicationSettings = obj.CommunicationModel.Settings;
            obj.CommunicationResult = obj.CommunicationModel.Result;
            obj.invalidateTimeline();
            if ~isempty(fieldnames(obj.CommunicationResult))
                r = obj.CommunicationResult;
                obj.CommunicationStatus = sprintf( ...
                    '%d/%d blocks pass CRC; coded BER %.4f; EVM %.2f%%; payload %.2f Mbps.', ...
                    r.PassedBlocks,r.TotalBlocks,r.MeanCodedBER,r.MeanEVM,r.PayloadMbps);
            elseif ~obj.CommunicationBusy
                if isempty(fieldnames(obj.WaveformGenerated))
                    obj.CommunicationStatus = "Generate a waveform in Tab 3, then run the receiver.";
                else
                    obj.CommunicationStatus = "Ready to receive the current generated frame.";
                end
            end
        end

        function invalidateSensing(obj)
            obj.invalidateDetection();
            obj.SensingRevision = obj.SensingRevision+1;
            obj.SensingResult = struct();
            if ~obj.SensingBusy
                obj.SensingStatus = "Inputs or settings changed. Process the current sensing CSI.";
            end
        end

        function invalidateDetection(obj)
            hadResult = ~isempty(fieldnames(obj.DetectionResult));
            obj.DetectionRevision = obj.DetectionRevision+1;
            obj.DetectionResult = struct();
            if hadResult, obj.Status = "Detection results cleared after an input change."; end
            if ~obj.DetectionBusy
                obj.DetectionStatus = "Map or settings changed. Run CFAR and DBSCAN.";
            end
        end

        function invalidateTimeline(obj,force)
            if nargin<2, force = false; end
            parameters = obj.State.Parameters;
            parameters = rmfield(parameters,'Time');
            signature = struct('Parameters',parameters,'Channel',obj.ChannelSettings, ...
                'Waveform',obj.WaveformSettings,'Communication',obj.CommunicationSettings, ...
                'Sensing',obj.SensingSettings,'Detection',obj.DetectionSettings, ...
                'Timeline',obj.TimelineSettings);
            if ~force && isequal(signature,obj.TimelineInputSignature), return; end
            obj.TimelineInputSignature = signature;
            obj.TimelineRevision = obj.TimelineRevision+1;
            obj.ShippedSessionID=string(tempname);
            obj.TimelineFrames = struct([]);
            if obj.TimelineBusy
                obj.TimelineStatus = "Inputs changed; the pending frame will be discarded.";
            else
                obj.TimelineStatus = "Session inputs changed. Advance the first frame.";
            end
        end

        function invalidateCommunicationIfStale(obj)
            result = obj.CommunicationModel.Result;
            if ~isempty(fieldnames(result)) && ~obj.communicationMatches(result)
                obj.CommunicationModel.invalidate();
            end
        end

        function matches = communicationMatches(obj,result)
            matches = ~isempty(fieldnames(obj.WaveformGenerated)) ...
                && isequal(result.Parameters,obj.State.Parameters) ...
                && isequal(result.ChannelSettings,obj.ChannelSettings) ...
                && isequal(result.WaveformSettings,obj.WaveformSettings) ...
                && isequal(result.WaveformContext,obj.WaveformGenerated.Context) ...
                && result.FrameSamples==size(obj.WaveformGenerated.Waveform,1);
        end
    end
end
