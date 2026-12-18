classdef ScenarioModel < handle
    %ScenarioModel - Geometry and channel configuration for tutorial step one

    properties (SetObservable, SetAccess = private)
        Parameters struct
        State struct
    end

    properties (Constant)
        Altitude = 10
    end

    properties (Access = private)
        Trajectories cell
        Paths cell
        ElementPattern double
    end

    methods
        function obj = ScenarioModel()
            obj.configure(obj.defaults());
        end

        function configure(obj, p)
            arguments
                obj
                p (1,1) struct
            end
            obj.validateParameters(p);
            rebuild = isempty(obj.Trajectories);
            if ~rebuild
                rebuild = ~isequal(rmfield(p,'Time'), ...
                    rmfield(obj.Parameters,'Time'));
            end
            if rebuild
                obj.Trajectories = cell(1,p.NumTargets);
                for k = 1:p.NumTargets
                    obj.Trajectories{k} = waypointTrajectory( ...
                        [p.TargetStarts(k,:);p.TargetEnds(k,:)],[0 p.Duration]);
                end
                times = linspace(0,p.Duration,81).';
                obj.Paths = cellfun(@(tr) lookupPose(tr,times), ...
                    obj.Trajectories,'UniformOutput',false);
                azimuth = -180:180;
                element = phased.IsotropicAntennaElement( ...
                    'BackBaffled',p.BackBaffled);
                response = element(p.CarrierGHz*1e9, ...
                    [azimuth; zeros(size(azimuth))]);
                obj.ElementPattern = abs(response(:)).^2;
            end
            obj.Parameters = p;
            obj.State = obj.evaluate(p);
        end

        function reset(obj)
            obj.configure(obj.defaults());
        end

        function scenario = exportScenario(obj)
            p = obj.Parameters;
            s = obj.State;
            channel = h38901ISACChannel;
            channel.SensingScenario = "ISAC-UAV";
            channel.SensingMode = "TRP-UE Bistatic";
            channel.CommunicationScenario = "UMi";
            frequency = p.CarrierGHz*1e9;
            wavelength = physconst('LightSpeed')/frequency;
            element = phased.IsotropicAntennaElement( ...
                'BackBaffled',p.BackBaffled);
            channel.STX.Position = s.TxPosition.';
            channel.STX.TransmitAntennaArray = phased.ULA( ...
                p.NumAntennas,wavelength/2,'Element',element);
            channel.STX.TransmitArrayOrientation = [p.TxBearing;0;0];
            channel.SRX.Position = s.RxPosition.';
            channel.SRX.ReceiveAntennaArray = phased.ULA( ...
                p.NumAntennas,wavelength/2,'Element',element);
            channel.SRX.ReceiveArrayOrientation = [p.RxBearing;0;0];
            channel.STs = repmat(channel.STs,1,p.NumTargets);
            channel.TargetChannel = p.NumTargets>0;
            for k = 1:p.NumTargets
                channel.STs(k).Position = s.Positions(k,:);
                channel.STs(k).Velocity = s.Velocities(k,:);
                channel.STs(k).Orientation = [0 0 0];
            end
            channel.CenterFrequency = frequency;
            channel.LOSProbability = 1;
            channel.TargetPowerOffset = 15;
            channel.Seed = 4;
            channel.InitialTime = p.Time;
            xy = [p.TxXY;p.RxXY;p.TargetStarts(:,1:2);p.TargetEnds(:,1:2)];
            lo = min(xy,[],1)-1;
            hi = max(xy,[],1)+1;
            channel.ScenarioExtents = [lo hi-lo];
            scenario.Channel = channel;
            scenario.Targets.Trajectories = obj.Trajectories;
            scenario.Parameters = p;
            scenario.State = s;
            heights = [p.TargetStarts(:,3);p.TargetEnds(:,3)];
            scenario.TrackingPlaneSupported = isempty(heights) || all(abs(heights-heights(1))<=1e-6);
            scenario.TrackerOrigin = []; scenario.TrackerTxPosition = []; scenario.TrackerRxPosition = [];
            if scenario.TrackingPlaneSupported
                geometry = isacTutorial.Models.TimelineModel.trackingGeometry(p);
                scenario.TrackerOrigin = geometry.Origin;
                scenario.TrackerTxPosition = geometry.TxPosition;
                scenario.TrackerRxPosition = geometry.RxPosition;
            end
            scenario.Note = "Geometry only: waveform generation and " + ...
                "independent Tx sounding are later tutorial steps.";
        end
    end

    methods (Static)
        function p = resolutionPreset(p,name)
            % Place static targets at prescribed excess ranges/local angles.
            baseline = norm([p.RxXY p.RxZ]-[p.TxXY p.TxZ]);
            switch string(name)
                case "Range"
                    ranges = [20;20+300*physconst('LightSpeed')/(p.CarrierGHz*1e9)];
                    angles = [10;10];
                case "Angle"
                    ranges = [20;20]; angles = [-6;6];
                case "Combined"
                    ranges = [20;23]; angles = [-3;3];
                otherwise
                    error('isacTutorial:ResolutionPreset','Unknown resolution preset.');
            end
            direction = [cosd(p.RxBearing+angles),sind(p.RxBearing+angles),zeros(2,1)];
            displacement = [p.RxXY p.RxZ]-[p.TxXY p.TxZ];
            total = baseline+ranges;
            denominator = 2*(total+direction*displacement.');
            assert(all(denominator>0),'isacTutorial:ResolutionGeometry', ...
                'These station positions cannot support the requested target geometry.');
            distance = (total.^2-baseline^2)./denominator;
            p.NumTargets = 2; p.Time = 0;
            p.TargetStarts = [p.RxXY p.RxZ]+distance.*direction;
            p.TargetEnds = p.TargetStarts;
        end

        function p = defaults()
            p = struct('TxXY',[0 0],'RxXY',[50 60],'TxZ',10,'RxZ',10, ...
                'NumTargets',1,'TargetStarts',[25 -5 10], ...
                'TargetEnds',[40 30 10], ...
                'Duration',4,'Time',0,'TxBearing',0,'RxBearing',270, ...
                'CarrierGHz',30,'NumAntennas',8,'BackBaffled',true);
        end

        function [starts,ends] = defaultTargetWaypoints(count)
            validateattributes(count,{'numeric'},{'scalar','integer','>=',0,'<=',3});
            starts = [25 -5;70 30]; ends = [40 30;80 10];
            for k = 3:count
                if k==3
                    starts(k,:) = [58 47]; ends(k,:) = [60 43];
                else
                    starts(k,:) = [15+15*mod(k-3,4),10+15*floor((k-3)/4)];
                    ends(k,:) = starts(k,:)+[8 12];
                end
            end
            starts = [starts(1:count,:) repmat(isacTutorial.Models.ScenarioModel.Altitude,count,1)];
            ends = [ends(1:count,:) repmat(isacTutorial.Models.ScenarioModel.Altitude,count,1)];
        end
    end

    methods (Access = private)
        function s = evaluate(obj,p)
            s.TxPosition = [p.TxXY p.TxZ];
            s.RxPosition = [p.RxXY p.RxZ];
            s.Positions = zeros(p.NumTargets,3);
            s.Velocities = zeros(p.NumTargets,3);
            for k = 1:p.NumTargets
                [s.Positions(k,:),~,s.Velocities(k,:)] = ...
                    lookupPose(obj.Trajectories{k},p.Time);
            end
            txVectors = s.Positions-s.TxPosition;
            rxVectors = s.Positions-s.RxPosition;
            txDistances = vecnorm(txVectors,2,2);
            rxDistances = vecnorm(rxVectors,2,2);
            s.Baseline = norm(s.TxPosition-s.RxPosition);
            totalPath = txDistances+rxDistances;
            excessRange = totalPath-s.Baseline;
            c = physconst('LightSpeed');
            s.Wavelength = c/(p.CarrierGHz*1e9);
            s.ArrayLength = (p.NumAntennas-1)*s.Wavelength/2;
            s.AoA = mod(atan2d(rxVectors(:,2),rxVectors(:,1)) ...
                -p.RxBearing+180,360)-180;
            s.Elevation = atan2d(rxVectors(:,3), ...
                hypot(rxVectors(:,1),rxVectors(:,2)));
            txUnit = txVectors./max(txDistances,eps);
            rxUnit = rxVectors./max(rxDistances,eps);
            s.PathRate = sum((txUnit+rxUnit).*s.Velocities,2);
            s.Doppler = -s.PathRate/s.Wavelength;
            s.Paths = obj.Paths;
            s.Parameters = p;
            s.ElementAzimuth = (-180:180).';
            s.ElementPower = obj.ElementPattern;
            targetNames = "UAV "+string((1:p.NumTargets).');
            s.SceneTable = table(targetNames, ...
                s.Positions(:,1),s.Positions(:,2),s.Positions(:,3), ...
                vecnorm(s.Velocities,2,2),excessRange,s.AoA,s.Elevation, ...
                'VariableNames',{'Target','X_m','Y_m','Z_m', ...
                'Speed_mps','ExcessRange_m','AoA_deg','Elevation_deg'});
            s.PathTable = table(targetNames, ...
                txDistances,rxDistances,totalPath,totalPath/c*1e9, ...
                s.PathRate,s.Doppler, ...
                'VariableNames',{'Target','TxLeg_m','RxLeg_m', ...
                'TotalPath_m','Delay_ns','PathRate_mps','Doppler_Hz'});
        end
    end

    methods (Static, Access = private)
        function validateParameters(p)
            names = {'TxXY','RxXY'};
            for k = 1:numel(names)
                validateattributes(p.(names{k}),{'numeric'}, ...
                    {'real','finite','size',[1 2]},mfilename,names{k});
            end
            validateattributes(p.NumTargets,{'numeric'}, ...
                {'scalar','integer','>=',0,'<=',3});
            validateattributes(p.TxZ,{'numeric'},{'scalar','real','finite'});
            validateattributes(p.RxZ,{'numeric'},{'scalar','real','finite'});
            validateattributes(p.TargetStarts,{'numeric'}, ...
                {'real','finite','size',[p.NumTargets 3]});
            validateattributes(p.TargetEnds,{'numeric'}, ...
                {'real','finite','size',[p.NumTargets 3]});
            validateattributes(p.Duration,{'numeric'}, ...
                {'scalar','real','finite','>=',1,'<=',10});
            validateattributes(p.Time,{'numeric'}, ...
                {'scalar','real','finite','>=',0,'<=',p.Duration});
            validateattributes(p.CarrierGHz,{'numeric'}, ...
                {'scalar','real','finite','>=',1,'<=',100});
            validateattributes(p.NumAntennas,{'numeric'}, ...
                {'scalar','integer','>=',2,'<=',32});
            validateattributes(p.TxBearing,{'numeric'}, ...
                {'scalar','real','finite','>=',0,'<=',360});
            validateattributes(p.RxBearing,{'numeric'}, ...
                {'scalar','real','finite','>=',0,'<=',360});
            validateattributes(p.BackBaffled,{'logical'},{'scalar'});
            assert(norm(p.TxXY-p.RxXY)>1e-6, ...
                'isacTutorial:CoincidentStations', ...
                'Place Tx and Rx at different horizontal positions.');
        end
    end
end
