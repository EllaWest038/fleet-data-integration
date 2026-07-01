-- CREATE OR ALTER VIEW rel.ProgramTaskFindings AS
    WITH mc AS (
        SELECT MAC_CHECK_ID,
            MAC_CHECK_NAME
        FROM wa.MAC_CHECK
    ), mco AS (
        SELECT MAC_COMP_ID,
            MAC_COMP_NAME
        FROM wa.MAC_COMP
    ), mcr AS (
        SELECT MAC_CHECK_REV_ID,
            MAC_CHECK_ID
        FROM wa.MAC_CHECK_REV
        WHERE CLOSED = 0
    ), mcp AS (
        SELECT POSITION_NAME,
            MAC_COMP_POS_ID,
            MAC_COMP_ID
        FROM wa.MAC_COMP_POS
    ), mit AS (
        SELECT MAC_INTVL_TYPE_ID,
            DISPLAY
        FROM wa.MAC_INTVL_TYPE
        -- WHERE DISPLAY = 'Repetitive'
    ), mp AS (
        SELECT MAC_PHASE_ID,
            MAC_CHECK_REV_ID
        FROM wa.MAC_PHASE
        WHERE DELETED = 0
    ), mt AS (
        SELECT MAC_TASK_ID,
            MAC_TASK_TYPE_ID,
            MAC_TASK_NAME
        FROM wa.MAC_TASK
    ), mtd AS (
        SELECT MAC_TASK_REV_ID,
            MAC_INTVL_TYPE_ID
        FROM wa.MAC_TASK_DETL mtd
    ), mtlo AS (
        SELECT MAC_TASK_LINK_OCCR_ID,
            MAC_COMP_LINK_OCCR_ID,
            ZONE_MAC_POS_ID
        FROM wa.MAC_TASK_LINK_OCCR
    ), mtr AS (
        SELECT MAC_TASK_REV_ID,
            MAC_TASK_ID
        FROM wa.MAC_TASK_REV
    ), pd AS (
        SELECT PROD_DEFECT_ID,
            PARENT_TASK_ID,
            DEFECT_DATE
        FROM wa.PROD_DEFECT
        WHERE DEFECT_DATE IS NULL
            OR DEFECT_DATE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -120, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
    ), ra AS (
        SELECT REC_COMP_ID,
            REPLACE(AIRCRAFT, '--', '-') AS AIRCRAFT
        FROM wa.REC_AIRCRAFT
        WHERE AIRCRAFT LIKE 'VH%'
    ), rct AS (
        SELECT REC_COMP_TIMELINE_ID,
            CAST(TIMELINE_DATE AS DATE) AS TIMELINE_DATE
        FROM wa.REC_COMP_TIMELINE
        WHERE TIMELINE_DATE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -120, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)
    ), rcp AS (
        SELECT MAC_PHASE_ID,
            REC_CHECK_PHASE_ID
        FROM wa.REC_CHECK_PHASE
        WHERE DELETED = 0
    ), rt AS (
        SELECT SUBJECT_REC_COMP_ID,
            MAC_TASK_REV_ID,
            MAC_TASK_LINK_OCCR_ID,
            REC_CHECK_PHASE_ID,
            PROD_TASK_ID,
            ROOT_COMP_TIMELINE_ID,
            PROD_DEFECT_ID
        FROM wa.REC_TASK
        WHERE DELETED = 0
    ), t AS (
        SELECT TASK_ID,
            WORKNUM,
            BASE,
            SHORTDESCR,
            ATA_ID,
            DTE,
            DESCR
        FROM wa.TASK
        WHERE STATUS = 'C'
            AND DTE >= DATEADD(MONTH, DATEDIFF(MONTH, 0, DATEADD(MONTH, -120, (GETDATE() AT TIME ZONE 'UTC') AT TIME ZONE 'AUS Eastern Standard Time')), 0)            
    ), wo AS (
        SELECT WORKNUM,
            DESCR
        FROM wa.WORKORD
    ), Checks AS (
        SELECT rcp.REC_CHECK_PHASE_ID,
            mc.MAC_CHECK_NAME
        FROM rcp
            INNER JOIN mp ON rcp.MAC_PHASE_ID = mp.MAC_PHASE_ID
            INNER JOIN mcr ON mp.MAC_CHECK_REV_ID = mcr.MAC_CHECK_REV_ID
            INNER JOIN mc ON mcr.MAC_CHECK_ID = mc.MAC_CHECK_ID
    ), TaskPerformances AS (
        SELECT rct.TIMELINE_DATE,
            ra.AIRCRAFT AS Rego,
            t.BASE, 
            -- wo.DESCR AS WODescription,
            CASE
                WHEN wo.DESCR LIKE 'HM%' THEN 1
                ELSE 0
            END AS IsHM,
            mt.MAC_TASK_NAME, 
            t.SHORTDESCR,
            mco.MAC_COMP_NAME AS Zone,
            Checks.MAC_CHECK_NAME, 
            t.TASK_ID,
            mit.DISPLAY AS Interval
        FROM rt
            INNER JOIN mtd ON rt.MAC_TASK_REV_ID = mtd.MAC_TASK_REV_ID
            INNER JOIN mtr ON rt.MAC_TASK_REV_ID = mtr.MAC_TASK_REV_ID
            INNER JOIN mt ON mtr.MAC_TASK_ID = mt.MAC_TASK_ID
            INNER JOIN mtlo ON rt.MAC_TASK_LINK_OCCR_ID = mtlo.MAC_TASK_LINK_OCCR_ID 
            INNER JOIN mcp ON mtlo.ZONE_MAC_POS_ID = mcp.MAC_COMP_POS_ID
            INNER JOIN mco ON mcp.MAC_COMP_ID = mco.MAC_COMP_ID
            INNER JOIN t ON rt.PROD_TASK_ID = t.TASK_ID
            INNER JOIN wo ON t.WORKNUM = wo.WORKNUM
            INNER JOIN rct ON rt.ROOT_COMP_TIMELINE_ID = rct.REC_COMP_TIMELINE_ID
            INNER JOIN ra ON rt.SUBJECT_REC_COMP_ID = ra.REC_COMP_ID
            LEFT JOIN mit ON mit.MAC_INTVL_TYPE_ID = mtd.MAC_INTVL_TYPE_ID
            LEFT JOIN Checks ON rt.REC_CHECK_PHASE_ID = Checks.REC_CHECK_PHASE_ID
    ), ChildTasks AS (
        SELECT pd.PARENT_TASK_ID,
            t.DESCR AS ChildTaskDescription,
            CASE
                WHEN t.DESCR LIKE '%CORRO%' THEN 1
                ELSE 0
            END AS IsCorrosion
        FROM t
            INNER JOIN rt ON t.TASK_ID = rt.PROD_TASK_ID
            INNER JOIN pd ON rt.PROD_DEFECT_ID = pd.PROD_DEFECT_ID
        WHERE rt.MAC_TASK_REV_ID IS NULL
    )
    SELECT TaskPerformances.TIMELINE_DATE,
        TaskPerformances.Rego,
        TaskPerformances.BASE,
        -- TaskPerformances.WODescription,
        TaskPerformances.IsHM,
        TaskPerformances.MAC_TASK_NAME AS ProgramTask,
        TaskPerformances.SHORTDESCR AS ProgramTaskDescription,
        CASE
            WHEN TaskPerformances.Zone LIKE '[0-9][0-9][0-9]' THEN LEFT(TaskPerformances.Zone, 1) + '00'
            WHEN TaskPerformances.Zone LIKE '[0-9][0-9][0-9]/[0-9][0-9][0-9]'
                AND LEFT(TaskPerformances.Zone, 1) = SUBSTRING(TaskPerformances.Zone, 5, 1)
            THEN LEFT(TaskPerformances.Zone, 1) + '00'
            WHEN TaskPerformances.Zone LIKE '[0-9][0-9][0-9]/[0-9][0-9][0-9]'
                THEN LEFT(TaskPerformances.Zone, 1) + '00/' + SUBSTRING(TaskPerformances.Zone, 5, 1) + '00'
            ELSE TaskPerformances.Zone
        END AS ZoneGeneral,
        TaskPerformances.Zone,
        TaskPerformances.MAC_CHECK_NAME AS PerformedCheck,
        ChildTasks.ChildTaskDescription,
        ChildTasks.IsCorrosion,
        TaskPerformances.Interval
    FROM TaskPerformances
        INNER JOIN ChildTasks ON TaskPerformances.TASK_ID = ChildTasks.PARENT_TASK_ID
    -- ORDER BY TIMELINE_DATE, Rego, MAC_TASK_NAME