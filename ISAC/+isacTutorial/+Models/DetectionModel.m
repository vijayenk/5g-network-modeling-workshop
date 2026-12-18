classdef DetectionModel
    %DetectionModel - CFAR cells, DBSCAN labels, and cluster representatives

    methods (Static)
        function s = defaults()
            s = struct('Method',"CA",'ThresholdMode',"Auto", ...
                'ThresholdFactor',1.5,'ProbabilityFalseAlarm',1e-3, ...
                'AutomaticGuards',true,'GuardRange',5,'GuardAngle',6, ...
                'TrainingRange',4,'TrainingAngle',6,'OSRankFraction',0.75, ...
                'NonnegativeOnly',false,'EpsilonRange',10,'EpsilonAngle',10,'MinPoints',3);
        end

        function validate(s)
            assert(ismember(s.Method,["CA","GOCA","SOCA","OS"]), ...
                'isacTutorial:CFARMethod','Choose a supported CFAR method.');
            assert(ismember(s.ThresholdMode,["Custom","Auto"]), ...
                'isacTutorial:CFARThreshold','Choose Custom or Auto.');
            validateattributes(s.ThresholdFactor,{'numeric'},{'scalar','real','finite','>=',0.1,'<=',100});
            validateattributes(s.ProbabilityFalseAlarm,{'numeric'},{'scalar','real','finite','>=',1e-8,'<=',0.5});
            validateattributes(s.AutomaticGuards,{'logical'},{'scalar'});
            validateattributes(s.NonnegativeOnly,{'logical'},{'scalar'});
            for name = {'GuardRange','GuardAngle'}
                validateattributes(s.(name{1}),{'numeric'},{'scalar','integer','>=',0,'<=',20});
            end
            for name = {'TrainingRange','TrainingAngle'}
                validateattributes(s.(name{1}),{'numeric'},{'scalar','integer','>=',1,'<=',20});
            end
            validateattributes(s.OSRankFraction,{'numeric'},{'scalar','finite','>',0,'<=',1});
            validateattributes(s.EpsilonRange,{'numeric'},{'scalar','finite','>',0,'<=',100});
            validateattributes(s.EpsilonAngle,{'numeric'},{'scalar','finite','>',0,'<=',90});
            validateattributes(s.MinPoints,{'numeric'},{'scalar','integer','>=',1,'<=',100});
        end

        function r = process(input,settings,revision,sendProgress)
            isacTutorial.Models.DetectionModel.validate(settings);
            map = double(input.Map);
            rangeGrid = input.RangeGrid; angleGrid = input.AoAGrid;
            guard = [settings.GuardRange settings.GuardAngle];
            beamwidth = ap2beamwidth((input.NumRx-1)/2,1);
            if settings.AutomaticGuards
                guard = [ceil(input.RangeResolution/diff(rangeGrid(1:2)))+1, ...
                    ceil(beamwidth/diff(angleGrid(1:2)))+1];
            end
            training = [settings.TrainingRange settings.TrainingAngle];
            offset = guard+training;
            nTraining = prod(2*offset+1)-prod(2*guard+1);
            rows = offset(1)+1:size(map,1)-offset(1);
            cols = offset(2)+1:size(map,2)-offset(2);
            if settings.NonnegativeOnly
                rows = rows(rangeGrid(rows)>=0);
            end
            assert(~isempty(rows) && ~isempty(cols),'isacTutorial:CFARWindowTooLarge', ...
                'No valid cells under test. Reduce guard/training bands or increase the Step 7 grid extent/count.');
            [rr,cc] = meshgrid(rows,cols);
            cuts = [rr(:).';cc(:).'];
            detector = phased.CFARDetector2D('Method',char(settings.Method), ...
                'GuardBandSize',guard,'TrainingBandSize',training, ...
                'ThresholdFactor',char(settings.ThresholdMode), ...
                'OutputFormat','CUT result','ThresholdOutputPort',true,'NoisePowerOutputPort',true);
            if settings.ThresholdMode=="Custom"
                detector.CustomThresholdFactor = settings.ThresholdFactor;
            else
                detector.ProbabilityFalseAlarm = settings.ProbabilityFalseAlarm;
            end
            if settings.Method=="OS"
                detector.Rank = max(1,ceil(settings.OSRankFraction*nTraining));
            end
            sendProgress(struct('Phase',"Testing valid range-AoA cells",'Fraction',0.2));
            [hits,threshold,noise] = detector(map,cuts);
            linear = sub2ind(size(map),cuts(1,:),cuts(2,:));
            tested = false(size(map)); tested(linear) = true;
            detectionMap = false(size(map)); detectionMap(linear) = hits;
            thresholdMap = nan(size(map)); thresholdMap(linear) = threshold;
            noiseMap = nan(size(map)); noiseMap(linear) = noise;
            detectionIndices = cuts(:,hits);
            features = [rangeGrid(detectionIndices(1,:)).',angleGrid(detectionIndices(2,:)).'];
            strengths = map(linear(hits)); strengths = strengths(:);
            sendProgress(struct('Phase',"Clustering detected range/angle values",'Fraction',0.55));
            labels = zeros(0,1); primaryLabels = zeros(0,1); counts = zeros(0,1); core = false(0,1);
            if ~isempty(features)
                epsilon = [settings.EpsilonRange settings.EpsilonAngle];
                if settings.EpsilonRange==settings.EpsilonAngle, epsilon=settings.EpsilonRange; end
                clusterer = clusterDBSCAN('Epsilon',epsilon, ...
                    'MinNumPoints',settings.MinPoints);
                [primaryLabels,alternativeIDs] = clusterer(features);
                labels = alternativeIDs(:);
                counts = zeros(size(labels));
                for n = 1:size(features,1)
                    delta = (features-features(n,:))./[settings.EpsilonRange settings.EpsilonAngle];
                    counts(n) = nnz(sum(delta.^2,2)<=1+1e-12);
                end
                core = counts>=settings.MinPoints;
            end
            ids = unique(labels);
            centers = zeros(numel(ids),2); sizes = zeros(numel(ids),1);
            for n = 1:numel(ids)
                members = labels==ids(n);
                values = features(members,:).';
                centers(n,:) = mean(values,2).';
                sizes(n) = nnz(members);
            end
            types = repmat("Border",numel(labels),1);
            types(core) = "Core"; types(primaryLabels<=0) = "Noise";
            r.Input = input; r.Settings = settings; r.Revision = revision;
            r.Map = map; r.Guards = guard; r.Training = training; r.Offset = offset;
            r.NumTraining = nTraining; r.Beamwidth = beamwidth;
            r.CUTIndices = cuts; r.CUTResults = hits;
            r.TestedMap = tested; r.DetectionMap = detectionMap;
            r.ThresholdMap = thresholdMap; r.NoiseMap = noiseMap;
            r.DetectionIndices = detectionIndices; r.DetectionValues = features;
            r.Strengths = strengths; r.ClusterLabels = labels;
            r.PrimaryLabels = primaryLabels;
            r.NeighborCounts = counts; r.CorePoints = core; r.PointTypes = types;
            r.ClusterCenters = centers;
            r.DetectionTable = table((1:numel(labels)).',features(:,1),features(:,2),strengths, ...
                labels,counts,types,'VariableNames',{'Detection','Range_m','AoA_deg','MapAmplitude', ...
                'ClusterID','NeighborhoodCount','PointType'});
            r.ClusterTable = table(ids,centers(:,1),centers(:,2),sizes, ...
                'VariableNames',{'ClusterID','MeanRange_m','MeanAoA_deg','Points'});
            r.Note = 'CFAR operates on integrated amplitude. Auto Pfa is nominal; Custom factor requires empirical tuning. Centers use the original alternative cluster IDs.';
            sendProgress(struct('Phase',"CFAR and DBSCAN ready",'Fraction',1));
        end

        function w = window(r,selectedRange,selectedAngle)
            [~,ri] = min(abs(r.Input.RangeGrid-selectedRange));
            [~,ai] = min(abs(r.Input.AoAGrid-selectedAngle));
            validRows = unique(r.CUTIndices(1,:)); validCols = unique(r.CUTIndices(2,:));
            [~,nearest] = min(abs(validRows-ri)); ri = validRows(nearest);
            [~,nearest] = min(abs(validCols-ai)); ai = validCols(nearest);
            rows = ri+(-r.Offset(1):r.Offset(1));
            cols = ai+(-r.Offset(2):r.Offset(2));
            [dr,dc] = ndgrid(-r.Offset(1):r.Offset(1),-r.Offset(2):r.Offset(2));
            guard = abs(dr)<=r.Guards(1) & abs(dc)<=r.Guards(2);
            mask = ones(size(dr)); mask(guard) = 2; mask(dr==0 & dc==0) = 3;
            data = r.Map(rows,cols);
            w.Rows = rows; w.Columns = cols; w.Mask = mask; w.Data = data;
            w.Range = r.Input.RangeGrid(ri); w.Angle = r.Input.AoAGrid(ai);
            w.Indices = [ri ai]; w.Value = r.Map(ri,ai);
            w.Threshold = r.ThresholdMap(ri,ai); w.Noise = r.NoiseMap(ri,ai);
            w.TrainingMean = mean(data(~guard)); w.Detected = r.DetectionMap(ri,ai);
        end
    end
end
