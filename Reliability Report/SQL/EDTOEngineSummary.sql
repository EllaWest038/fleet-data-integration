-- CREATE OR ALTER VIEW rel.ReportEDTOEngineSummary AS
    WITH ac AS (
        SELECT [A/C Rego]
        FROM rel.DimActiveAircraft
        WHERE IsEDTO = 1
    ), cn AS (
        SELECT CC_NAME_ID,
            UPPER(CALC_NAME) AS CALC_NAME
        FROM wa.CC_NAME
        WHERE UPPER(CALC_NAME) IN ('HOURS', 'A/F CYCLES', 'ENGINE CYCLES')
    ), mclo AS (
        SELECT MAC_COMP_LINK_OCCR_ID,
            POSITION_PATH,
            CASE
                WHEN UPPER(POSITION_PATH) LIKE '%-R%' THEN 'Right'
                WHEN UPPER(POSITION_PATH) LIKE '%-L%' THEN 'Left'
            END AS Position
        FROM wa.MAC_COMP_LINK_OCCR
        WHERE LEFT(POSITION_PATH, 4) IN ('400:', '410:', '420:')
    ), mtc AS (
        SELECT MAC_TEMPL_CC_ID,
            CC_NAME_ID
        FROM wa.MAC_TEMPL_CC
    ), pm AS (
        SELECT PARTNUM
        FROM wa.PART_MASTER
        WHERE UPPER(DESCRIPTION) = 'ENGINE'
    ), r AS (
        SELECT REC_COMP_ID,
            PARTNUM,
            SERIALNUM
        FROM wa.ROTSTOCK
    ), ra AS (
        SELECT REC_COMP_ID,
            REPLACE(AIRCRAFT, '--', '-') AS AIRCRAFT,
            BASE
        FROM wa.REC_AIRCRAFT
        WHERE AIRCRAFT LIKE 'VH%'
            AND DATE_CLOSED IS NULL
    ), racc AS (
        SELECT AIRCRAFT_COMP_ID,
            MAC_TEMPL_CC_ID,
            ACCUMULATED_TOTAL
        FROM wa.REC_AC_CURRENT_CC
    ), ras AS (
        SELECT REC_COMP_ID,
            CURR_MAC_COMP_LINK_OCCR_ID,
            LAST_REC_TASK_COMP_LOG_ID
        FROM wa.REC_ASSEMBLY
    ), rc AS (
        SELECT REC_COMP_ID,
            REC_COMP_TYPE_ID
        FROM wa.REC_COMP
    ), rct AS (
        SELECT REC_COMP_TIMELINE_ID,
            REC_COMP_ID,
            REC_AC_FLIGHTLOG_ID,
            TIMELINE_DATE
        FROM wa.REC_COMP_TIMELINE
    ), rctc AS (
        SELECT REC_COMP_TIMELINE_ID,
            CC_NAME_ID,
            ACCUMULATED_VALUE
        FROM wa.REC_COMP_TIMELINE_CC
    ), rcty AS (
        SELECT REC_COMP_TYPE_ID,
            UPPER(DISPLAY) AS DISPLAY
        FROM wa.REC_COMP_TYPE
        WHERE UPPER(DISPLAY) = 'AIRCRAFT'
    ), rt AS (
        SELECT REC_TASK_ID,
            ROOT_COMP_TIMELINE_ID
        FROM wa.REC_TASK
    ), rtcl AS (
        SELECT REC_TASK_COMP_LOG_ID,
            REC_TASK_COMP_LOG_TYPE_ID,
            REC_COMP_TIMELINE_ID,
            REC_TASK_ID
        FROM wa.REC_TASK_COMP_LOG
    ), rtclt AS (
        SELECT REC_TASK_COMP_LOG_TYPE_ID,
            UPPER(DISPLAY) AS DISPLAY
        FROM wa.REC_TASK_COMP_LOG_TYPE
        WHERE UPPER(DISPLAY) IN ('PART ON', 'ACCUM ASSY ON')
    ), racc_stats AS (
        SELECT ra.REC_COMP_ID,
            ra.AIRCRAFT,
            cn.CALC_NAME,
            racc.ACCUMULATED_TOTAL
        FROM ra
            INNER JOIN racc ON ra.REC_COMP_ID = racc.AIRCRAFT_COMP_ID
            INNER JOIN mtc ON racc.MAC_TEMPL_CC_ID = mtc.MAC_TEMPL_CC_ID
            INNER JOIN cn ON cn.CC_NAME_ID = mtc.CC_NAME_ID
    ), racc_p AS (
        SELECT REC_COMP_ID,
            AIRCRAFT,
            [HOURS] AS CURRENT_HOURS,
            [A/F CYCLES] AS CURRENT_CYCLES,
            [ENGINE CYCLES] AS CURRENT_ENGINECYCLES
        FROM racc_stats
        PIVOT (
            MAX(ACCUMULATED_TOTAL)
            FOR CALC_NAME IN (
                [HOURS],
                [A/F CYCLES],
                [ENGINE CYCLES]
            )
        ) AS PVT
    ), rct_stats AS (
        SELECT rct.REC_COMP_TIMELINE_ID,
            rct.REC_COMP_ID,
            cn.CALC_NAME,
            rctc.ACCUMULATED_VALUE
        FROM rct
            LEFT JOIN rctc ON rct.REC_COMP_TIMELINE_ID = rctc.REC_COMP_TIMELINE_ID
            INNER JOIN cn ON rctc.CC_NAME_ID = cn.CC_NAME_ID
    ), rct_p AS (
        SELECT REC_COMP_TIMELINE_ID,
            REC_COMP_ID,
            [HOURS] AS TIMELINE_HOURS,
            [ENGINE CYCLES] AS TIMELINE_ENGINECYCLES
        FROM rct_stats
        PIVOT (
            MAX(ACCUMULATED_VALUE)
            FOR CALC_NAME IN (
                [HOURS],
                [ENGINE CYCLES]
            )
        ) AS PVT
    ), part_hours AS (
        SELECT ras.REC_COMP_ID,
            rct_p.TIMELINE_HOURS + racc_p.CURRENT_HOURS - rct_p_a.TIMELINE_HOURS AS HOURS_SINCE_NEW,
            rct_p.TIMELINE_ENGINECYCLES + racc_p.CURRENT_ENGINECYCLES - rct_p_a.TIMELINE_ENGINECYCLES  AS ENGINECYCLES_SINCE_NEW,
            racc_p.AIRCRAFT AS AIRCRAFT_INSTALLED,
            mclo.Position
        FROM ras
            INNER JOIN mclo ON ras.CURR_MAC_COMP_LINK_OCCR_ID = mclo.MAC_COMP_LINK_OCCR_ID
            INNER JOIN rtcl ON ras.LAST_REC_TASK_COMP_LOG_ID = rtcl.REC_TASK_COMP_LOG_ID
            INNER JOIN rtclt ON rtcl.REC_TASK_COMP_LOG_TYPE_ID = rtclt.REC_TASK_COMP_LOG_TYPE_ID
            INNER JOIN rct_p ON rtcl.REC_COMP_TIMELINE_ID = rct_p.REC_COMP_TIMELINE_ID
            INNER JOIN rt ON rtcl.REC_TASK_ID = rt.REC_TASK_ID
            INNER JOIN rct_p AS rct_p_a ON rt.ROOT_COMP_TIMELINE_ID = rct_p_a.REC_COMP_TIMELINE_ID
            INNER JOIN rc ON rct_p_a.REC_COMP_ID = rc.REC_COMP_ID
            INNER JOIN rcty ON rc.REC_COMP_TYPE_ID = rcty.REC_COMP_TYPE_ID
            INNER JOIN racc_p ON rct_p_a.REC_COMP_ID = racc_p.REC_COMP_ID
    )
    SELECT part_hours.AIRCRAFT_INSTALLED AS Aircraft,
        part_hours.Position,
        r.SERIALNUM AS [Engine S/N],
        ROUND(CAST(part_hours.HOURS_SINCE_NEW AS FLOAT), 1) AS [Engine TSN],
        CAST(part_hours.ENGINECYCLES_SINCE_NEW AS INT) AS [Engine CSN]
    FROM r
        INNER JOIN pm ON pm.PARTNUM = r.PARTNUM
        INNER JOIN part_hours ON r.REC_COMP_ID = part_hours.REC_COMP_ID
        INNER JOIN ac ON ac.[A/C Rego] = AIRCRAFT_INSTALLED