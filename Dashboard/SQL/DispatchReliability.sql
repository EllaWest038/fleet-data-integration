-- CREATE OR ALTER VIEW rel.DispatchReliability AS
    WITH f2sd AS (
        SELECT FlightId,
            ISNULL(OtpAgreedSubDelayCodeId, SubDelayCodeId) AS SubDelayCode,
            ISNULL(OtpAgreedDurationInMinutes, DurationInMinutes) AS DurationInMinutes,
            OtpATA4Id,
            ISNULL(CAST(SourceSystemKeyReference AS INT), 100000000 + Id) AS SourceSystemKeyReference,
            CASE 
                WHEN TRIM(OtpSwapRegistration) <> '' AND OtpSwapRegistration IS NOT NULL THEN TRIM(OtpSwapRegistration)
                ELSE NULL
            END AS OtpSwapRegistration
        FROM av8.FlightToSubDelayCode
        WHERE ISNULL(OtpAgreedSubDelayCodeId, SubDelayCodeId) <> '930'
    ), f AS (
        SELECT Id,
            SectorDateLocal,
            Registration,
            UPPER(COALESCE(ActualPortFrom, PortFrom)) AS Base,
            ISNULL(OtpAgreedClientId, ClientId) AS ClientId,
            ClientCode,
            CalculatedDelayOffBlocksMinutes,
            CAST(SourceSectorKeyReference AS INT) AS SourceSectorKeyReference,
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
            SourceSectorKeyReference,
            CASE
                WHEN rn = 1 THEN 1
                ELSE 0
            END AS IsHeadstart
        FROM f
        WHERE CalculatedDelayOffBlocksMinutes > 15
    ), i AS (
        SELECT SectorKey,
            DelayKey,
            CAST(Closed & Reportable AS INT) AS IsT15,
            DefectKeywords,
            CauseKeywords
        FROM camo01.Interruptions
    ), ata AS (
        SELECT Id,
            Code
        FROM av8.ATA4
    ), c AS (
        SELECT Id,
            ClientCode,
            ClientName
        FROM av8.Client
    )
    SELECT f.SectorDateLocal,
        ISNULL(f2sd.OtpSwapRegistration, f.Registration) AS Registration,
        UPPER(TRIM(c.ClientName)) AS ClientName,
        f.Base,
        f2sd.SubDelayCode,
        ata.Code AS ATA,
        LEFT(ata.Code, 2) AS ATA2,
        i.DefectKeywords,
        i.CauseKeywords,
        f.IsHeadstart,
        ISNULL(i.IsT15, 0) AS IsT15,
        CASE
            WHEN f2sd.DurationInMinutes > 15
                AND i.IsT15 <> 1
                AND f2sd.SubDelayCode IN (420, 430, 440, 450, 470)
            THEN 1
            ELSE 0
        END AS IsEM15
    FROM f2sd
        INNER JOIN f_filtered f ON f.Id = f2sd.FlightId
        LEFT JOIN i ON i.SectorKey = f.SourceSectorKeyReference AND f2sd.SourceSystemKeyReference = i.DelayKey
        LEFT JOIN ata ON ata.Id = f2sd.OtpATA4Id
        LEFT JOIN c ON c.Id = f.ClientId OR (f.ClientId IS NULL AND c.ClientCode = f.ClientCode)
    WHERE i.IsT15 = 1
        OR (
            f2sd.DurationInMinutes > 15 AND
            i.IsT15 <> 1 AND
            f2sd.SubDelayCode IN (420, 430, 440, 450, 470)
        )