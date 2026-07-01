-- CREATE OR ALTER VIEW rel.InterruptionsReview AS
    WITH i AS (
        SELECT InterruptionId,
            SectorKey,
            DelayKey,
            CAST(Closed AS INT) AS Closed,
            CAST(Closed & Reportable AS INT) AS IsT15
        FROM camo01.Interruptions
    ), f2sd AS (
        SELECT FlightId,
            ISNULL(CAST(SourceSystemKeyReference AS INT), 100000000 + Id) AS SourceSystemKeyReference,
            ISNULL(OtpAgreedSubDelayCodeId, SubDelayCodeId) AS SubDelayCode,
            ISNULL(OtpAgreedDurationInMinutes, DurationInMinutes) AS DurationInMinutes,
            CASE
                WHEN ISNULL(OtpAgreedDurationInMinutes, DurationInMinutes) > 15 AND
                    ISNULL(OtpAgreedSubDelayCodeId, SubDelayCodeId) IN ('012', '013', '410', '460') THEN 1
                ELSE 0
            END AS IsT15
        FROM av8.FlightToSubDelayCode
    ), f AS (
        SELECT Id,
            SectorDateLocal,
            RegistrationPrefix + '-' + Registration AS Registration,
            Designator + FlightNumber + ISNULL(Suffix, '') AS FlightNumber,
            CAST(SourceSectorKeyReference AS INT) AS SourceSectorKeyReference
        FROM av8.Flight
    )
    SELECT i.InterruptionId,
        f.SectorDateLocal,
        f.Registration,
        f.FlightNumber,
        f2sd.SubDelayCode,
        f2sd.DurationInMinutes,
        i.IsT15 AS InterruptionsT15,
        f2sd.IsT15 AS SubDelayCodeT15,
        i.Closed
    FROM f2sd
        INNER JOIN f ON f.Id = f2sd.FlightId
        INNER JOIN i ON i.SectorKey = f.SourceSectorKeyReference AND f2sd.SourceSystemKeyReference = i.DelayKey
    WHERE (
        i.Closed = 1 AND
        i.IsT15 <> f2sd.IsT15
    )
        OR (
            i.Closed = 0 AND
            f2sd.IsT15 = 1
        )
    -- ORDER BY InterruptionId
