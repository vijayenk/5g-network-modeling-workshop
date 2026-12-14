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
            details = info(scenario.Channel);
            sendProgress(struct('Phase',"Preparing channel delay results",'Fraction',0.9));
            groups = ["Background";"UAV "+string((1:parameters.NumTargets).')];
            counts = cellfun(@numel,details.PathDelays).';
            minimumDelays = cellfun(@(v) min([v(:);NaN],[],'omitnan'), ...
                details.PathDelays).'*1e9;
            maximumDelays = cellfun(@(v) max([v(:);NaN],[],'omitnan'), ...
                details.PathDelays).'*1e9;
            result.Parameters = parameters;
            result.Settings = settings;
            result.PathDelays = details.PathDelays;
            result.UniqueDelayCount = numel(details.UniquePathDelays);
            result.Summary = table(groups,counts,minimumDelays,maximumDelays, ...
                'VariableNames',{'Channel','DelayEntries','MinimumDelay_ns', ...
                'MaximumDelay_ns'});
            result.Baseline = scenario.State.Baseline;
            result.SceneTime = parameters.Time;
            result.TargetPowerMultiplier = 10^(settings.TargetPowerOffset/10);
            result.BackgroundPowerMultiplier = 10^(settings.BackgroundPowerOffset/10);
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
