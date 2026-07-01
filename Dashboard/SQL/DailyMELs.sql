-- CREATE OR ALTER VIEW rel.DailyMELs AS
    WITH FlightLog AS (
        SELECT SectorDateLocal AS LogDate,
            Registration AS Registration
        FROM av8.Flight
        WHERE SectorDateLocal >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            AND EquipmentType IN ('E90', '100', 'F70')
            AND LOWER(FlightStatus) IN ('arr','normal','delayed')
        GROUP BY SectorDateLocal, Registration
    ), pd AS (
        SELECT PROD_DEFECT_ID,
            DEFECT_DATE
        FROM wa.PROD_DEFECT
        WHERE DEFECT_DATE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            AND (
                DEFERRAL_NUM LIKE '[0-9][0-9]-[0-9]%' OR
                DEFERRAL_NUM LIKE 'MEL%'
            )
    ), rt AS (
        SELECT SUBJECT_REC_COMP_ID,
            REC_COMP_TIMELINE_ID,
            PROD_DEFECT_ID,
            PROD_TASK_ID
        FROM wa.REC_TASK
        WHERE DELETED = 0
    ), ra AS (
        SELECT REC_COMP_ID,
            REGISTRATION
        FROM wa.REC_AIRCRAFT
    ), t AS (
        SELECT TASK_ID,
            DTE,
            BASE,
            STATUS,
            ATA_ID
        FROM wa.TASK
        WHERE STATUS NOT IN ('I/P', 'N/R')
    ), ata AS (
        SELECT ATA_ID
        FROM wa.ATA
        WHERE ATA IN ('25-20-00', '33-20-00')
    ), rct AS (
        SELECT REC_COMP_TIMELINE_ID,
            TIMELINE_DATE
        FROM wa.REC_COMP_TIMELINE
        WHERE TIMELINE_DATE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
            OR TIMELINE_DATE IS NULL
    ), mr AS (
        SELECT TASK_ID, Omit
        FROM camo01.MaintenanceReview
    ), MELs AS (
        SELECT CAST(pd.DEFECT_DATE AS DATE) AS DateDeferred,
            RIGHT(ra.REGISTRATION, 3) AS Registration,
            CAST(
                CASE
                    WHEN t.STATUS IN ('C', 'M/C') THEN ISNULL(rct.TIMELINE_DATE, t.DTE)
                    ELSE rct.TIMELINE_DATE
                END
            AS DATE) AS DateClosed,
            CASE
                WHEN ata.ATA_ID IS NOT NULL THEN 1
                ELSE 0
            END AS Cabin
        FROM rt
            INNER JOIN t ON  rt.PROD_TASK_ID = t.TASK_ID 
            INNER JOIN pd ON pd.PROD_DEFECT_ID = rt.PROD_DEFECT_ID 
            INNER JOIN ra ON rt.SUBJECT_REC_COMP_ID = ra.REC_COMP_ID
            LEFT JOIN mr ON t.TASK_ID = mr.TASK_ID
            LEFT JOIN ata ON t.ATA_ID = ata.ATA_ID
            LEFT JOIN rct ON rt.REC_COMP_TIMELINE_ID = rct.REC_COMP_TIMELINE_ID
        WHERE ISNULL(mr.Omit, 0) = 0
    )
    SELECT f.LogDate,
        f.Registration,
        SUM(1 - ISNULL(Cabin, 0)) AS NonCabinMELsOpen,
        SUM(ISNULL(Cabin, 0)) AS CabinMELsOpen
    FROM FlightLog f
        LEFT JOIN MELs m ON m.Registration = f.Registration AND m.DateDeferred <= f.LogDate AND (m.DateClosed IS NULL OR m.DateClosed >= f.LogDate)
    GROUP BY f.LogDate, f.Registration
    -- ORDER BY f.LogDate, f.Registration