-- CREATE OR ALTER VIEW rel.DimAOG AS
    WITH TimeZone AS (
        SELECT IataCode,
            WindowsTimeZone
        FROM av8.Port
    ), AOGLastUpdate AS (
        SELECT packageKey,
            LEFT(aircraft, 2) + '-' + RIGHT(aircraft, 3) AS aircraft,
            airport,
            (startUTC AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone AS StartDate,
            (endUTC AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone AS EndDate,
            flightNumber,
            checkComment,
            packageName,
            CASE
                WHEN estimatedTimeServiceableLocal < (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone THEN 'true'
                ELSE carriedOut
            END AS relCarriedOut,
            carriedOut,
            ROW_NUMBER() OVER (PARTITION BY packageKey ORDER BY updateNo DESC) AS rn
        FROM aa.AOG_Data a
            LEFT JOIN TimeZone t ON t.IataCode = a.airport
        WHERE (startUTC AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone >= '2025-09-01'
            AND packageKey <> 'AOG15571' ---- THIS IS REQUIRED DUE TO DATA DESCREPANCY
            AND startUTC <> endUTC
    ), AOGs AS (
        SELECT alu.packageKey AS [AOG ID],
            alu.aircraft AS [A/C Rego],
            alu.airport AS [AOG BASE],
            CAST(alu.StartDate AS DATE) AS [DATE],
            alu.StartDate AS [Start Date],
            alu.EndDate AS [End Date],
            alu.flightNumber AS [Flight No],
            alu.checkComment AS [Defect Details],
            UPPER(alu.packageName) AS [DEFECT KEYWORD],
            alu.relCarriedOut AS [REL AOG CLOSED],
            alu.carriedOut AS [AOG CLOSED],
            ROUND(CAST(ABS(DATEDIFF(MINUTE,  alu.StartDate, alu.EndDate)) AS FLOAT) / 60, 1) AS [AOG Hrs]
        FROM AOGLastUpdate alu
        WHERE alu.rn = 1

        UNION
            
        SELECT pa.[AOG Id],
            LEFT(pa.aircraft, 2) + '-' + RIGHT(pa.aircraft, 3) AS [A/C Rego],
            pa.airport AS [AOG BASE],
            CAST(pa.startLocal AS DATE) AS [DATE],
            pa.startLocal AT TIME ZONE t.WindowsTimeZone AS StartDate,
            pa.endLocal AT TIME ZONE t.WindowsTimeZone AS EndDate,
            pa.[Flight No],
            pa.checkComment AS [Defect Details],
            UPPER(pa.packagename) AS [DEFECT KEYWORD],
            CASE
                WHEN pa.endLocal < (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE t.WindowsTimeZone THEN 'true'
                ELSE pa.carriedOut
            END AS [REL AOG CLOSED],
            pa.carriedOut AS [AOG CLOSED],
            ROUND(CAST(ABS(DATEDIFF(MINUTE, pa.startLocal, pa.endLocal)) AS FLOAT) / 60, 1) AS [AOG Hrs]
        FROM aa.PastAOG pa
            LEFT JOIN TimeZone t ON t.IataCode = pa.airport
        WHERE pa.startLocal <= '2025-08-31'
            AND pa.[AOG Id] <> 'AOG15571' ----THIS IS REQUIRED DUE TO DATA DESCREPANCY
    )
    SELECT [AOG ID],
        [A/C Rego],
        [AOG BASE],
        [DATE],
        [Start Date],
        [End Date],
        [Flight No],
        [Defect Details],
        [DEFECT KEYWORD],
        [REL AOG CLOSED],
        [AOG CLOSED],
        [AOG Hrs]
    FROM AOGs