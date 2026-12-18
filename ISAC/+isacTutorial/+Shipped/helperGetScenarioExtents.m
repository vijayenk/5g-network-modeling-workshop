function extents = helperGetScenarioExtents(channel,trajectories)

    % Derive channel's scenario extents from target trajectories and STX/SRX positions
    wp = cell(1,numel(trajectories));
    for i = 1:numel(trajectories)
        wp{i} = trajectories{i}.Waypoints;
    end
    wp = cat(3,wp{:});

    txPos = channel.STX.Position; 
    rxPos = channel.SRX.Position; 

    X = [squeeze(wp(1,1,:));squeeze(wp(2,1,:));txPos(1);rxPos(1)];
    Y = [squeeze(wp(1,2,:));squeeze(wp(2,2,:));txPos(2);rxPos(2)];

    extentMargin = 1; % m
    minX = min(X) - extentMargin;
    minY = min(Y) - extentMargin; 
    width = max(X) - minX + extentMargin; 
    height = max(Y) - minY + extentMargin;
    
    extents = [minX minY width height];

end
