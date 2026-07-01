-- CREATE OR ALTER VIEW rel.FleetTechnicalOTP AS
    WITH f2sd AS (
        SELECT FlightId,
            ISNULL(OtpAgreedSubDelayCodeId, SubDelayCodeId) AS SubDelayCode,
            ISNULL(OtpAgreedDurationInMinutes, DurationInMinutes) AS DurationInMinutes,
            CASE 
                WHEN TRIM(OtpSwapRegistration) <> '' AND OtpSwapRegistration IS NOT NULL THEN TRIM(OtpSwapRegistration)
                ELSE NULL
            END AS OtpSwapRegistration,
            ROW_NUMBER() OVER (PARTITION BY FlightId ORDER BY ISNULL(OtpAgreedDurationInMinutes, DurationInMinutes) DESC) AS rn
        FROM av8.FlightToSubDelayCode
    ), f2sd_filtered AS (
        SELECT FlightId,
            SubDelayCode,
            DurationInMinutes,
            OtpSwapRegistration
        FROM f2sd
        WHERE rn = 1
            AND SubDelayCode <> '930'
    ), f AS (
        SELECT Id,
            SectorDateLocal,
            Registration,
            UPPER(COALESCE(ActualPortFrom, PortFrom)) AS Base,
            ISNULL(OtpAgreedClientId, ClientId) AS ClientId,
            ClientCode,
            CalculatedDelayOffBlocksMinutes,
            ROW_NUMBER() OVER (PARTITION BY SectorDateLocal, Registration ORDER BY ScheduledDepartureUtc) AS rn
        FROM av8.Flight
        WHERE SectorDateLocal >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            AND EquipmentType IN ('E90', '100', 'F70')
            AND Designator <> 'XX'
            AND LOWER(FlightStatus) IN ('arr','normal','delayed')
            AND ISNULL(AirTimeMinutes, DATEDIFF(MINUTE, TakeOffUtc, LandingUtc)) > 0
    ), f_filtered AS (
        SELECT Id,
            SectorDateLocal,
            Registration,
            Base,
            ClientId,
            ClientCode,
            CalculatedDelayOffBlocksMinutes,
            CASE
                WHEN rn = 1 THEN 1
                ELSE 0
            END AS IsHeadstart
        FROM f
        WHERE CalculatedDelayOffBlocksMinutes > 15
    ), c AS (
        SELECT Id,
            ClientCode,
            UPPER(ClientName) AS ClientName
        FROM av8.Client
    )
    SELECT f.SectorDateLocal,
        ISNULL(f2sd.OtpSwapRegistration, f.Registration) AS Registration,
        c.ClientName,
        f.Base,
        CASE
            WHEN f2sd.SubDelayCode IN (012, 013, 410, 420, 430, 440, 450, 460, 470) THEN 1
            ELSE 0
        END AS IsEng,
        f.IsHeadstart
    FROM f2sd_filtered f2sd
        INNER JOIN f_filtered f ON f2sd.FlightId = f.Id
        LEFT JOIN c ON c.Id = f.ClientId OR (f.ClientId IS NULL AND c.ClientCode = f.ClientCode)