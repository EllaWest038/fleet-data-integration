-- CREATE OR ALTER VIEW rel.ReportCycles AS
    WITH ac AS (
        SELECT [A/C Rego3],
            [A/C Rego] AS Aircraft,
            [Aircraft Type] AS FleetGroup,
            IsEDTO
        FROM rel.DimActiveAircraft  
    ), f AS (
        SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, SectorDateLocal), 0) AS Period,
            Registration,
            ISNULL(OtpAgreedClientId, ClientId) AS ClientId,
            ClientCode,
            CAST(COALESCE(f.AirTimeMinutes, DATEDIFF(MINUTE, f.TakeOffUtc, f.LandingUtc), 0) AS FLOAT) AS FlightHours
        FROM av8.Flight f
        WHERE EquipmentType IN ('E90', '100', 'F70')
            AND Designator <> 'XX'
            AND LOWER(FlightStatus) IN ('arr','normal','delayed')
            AND COALESCE(f.AirTimeMinutes, DATEDIFF(MINUTE, f.TakeOffUtc, f.LandingUtc), 0) <> 0
    ), c AS (
        SELECT Id,
            ClientCode,
            ClientName
        FROM rel.DimClient
    ), mtci AS (
        SELECT MAC_TEMPL_ID,
            MAC_TEMPL_CC_INPUT_ID,
            INPUT_TITLE
        FROM wa.MAC_TEMPL_CC_INPUT
        WHERE INPUT_TITLE IN ('A/F Cycles', 'Hours')
    ), ra AS (
        SELECT AIRCRAFT,
            RIGHT(AIRCRAFT, 3) AS Registration,
            REC_COMP_ID,
            AC
        FROM wa.REC_AIRCRAFT
        WHERE DATE_CLOSED IS NULL
            AND AIRCRAFT LIKE 'VH%'
    ), raf AS (
        SELECT AIRCRAFT_COMP_ID,
            REC_AC_FLIGHTLOG_ID,
            DATEADD(MONTH, DATEDIFF(MONTH, 0, LOG_DATE), 0) AS Period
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
        SELECT raf.Period,
            ra.Registration,
            ra.AIRCRAFT,
            ra.AC,
            mtci.INPUT_TITLE,
            rafc.LOG_VALUE,
            ISNULL(ac.IsEDTO, 0) AS IsEDTO
        FROM raf
            INNER JOIN ra ON ra.REC_COMP_ID = raf.AIRCRAFT_COMP_ID
            INNER JOIN rcc ON rcc.REC_COMP_ID = ra.REC_COMP_ID
            INNER JOIN mtci ON mtci.MAC_TEMPL_ID = rcc.MAC_TEMPL_ID
            INNER JOIN rafc ON rafc.MAC_TEMPL_CC_INPUT_ID = mtci.MAC_TEMPL_CC_INPUT_ID AND rafc.REC_AC_FLIGHTLOG_ID = raf.REC_AC_FLIGHTLOG_ID
            LEFT JOIN ac ON ac.[A/C Rego3] = ra.Registration
    )
    SELECT Period,
        Registration,
        AIRCRAFT AS Aircraft,
        AC AS [FleetGroup],
        'ALLIANCE' AS Client,
        IsEDTO,
        CAST(ISNULL([Hours], 0) AS FLOAT) AS FlightHours,
        CAST(ISNULL([A/F Cycles], 0) AS INT) AS FlightCycles
    FROM fl_stats
    PIVOT (
        SUM(LOG_VALUE)
        FOR INPUT_TITLE IN (
            [Hours],
            [A/F Cycles]
        )
    ) AS PVT

    UNION ALL

    SELECT f.Period,
        f.Registration,
        ac.Aircraft,
        ac.FleetGroup,
        c.ClientCode AS Client,
        ac.IsEDTO,
        ROUND(SUM(f.FlightHours) / 60, 1) AS FlightHours,
        CAST(COUNT(*) AS INT) AS FlightCycles
    FROM f
        INNER JOIN ac ON ac.[A/C Rego3] = f.Registration
        INNER JOIN c ON c.Id = f.ClientId OR (f.ClientId IS NULL AND c.ClientCode = f.ClientCode)
    GROUP BY f.Period, f.Registration, ac.Aircraft, ac.FleetGroup, c.ClientCode, ac.IsEDTO