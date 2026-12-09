USE KFC_Kiosco1;
GO
-- 10. Menu replicado con precio distinto (vacio = consistente)
SELECT 'Sangolqui' AS nodo, a.codigo, a.precio_unitario AS local, b.precio_unitario AS remoto
FROM KFC_Kiosco1.dbo.PRODUCTO a LEFT JOIN KIOSCO2.KFC_Kiosco2.dbo.PRODUCTO b ON b.codigo COLLATE DATABASE_DEFAULT = a.codigo COLLATE DATABASE_DEFAULT
WHERE b.codigo IS NULL OR b.precio_unitario <> a.precio_unitario
UNION ALL
SELECT 'Norte y Sur' AS nodo, a.codigo, a.precio_unitario AS local, b.precio_unitario AS remoto
FROM KFC_Kiosco1.dbo.PRODUCTO a LEFT JOIN KIOSCO3.KFC_Kiosco3.dbo.PRODUCTO b ON b.codigo COLLATE DATABASE_DEFAULT = a.codigo COLLATE DATABASE_DEFAULT
WHERE b.codigo IS NULL OR b.precio_unitario <> a.precio_unitario;
GO
