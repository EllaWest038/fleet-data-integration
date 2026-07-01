-- CREATE OR ALTER VIEW rel.ReportEngineCondition AS
    WITH t AS (
        SELECT TASK_ID,
            CAST(ISSDTE AS DATE) AS DateOpened,
            ATA_ID,
            DESCR,
            CORR_MSG
        FROM wa.TASK
        WHERE STATUS NOT IN ('I/P', 'N/R')
            AND UPPER(DESCR) NOT LIKE '[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]%ML%'
            AND (
                UPPER(DESCR) LIKE 'ATA%HM%' OR
                UPPER(DESCR) LIKE '%MONITORING%' OR
                UPPER(DESCR) LIKE '%TRENDING%'
            )
    ), ata AS (
        SELECT ATA_ID
        FROM wa.ATA
        WHERE DELETED = 0
            AND ATA LIKE '[0-9][0-9]%'
            AND LEFT(ATA, 2) BETWEEN 70 AND 80
    ), rt AS (
        SELECT PROD_TASK_ID,
            SUBJECT_REC_COMP_ID,
            ROOT_COMP_TIMELINE_ID
        FROM wa.REC_TASK
        WHERE DELETED = 0
    ), ra AS (
        SELECT REC_COMP_ID,
            REPLACE(AIRCRAFT, '--', '-') AS AIRCRAFT,
            AC
        FROM wa.REC_AIRCRAFT
        WHERE AIRCRAFT LIKE 'VH%'
    ), arct AS (
        SELECT REC_COMP_TIMELINE_ID,
            REC_COMP_ID
        FROM wa.REC_COMP_TIMELINE
    )
    SELECT t.DateOpened AS [Date Opened],
        ra.AIRCRAFT AS Aircraft,
        ra.AC AS FleetGroup,
        t.DESCR AS Description
    FROM t
        INNER JOIN ata ON ata.ATA_ID = t.ATA_ID
        INNER JOIN rt ON rt.PROD_TASK_ID = t.TASK_ID
        INNER JOIN arct ON rt.ROOT_COMP_TIMELINE_ID = arct.REC_COMP_TIMELINE_ID
        INNER JOIN ra ON ra.REC_COMP_ID = arct.REC_COMP_ID