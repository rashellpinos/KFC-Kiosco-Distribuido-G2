USE KFC_Kiosco1;
GO
-- 9. Ticket promedio por nodo y tipo de consumo
SELECT 'Cumbaya' AS nodo, d.tipo_consumo COLLATE DATABASE_DEFAULT AS tipo, CAST(AVG(f.valor_total) AS DECIMAL(10,2)) AS promedio FROM KFC_Kiosco1.dbo.PEDIDO d JOIN KFC_Kiosco1.dbo.CABECERA_FACTURA f ON f.id_pedido=d.id_pedido GROUP BY d.tipo_consumo
UNION ALL
SELECT 'Sangolqui' AS nodo, d.tipo_consumo COLLATE DATABASE_DEFAULT AS tipo, CAST(AVG(f.valor_total) AS DECIMAL(10,2)) AS promedio FROM KIOSCO2.KFC_Kiosco2.dbo.PEDIDO d JOIN KIOSCO2.KFC_Kiosco2.dbo.CABECERA_FACTURA f ON f.id_pedido=d.id_pedido GROUP BY d.tipo_consumo
UNION ALL
SELECT 'Norte y Sur' AS nodo, d.tipo_consumo COLLATE DATABASE_DEFAULT AS tipo, CAST(AVG(f.valor_total) AS DECIMAL(10,2)) AS promedio FROM KIOSCO3.KFC_Kiosco3.dbo.PEDIDO d JOIN KIOSCO3.KFC_Kiosco3.dbo.CABECERA_FACTURA f ON f.id_pedido=d.id_pedido GROUP BY d.tipo_consumo;
GO
