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

                sendProgress(struct('Phase',"Original example sensing operations",'Fraction',0.2));
                [map,grids]=isacTutorial.Models.ShippedBackend.map(csi,parameters, ...
                    struct('SCS',waveform.HelperConfig.Carrier.SubcarrierSpacing));
                result=grids; result.Backend="shipped"; result.Settings=settings;
                result.Signature=signature; result.Revision=revision; result.Parameters=parameters;
                result.InputCSI=csi; result.RangeAoAMap=map;
                result.TxWeights=waveform.PrecodingMatrix(:,1);
                result.InputEnergy=sum(abs(csi).^2,'all'); result.FilteredEnergy=sum(abs(result.FilteredCSI).^2,'all');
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
                sendProgress(struct('Phase',"Original sensing map ready",'Fraction',1));
        end

        function s = slice(r,selection)
            s=isacTutorial.Models.ShippedBackend.slice(r,selection);
        end
    end
end