-- CREATE OR ALTER VIEW rel.ReportUnscheduledRemovalsByMonth AS
    WITH r AS (
        SELECT PARTNUM,
            REC_COMP_ID
        FROM wa.ROTSTOCK
    ), pm AS (
        SELECT PARTNUM,
            DESCRIPTION
        FROM wa.PART_MASTER
    ), rct AS (
        SELECT REC_COMP_ID,
            REC_COMP_TIMELINE_ID,
            TIMELINE_DATE
        FROM wa.REC_COMP_TIMELINE
    ), rtcl AS (
        SELECT REC_COMP_TIMELINE_ID,
            REC_TASK_COMP_LOG_ID,
            REC_TASK_ID,
            REC_TASK_COMP_LOG_TYPE_ID
        FROM wa.REC_TASK_COMP_LOG
    ), rr AS (
        SELECT REC_TASK_COMP_LOG_ID
        FROM camo01.RemovalsReview
        WHERE Omit = 0
    ), rt AS (
        SELECT REC_TASK_ID,
            PROD_TASK_ID,
            ROOT_COMP_TIMELINE_ID
        FROM wa.REC_TASK
        WHERE DELETED = 0
    ), t AS (
        SELECT TASK_ID,
            BASE,
            ATA_ID
        FROM wa.TASK
        WHERE STATUS IN ('C', 'I/P', 'M/C')
    ), arct AS (
        SELECT REC_COMP_TIMELINE_ID,
            REC_COMP_ID
        FROM wa.REC_COMP_TIMELINE
    ), ra AS (
        SELECT AIRCRAFT,
            REC_COMP_ID,
            AC
        FROM wa.REC_AIRCRAFT
    ), rtclt AS (
        SELECT REC_TASK_COMP_LOG_TYPE_ID
        FROM wa.REC_TASK_COMP_LOG_TYPE
        WHERE DISPLAY = 'Part Off'
    ), edtopn AS (
        SELECT Template,
            PartNumber
        FROM camo01.EDTOSignificantPartNumber
    ), ata AS (
        SELECT ATA_ID,
            ATA
        FROM wa.ATA
    ), ac AS (
        SELECT [A/C Rego],
            TEMPLATE
        FROM rel.DimActiveAircraft
    ), Removals AS (
        SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, rct.TIMELINE_DATE), 0) AS Period,
            ra.AC AS FleetGroup,
            RIGHT(ra.AIRCRAFT, 3) AS Registration,
            r.PARTNUM,
            pm.DESCRIPTION AS PartDescription,
            LEFT(ata.ATA, 2) AS ATA,
            CASE 
                WHEN edtopn.PartNumber IS NOT NULL THEN 'YES'
                ELSE 'NO'
            END AS [EDTO Significant]
        FROM r 
            INNER JOIN pm ON r.PARTNUM = pm.PARTNUM
            INNER JOIN rct ON r.REC_COMP_ID = rct.REC_COMP_ID
            INNER JOIN rtcl ON rct.REC_COMP_TIMELINE_ID = rtcl.REC_COMP_TIMELINE_ID
            INNER JOIN rr ON rtcl.REC_TASK_COMP_LOG_ID = rr.REC_TASK_COMP_LOG_ID
            INNER JOIN rt ON rtcl.REC_TASK_ID = rt.REC_TASK_ID
            INNER JOIN t ON rt.PROD_TASK_ID = t.TASK_ID
            INNER JOIN arct ON rt.ROOT_COMP_TIMELINE_ID = arct.REC_COMP_TIMELINE_ID
            INNER JOIN ra ON arct.REC_COMP_ID = ra.REC_COMP_ID
            INNER JOIN rtclt ON rtcl.REC_TASK_COMP_LOG_TYPE_ID = rtclt.REC_TASK_COMP_LOG_TYPE_ID
            INNER JOIN ac ON ac.[A/C Rego] = ra.AIRCRAFT
            LEFT JOIN edtopn ON edtopn.Template = ac.TEMPLATE AND edtopn.PartNumber = r.PARTNUM
            LEFT JOIN ata ON ata.ATA_ID = t.ATA_ID
    )
    SELECT r.Period,
        r.FleetGroup,
        r.Registration,
        r.PARTNUM AS [Part Number],
        r.PartDescription AS [Description],
        rb.ATA,
        r.[EDTO Significant],
        COUNT(*) AS MonthRemovals
    FROM Removals r
        LEFT JOIN (
            SELECT rb.PARTNUM,
                CAST(MIN(CAST(ATA AS INT)) AS VARCHAR) AS ATA
            FROM Removals rb
            WHERE ATA <> '00'
            GROUP BY rb.PARTNUM
        ) AS rb ON rb.PARTNUM = r.PARTNUM
    WHERE FleetGroup IS NOT NULL
    GROUP BY FleetGroup, Period, r.PARTNUM, Registration, rb.ATA, PartDescription, [EDTO Significant]