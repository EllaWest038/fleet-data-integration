-- CREATE OR ALTER VIEW rel.ReportPIREPs AS
    WITH pd AS (
        SELECT PROD_DEFECT_ID,
            DEFECT_DATE
        FROM wa.PROD_DEFECT
    ), rt AS (
        SELECT PROD_DEFECT_ID,
            SUBJECT_REC_COMP_ID,
            PROD_TASK_ID
        FROM wa.REC_TASK
        WHERE DELETED = 0
    ), ra AS (
        SELECT REC_COMP_ID,
            AC
        FROM wa.REC_AIRCRAFT
    ), t AS (
        SELECT TASK_ID,
            WORKNUM,
            ATA_ID
        FROM wa.TASK
        WHERE STATUS NOT IN ('I/P', 'N/R')
    ), wo AS (
        SELECT WORKNUM
        FROM wa.WORKORD
        WHERE DESCR Like 'PIREP%'
    ), cata AS (
        SELECT WinAirATA_ID,
            AlertCategory,
            LEFT(DisplayAs, 2) AS ATA
        FROM camo01.ATA
        WHERE DisplayAs LIKE '[0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
            AND CAST(LEFT(DisplayAs, 2) AS INT) BETWEEN 21 AND 80
    )
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, pd.DEFECT_DATE), 0) AS Period,
        ra.AC AS FleetGroup,
        cata.AlertCategory,
        cata.ATA
    FROM pd 
        INNER JOIN rt ON pd.PROD_DEFECT_ID = rt.PROD_DEFECT_ID 
        INNER JOIN ra ON rt.SUBJECT_REC_COMP_ID = ra.REC_COMP_ID
        INNER JOIN t ON rt.PROD_TASK_ID = t.TASK_ID 
        INNER JOIN wo ON t.WORKNUM = wo.WORKNUM 
        INNER JOIN cata ON t.ATA_ID = cata.WinAirATA_ID