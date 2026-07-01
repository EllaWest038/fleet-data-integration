-- CREATE OR ALTER VIEW rel.ReportMELs AS
    WITH pd AS (
        SELECT PROD_DEFECT_ID,
            DEFECT_DATE,
            CASE
                WHEN LEFT(
                    REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                        TRIM(REPLACE(UPPER(DEFERRAL_NUM), 'MEL', '')),
                        '/', ''), '000', '00'), '01', '1'), '02', '2'), '03', '3'), '04', '4'), '05', '5'), '06', '6'), '07', '7'), '08', '8'), '09', '9'),
                    8
                ) NOT LIKE '%[0-9]' THEN LEFT(
                    REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                        TRIM(REPLACE(UPPER(DEFERRAL_NUM), 'MEL', '')),
                        '/', ''), '000', '00'), '01', '1'), '02', '2'), '03', '3'), '04', '4'), '05', '5'), '06', '6'), '07', '7'), '08', '8'), '09', '9'),
                    7
                )
                ELSE LEFT(
                    REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                        TRIM(REPLACE(UPPER(DEFERRAL_NUM), 'MEL', '')),
                        '/', ''), '000', '00'), '01', '1'), '02', '2'), '03', '3'), '04', '4'), '05', '5'), '06', '6'), '07', '7'), '08', '8'), '09', '9'),
                    8
                )
            END AS DEFERRAL_NUM
        FROM wa.PROD_DEFECT
        WHERE (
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
    ), mr AS (
        SELECT TASK_ID, Omit
        FROM camo01.MaintenanceReview
    ), esm AS (
        SELECT Template,
            REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                MEL,
                '01', '1'), '02', '2'), '03', '3'), '04', '4'), '05', '5'), '06', '6'), '07', '7'), '08', '8'), '09', '9'
            ) AS MEL
        FROM camo01.EDTOSignificantMEL
    ), ac AS (
        SELECT [A/C Rego],
            [Aircraft Type] AS FleetGroup,
            TEMPLATE,
            IsEDTO
        FROM rel.DimActiveAircraft
    )
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, pd.DEFECT_DATE), 0) AS Period,
        CAST(pd.DEFECT_DATE AS DATE) AS DateDeferred,
        CAST(
            CASE
                WHEN t.STATUS IN ('C', 'M/C') THEN ISNULL(rct.TIMELINE_DATE, t.DTE)
                ELSE rct.TIMELINE_DATE
            END AS DATE
        ) AS DateClosed,
        ac.FleetGroup,
        RIGHT(ra.REGISTRATION, 3) AS Registration,
        CASE
            WHEN ata.ATA_ID IS NOT NULL THEN 1
            ELSE 0
        END AS Cabin,
        CASE 
            WHEN esm.MEL IS NOT NULL THEN 1
            ELSE 0
        END AS EDTOCritical,
        ac.IsEDTO
    FROM rt
        INNER JOIN t ON  rt.PROD_TASK_ID = t.TASK_ID 
        INNER JOIN pd ON pd.PROD_DEFECT_ID = rt.PROD_DEFECT_ID 
        INNER JOIN ra ON rt.SUBJECT_REC_COMP_ID = ra.REC_COMP_ID
        INNER JOIN ac ON ra.REGISTRATION = ac.[A/C Rego]
        LEFT JOIN mr ON t.TASK_ID = mr.TASK_ID
        LEFT JOIN ata ON t.ATA_ID = ata.ATA_ID
        LEFT JOIN rct ON rt.REC_COMP_TIMELINE_ID = rct.REC_COMP_TIMELINE_ID
        LEFT JOIN esm ON esm.Template = ac.TEMPLATE AND esm.MEL = pd.DEFERRAL_NUM
    WHERE ISNULL(mr.Omit, 0) = 0