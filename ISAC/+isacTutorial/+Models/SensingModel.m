classdef SensingModel
    %SensingModel - ISAC processing for NR and pre-6G channel estimates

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

                sendProgress(struct('Phase',"Processing delay and spatial patterns",'Fraction',0.2));
                native=isfield(waveform,'Backend') && waveform.Backend=="pre6g";
                if native
                    nativeSettings=settings; nativeSettings.SCS=waveform.HelperConfig.Carrier.SubcarrierSpacing;
                    weights=waveform.PrecodingMatrix(:,1);
                    if isfield(waveform,'TxWeightsPerSymbol'), weights=waveform.TxWeightsPerSymbol; end
                    [map,grids]=isacTutorial.Models.Pre6GBackend.map(csi,parameters, ...
                        nativeSettings,weights);
                else
                    nrSettings = settings; nrSettings.SCS = waveform.HelperConfig.Carrier.SubcarrierSpacing;
                    [map,grids]=isacTutorial.Models.ShippedBackend.map(csi,parameters,nrSettings);
                end
                result=grids; result.Backend="shipped"; result.Settings=settings;
                if native, result.Backend="pre6g"; end
                result.Signature=signature; result.Revision=revision; result.Parameters=parameters;
                result.InputCSI=csi; result.RangeAoAMap=map;
                result.TxWeights=waveform.PrecodingMatrix(:,1);
                if native
                    result.TxWeights=weights;
                    if size(weights,2)==1, result.TxWeights=repmat(weights,1,grids.Dimensions(2)); end
                end
                result.InputEnergy=sum(abs(csi).^2,'all'); result.FilteredEnergy=sum(abs(result.FilteredCSI).^2,'all');
                if native, result.InputEnergy=grids.InputEnergy; result.FilteredEnergy=grids.FilteredEnergy; end
                d=result.Dimensions;
                stages=["Original Tx-index CSI";"Background suppression";"AoD";"Range";"AoA";"Energy integration"];
                sizes=string({sprintf('%d x %d x %d x %d',d(1),d(2),d(3),d(4)); ...
                    sprintf('%d x %d x %d x %d',d(1),d(2),d(3),d(4)); ...
                    sprintf('%d x %d x %d x %d',d(5),d(1),d(3),d(2)); ...
                    sprintf('%d x %d x %d x %d',d(6),d(3),d(5),d(2)); ...
                    sprintf('%d x %d x %d x %d',d(7),d(6),d(5),d(2));sprintf('%d x %d',d(6),d(7))});
                orders=["Subcarrier, symbol, Rx, Tx";"Subcarrier, symbol, Rx, Tx"; ...
                    "AoD, subcarrier, Rx, symbol";"Range, Rx, AoD, symbol";"AoA, range, AoD, symbol";"Range, AoA"];
                result.StageSummary=table(stages,sizes,orders,'VariableNames',{'Stage','ConceptualSize','DimensionOrder'});
                result.Note='Map uses original full-cube operations; diagnostic slices are computed on demand.';
                if native
                    result.StageSummary.Stage(1)="Effective port CSI (Tx projection on demand)";
                    result.StageSummary.ConceptualSize(1)=string(sprintf('%d x %d x %d x 1',d(1),d(2),d(3)));
                    result.StageSummary.DimensionOrder(1)="Subcarrier, symbol, Rx, port";
                    result.StageSummary.Stage(2)="Background suppression after Tx projection";
                    result.Note='Per-symbol Tx projection and DC suppression are factored analytically; range/AoA processing runs in symbol batches.';
                end
                sendProgress(struct('Phase',"Sensing map ready",'Fraction',1));
        end

        function s = slice(r,selection)
            if r.Backend=="pre6g", s=isacTutorial.Models.Pre6GBackend.slice(r,selection);
            else, s=isacTutorial.Models.ShippedBackend.slice(r,selection); end
        end
    end
end
