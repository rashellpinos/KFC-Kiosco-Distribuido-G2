USE KFC_Kiosco1;
GO
-- 8. Pedidos no entregados en todos los nodos
SELECT 'Cumbaya' AS nodo, numero_orden, fecha_hora, estado COLLATE DATABASE_DEFAULT AS estado FROM KFC_Kiosco1.dbo.PEDIDO WHERE estado<>'Entregado'
UNION ALL
SELECT 'Sangolqui' AS nodo, numero_orden, fecha_hora, estado COLLATE DATABASE_DEFAULT AS estado FROM KIOSCO2.KFC_Kiosco2.dbo.PEDIDO WHERE estado<>'Entregado'
UNION ALL
SELECT 'Norte y Sur' AS nodo, numero_orden, fecha_hora, estado COLLATE DATABASE_DEFAULT AS estado FROM KIOSCO3.KFC_Kiosco3.dbo.PEDIDO WHERE estado<>'Entregado'
ORDER BY fecha_hora;
GO
