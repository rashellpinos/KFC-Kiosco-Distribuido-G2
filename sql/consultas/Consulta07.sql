USE KFC_Kiosco1;
GO
-- 7. Clientes que compraron en mas de un nodo
SELECT t.identificacion, t.cliente, COUNT(DISTINCT t.nodo) AS nodos FROM (
SELECT 'Cumbaya' AS nodo, c.identificacion COLLATE DATABASE_DEFAULT AS identificacion, (c.nombres+' '+ISNULL(c.apellidos,'')) COLLATE DATABASE_DEFAULT AS cliente FROM KFC_Kiosco1.dbo.PEDIDO d JOIN KFC_Kiosco1.dbo.CLIENTE c ON c.id_cliente=d.id_cliente WHERE c.id_cliente<>1
UNION ALL
SELECT 'Sangolqui' AS nodo, c.identificacion COLLATE DATABASE_DEFAULT AS identificacion, (c.nombres+' '+ISNULL(c.apellidos,'')) COLLATE DATABASE_DEFAULT AS cliente FROM KIOSCO2.KFC_Kiosco2.dbo.PEDIDO d JOIN KIOSCO2.KFC_Kiosco2.dbo.CLIENTE c ON c.id_cliente=d.id_cliente WHERE c.id_cliente<>1
UNION ALL
SELECT 'Norte y Sur' AS nodo, c.identificacion COLLATE DATABASE_DEFAULT AS identificacion, (c.nombres+' '+ISNULL(c.apellidos,'')) COLLATE DATABASE_DEFAULT AS cliente FROM KIOSCO3.KFC_Kiosco3.dbo.PEDIDO d JOIN KIOSCO3.KFC_Kiosco3.dbo.CLIENTE c ON c.id_cliente=d.id_cliente WHERE c.id_cliente<>1
) t GROUP BY t.identificacion, t.cliente HAVING COUNT(DISTINCT t.nodo)>1;
GO
