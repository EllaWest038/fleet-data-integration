-- CREATE OR ALTER VIEW rel.ReportDelays AS
    WITH f2sd AS (
        SELECT FlightId,
            CAST(ISNULL(SourceSystemKeyReference, 100000000 + Id) AS INT) AS SourceSystemKeyReference,
            CASE 
                WHEN TRIM(OtpSwapRegistration) <> '' AND OtpSwapRegistration IS NOT NULL THEN OtpSwapRegistration
                ELSE NULL
            END AS OtpSwapRegistration
        FROM av8.FlightToSubDelayCode
    ), f AS (
        SELECT Id,
            CAST(SourceSectorKeyReference AS INT) AS SourceSectorKeyReference,
            SectorDateLocal,
            Registration,
            ISNULL(OtpAgreedClientId, ClientId) AS ClientId,
            ClientCode
        FROM av8.Flight
        WHERE EquipmentType IN ('E90', '100', 'F70')
            AND Designator <> 'XX'
            AND LOWER(FlightStatus) IN ('arr','normal','delayed')
    ), c AS (
        SELECT Id,
            ClientCode,
            ClientName
        FROM rel.DimClient
    ), i AS (
        SELECT SectorKey,
            DelayKey,
            RootCause
        FROM camo01.Interruptions
        WHERE Closed = 1
            AND Reportable = 1
    ), ac AS (
        SELECT [A/C Rego3],
            [Aircraft Type] AS FleetGroup
        FROM rel.DimActiveAircraft
    )
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, f.SectorDateLocal), 0) AS Period,
        ac.FleetGroup,
        'ALLIANCE' AS Client,
        i.RootCause
    FROM f2sd
        INNER JOIN f ON f2sd.FlightId = f.Id
        INNER JOIN i ON i.SectorKey = f.SourceSectorKeyReference AND i.DelayKey = f2sd.SourceSystemKeyReference
        INNER JOIN ac ON ac.[A/C Rego3] = ISNULL(f2sd.OtpSwapRegistration, f.Registration)

    UNION ALL

    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, f.SectorDateLocal), 0) AS Period,
        ac.FleetGroup,
        c.ClientCode AS Client,
        i.RootCause
    FROM f2sd
        INNER JOIN f ON f2sd.FlightId = f.Id
        INNER JOIN i ON i.SectorKey = f.SourceSectorKeyReference AND i.DelayKey = f2sd.SourceSystemKeyReference
        INNER JOIN ac ON ac.[A/C Rego3] = ISNULL(f2sd.OtpSwapRegistration, f.Registration)
        INNER JOIN c ON c.Id = f.ClientId OR (f.ClientId IS NULL AND c.ClientCode = f.ClientCode)