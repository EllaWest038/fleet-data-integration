-- CREATE OR ALTER VIEW rel.ReportFlights AS
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, SectorDateLocal), 0) AS Period,
        RegistrationPrefix + '-' + Registration AS Aircraft,
        UPPER(FleetGroup) AS FleetGroup,
        ISNULL(ActualPortFrom, PortFrom) AS PortFrom,
        ISNULL(ActualPortTo, PortTo) AS PortTo,
        CAST(COALESCE(AirTimeMinutes, DATEDIFF(MINUTE, TakeOffUtc, LandingUtc), 0) AS FLOAT) AS FlightHours
    FROM av8.Flight
    WHERE EquipmentType IN ('E90', '100', 'F70')
        AND Designator <> 'XX'
        AND LOWER(FlightStatus) IN ('arr','normal','delayed')
        AND COALESCE(AirTimeMinutes, DATEDIFF(MINUTE, TakeOffUtc, LandingUtc), 0) > 0