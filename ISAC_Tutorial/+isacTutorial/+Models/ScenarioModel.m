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
                altitude = obj.Altitude;
                obj.Trajectories = {
                    waypointTrajectory([p.Target1Start altitude; ...
                        p.Target1End altitude],[0 p.Duration]), ...
                    waypointTrajectory([p.Target2Start altitude; ...
                        p.Target2End altitude],[0 p.Duration])};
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
            channel.SensingMode = "TRP-TRP Bistatic";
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
            channel.STs = repmat(channel.STs,1,2);
            for k = 1:2
                channel.STs(k).Position = s.Positions(k,:);
                channel.STs(k).Velocity = s.Velocities(k,:);
                channel.STs(k).Orientation = [0 0 0];
            end
            channel.CenterFrequency = frequency;
            channel.LOSProbability = 1;
            channel.TargetPowerOffset = 15;
            channel.Seed = 4;
            channel.InitialTime = p.Time;
            xy = [p.TxXY;p.RxXY;p.Target1Start;p.Target1End; ...
                p.Target2Start;p.Target2End];
            lo = min(xy,[],1)-1;
            hi = max(xy,[],1)+1;
            channel.ScenarioExtents = [lo hi-lo];
            scenario.Channel = channel;
            scenario.Targets.Trajectories = obj.Trajectories;
            scenario.Parameters = p;
            scenario.State = s;
            scenario.TrackerOrigin = [0;0;obj.Altitude];
            scenario.TrackerTxPosition = s.TxPosition.'-scenario.TrackerOrigin;
            scenario.TrackerRxPosition = s.RxPosition.'-scenario.TrackerOrigin;
            scenario.Note = "Geometry only: waveform generation and " + ...
                "independent Tx sounding are later tutorial steps.";
        end
    end

    methods (Static)
        function p = defaults()
            p = struct('TxXY',[0 0],'RxXY',[50 60], ...
                'Target1Start',[25 -5],'Target1End',[40 30], ...
                'Target2Start',[70 30],'Target2End',[80 10], ...
                'Duration',4,'Time',0,'TxBearing',0,'RxBearing',270, ...
                'CarrierGHz',30,'NumAntennas',8,'BackBaffled',true);
        end
    end

    methods (Access = private)
        function s = evaluate(obj,p)
            s.TxPosition = [p.TxXY obj.Altitude];
            s.RxPosition = [p.RxXY obj.Altitude];
            s.Positions = zeros(2,3);
            s.Velocities = zeros(2,3);
            for k = 1:2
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
            s.SceneTable = table(["UAV 1";"UAV 2"], ...
                s.Positions(:,1),s.Positions(:,2),s.Positions(:,3), ...
                vecnorm(s.Velocities,2,2),excessRange,s.AoA,s.Elevation, ...
                'VariableNames',{'Target','X_m','Y_m','Z_m', ...
                'Speed_mps','ExcessRange_m','AoA_deg','Elevation_deg'});
            s.PathTable = table(["UAV 1";"UAV 2"], ...
                txDistances,rxDistances,totalPath,totalPath/c*1e9, ...
                s.PathRate,s.Doppler, ...
                'VariableNames',{'Target','TxLeg_m','RxLeg_m', ...
                'TotalPath_m','Delay_ns','PathRate_mps','Doppler_Hz'});
        end
    end

    methods (Static, Access = private)
        function validateParameters(p)
            names = {'TxXY','RxXY','Target1Start','Target1End', ...
                'Target2Start','Target2End'};
            for k = 1:numel(names)
                validateattributes(p.(names{k}),{'numeric'}, ...
                    {'real','finite','size',[1 2]},mfilename,names{k});
            end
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
