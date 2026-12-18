classdef ChannelModel < handle
    %ChannelModel - Channel settings and model-generated delay realizations

    properties (SetObservable, SetAccess = private)
        Settings struct
        Preview struct = struct()
    end

    methods
        function obj = ChannelModel()
            obj.Settings = obj.defaults();
        end

        function configure(obj,settings)
            arguments
                obj
                settings (1,1) struct
            end
            obj.validateSettings(settings);
            obj.Preview = struct();
            obj.Settings = settings;
        end

        function setPreview(obj,preview)
            arguments
                obj
                preview (1,1) struct
            end
            obj.Preview = preview;
        end

        function invalidate(obj)
            obj.Preview = struct();
        end
    end

    methods (Static)
        function options = choices()
            options.SensingMode = {'TRP Monostatic','UE Monostatic', ...
                'TRP-UE Bistatic','UE-TRP Bistatic', ...
                'TRP-TRP Bistatic','UE-UE Bistatic'};
            options.SensingScenario = {'ISAC-UAV','ISAC-Human', ...
                'ISAC-AGV','ISAC-Automotive'};
            options.CommunicationScenario = {'UMi','UMa','RMa','InH', ...
                'InF-SL','InF-DL','InF-SH','InF-DH','InF-HH', ...
                'UMi-AV','UMa-AV','RMa-AV'};
        end

        function settings = defaults()
            settings = struct('SensingMode',"TRP-UE Bistatic", ...
                'SensingScenario',"ISAC-UAV",'CommunicationScenario',"UMi", ...
                'LOSProbability',1,'TargetPowerOffset',15, ...
                'BackgroundPowerOffset',0,'Seed',4,'ThresholdPower',-25, ...
                'SampleRate',61.44e6);
        end

        function scenario = applySettings(scenario,settings)
            arguments
                scenario (1,1) struct
                settings (1,1) struct
            end
            isacTutorial.Models.ChannelModel.validateSettings(settings);
            channel = scenario.Channel;
            channel.SensingMode = settings.SensingMode;
            channel.SensingScenario = settings.SensingScenario;
            if ismember(settings.SensingScenario,["ISAC-AGV","ISAC-Automotive"])
                channel.RCSModel = "Model 2";
            end
            channel.CommunicationScenario = settings.CommunicationScenario;
            channel.LOSProbability = settings.LOSProbability;
            channel.TargetPowerOffset = settings.TargetPowerOffset;
            channel.BackgroundPowerOffset = settings.BackgroundPowerOffset;
            channel.Seed = settings.Seed;
            channel.ThresholdPower = settings.ThresholdPower;
            channel.SampleRate = settings.SampleRate;
            scenario.ChannelSettings = settings;
            scenario.Note = "Configured scenario and channel; no PDSCH frame " + ...
                "has been transmitted or decoded at this stage.";
        end

        function result = generate(parameters,settings,sendProgress)
            arguments
                parameters (1,1) struct
                settings (1,1) struct
                sendProgress (1,1) function_handle = @(~) []
            end
            model = isacTutorial.Models.ScenarioModel;
            cleanup = onCleanup(@() delete(model));
            sendProgress(struct('Phase',"Configuring the channel",'Fraction',0.05));
            model.configure(parameters);
            scenario = isacTutorial.Models.ChannelModel.applySettings( ...
                model.exportScenario(),settings);
            scenario.Channel.ChannelFiltering = false;
            scenario.Channel.NumTimeSamples=max(1,round(settings.SampleRate*1e-3));
            sendProgress(struct('Phase',"Sampling modeled path gains",'Fraction',0.45));
            scenario.Channel();
            details=info(scenario.Channel);
            sendProgress(struct('Phase',"Preparing path delays and powers",'Fraction',0.9));
            groups = ["Background";"UAV "+string((1:parameters.NumTargets).')];
            counts = cellfun(@numel,details.PathDelays).';
            minimumDelays = cellfun(@(v) min([v(:);NaN],[],'omitnan'), ...
                details.PathDelays).'*1e9;
            maximumDelays = cellfun(@(v) max([v(:);NaN],[],'omitnan'), ...
                details.PathDelays).'*1e9;
            result.Parameters = parameters;
            result.Settings = settings;
            result.PathDelays = details.PathDelays;
            result.PathPowers=cell(size(details.PathDelays));
            result.PathPowersDB=cell(size(details.PathDelays));
            sampleCounts=zeros(numel(groups),1);
            powerSums=zeros(numel(groups),1);
            pathTables=cell(numel(groups),1);
            for k=1:numel(groups)
                gains=details.PathGains{k};
                powers=reshape(mean(abs(double(gains)).^2,[1 3 4]),[],1);
                assert(numel(powers)==numel(details.PathDelays{k}), ...
                    'isacTutorial:PathPowerAlignment','Power and delay entries must align.');
                result.PathPowers{k}=powers;
                result.PathPowersDB{k}=10*log10(powers);
                sampleCounts(k)=size(gains,1); powerSums(k)=sum(powers);
                pathTables{k}=table(repmat(groups(k),numel(powers),1), ...
                    (1:numel(powers)).',details.PathDelays{k}(:)*1e9,powers,10*log10(powers), ...
                    'VariableNames',{'Channel','PathEntry','Delay_ns','MeanPowerLinear','MeanPower_dB'});
            end
            result.PathTable=vertcat(pathTables{:});
            peak=max(result.PathTable.MeanPowerLinear);
            if peak>0
                result.PathTable.RelativePower_dB=10*log10(result.PathTable.MeanPowerLinear/peak);
            else
                result.PathTable.RelativePower_dB=-inf(height(result.PathTable),1);
            end
            result.PowerReference='Mean |h|^2 over gain samples and Tx/Rx pairs; 0 dB = unit power gain. Includes modeled path loss, normalization and offsets; not received power in dBm.';
            result.PowerPreviewDuration=1e-3;
            result.UniqueDelayCount = numel(details.UniquePathDelays);
            result.Summary = table(groups,counts,minimumDelays,maximumDelays, ...
                'VariableNames',{'Channel','DelayEntries','MinimumDelay_ns', ...
                'MaximumDelay_ns'});
            result.Summary.SumPathPower_dB=10*log10(powerSums);
            result.Summary.GainSamples=sampleCounts;
            result.Baseline = scenario.State.Baseline;
            result.SceneTime = parameters.Time;
            result.TargetPowerMultiplier = 10^(settings.TargetPowerOffset/10);
            result.BackgroundPowerMultiplier = 10^(settings.BackgroundPowerOffset/10);
            release(scenario.Channel);
            clear cleanup;
            sendProgress(struct('Phase',"Channel realization ready",'Fraction',1));
        end
    end

    methods (Static, Access = private)
        function validateSettings(s)
            options = isacTutorial.Models.ChannelModel.choices();
            names = fieldnames(options);
            for k = 1:numel(names)
                name = names{k};
                assert(isscalar(string(s.(name))) && ...
                    ismember(string(s.(name)),string(options.(name))), ...
                    'isacTutorial:ChannelChoice','Choose a supported %s.',name);
            end
            validateattributes(s.LOSProbability,{'numeric'}, ...
                {'scalar','real','finite','>=',0,'<=',1});
            validateattributes(s.TargetPowerOffset,{'numeric'}, ...
                {'scalar','real','finite','>=',-20,'<=',40});
            validateattributes(s.BackgroundPowerOffset,{'numeric'}, ...
                {'scalar','real','finite','>=',-20,'<=',20});
            validateattributes(s.Seed,{'numeric'}, ...
                {'scalar','integer','>=',0,'<=',999999});
            validateattributes(s.ThresholdPower,{'numeric'}, ...
                {'scalar','real','finite','>=',-60,'<=',-5});
            validateattributes(s.SampleRate,{'numeric'}, ...
                {'scalar','real','finite','positive'});
        end
    end
end
