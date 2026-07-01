-- CREATE OR ALTER VIEW rel.FleetUtilisation AS
    WITH f AS (
        SELECT SectorDateLocal,
            UPPER(TRIM(Registration)) AS Registration,
            UPPER(TRIM(ISNULL(ActualPortFrom, PortFrom))) AS Base,
            ISNULL(OtpAgreedClientId, ClientId) AS ClientId,
            ClientCode,
            ROUND(CAST(ISNULL(AirTimeMinutes, DATEDIFF(MINUTE, TakeOffUtc, LandingUtc)) AS FLOAT) / 60, 1) AS AircraftHours
        FROM av8.Flight
        WHERE SectorDateLocal >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            AND EquipmentType IN ('E90', '100', 'F70')
            AND Designator <> 'XX'
            AND LOWER(FlightStatus) IN ('arr','normal','delayed')
            AND COALESCE(AirTimeMinutes, DATEDIFF(MINUTE, TakeOffUtc, LandingUtc), 0) <> 0
    ), c AS (
            SELECT Id,
                ClientCode,
                ClientName
            FROM av8.Client
        )
    SELECT f.SectorDateLocal,
        f.Registration,
        f.Base,
        UPPER(TRIM(c.ClientName)) AS ClientName,
        f.AircraftHours
    FROM f
        LEFT JOIN c ON c.Id = f.ClientId OR (f.ClientId IS NULL AND c.ClientCode = f.ClientCode)