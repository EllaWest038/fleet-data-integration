-- CREATE OR ALTER VIEW rel.UnscheduledRemovalsWithHours AS
    WITH r AS (
        SELECT PARTNUM,
            REC_COMP_ID
        FROM wa.ROTSTOCK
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
            BASE
        FROM wa.TASK
        WHERE STATUS IN ('C', 'I/P', 'M/C')
    ), ra AS (
        SELECT AIRCRAFT,
            REC_COMP_ID
        FROM wa.REC_AIRCRAFT
    ), rtclt AS (
        SELECT REC_TASK_COMP_LOG_TYPE_ID,
            DISPLAY
        FROM wa.REC_TASK_COMP_LOG_TYPE
        WHERE DISPLAY IN ('Part Off', 'Part On', 'Accum Assy On')
    ), ac AS (
        SELECT [A/C Rego],
            TEMPLATE
        FROM rel.DimActiveAircraft
    ), cn AS (
        SELECT CC_NAME_ID
        FROM wa.CC_NAME
        WHERE CALC_NAME = 'Hours'
    ), rctc AS (
        SELECT REC_COMP_TIMELINE_ID,
            REC_COMP_TIMELINE_CC_ID,
            ACCUMULATED_VALUE,
            CC_NAME_ID
        FROM wa.REC_COMP_TIMELINE_CC
    ), component_hours AS (
        SELECT REC_COMP_TIMELINE_ID,
            ACCUMULATED_VALUE,
            ROW_NUMBER() OVER (
                PARTITION BY rctc.REC_COMP_TIMELINE_ID
                ORDER BY rctc.REC_COMP_TIMELINE_CC_ID DESC
            ) AS rn
        FROM rctc
            INNER JOIN cn ON cn.CC_NAME_ID = rctc.CC_NAME_ID
    ), component_hours_filtered AS (
        SELECT REC_COMP_TIMELINE_ID,
            ACCUMULATED_VALUE AS Hours
        FROM component_hours
        WHERE rn = 1
    ), timeline AS (
        SELECT rct.REC_COMP_TIMELINE_ID,
            rct.REC_COMP_ID,
            rct.TIMELINE_DATE,
            ch.Hours
        FROM rct
            LEFT JOIN component_hours_filtered ch ON ch.REC_COMP_TIMELINE_ID = rct.REC_COMP_TIMELINE_ID
    ), installations AS (
        SELECT timeline.REC_COMP_ID,
            arct.REC_COMP_ID AS AC_REC_COMP_ID,
            rtcl.REC_TASK_COMP_LOG_ID,
            timeline.Hours
        FROM r
            INNER JOIN timeline ON r.REC_COMP_ID = timeline.REC_COMP_ID
            INNER JOIN rtcl ON timeline.REC_COMP_TIMELINE_ID = rtcl.REC_COMP_TIMELINE_ID
            INNER JOIN rt ON rtcl.REC_TASK_ID = rt.REC_TASK_ID
            INNER JOIN t ON rt.PROD_TASK_ID = t.TASK_ID
            INNER JOIN rct arct ON rt.ROOT_COMP_TIMELINE_ID = arct.REC_COMP_TIMELINE_ID
            INNER JOIN ra ON arct.REC_COMP_ID = ra.REC_COMP_ID
            INNER JOIN rtclt ON rtcl.REC_TASK_COMP_LOG_TYPE_ID = rtclt.REC_TASK_COMP_LOG_TYPE_ID AND rtclt.DISPLAY IN ('Part On', 'Accum Assy On')
    ), removals AS (
        SELECT CAST(timeline.TIMELINE_DATE AS DATE) AS TIMELINE_DATE,
            RIGHT(ra.AIRCRAFT, 3) AS Registration,
            t.BASE,
            r.PARTNUM,
            installations.Hours AS HoursWhenInstalled,
            timeline.Hours AS HoursWhenRemoved,
            ROW_NUMBER() OVER (PARTITION BY timeline.REC_COMP_ID, arct.REC_COMP_ID, rtcl.REC_TASK_COMP_LOG_ID ORDER BY installations.REC_TASK_COMP_LOG_ID DESC) AS rn
        FROM r 
            INNER JOIN timeline ON r.REC_COMP_ID = timeline.REC_COMP_ID
            INNER JOIN rtcl ON timeline.REC_COMP_TIMELINE_ID = rtcl.REC_COMP_TIMELINE_ID
            INNER JOIN rr ON rtcl.REC_TASK_COMP_LOG_ID = rr.REC_TASK_COMP_LOG_ID
            INNER JOIN rt ON rtcl.REC_TASK_ID = rt.REC_TASK_ID
            INNER JOIN t ON rt.PROD_TASK_ID = t.TASK_ID
            INNER JOIN rct arct ON rt.ROOT_COMP_TIMELINE_ID = arct.REC_COMP_TIMELINE_ID
            INNER JOIN ra ON arct.REC_COMP_ID = ra.REC_COMP_ID
            INNER JOIN rtclt ON rtcl.REC_TASK_COMP_LOG_TYPE_ID = rtclt.REC_TASK_COMP_LOG_TYPE_ID AND rtclt.DISPLAY = 'Part Off'
            INNER JOIN ac ON ac.[A/C Rego] = ra.AIRCRAFT
            LEFT JOIN installations ON installations.REC_COMP_ID = timeline.REC_COMP_ID AND installations.AC_REC_COMP_ID = arct.REC_COMP_ID AND installations.REC_TASK_COMP_LOG_ID < rtcl.REC_TASK_COMP_LOG_ID
        WHERE timeline.TIMELINE_DATE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -36, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
    )
    SELECT TIMELINE_DATE,
        Registration,
        BASE,
        PARTNUM,
        HoursWhenRemoved - HoursWhenInstalled AS HoursInstalled,
        CASE
            WHEN HoursWhenRemoved - HoursWhenInstalled <= 10 THEN '0-10'
            WHEN HoursWhenRemoved - HoursWhenInstalled <= 100 THEN '11-100'
            WHEN HoursWhenRemoved - HoursWhenInstalled <= 500 THEN '101-500'
            WHEN HoursWhenRemoved - HoursWhenInstalled <= 3000 THEN '501-3000'
            WHEN HoursWhenRemoved - HoursWhenInstalled > 3000 THEN '3000+'
            ELSE 'N/A'
        END AS HoursInstalledCategory
    FROM removals
    WHERE rn = 1