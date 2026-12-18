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

        function reset(obj)
            obj.Capture=struct();
            obj.configure(obj.defaults());
        end
    end

    methods (Static)
        function s = gridSlice(result,slot,rx,scope,rb,channelEstimate)
            % Select actual received/channel values for one slot and Rx.
            K=size(result.ReceivedGrid,1);
            assert(mod(K,12)==0,'isacTutorial:ReceivedGridRB','The grid must contain whole resource blocks.');
            s.NumRB=K/12;
            validateattributes(slot,{'numeric'},{'scalar','integer','>=',1,'<=',result.TotalBlocks});
            validateattributes(rx,{'numeric'},{'scalar','integer','>=',1,'<=',size(result.ReceivedGrid,3)});
            validateattributes(rb,{'numeric'},{'scalar','integer','>=',0,'<',s.NumRB});
            assert(ismember(string(scope),["Full grid","One RB"]), ...
                'isacTutorial:ReceivedGridScope','Choose Full grid or One RB.');
            rows=1:K; s.Subcarriers=0:K-1;
            if strcmp(scope,'One RB'), rows=12*rb+(1:12); s.Subcarriers=0:11; end
            symbols=(slot-1)*14+(1:14);
            if channelEstimate
                s.Data=result.EstimatedCSI(rows,symbols,rx);
                s.Label='Estimated channel';
            else
                s.Data=result.ReceivedGrid(rows,symbols,rx);
                s.Label='Received grid';
            end
            s.GlobalSubcarriers=rows-1; s.RB=rb; s.Slot=slot-1; s.Rx=rx;
        end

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
            if waveform.Backend=="pre6g"
                result=isacTutorial.Models.Pre6GBackend.receive(waveform,parameters,channelSettings,settings,sendProgress);
            else
                result = isacTutorial.Models.ShippedBackend.receive(waveform,parameters,channelSettings,settings,sendProgress);
            end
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
