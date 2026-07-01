-- CREATE OR ALTER VIEW rel.DimActiveAircraft AS
    WITH rac AS (
        SELECT
            CASE AIRCRAFT_COMP_ID
                WHEN 79986 THEN 80059   -- 'VH--UYW' -> 'VH-UYW'
                WHEN 79395 THEN 80050   -- 'VH--UYZ' -> 'VH-UYZ'
                ELSE AIRCRAFT_COMP_ID
            END AS AIRCRAFT_COMP_ID,
            MAC_TEMPL_CC_ID,
            ACCUMULATED_TOTAL
        FROM wa.REC_AC_CURRENT_CC
    ), ra AS (
        SELECT AIRCRAFT,
            REC_COMP_ID,
            -- CUSTNUM,
            -- REGISTRATION,
            MODEL,
            [SERIAL],
            AC,
            MFG_DATE,
            BASE
            -- DATE_CLOSED 
        FROM wa.REC_AIRCRAFT
        WHERE DATE_CLOSED IS NULL
            AND AIRCRAFT LIKE 'VH%'
    ), rc AS (
        SELECT REC_COMP_ID,
            MSG_GRP_ID
            -- MOD_DATE
        FROM wa.REC_COMP
    ), rcc AS (
        SELECT MAC_TEMPL_ID,
            REC_COMP_ID
        FROM wa.REC_COMP_CONF
        WHERE IS_CURRENT = 1
    ), mt AS (
        SELECT MAC_TEMPL_ID,
            NAME
        FROM wa.MAC_TEMPL
        WHERE NAME IN ('F70/100', 'E190')
    ), mtc AS (
        SELECT MAC_TEMPL_CC_ID,
            CC_NAME_ID
        FROM wa.MAC_TEMPL_CC
    ), cc AS (
        SELECT CC_NAME_ID,
            CALC_NAME
        FROM wa.CC_NAME
    ), fl AS (
        SELECT AIRCRAFT_COMP_ID,
            LOG_DATE
        FROM wa.REC_AC_FLIGHTLOG
    )
    , av8a AS (
        SELECT SerialNumber,
            OperationalStatus,
            Status,
            FirstPassengerFlightDate
        FROM av8.Aircraft
        WHERE IsActive = 1
    )
    , dmgi AS (
        SELECT MSG_GRP_ID,
            DOCUMENT_ID
        FROM wa.DOC_MSG_GRP_IXN
    ), dd AS (
        SELECT DOCUMENT_ID,
            CATEGORY_ID
        FROM wa.DOC_DOCUMENT
    ), dc AS (
        SELECT CATEGORY_ID
        FROM wa.DOC_CATEGORY
        WHERE NAME = 'EDTO Start Date'
    ), stats AS (
        SELECT ra.AIRCRAFT AS AIRCRAFT,
            MAX(fl.LOG_DATE) AS LOG_DATE,
            cc.CALC_NAME,
            rac.ACCUMULATED_TOTAL
        FROM rac
            INNER JOIN ra ON ra.REC_COMP_ID = rac.AIRCRAFT_COMP_ID
            INNER JOIN mtc ON mtc.MAC_TEMPL_CC_ID = rac.MAC_TEMPL_CC_ID
            INNER JOIN cc ON cc.CC_NAME_ID = mtc.CC_NAME_ID
            INNER JOIN fl ON ra.REC_COMP_ID = fl.AIRCRAFT_COMP_ID
        GROUP BY ra.AIRCRAFT, cc.CALC_NAME, rac.ACCUMULATED_TOTAL
    ), AircraftAccumulatedCC AS (
        SELECT AIRCRAFT as Registration,
            -- CAST(LOG_DATE AS DATE) as LogDate,
            [A/F Cycles] as AirframeCycles,
            [Hours]
            -- [APU Hours] as ApuHours,
            -- [APU Cycles] as ApuCycles,
            -- ISNULL([Penalty Cycles], 0) + [A/F Cycles] as EngineCycles
        FROM stats
        PIVOT (
            SUM(ACCUMULATED_TOTAL)
            FOR CALC_NAME IN (
                [A/F Cycles],
                [Hours]
                -- [APU Hours],
                -- [APU Cycles],
                -- [Penalty Cycles]
            )
        ) AS PVT
    ), edto AS (
        SELECT ra.AIRCRAFT AS Registration
        FROM rc
            INNER JOIN ra ON ra.REC_COMP_ID = rc.REC_COMP_ID 
            INNER JOIN dmgi ON rc.MSG_GRP_ID = dmgi.MSG_GRP_ID 
            INNER JOIN dd ON dmgi.DOCUMENT_ID = dd.DOCUMENT_ID 
            INNER JOIN dc ON dd.CATEGORY_ID = dc.CATEGORY_ID
    )
    SELECT ra.AIRCRAFT AS [A/C Rego],
        RIGHT(ra.AIRCRAFT, 3) AS [A/C Rego3],
        SUBSTRING(ra.AIRCRAFT, 4, 2) AS [REGO INI],
        UPPER(ra.AC) AS [Aircraft Type],
        UPPER(mt.NAME) AS TEMPLATE,
        TRIM(ra.MODEL) AS Model,
        ra.SERIAL AS Serial,
        UPPER(ra.BASE) AS Base,
        -- TRIM(ra.CUSTNUM) AS CustNum,
        -- pa.FirstServiceFlight,
        -- av8a.FirstPassengerFlightDate,
        -- CAST(DATEDIFF(DAY, ra.MFG_DATE, GETDATE()) / 365.25 AS DECIMAL(10, 1)) AS [A/C AGE],
        -- CAST(DATEDIFF(DAY, av8a.FirstPassengerFlightDate, aacc.LogDate) / 365.25 AS DECIMAL(10, 1)) AS YearsInService,
        -- RC.MOD_DATE AS [TIMESTAMP],
        -- pa.IsServiceable,
        -- UPPER(TRIM(pa.ConfigurationNotes)) AS ConfigurationNotes,
        -- UPPER(TRIM(pa.LimitationComment)) AS [AIRCRAFT STATUS],
        -- UPPER(TRIM(pa.IssueComment)) AS IssueComment,
        -- pa.IsPlanningAlert,
        -- ra.REC_COMP_ID AS RecCompId,
        av8a.OperationalStatus,
        av8a.Status,
        -- aacc.LogDate AS [Last Log Date],
        aacc.AirframeCycles,
        aacc.Hours,
        -- aacc.ApuHours,
        -- aacc.ApuCycles,
        -- aacc.EngineCycles,
        CASE
            WHEN edto.Registration IS NOT NULL THEN 1
            ELSE 0
        END AS IsEDTO
    FROM ra
        -- INNER JOIN rc ON ra.REC_COMP_ID = rc.REC_COMP_ID
        INNER JOIN rcc ON ra.REC_COMP_ID = rcc.REC_COMP_ID
        INNER JOIN mt ON mt.MAC_TEMPL_ID = rcc.MAC_TEMPL_ID
        -- LEFT JOIN pa ON ra.RE = pa.AircraftRego
        LEFT JOIN av8a ON av8a.SerialNumber = ra.SERIAL
        LEFT JOIN AircraftAccumulatedCC aacc ON aacc.Registration = ra.AIRCRAFT
        LEFT JOIN edto ON edto.Registration = ra.AIRCRAFT