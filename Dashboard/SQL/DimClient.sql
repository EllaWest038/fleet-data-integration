-- CREATE OR ALTER VIEW rel.DimClient AS
    SELECT Id,
        ClientCode,
        UPPER(TRIM(ClientName)) AS ClientName
    FROM av8.Client
    WHERE Active = 1
        AND Deleted = 0