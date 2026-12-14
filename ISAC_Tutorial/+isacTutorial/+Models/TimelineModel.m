classdef TimelineModel
    %TimelineModel - Frame snapshots and history-based bistatic tracking

    methods (Static)
        function s = defaults(duration)
            s = struct('StartTime',0,'EndTime',duration,'FrameCount',21, ...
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
            index = request.Index; settings = request.Settings;
            p = request.Parameters;
            isacTutorial.Models.TimelineModel.validate(settings,p.Duration);
            times = linspace(settings.StartTime,settings.EndTime,settings.FrameCount);
            p.Time = times(index);
            commSettings = request.CommunicationSettings;
            commSettings.NoiseSeed = commSettings.NoiseSeed+index-1;
            reception = isacTutorial.Models.CommunicationModel.receive( ...
                request.Waveform,p,request.ChannelSettings,commSettings,struct(), ...
                @(msg) isacTutorial.Models.TimelineModel.progress(sendProgress,msg,0,0.7));
            signature = struct('Parameters',p,'ChannelSettings',request.ChannelSettings, ...
                'WaveformSettings',request.Waveform.Settings, ...
                'CommunicationSettings',commSettings,'FrameSamples',reception.FrameSamples);
            sensing = isacTutorial.Models.SensingModel.process(reception.EffectiveCSI,p, ...
                request.Waveform,request.SensingSettings,signature,request.Revision, ...
                @(msg) isacTutorial.Models.TimelineModel.progress(sendProgress,msg,0.7,0.18));
            input = struct('Map',sensing.RangeAoAMap,'RangeGrid',sensing.RangeGrid, ...
                'AoAGrid',sensing.AoAGrid,'RangeResolution',sensing.RangeResolution, ...
                'NumRx',sensing.Dimensions(3),'Parameters',p, ...
                'SensingSettings',sensing.Settings,'Signature',signature);
            detections = isacTutorial.Models.DetectionModel.process(input,request.DetectionSettings, ...
                request.Revision,@(msg) isacTutorial.Models.TimelineModel.progress(sendProgress,msg,0.88,0.07));
            centers = detections.ClusterCenters;
            scores = zeros(size(centers,1),1);
            for n = 1:numel(scores)
                scores(n) = sum(detections.Strengths(detections.ClusterLabels==detections.ClusterTable.ClusterID(n)));
            end
            [~,order] = sort(scores,'descend');
            positions = isacTutorial.Models.TimelineModel.cartesian(centers,p);
            valid = all(isfinite(positions),2);
            order = order(valid(order));
            used = order(1:min(numel(order),settings.MaxClusters));
            time = p.Time+request.Waveform.FrameDuration/2;
            current = struct('Time',time,'Centers',centers(used,:));
            history = [request.History current];
            sendProgress(struct('Phase',"Updating bistatic tracks from measurement history",'Fraction',0.97));
            tracks = isacTutorial.Models.TimelineModel.track(history,p,sensing.RangeResolution,detections.Beamwidth,settings);
            model = isacTutorial.Models.ScenarioModel;
            cleanup = onCleanup(@() delete(model));
            truthParameters = p; truthParameters.Time = min(time,p.Duration);
            model.configure(truthParameters); truth = model.State;
            frame.Revision = request.Revision; frame.Index = index; frame.Time = time;
            frame.StartTime = p.Time; frame.FrameDuration = request.Waveform.FrameDuration;
            frame.TruthPositions = truth.Positions;
            frame.TruthVelocities = truth.Velocities;
            if time>p.Duration, frame.TruthVelocities = zeros(2,3); end
            frame.TruthRangeAoA = [truth.SceneTable.ExcessRange_m truth.AoA];
            frame.RangeAoAMap = sensing.RangeAoAMap;
            frame.RangeGrid = sensing.RangeGrid; frame.AoAGrid = sensing.AoAGrid;
            frame.ClusterCenters = centers; frame.TrackingCenters = current.Centers;
            frame.MeasurementPositions = isacTutorial.Models.TimelineModel.cartesian(centers,p);
            frame.DetectionValues = detections.DetectionValues;
            frame.Tracks = tracks;
            frame.PassedBlocks = reception.PassedBlocks; frame.TotalBlocks = reception.TotalBlocks;
            frame.MeanEVM = reception.MeanEVM; frame.CodedBER = reception.MeanCodedBER;
            frame.PayloadMbps = reception.PayloadMbps; frame.NumDetections = size(detections.DetectionValues,1);
            frame.NumClusters = size(centers,1); frame.NumTrackingMeasurements = size(current.Centers,1);
            frame.Slots = repmat(struct('Raw',[],'Equalized',[],'Reference',[]),1,reception.TotalBlocks);
            for n = 1:reception.TotalBlocks
                slot = reception.Slots(n); rows = 1:min(256,numel(slot.EqualizedSymbols));
                frame.Slots(n).Raw = single(slot.RawSymbols(rows,:));
                frame.Slots(n).Equalized = single(slot.EqualizedSymbols(rows));
                frame.Slots(n).Reference = single(slot.ReferenceSymbols(rows));
            end
            frame.Note = 'Each frame is a timestamped channel snapshot; gaps are not simulated. Tracks use only cluster measurements and their accumulated history.';
            clear cleanup;
            sendProgress(struct('Phase',"Frame complete",'Fraction',1));
        end

        function tracks = track(history,p,rangeResolution,angleResolution,s)
            sensor = trackerSensorSpec('aerospace','radar','bistatic');
            sensor.MeasurementMode = 'range-angle';
            sensor.IsReceiverStationary = true; sensor.IsEmitterStationary = true;
            sensor.HasElevation = false; sensor.HasRangeRate = false;
            sensor.MaxNumLooksPerUpdate = 1; sensor.MaxNumMeasurementsPerUpdate = s.MaxClusters;
            sensor.EmitterPlatformPosition = [p.TxXY 0].';
            sensor.ReceiverPlatformPosition = [p.RxXY 0].';
            sensor.EmitterPlatformOrientation = isacTutorial.Models.TimelineModel.axes(p.TxBearing).';
            sensor.ReceiverPlatformOrientation = isacTutorial.Models.TimelineModel.axes(p.RxBearing).';
            sensor.RangeResolution = rangeResolution; sensor.AzimuthResolution = angleResolution;
            sensor.ReceiverFieldOfView = [360 180]; sensor.EmitterFieldOfView = [360 180];
            sensor.ReceiverRangeLimits = [0 500]; sensor.EmitterRangeLimits = [0 500];
            sensor.DetectionProbability = 0.9;
            target = trackerTargetSpec('custom');
            target.StateTransitionModel = targetStateTransitionModel('constant-velocity');
            target.StateTransitionModel.NumMotionDimensions = 2;
            target.StateTransitionModel.VelocityVariance = 15^2/3*eye(2);
            target.StateTransitionModel.AccelerationVariance = s.AccelerationStd^2/3*eye(2);
            tracker = multiSensorTargetTracker(target,sensor,'jipda');
            tracker.ConfirmationExistenceProbability = s.ConfirmationProbability;
            tracker.MaxMahalanobisDistance = s.AssociationGate;
            all = []; confirmed = [];
            for n = 1:numel(history)
                h = history(n); count = size(h.Centers,1);
                data = struct('ReceiverLookTime',h.Time,'ReceiverLookAzimuth',0, ...
                    'ReceiverLookElevation',0,'EmitterLookAzimuth',0,'EmitterLookElevation',0, ...
                    'DetectionTime',ones(1,count)*h.Time,'Azimuth',h.Centers(:,2).', ...
                    'Range',h.Centers(:,1).','AzimuthAccuracy',ones(1,count)*angleResolution/12, ...
                    'RangeAccuracy',ones(1,count)*rangeResolution/8);
                [confirmed,~,all] = tracker(data);
            end
            tracks = repmat(struct('ID',0,'State',zeros(4,1),'Confirmed',false),1,numel(all));
            confirmedIDs = [confirmed.TrackID];
            for n = 1:numel(all)
                tracks(n).ID = all(n).TrackID;
                tracks(n).State = all(n).State;
                tracks(n).Confirmed = ismember(all(n).TrackID,confirmedIDs);
            end
        end

        function positions = cartesian(centers,p)
            positions = nan(size(centers,1),2);
            baseline = norm(p.RxXY-p.TxXY); b = p.RxXY-p.TxXY;
            for n = 1:size(centers,1)
                L = baseline+centers(n,1);
                angle = p.RxBearing+centers(n,2);
                direction = [cosd(angle) sind(angle)];
                denominator = 2*(L+dot(b,direction));
                if centers(n,1)>=0 && denominator>1e-9
                    distance = (L^2-baseline^2)/denominator;
                    if distance>=0, positions(n,:) = p.RxXY+distance*direction; end
                end
            end
        end
    end

    methods (Static, Access = private)
        function rotation = axes(bearing)
            rotation = [cosd(bearing) -sind(bearing) 0; ...
                sind(bearing) cosd(bearing) 0;0 0 1];
        end

        function progress(send,msg,offset,scale)
            send(struct('Phase',msg.Phase,'Fraction',offset+scale*msg.Fraction));
        end
    end
end
