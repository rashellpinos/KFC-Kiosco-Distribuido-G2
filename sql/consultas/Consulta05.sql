USE KFC_Kiosco1;
GO
-- 5. Productos adicionales mas vendidos
SELECT TOP 5 t.nombre, SUM(t.cantidad) AS vendidos FROM (
SELECT x.nombre COLLATE DATABASE_DEFAULT AS nombre, d.cantidad FROM KFC_Kiosco1.dbo.DETALLE_PEDIDO d JOIN KFC_Kiosco1.dbo.PRODUCTO x ON x.id_producto=d.id_producto
UNION ALL
SELECT x.nombre COLLATE DATABASE_DEFAULT AS nombre, d.cantidad FROM KIOSCO2.KFC_Kiosco2.dbo.DETALLE_PEDIDO d JOIN KIOSCO2.KFC_Kiosco2.dbo.PRODUCTO x ON x.id_producto=d.id_producto
UNION ALL
SELECT x.nombre COLLATE DATABASE_DEFAULT AS nombre, d.cantidad FROM KIOSCO3.KFC_Kiosco3.dbo.DETALLE_PEDIDO d JOIN KIOSCO3.KFC_Kiosco3.dbo.PRODUCTO x ON x.id_producto=d.id_producto
) t GROUP BY t.nombre ORDER BY vendidos DESC;
GO
