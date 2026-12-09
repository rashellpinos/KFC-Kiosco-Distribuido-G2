USE KFC_Kiosco1;
GO
-- 6. Recaudacion por forma de pago
SELECT t.forma_pago, SUM(t.monto) AS total FROM (
SELECT f.nombre COLLATE DATABASE_DEFAULT AS forma_pago, g.monto FROM KFC_Kiosco1.dbo.PAGO g JOIN KFC_Kiosco1.dbo.FORMA_PAGO f ON f.id_forma_pago=g.id_forma_pago WHERE g.estado='Aprobado'
UNION ALL
SELECT f.nombre COLLATE DATABASE_DEFAULT AS forma_pago, g.monto FROM KIOSCO2.KFC_Kiosco2.dbo.PAGO g JOIN KIOSCO2.KFC_Kiosco2.dbo.FORMA_PAGO f ON f.id_forma_pago=g.id_forma_pago WHERE g.estado='Aprobado'
UNION ALL
SELECT f.nombre COLLATE DATABASE_DEFAULT AS forma_pago, g.monto FROM KIOSCO3.KFC_Kiosco3.dbo.PAGO g JOIN KIOSCO3.KFC_Kiosco3.dbo.FORMA_PAGO f ON f.id_forma_pago=g.id_forma_pago WHERE g.estado='Aprobado'
) t GROUP BY t.forma_pago ORDER BY total DESC;
GO
