-- CREATE OR ALTER VIEW rel.PIREPs AS
    WITH pd AS (
        SELECT PROD_DEFECT_ID,
            DEFECT_DATE
        FROM wa.PROD_DEFECT
        WHERE DEFECT_DATE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
    ), rt AS (
        SELECT PROD_DEFECT_ID,
            SUBJECT_REC_COMP_ID,
            PROD_TASK_ID
        FROM wa.REC_TASK
        WHERE DELETED = 0
    ), ra AS (
        SELECT AIRCRAFT,
            REC_COMP_ID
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
    ), ata AS (
        SELECT ATA_ID,
            ATA
        FROM wa.ATA
        WHERE ATA LIKE '[0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
            AND CAST(LEFT(ATA, 2) AS INT) BETWEEN 21 AND 80
    )
    SELECT CAST(pd.DEFECT_DATE AS DATE) AS DefectDate,
        ra.AIRCRAFT AS Registration,
        ata.ATA,
        LEFT(ata.ATA, 2) AS ATA2
    FROM pd 
        INNER JOIN rt ON pd.PROD_DEFECT_ID = rt.PROD_DEFECT_ID 
        INNER JOIN ra ON rt.SUBJECT_REC_COMP_ID = ra.REC_COMP_ID
        INNER JOIN t ON rt.PROD_TASK_ID = t.TASK_ID 
        INNER JOIN wo ON t.WORKNUM = wo.WORKNUM 
        INNER JOIN ata ON t.ATA_ID = ata.ATA_ID