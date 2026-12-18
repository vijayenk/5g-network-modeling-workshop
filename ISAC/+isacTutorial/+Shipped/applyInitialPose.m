function ST = applyInitialPose(ST,trajectory)

    ST.Position = trajectory.Waypoints(1,:); 
    ST.Orientation = [0 0 0]; 
    ST.Velocity = trajectory.Velocities(1,:);

end
%[text] Copyright 2025-2026 The MathWorks, Inc.
