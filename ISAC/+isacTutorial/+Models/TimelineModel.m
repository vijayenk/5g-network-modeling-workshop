classdef TimelineModel
    %TimelineModel - Frame snapshots and history-based bistatic tracking

    methods (Static)
        function s = defaults(duration)
            s = struct('StartTime',0,'EndTime',min(3.6,duration),'FrameCount',10, ...
                'ConfirmationProbability',0.98,'AssociationGate',10, ...
                'AccelerationStd',0.01,'MaxClusters',10);
        end

        function validate(s,duration)
            validateattributes(s.StartTime,{'numeric'},{'scalar','finite','>=',0,'<=',duration});
            validateattributes(s.EndTime,{'numeric'},{'scalar','finite','>',s.StartTime,'<=',duration});
            validateattributes(s.FrameCount,{'numeric'},{'scalar','integer','>=',2,'<=',101});
            validateattributes(s.ConfirmationProbability,{'numeric'},{'scalar','finite','>=',0.5,'<=',0.999});
            validateattributes(s.AssociationGate,{'numeric'},{'scalar','finite','>=',1,'<=',30});
            validateattributes(s.AccelerationStd,{'numeric'},{'scalar','finite','>=',0.001,'<=',10});
            validateattributes(s.MaxClusters,{'numeric'},{'scalar','integer','>=',1,'<=',20});
        end

        function frame = advance(request,sendProgress)
            frame = isacTutorial.Models.ShippedBackend.advance(request,sendProgress);
        end

        function geometry = trackingGeometry(parameters)
            heights = [parameters.TargetStarts(:,3);parameters.TargetEnds(:,3)];
            if isempty(heights), height=parameters.RxZ;
            else, height=heights(1); end
            assert(all(abs(heights-height)<=1e-6), ...
                'isacTutorial:TrackingFlightPlane', ...
                ['Step 9 uses a 2D tracker with a known flight height. Set all ' ...
                 'UAV start/end z coordinates to the same height. Different ' ...
                 'or changing heights require an elevation-aware tracker.']);
            geometry.Origin = [0;0;height];
            geometry.TxPosition = [parameters.TxXY parameters.TxZ].'-geometry.Origin;
            geometry.RxPosition = [parameters.RxXY parameters.RxZ].'-geometry.Origin;
        end
    end
end
