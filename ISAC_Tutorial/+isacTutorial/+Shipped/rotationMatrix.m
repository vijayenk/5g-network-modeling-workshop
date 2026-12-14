function R = rotationMatrix(angles)

    % Determine the "ZYX" axis-sequence rotation matrix from the set of
    % bearing, downtilt, and slant angles specifying the array orientation
    R = rotz(angles(1))*roty(angles(2))*rotx(angles(3));

end
