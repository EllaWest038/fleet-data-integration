-- CREATE OR ALTER VIEW rel.ReportFleetMonthAverages AS
    WITH mtci AS (
        SELECT MAC_TEMPL_ID,
            MAC_TEMPL_CC_INPUT_ID,
            INPUT_TITLE
        FROM wa.MAC_TEMPL_CC_INPUT
        WHERE INPUT_TITLE IN ('A/F Cycles', 'Hours')
    ), ra AS (
        SELECT RIGHT(AIRCRAFT, 3) AS Registration,
            REC_COMP_ID
        FROM wa.REC_AIRCRAFT
        WHERE DATE_CLOSED IS NULL
            AND AIRCRAFT LIKE 'VH%'
    ), raf AS (
        SELECT AIRCRAFT_COMP_ID,
            REC_AC_FLIGHTLOG_ID,
            LOG_DATE
        FROM wa.REC_AC_FLIGHTLOG
    ), rafc AS (
        SELECT MAC_TEMPL_CC_INPUT_ID,
            REC_AC_FLIGHTLOG_ID,
            LOG_VALUE
        FROM wa.REC_AC_FLIGHTLOG_CC
    ), rcc AS (
        SELECT REC_COMP_ID,
            MAC_TEMPL_ID
        FROM wa.REC_COMP_CONF
        WHERE IS_CURRENT = 1
    ), fl_stats AS (
        SELECT raf.LOG_DATE,
            ra.Registration,
            mtci.INPUT_TITLE,
            rafc.LOG_VALUE
        FROM raf
            INNER JOIN ra ON ra.REC_COMP_ID = raf.AIRCRAFT_COMP_ID
            INNER JOIN rcc ON rcc.REC_COMP_ID = ra.REC_COMP_ID
            INNER JOIN mtci ON mtci.MAC_TEMPL_ID = rcc.MAC_TEMPL_ID
            INNER JOIN rafc ON rafc.MAC_TEMPL_CC_INPUT_ID = mtci.MAC_TEMPL_CC_INPUT_ID AND rafc.REC_AC_FLIGHTLOG_ID = raf.REC_AC_FLIGHTLOG_ID
    ), fl_pivot AS (
        SELECT LOG_DATE,
            Registration,
            ROUND(CAST(ISNULL([Hours], 0) AS FLOAT), 2) AS DailyHours,
            ROUND(CAST(ISNULL([A/F Cycles], 0) AS FLOAT), 2) AS DailyCycles
        FROM fl_stats
        PIVOT (
            SUM(LOG_VALUE)
            FOR INPUT_TITLE IN (
                [Hours],
                [A/F Cycles]
            )
        ) AS PVT
    )
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, LOG_DATE), 0) AS Period,
        Registration,
        ROUND(AVG(DailyHours), 2) AS [Average Daily Hours],
        ROUND(AVG(DailyCycles), 2) AS [Average Daily Cycles],
        COUNT(*) AS Days
    FROM fl_pivot
    GROUP BY DATEADD(MONTH, DATEDIFF(MONTH, 0, LOG_DATE), 0), Registration