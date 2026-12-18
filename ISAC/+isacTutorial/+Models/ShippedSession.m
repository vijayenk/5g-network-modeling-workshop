classdef ShippedSession < handle
    %ShippedSession - One original channel, tracker, and RNG stream per run
    properties
        Count = 0
        Frames = struct([])
    end
    properties (Access = private)
        Request
        Scenario
        Tracker
        RNGState
        Times
        RangeResolution
        AngleResolution
        TxAxes
        RxAxes
        TrackingGeometry
    end
    methods
        function obj = ShippedSession(request)
            saved = rng; cleanup = onCleanup(@() rng(saved));
            rng('default');
            if request.CommunicationSettings.NoiseSeed~=0, rng(request.CommunicationSettings.NoiseSeed); end
            obj.Request = request;
            obj.TrackingGeometry = isacTutorial.Models.TimelineModel.trackingGeometry(request.Parameters);
            model = isacTutorial.Models.ScenarioModel;
            p = request.Parameters; p.Time = 0; model.configure(p);
            obj.Scenario = isacTutorial.Models.ChannelModel.applySettings(model.exportScenario(),request.ChannelSettings);
            delete(model);
            obj.Times = linspace(request.Settings.StartTime,request.Settings.EndTime,request.Settings.FrameCount);
            K = request.Waveform.HelperConfig.Carrier.NSizeGrid*12;
            obj.RangeResolution = physconst('LightSpeed')/(K*request.Waveform.Settings.SCS*1e3);
            lambda = physconst('LightSpeed')/(p.CarrierGHz*1e9);
            obj.AngleResolution = ap2beamwidth((p.NumAntennas-1)*lambda/2,lambda);
            obj.TxAxes = isacTutorial.Shipped.rotationMatrix([p.TxBearing;0;0]);
            obj.RxAxes = isacTutorial.Shipped.rotationMatrix([p.RxBearing;0;0]);
            obj.Tracker = isacTutorial.Shipped.helperConfigureTracker( ...
                obj.TrackingGeometry.TxPosition,obj.TrackingGeometry.RxPosition, ...
                obj.TxAxes,obj.RxAxes,obj.RangeResolution,obj.AngleResolution);
            obj.Tracker.ConfirmationExistenceProbability = request.Settings.ConfirmationProbability;
            obj.Tracker.MaxMahalanobisDistance = request.Settings.AssociationGate;
            obj.RNGState = rng; clear cleanup;
        end

        function f = next(obj,sendProgress)
            saved = rng; cleanup = onCleanup(@() rng(saved)); rng(obj.RNGState);
            index = obj.Count+1; r = obj.Request; p = r.Parameters; p.Time = obj.Times(index);
            helper = r.Waveform.HelperConfig;
            helper.PDSCHExtension.MaximumLDPCIterationCount = r.CommunicationSettings.LDPCIterations;
            nf = r.CommunicationSettings.NoiseFigure; if ~r.CommunicationSettings.NoiseEnabled, nf = -Inf; end
            if r.Waveform.Backend=="pre6g"
                helper.Parameters=p;
                [csi,trace]=isacTutorial.Models.Pre6GBackend.simulateFrame(obj.Scenario.Channel,helper, ...
                    r.Waveform.Settings.TxPowerDBm,nf,obj.Scenario.Targets,p.Time, ...
                    @(msg) sendProgress(struct('Phase',msg.Phase,'Fraction',0.8*msg.Fraction)));
            else
                [csi,trace] = isacTutorial.Shipped.simulateFrame(obj.Scenario.Channel,helper, ...
                r.Waveform.Settings.TxPowerDBm,nf,obj.Scenario.Targets,p.Time, ...
                @(msg) sendProgress(struct('Phase',msg.Phase,'Fraction',0.8*msg.Fraction)));
            end
            sendProgress(struct('Phase',"Range-AoA processing",'Fraction',0.9));
            if r.Waveform.Backend=="pre6g"
                nativeSettings=r.SensingSettings; nativeSettings.SCS=r.Waveform.Settings.SCS;
                [map,grids]=isacTutorial.Models.Pre6GBackend.map(csi,p,nativeSettings,trace.TxWeights);
            else
                nrSettings = r.SensingSettings; nrSettings.SCS = r.Waveform.Settings.SCS;
                [map,grids] = isacTutorial.Models.ShippedBackend.map(csi,p,nrSettings);
            end
            input = struct('Map',map,'RangeGrid',grids.RangeGrid,'AoAGrid',grids.AoAGrid, ...
                'RangeResolution',grids.RangeResolution,'NumRx',p.NumAntennas,'Parameters',p);
            d = isacTutorial.Models.DetectionModel.process(input,r.DetectionSettings,r.Revision,@(~) []);
            centers = d.ClusterCenters;
            data = isacTutorial.Shipped.helperFormatDetectionsForTracker(centers.',p.Time,obj.RangeResolution,obj.AngleResolution);
            [confirmed,~,all] = obj.Tracker(data);
            tracks = repmat(struct('ID',0,'State',zeros(4,1),'Confirmed',false),1,numel(all));
            confirmedIDs = [confirmed.TrackID];
            for n=1:numel(all)
                tracks(n).ID=all(n).TrackID; tracks(n).State=all(n).State;
                tracks(n).Confirmed=ismember(all(n).TrackID,confirmedIDs);
            end
            model = isacTutorial.Models.ScenarioModel; model.configure(p); truth = model.State; delete(model);
            f.Revision=r.Revision; f.Index=index; f.Time=p.Time; f.StartTime=p.Time; f.FrameDuration=0.01;
            f.TruthPositions=truth.Positions; f.TruthVelocities=truth.Velocities;
            f.TruthRangeAoA=[truth.SceneTable.ExcessRange_m truth.AoA];
            f.RangeAoAMap=map; f.RangeGrid=grids.RangeGrid; f.AoAGrid=grids.AoAGrid;
            f.ClusterCenters=centers; f.TrackingCenters=centers; f.DetectionValues=d.DetectionValues;
            f.TrackerOrigin = obj.TrackingGeometry.Origin;
            measured = isacTutorial.Shipped.helperGetCartesianMeasurement(centers.', ...
                obj.TrackingGeometry.TxPosition,obj.TrackingGeometry.RxPosition,obj.RxAxes);
            if ~isempty(measured), measured = measured+obj.TrackingGeometry.Origin; end
            if isempty(measured), f.MeasurementPositions=zeros(0,2); else, f.MeasurementPositions=measured(1:2,:).'; end
            f.Tracks=tracks;
            metrics=trace.SlotMetrics; f.PassedBlocks=nnz(metrics(:,2)); f.TotalBlocks=size(metrics,1);
            f.MeanEVM=mean(metrics(:,6)); f.CodedBER=mean(metrics(:,5));
            f.PayloadMbps=sum(metrics(:,4).*metrics(:,2))/0.01/1e6;
            f.NumDetections=size(d.DetectionValues,1); f.NumClusters=size(centers,1); f.NumTrackingMeasurements=size(centers,1);
            f.Slots=repmat(struct('Raw',[],'Equalized',[],'Reference',[]),1,f.TotalBlocks);
            for n=1:f.TotalBlocks
                slot=trace.Slots(n); rows=1:min(256,numel(slot.EqualizedSymbols));
                f.Slots(n).Raw=slot.RawSymbols(rows,:); f.Slots(n).Equalized=slot.EqualizedSymbols(rows);
                f.Slots(n).Reference=slot.ReferenceSymbols(rows);
            end
            f.Backend=r.Waveform.Backend;
            f.Note='Original channel and sensing processing; persistent 2D tracker uses the configured common UAV flight height as its coordinate origin.';
            obj.Count=index;
            if isempty(obj.Frames), obj.Frames=f; else, obj.Frames(end+1)=f; end
            obj.RNGState=rng; clear cleanup;
            sendProgress(struct('Phase',"Frame and tracker update complete",'Fraction',1));
        end

        function delete(obj)
            if ~isempty(obj.Scenario), release(obj.Scenario.Channel); end
        end
    end
end
