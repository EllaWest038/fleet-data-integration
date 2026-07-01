-- CREATE OR ALTER VIEW rel.AOGTrends AS
    WITH TimeZone AS (
        SELECT IataCode,
            WindowsTimeZone
        FROM av8.Port
    ), AOGLastUpdate AS (
        SELECT (startUTC AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone AS StartDate,
            startUTC AT TIME ZONE 'UTC' AS StartDateUTC,
            endUTC AT TIME ZONE 'UTC' AS EndDateUTC,
            RIGHT(TRIM(aircraft), 3) AS Registration,
            airport AS Base,
            ROW_NUMBER() OVER (PARTITION BY packageKey ORDER BY updateNo DESC) AS rn
        FROM aa.AOG_Data a
            LEFT JOIN TimeZone t ON t.IataCode = a.airport
        WHERE (a.startUTC AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -40, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            AND (a.startUTC AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone >= '2025-09-01'
            AND a.packageKey <> 'AOG15571' ---- THIS IS REQUIRED DUE TO DATA DESCREPANCY
            AND a.startUTC <> a.endUTC
    ), AOGs AS (
        SELECT alu.StartDate,
            alu.StartDateUTC,
            alu.EndDateUTC,
            alu.Registration,
            alu.Base
        FROM AOGLastUpdate alu
        WHERE rn = 1

        UNION
            
        SELECT ap.startLocal AT TIME ZONE t.WindowsTimeZone AS StartDate,
            (ap.startLocal AT TIME ZONE t.WindowsTimeZone) AT TIME ZONE 'UTC' AS StartDateUTC,
            (ap.endLocal AT TIME ZONE t.WindowsTimeZone) AT TIME ZONE 'UTC' AS EndDateUTC,
            RIGHT(TRIM(ap.aircraft), 3) AS Registration,
            ap.airport AS Base
        FROM aa.PastAOG ap
            LEFT JOIN TimeZone t ON t.IataCode = ap.airport
        WHERE ap.startLocal >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -40, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            AND ap.startLocal <= '2025-08-31'
            AND ap.[AOG Id] <> 'AOG15571' ---- THIS IS REQUIRED DUE TO DATA DESCREPANCY
            AND ap.startLocal <> ap.endLocal
    ), AOGPrev AS (
        SELECT StartDate,
            StartDateUTC,
            EndDateUTC,
            Registration,
            Base,
            LAG(EndDateUTC) OVER (PARTITION BY Registration ORDER BY StartDate) AS PrevEndDate
        FROM AOGs  
    ), FilteredAOGPrev AS (
        SELECT StartDate,
            StartDateUTC,
            EndDateUTC,
            Registration,
            Base,
            PrevEndDate
        FROM AOGPrev
        WHERE StartDate >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
    ), Flights AS (
        SELECT Registration,
            ActualDepartureUtc
        FROM av8.Flight
        WHERE SectorDateLocal >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -40, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            AND LOWER(FlightStatus) IN ('arr', 'normal', 'delayed')
            -- AND UPPER(TRIM(EquipmentType)) IN ('E90', '100', 'F70')
    )
    SELECT CAST(a.StartDate AS DATE) AS StartDate,
        a.Registration,
        a.Base,
        ROUND(CAST(ABS(DATEDIFF(MINUTE, a.StartDateUTC, a.EndDateUTC)) AS FLOAT) / 60, 1) AS Duration,
        SUM(CASE WHEN f.ActualDepartureUtc IS NOT NULL THEN 1 ELSE 0 END) AS CyclesSinceLastAOG
    FROM FilteredAOGPrev a
        LEFT JOIN Flights f ON f.Registration = a.Registration AND f.ActualDepartureUtc <= a.StartDateUTC AND f.ActualDepartureUtc >= a.PrevEndDate
    GROUP BY a.StartDate, a.StartDateUTC, a.EndDateUTC, a.Base, a.Registration
    -- ORDER BY StartDate, Registration