function helperVisualizeScenario(channel,targetTrajectories)

    %   Copyright 2025-2026 The MathWorks, Inc.
    
    figure;
    hold on;

    ax = gca;
    colors = ax.ColorOrder;
    dx = 12; 
    dy = 15;
    R_stx = rotationMatrix(channel.STX.TransmitArrayOrientation); % orientation axis
    R_srx = rotationMatrix(channel.SRX.ReceiveArrayOrientation);

    plot(channel.STX.Position(1),channel.STX.Position(2),'o','Color',colors(5,:),'MarkerSize',12,'MarkerFaceColor',colors(5,:),'LineWidth',1.5,'DisplayName','gNB');
    quiver(channel.STX.Position(1),channel.STX.Position(2),dx*R_stx(1,1),dy*R_stx(2,1),'Color',colors(5,:),'LineWidth',1.5,'DisplayName','gNB array normal','MaxHeadSize',1);

    plot(channel.SRX.Position(1),channel.SRX.Position(2),'v','Color',colors(3,:),'MarkerSize',10,'MarkerFaceColor',colors(3,:),'LineWidth',1.5,'DisplayName','UE');
    quiver(channel.SRX.Position(1),channel.SRX.Position(2),dx*R_srx(1,1),dy*R_srx(2,1),'Color',colors(3,:),'LineWidth',1.5,'DisplayName','UE array normal','MaxHeadSize',1);
    
    T = targetTrajectories{1}.TimeOfArrival(end);
    t = linspace(0,T);
    numFrames = numel(t);

    for it = 1:numel(targetTrajectories)

        traj = clone(targetTrajectories{it});
        reset(traj);
        targetPositions = zeros(3, numFrames);
        for j = 1:numFrames
            targetPositions(:, j) = lookupPose(traj, t(j));
        end

        if it == 1
            plot(targetPositions(1, 1), targetPositions(2, 1), 'x', 'Color', colors(2, :), 'MarkerSize', 12, 'LineWidth', 2, 'DisplayName', 'Sensing targets');
        else
            plot(targetPositions(1, 1), targetPositions(2, 1), 'x', 'Color', colors(2, :), 'MarkerSize', 12, 'LineWidth', 2, 'HandleVisibility', 'off');
        end

        text(targetPositions(1, 1)+3, targetPositions(2, 1)+3, num2str(it));

        if it == 1
            plot(targetPositions(1, :), targetPositions(2, :), '--', 'Color', colors(2, :), 'LineWidth', 1, 'DisplayName', 'Trajectories');
        else
            plot(targetPositions(1, :), targetPositions(2, :), '--', 'Color', colors(2, :), 'LineWidth', 1, 'HandleVisibility', 'off');
        end  
          
    end
    
    grid on;
    xlabel('x (m)');
    ylabel('y (m)');
    se = channel.ScenarioExtents;
    plotMargin = 25; % m
    xlim([se(1)-plotMargin se(1)+se(3)+plotMargin]);
    ylim([se(2)-plotMargin se(2)+se(4)+plotMargin]);
    legend('Location', 'eastoutside', 'Orientation', 'horizontal', 'NumColumns', 1);
    axis equal;
    box on;

end

function R = rotationMatrix(angles)
    R = rotz(angles(1))*roty(angles(2))*rotx(angles(3));
end