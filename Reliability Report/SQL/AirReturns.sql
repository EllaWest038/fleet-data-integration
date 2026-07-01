-- CREATE OR ALTER VIEW rel.ReportAirReturns AS
    WITH f2sd AS (
        SELECT FlightId,
            CAST(ISNULL(SourceSystemKeyReference, 100000000 + Id) AS INT) AS SourceSystemKeyReference,
            CASE 
                WHEN TRIM(OtpSwapRegistration) <> '' AND OtpSwapRegistration IS NOT NULL THEN 'VH-' + OtpSwapRegistration
                ELSE NULL
            END AS OtpSwapRegistration
        FROM av8.FlightToSubDelayCode
        WHERE COALESCE(OtpAgreedSubDelayCodeId, SubDelayCodeId) = '013'
    ), f AS (
        SELECT Id,
            CAST(SourceSectorKeyReference AS INT) AS SourceSectorKeyReference,
            SectorDateLocal,
            RegistrationPrefix + '-' + Registration AS Aircraft
        FROM av8.Flight
        WHERE EquipmentType IN ('E90', '100', 'F70')
            AND Designator <> 'XX'
            AND LOWER(FlightStatus) IN ('arr','normal','delayed')
            AND COALESCE(AirTimeMinutes, DATEDIFF(MINUTE, TakeOffUtc, LandingUtc), 0) > 0
    ), i AS (
        SELECT SectorKey,
            DelayKey,
            ProblemDescription,
            CorrectiveAction
        FROM camo01.Interruptions
    ), ac AS (
        SELECT [A/C Rego],
            [Aircraft Type] AS FleetGroup
        FROM rel.DimActiveAircraft
    )
    SELECT f.SectorDateLocal AS [Date],
        ISNULL(f2sd.OtpSwapRegistration, f.Aircraft) AS Aircraft,
        ac.FleetGroup,
        i.ProblemDescription AS [ProblemDescription],
        i.CorrectiveAction AS [CorrectiveAction]
    FROM f2sd
        INNER JOIN f ON f2sd.FlightId = f.Id
        INNER JOIN i ON i.SectorKey = f.SourceSectorKeyReference AND i.DelayKey = f2sd.SourceSystemKeyReference
        INNER JOIN ac ON ac.[A/C Rego] = ISNULL(f2sd.OtpSwapRegistration, f.Aircraft)