-- CREATE OR ALTER VIEW rel.InterruptionsReviewProgress AS
    WITH i AS (
        SELECT SectorKey,
            DelayKey,
            CAST(Closed AS INT) AS Closed
        FROM camo01.Interruptions
    ), f2sd AS (
        SELECT FlightId,
            ISNULL(CAST(SourceSystemKeyReference AS INT), 100000000 + Id) AS SourceSystemKeyReference,
            CASE
                WHEN ISNULL(OtpAgreedDurationInMinutes, DurationInMinutes) > 15 AND (
                    ISNULL(OtpAgreedSubDelayCodeId, SubDelayCodeId) IN ('012', '013') OR
                    ISNULL(OtpAgreedSubDelayCodeId, SubDelayCodeId) LIKE '4%'
                ) THEN 1
                ELSE 0
            END AS IsEng,
            CASE 
                WHEN TRIM(OtpSwapRegistration) <> '' AND OtpSwapRegistration IS NOT NULL THEN TRIM(OtpSwapRegistration)
                ELSE NULL
            END AS OtpSwapRegistration
        FROM av8.FlightToSubDelayCode
    ), f AS (
        SELECT Id,
            SectorDateLocal,
            Registration,
            CAST(SourceSectorKeyReference AS INT) AS SourceSectorKeyReference
        FROM av8.Flight
        WHERE SectorDateLocal >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -1, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
    )
    SELECT f.SectorDateLocal,
        ISNULL(f2sd.OtpSwapRegistration, f.Registration) AS Registration,
        i.Closed,
        CASE
            WHEN f.SectorDateLocal >= DATEADD(MONTH, DATEDIFF(MONTH, 0, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time'), 0) THEN 1
            ELSE 0
        END AS ThisMonth
    FROM f2sd
        INNER JOIN f ON f.Id = f2sd.FlightId
        INNER JOIN i ON i.SectorKey = f.SourceSectorKeyReference AND f2sd.SourceSystemKeyReference = i.DelayKey
    WHERE i.Closed = 1
        OR (
            i.Closed = 0 AND
            f2sd.IsEng = 1
        )