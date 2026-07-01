-- CREATE OR ALTER VIEW rel.ReportIncidents AS
    WITH ac AS (
        SELECT [A/C Rego],
            UPPER([Aircraft Type]) AS FleetGroup
        FROM rel.DimActiveAircraft
    ), i AS (
        SELECT CAST(DateOccurred AS DATE) AS DateOccurred,
            Rego AS Registration,
            ATA,
            EventDescription AS [Defect Description],
            MajorDefect,
            Diversion,
            IFSD,
            EngineIncident,
            UER,
            HSABTO,
            EDTO
        FROM camo01.Incidents
    )
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, i.DateOccurred), 0) AS Period,
        i.DateOccurred,
        ac.FleetGroup,
        i.Registration AS [Aircraft],
        i.ATA,
        i.[Defect Description],
        i.MajorDefect,
        i.Diversion,
        i.IFSD,
        i.EngineIncident,
        i.UER,
        i.HSABTO,
        i.EDTO
    FROM i
        INNER JOIN ac ON i.Registration = ac.[A/C Rego]