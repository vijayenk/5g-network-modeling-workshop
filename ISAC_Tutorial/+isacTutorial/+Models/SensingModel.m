classdef SensingModel
    %SensingModel - Factored sensing processing for single-port NR CSI

    methods (Static)
        function s = defaults()
            s = struct('SuppressBackground',true,'UseAoD',true, ...
                'MinimumRange',-20,'MaximumRange',100,'RangeOversampling',4, ...
                'NumAoD',0,'NumAoA',0);
        end

        function validate(s)
            validateattributes(s.SuppressBackground,{'logical'},{'scalar'});
            validateattributes(s.UseAoD,{'logical'},{'scalar'});
            validateattributes(s.MinimumRange,{'numeric'},{'scalar','finite','>=',-50,'<=',0});
            validateattributes(s.MaximumRange,{'numeric'},{'scalar','finite','>=',10,'<=',200});
            validateattributes(s.RangeOversampling,{'numeric'},{'scalar','integer','>=',1,'<=',8});
            assert(ismember(s.NumAoD,[0 13 25 51 101]) && ...
                ismember(s.NumAoA,[0 13 25 51 101]), ...
                'isacTutorial:SensingAngles','Choose a supported angular grid count.');
        end

        function result = process(csi,parameters,waveform,settings,signature,revision,sendProgress)
            isacTutorial.Models.SensingModel.validate(settings);
            K = size(csi,1); N = size(csi,2); R = size(csi,3);
            T = size(waveform.PrecodingMatrix,1);
            fc = parameters.CarrierGHz*1e9;
            speed = physconst('LightSpeed');
            baseline = norm(parameters.TxXY-parameters.RxXY);
            scs = waveform.HelperConfig.Carrier.SubcarrierSpacing*1e3;
            resolution = speed/(K*scs);
            rangeGrid = settings.MinimumRange:resolution/settings.RangeOversampling:settings.MaximumRange;
            M = numel(rangeGrid);
            A = settings.NumAoD; Q = settings.NumAoA;
            if A==0, A = ceil(2*pi*T); end
            if Q==0, Q = ceil(2*pi*R); end
            if ~settings.UseAoD, A = 1; end
            assert(8*Q*M*N < 256*1024^2,'isacTutorial:SensingGridMemory', ...
                'This grid exceeds the tutorial storage limit. Reduce range oversampling or the AoA count.');
            sendProgress(struct('Phase',"Suppressing constant slow-time component",'Fraction',0.1));
            input = single(csi);
            removedMean = mean(input,2);
            filtered = input;
            if settings.SuppressBackground
                % Exactly equivalent to fft(...,[],2), zero first bin,
                % ifft(...,[],2), up to floating-point rounding.
                filtered = input-removedMean;
            end
            element = phased.IsotropicAntennaElement('BackBaffled',parameters.BackBaffled);
            txArray = phased.ULA(T,speed/fc/2,'Element',element);
            rxArray = phased.ULA(R,speed/fc/2,'Element',element);
            aodGrid = linspace(-90,90,A);
            if ~settings.UseAoD, aodGrid = 0; end
            aoaGrid = linspace(-90,90,Q);
            txSteering = phased.SteeringVector('SensorArray',txArray);
            rxSteering = phased.SteeringVector('SensorArray',rxArray);
            txsv = single(txSteering(fc,[aodGrid;zeros(1,A)]));
            rxsv = single(rxSteering(fc,[aoaGrid;zeros(1,Q)]));
            w = single(waveform.PrecodingMatrix(:,1));
            gain = txsv'*conj(w);
            if ~settings.UseAoD
                aodGrid = 0; gain = single(1);
            end
            sendProgress(struct('Phase',"Combining projected Tx patterns and compensating delay",'Fraction',0.3));
            bins = (rangeGrid+baseline)/resolution;
            k = (0:K-1).';
            rngsv = single(exp(2*pi*1i*k*bins/K)/K);
            rangeCSI = reshape(rngsv.'*reshape(filtered,K,[]),M,N,R);
            rangeCSI = permute(rangeCSI,[1 3 2]); % range, Rx, symbol
            sendProgress(struct('Phase',"Scanning arrival angles",'Fraction',0.6));
            rxFirst = permute(rangeCSI,[2 1 3]);
            aoaCSI = reshape(rxsv'*reshape(rxFirst,R,[]),Q,M,N);
            sendProgress(struct('Phase',"Integrating energy across symbols and AoDs",'Fraction',0.85));
            map = sqrt(sum(abs(aoaCSI).^2,3)*sum(abs(gain).^2)).';
            result.Settings = settings;
            result.Signature = signature;
            result.Revision = revision;
            result.Parameters = parameters;
            result.InputCSI = input;
            result.FilteredCSI = filtered;
            result.RemovedMean = removedMean;
            result.TxWeights = w;
            result.AoDGain = gain;
            result.TxSV = txsv;
            result.RxSV = rxsv;
            result.RangeSV = rngsv;
            result.RangeCSI = rangeCSI;
            result.AoACSI = aoaCSI;
            result.RangeAoAMap = map;
            result.RangeGrid = rangeGrid;
            result.AoDGrid = aodGrid;
            result.AoAGrid = aoaGrid;
            result.RangeFFTBins = bins;
            result.Baseline = baseline;
            result.RangeResolution = resolution;
            result.SubcarrierSpacing = scs;
            result.Dimensions = [K N R T A M Q];
            result.InputEnergy = sum(abs(input).^2,'all');
            result.FilteredEnergy = sum(abs(filtered).^2,'all');
            stages = ["Measured effective CSI";"Projected Tx CSI";"Background suppression"; ...
                "AoD";"Range";"AoA";"Energy integration"];
            dimensions = string({sprintf('%d x %d x %d x 1',K,N,R); ...
                sprintf('%d x %d x %d x %d',K,N,R,T); ...
                sprintf('%d x %d x %d x %d',K,N,R,T); ...
                sprintf('%d x %d x %d x %d',A,K,R,N); ...
                sprintf('%d x %d x %d x %d',M,R,A,N); ...
                sprintf('%d x %d x %d x %d',Q,M,A,N);sprintf('%d x %d',M,Q)});
            meanings = ["Subcarrier, symbol, Rx, port";"Subcarrier, symbol, Rx, projected Tx"; ...
                "Subcarrier, symbol, Rx, projected Tx";"AoD, subcarrier, Rx, symbol"; ...
                "Range, Rx, AoD, symbol";"AoA, range, AoD, symbol";"Range, AoA"];
            result.StageSummary = table(stages,dimensions,meanings, ...
                'VariableNames',{'Stage','ConceptualSize','DimensionOrder'});
            result.Note = 'AoD-expanded arrays are retained exactly in factored form because Tx channels are projected from one pilot port.';
            sendProgress(struct('Phase',"Sensing stages ready",'Fraction',1));
        end

        function s = slice(r,selection)
            dims = r.Dimensions;
            K = dims(1); N = dims(2); R = dims(3); T = dims(4);
            sym = selection.Symbol+1; rx = selection.Rx;
            assert(sym>=1 && sym<=N && rx>=1 && rx<=R,'isacTutorial:SensingIndex','Choose valid symbol and Rx indices.');
            [~,aod] = min(abs(r.AoDGrid-selection.AoD));
            [~,aoa] = min(abs(r.AoAGrid-selection.AoA));
            [~,range] = min(abs(r.RangeGrid-selection.Range));
            symbols = 1:N;
            if ~selection.FullFrame
                symbols = floor((sym-1)/14)*14+(1:14);
            end
            gain = r.AoDGain(aod);
            s.SelectedIndices = [aod aoa range];
            s.SelectedValues = [r.AoDGrid(aod) r.AoAGrid(aoa) r.RangeGrid(range)];
            s.Fixed = '';
            switch selection.Stage
                case 'Background suppression'
                    s.Matrix = r.FilteredCSI(:,symbols,rx)*conj(r.TxWeights(1));
                    s.Before = r.InputCSI(:,symbols,rx)*conj(r.TxWeights(1));
                    s.X = symbols-1; s.Y = 0:K-1;
                    s.XLabel = 'Frame symbol (zero-based)'; s.YLabel = 'Subcarrier (zero-based)';
                    s.Fixed = sprintf('Rx %d, projected Tx index 1',rx);
                case 'AoD'
                    s.Matrix = r.AoDGain*reshape(r.FilteredCSI(:,sym,rx),1,K);
                    s.X = 0:K-1; s.Y = r.AoDGrid;
                    s.XLabel = 'Subcarrier (zero-based)'; s.YLabel = 'Candidate local AoD (degrees)';
                    s.Fixed = sprintf('Rx %d, symbol %d; projected Tx scan',rx,sym-1);
                    if selection.Weights
                        s.Matrix = r.TxSV; s.X = r.AoDGrid; s.Y = 1:T;
                        s.XLabel = 'Candidate local AoD (degrees)'; s.YLabel = 'Tx antenna index (one-based)';
                    end
                case 'Range'
                    s.Matrix = r.RangeCSI(:,:,sym)*gain;
                    s.X = 1:R; s.Y = r.RangeGrid;
                    s.XLabel = 'Rx antenna (one-based)'; s.YLabel = 'Candidate bistatic excess range (m)';
                    s.Fixed = sprintf('AoD %.2f degrees, symbol %d',r.AoDGrid(aod),sym-1);
                    if selection.Weights
                        s.Matrix = r.RangeSV; s.X = r.RangeGrid; s.Y = 0:K-1;
                        s.XLabel = 'Candidate bistatic excess range (m)'; s.YLabel = 'Subcarrier (zero-based)';
                    end
                case 'AoA'
                    s.Matrix = r.AoACSI(:,:,sym)*gain;
                    s.X = r.RangeGrid; s.Y = r.AoAGrid;
                    s.XLabel = 'Candidate bistatic excess range (m)'; s.YLabel = 'Candidate local AoA (degrees)';
                    s.Fixed = sprintf('AoD %.2f degrees, symbol %d',r.AoDGrid(aod),sym-1);
                    if selection.Weights
                        s.Matrix = r.RxSV; s.X = r.AoAGrid; s.Y = 1:R;
                        s.XLabel = 'Candidate local AoA (degrees)'; s.YLabel = 'Rx antenna index (one-based)';
                    end
                case 'Energy integration'
                    s.Matrix = r.RangeAoAMap;
                    s.X = r.AoAGrid; s.Y = r.RangeGrid;
                    s.XLabel = 'Candidate local AoA (degrees)'; s.YLabel = 'Bistatic excess range (m)';
                    s.Contributions = r.AoDGain*reshape(r.AoACSI(aoa,range,symbols),1,[]);
                    s.ContributionSymbols = symbols-1;
                    s.Fixed = sprintf('Integrated %d AoDs x %d symbols; selected cell %.2f m, %.2f degrees',dims(5),N,r.RangeGrid(range),r.AoAGrid(aoa));
            end
            if selection.Weights && ismember(selection.Stage,{'AoD','Range','AoA'})
                s.Fixed = 'Predetermined steering weights; each column is a candidate pattern';
            end
            s.Shape = size(s.Matrix);
            rows = 1:min(8,size(s.Matrix,1)); cols = 1:min(8,size(s.Matrix,2));
            z = s.Matrix(rows,cols);
            s.Table = reshape(cellstr(compose('%+.4g%+.4gi',real(z(:)),imag(z(:)))),size(z));
            s.TableRows = cellstr(compose('%.3g',s.Y(rows).'));
            s.TableColumns = cellstr(compose('%.3g',s.X(cols).'));
        end
    end
end
