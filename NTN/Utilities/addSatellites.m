function sat = addSatellites(sc,const)
% Add the satellites to the scenario with the input constellation

sat = [];
for i = 1:numel(const.ShellAltitude)
    % Get orbital elements for each satellite in the shell
    [semimajoraxis,eccentricity, ...
        inclination,RAAN,argofperiapsis, ...
        trueanomaly,numTotSat] = getOrbitalElements(const.ShellAltitude(i),const.ShellInclination(i), ...
        const.NumOrbits(i),const.NumSatellitesPerOrbit(i));

    % Add satellites to the scenario
    satellitesOrbit = satellite(sc, ...
        semimajoraxis,eccentricity,inclination,RAAN,argofperiapsis,trueanomaly);

    % Output the satellite objects
    sat = [sat(:); satellitesOrbit(:)];
end

end