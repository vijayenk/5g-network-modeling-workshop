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
                'NoiseSeed',0,'CaptureOffset',0,'Synchronize',true, ...
                'Equalize',true,'LDPCIterations',6);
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
            result = isacTutorial.Models.ShippedBackend.receive(waveform,parameters,channelSettings,settings,sendProgress);
            result.CaptureWasIgnored = ~isempty(fieldnames(cachedCapture));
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
