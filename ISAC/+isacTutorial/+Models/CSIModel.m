classdef CSIModel
    %CSIModel - Two-dimensional views of measured and projected CSI

    methods (Static)
        function s = slice(result,waveform,selection)
            cube = result.(selection.Source);
            K = size(cube,1); N = size(cube,2); R = size(cube,3);
            w = waveform.PrecodingMatrix(:,1);
            projected = selection.ProjectTx;
            original = projected && isfield(result,'OriginalCSI');
            if isfield(result,'TxWeightsPerSymbol'), w=result.TxWeightsPerSymbol(:,selection.Symbol+1); end
            if original
                fullCube=result.OriginalCSI;
                cube=fullCube(:,:,:,selection.Tx);
            end
            sc = selection.Subcarrier+1;
            sym = selection.Symbol+1;
            rx = selection.Rx;
            tx = selection.Tx;
            assert(sc>=1 && sc<=K && sym>=1 && sym<=N ...
                && rx>=1 && rx<=R && tx>=1 && tx<=numel(w), ...
                'isacTutorial:CSIIndex','Choose indices within the CSI dimensions.');
            if selection.FrameScope
                symbols = 1:N;
            else
                slot = floor(selection.Symbol/14);
                symbols = slot*14+(1:min(14,N-slot*14));
            end
            multiplier = 1;
            if projected && ~original
                multiplier = conj(w(tx));
            end
            s.Dimensions = [K N R 1];
            s.Symbols = symbols-1;
            s.Sample = cube(sc,sym,rx)*multiplier;
            s.EffectiveSample = cube(sc,sym,rx);
            s.Weight = w(tx);
            if projected
                s.Dimensions(4) = numel(w);
            end
            switch selection.View
                case 'Rx by Tx indices'
                    h = reshape(cube(sc,sym,:),R,1);
                    if original
                        s.Matrix=reshape(fullCube(sc,sym,:,:),R,numel(w)); s.X=1:numel(w);
                        s.XLabel='Original helper Tx index (one-based)';
                    elseif projected
                        s.Matrix = h*w';
                        s.X = 1:numel(w);
                        s.XLabel = 'Projected Tx index (one-based)';
                    else
                        s.Matrix = h;
                        s.X = 1;
                        s.XLabel = 'Effective pilot port (one column)';
                    end
                    s.Y = 1:R;
                    s.YLabel = 'Rx antenna (one-based)';
                    s.Fixed = sprintf('Subcarrier %d, frame symbol %d',sc-1,sym-1);
                case 'Subcarrier by symbol'
                    s.Matrix = cube(:,symbols,rx)*multiplier;
                    s.X = symbols-1; s.Y = 0:K-1;
                    s.XLabel = 'Frame OFDM symbol (zero-based)';
                    s.YLabel = 'Subcarrier (zero-based)';
                    s.Fixed = sprintf('Rx antenna %d',rx);
                case 'Subcarrier by Rx'
                    s.Matrix = reshape(cube(:,sym,:),K,R)*multiplier;
                    s.X = 1:R; s.Y = 0:K-1;
                    s.XLabel = 'Rx antenna (one-based)';
                    s.YLabel = 'Subcarrier (zero-based)';
                    s.Fixed = sprintf('Frame symbol %d',sym-1);
                case 'Rx by symbol'
                    s.Matrix = reshape(cube(sc,symbols,:),numel(symbols),R).'*multiplier;
                    s.X = symbols-1; s.Y = 1:R;
                    s.XLabel = 'Frame OFDM symbol (zero-based)';
                    s.YLabel = 'Rx antenna (one-based)';
                    s.Fixed = sprintf('Subcarrier %d',sc-1);
                case 'Frequency and time phase'
                    s.Matrix = cube(:,symbols,rx)*multiplier;
                    s.FrequencyTrace = cube(:,sym,rx)*multiplier;
                    s.TimeTrace = reshape(cube(sc,symbols,rx),1,[])*multiplier;
                    lengths = waveform.FrameSymbolLengths;
                    starts = [0 cumsum(double(lengths(1:end-1)))];
                    s.Times = starts(symbols)/result.SampleRate;
                    s.Fixed = sprintf('Rx %d, subcarrier %d, symbol %d',rx,sc-1,sym-1);
                    carrier = waveform.HelperConfig.Carrier;
                    pdsch = waveform.HelperConfig.PDSCH;
                    if isfield(waveform.HelperConfig,'ReferenceIndices')
                        pilotIndices=waveform.HelperConfig.ReferenceIndices;
                    else
                        pilotIndices = nrPDSCHDMRSIndices(carrier,pdsch);
                    end
                    mask = false(K,14);
                    mask(pilotIndices) = true;
                    s.FrequencyPilots = mask(:,mod(sym-1,14)+1);
                    s.TimePilots = mask(sc,mod(symbols-1,14)+1);
                    s.X = symbols-1; s.Y = 0:K-1;
                    s.XLabel = 'Frame OFDM symbol (zero-based)';
                    s.YLabel = 'Subcarrier (zero-based)';
            end
            if projected && ~strcmp(selection.View,'Rx by Tx indices')
                s.Fixed = sprintf('%s, projected Tx index %d',s.Fixed,tx);
            end
            s.Shape = size(s.Matrix);
            % The table previews a small portion of the actual displayed
            % slice, not a resampled or averaged version of that slice.
            rowIdx = 1:min(8,size(s.Matrix,1));
            colIdx = 1:min(8,size(s.Matrix,2));
            z = s.Matrix(rowIdx,colIdx);
            values = compose('%+.4g%+.4gi',real(z(:)),imag(z(:)));
            s.Table = reshape(cellstr(values),size(z));
            s.TableRows = cellstr(string(s.Y(rowIdx)));
            s.TableColumns = cellstr(string(s.X(colIdx)));
        end
    end
end
