-- CREATE OR ALTER VIEW rel.UnscheduledRemovals AS
    WITH r AS (
        SELECT PARTNUM,
            REC_COMP_ID
        FROM wa.ROTSTOCK
    ), rct AS (
        SELECT REC_COMP_ID,
            REC_COMP_TIMELINE_ID,
            TIMELINE_DATE
        FROM wa.REC_COMP_TIMELINE
        WHERE TIMELINE_DATE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
    ), rtcl AS (
        SELECT REC_COMP_TIMELINE_ID,
            REC_TASK_COMP_LOG_ID,
            REC_TASK_ID,
            REC_TASK_COMP_LOG_TYPE_ID
        FROM wa.REC_TASK_COMP_LOG
    ), rr AS (
        SELECT REC_TASK_COMP_LOG_ID,
            Omit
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
            BASE
        FROM wa.TASK
        WHERE STATUS IN ('C', 'I/P', 'M/C')
    ), ra AS (
        SELECT AIRCRAFT,
            REC_COMP_ID
        FROM wa.REC_AIRCRAFT
    ), rtclt AS (
        SELECT REC_TASK_COMP_LOG_TYPE_ID
        FROM wa.REC_TASK_COMP_LOG_TYPE
        WHERE DISPLAY = 'Part Off'
    ), ac AS (
        SELECT [A/C Rego],
            TEMPLATE
        FROM rel.DimActiveAircraft
    )
    SELECT CAST(rct.TIMELINE_DATE AS DATE) AS TIMELINE_DATE,
        RIGHT(ra.AIRCRAFT, 3) AS Registration,
        t.BASE,
        r.PARTNUM
    FROM r 
        INNER JOIN rct ON r.REC_COMP_ID = rct.REC_COMP_ID
        INNER JOIN rtcl ON rct.REC_COMP_TIMELINE_ID = rtcl.REC_COMP_TIMELINE_ID
        
        INNER JOIN rt ON rtcl.REC_TASK_ID = rt.REC_TASK_ID
        INNER JOIN t ON rt.PROD_TASK_ID = t.TASK_ID
        INNER JOIN rct arct ON rt.ROOT_COMP_TIMELINE_ID = arct.REC_COMP_TIMELINE_ID
        INNER JOIN ra ON arct.REC_COMP_ID = ra.REC_COMP_ID
        INNER JOIN rtclt ON rtcl.REC_TASK_COMP_LOG_TYPE_ID = rtclt.REC_TASK_COMP_LOG_TYPE_ID
        INNER JOIN ac ON ac.[A/C Rego] = ra.AIRCRAFT
        INNER JOIN rr ON rtcl.REC_TASK_COMP_LOG_ID = rr.REC_TASK_COMP_LOG_ID
    -- WHERE ISNULL(rr.Omit, 0) = 0