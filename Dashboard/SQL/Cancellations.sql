-- CREATE OR ALTER VIEW rel.Cancellations AS
    WITH TimeZone AS (
        SELECT IataCode,
            WindowsTimeZone
        FROM av8.Port
    ), Flights AS (
        SELECT SectorDateLocal,
            ScheduledDepartureUtc,
            ISNULL(RegistrationPrefix, PreviousRegistrationPrefix) + '-' + ISNULL(Registration, PreviousRegistration) AS Registration,
            UPPER(FleetGroup) AS [Aircraft Type],
            Designator + FlightNumber + ISNULL(Suffix, '') AS FlightNumber,
            ISNULL(OtpAgreedClientId, ClientId) AS ClientId,
            ClientCode,
            UPPER(ISNULL(ActualPortFrom, PortFrom)) AS PortFrom,
            UPPER(ISNULL(ActualPortTo, PortTo)) AS PortTo,
            OtpRootCauseComment,
            OtpCompanyAttributableType
        FROM av8.Flight 
        WHERE UPPER(FlightStatus) IN ('CNL', 'CANCELLED') 
            AND OtpCompanyAttributable = 1
            AND COALESCE(OtpExcluded, ~IncludeInOnTimePerformance, 0) = 0
    ), Clients AS (
        SELECT Id,
            ClientCode,
            UPPER(TRIM(ClientName)) AS ClientName
        FROM av8.Client
    )
    SELECT f.SectorDateLocal,
        (f.ScheduledDepartureUtc AT TIME ZONE 'UTC') AT TIME ZONE p.WindowsTimeZone AS ScheduledDepartureLocal,
        f.Registration,
        f.[Aircraft Type],
        f.FlightNumber,
        c.ClientName,
        f.PortFrom,
        f.PortTo,
        f.OtpRootCauseComment,
        f.OtpCompanyAttributableType
    FROM Flights f
        LEFT JOIN TimeZone p ON p.IataCode = f.PortFrom
        LEFT JOIN Clients c ON c.Id = f.ClientId OR (f.ClientId IS NULL AND c.ClientCode = f.ClientCode)