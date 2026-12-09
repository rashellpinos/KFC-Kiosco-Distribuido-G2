/* 10 consultas distribuidas - ejecutar en la VM del KIOSCO 1 */
USE KFC_Kiosco1;
GO

-- 1. Pedidos por nodo
SELECT 'Cumbaya' AS nodo, COUNT(*) AS pedidos FROM KFC_Kiosco1.dbo.PEDIDO
UNION ALL
SELECT 'Sangolqui' AS nodo, COUNT(*) AS pedidos FROM KIOSCO2.KFC_Kiosco2.dbo.PEDIDO
UNION ALL
SELECT 'Norte y Sur' AS nodo, COUNT(*) AS pedidos FROM KIOSCO3.KFC_Kiosco3.dbo.PEDIDO;
GO

-- 2. Total facturado por nodo
SELECT 'Cumbaya' AS nodo, SUM(valor_total) AS total FROM KFC_Kiosco1.dbo.CABECERA_FACTURA WHERE estado='Autorizada'
UNION ALL
SELECT 'Sangolqui' AS nodo, SUM(valor_total) AS total FROM KIOSCO2.KFC_Kiosco2.dbo.CABECERA_FACTURA WHERE estado='Autorizada'
UNION ALL
SELECT 'Norte y Sur' AS nodo, SUM(valor_total) AS total FROM KIOSCO3.KFC_Kiosco3.dbo.CABECERA_FACTURA WHERE estado='Autorizada';
GO

-- 3. Kioscos de toda la cadena
SELECT 'Cumbaya' AS nodo, codigo COLLATE DATABASE_DEFAULT AS codigo, estado COLLATE DATABASE_DEFAULT AS estado FROM KFC_Kiosco1.dbo.KIOSCO
UNION ALL
SELECT 'Sangolqui' AS nodo, codigo COLLATE DATABASE_DEFAULT AS codigo, estado COLLATE DATABASE_DEFAULT AS estado FROM KIOSCO2.KFC_Kiosco2.dbo.KIOSCO
UNION ALL
SELECT 'Norte y Sur' AS nodo, codigo COLLATE DATABASE_DEFAULT AS codigo, estado COLLATE DATABASE_DEFAULT AS estado FROM KIOSCO3.KFC_Kiosco3.dbo.KIOSCO;
GO

-- 4. Combos mas vendidos
SELECT t.nombre, SUM(t.cantidad) AS vendidos FROM (
SELECT c.nombre COLLATE DATABASE_DEFAULT AS nombre, d.cantidad FROM KFC_Kiosco1.dbo.DETALLE_PEDIDO d JOIN KFC_Kiosco1.dbo.COMBO c ON c.id_combo=d.id_combo
UNION ALL
SELECT c.nombre COLLATE DATABASE_DEFAULT AS nombre, d.cantidad FROM KIOSCO2.KFC_Kiosco2.dbo.DETALLE_PEDIDO d JOIN KIOSCO2.KFC_Kiosco2.dbo.COMBO c ON c.id_combo=d.id_combo
UNION ALL
SELECT c.nombre COLLATE DATABASE_DEFAULT AS nombre, d.cantidad FROM KIOSCO3.KFC_Kiosco3.dbo.DETALLE_PEDIDO d JOIN KIOSCO3.KFC_Kiosco3.dbo.COMBO c ON c.id_combo=d.id_combo
) t GROUP BY t.nombre ORDER BY vendidos DESC;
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

-- 6. Recaudacion por forma de pago
SELECT t.forma_pago, SUM(t.monto) AS total FROM (
SELECT f.nombre COLLATE DATABASE_DEFAULT AS forma_pago, g.monto FROM KFC_Kiosco1.dbo.PAGO g JOIN KFC_Kiosco1.dbo.FORMA_PAGO f ON f.id_forma_pago=g.id_forma_pago WHERE g.estado='Aprobado'
UNION ALL
SELECT f.nombre COLLATE DATABASE_DEFAULT AS forma_pago, g.monto FROM KIOSCO2.KFC_Kiosco2.dbo.PAGO g JOIN KIOSCO2.KFC_Kiosco2.dbo.FORMA_PAGO f ON f.id_forma_pago=g.id_forma_pago WHERE g.estado='Aprobado'
UNION ALL
SELECT f.nombre COLLATE DATABASE_DEFAULT AS forma_pago, g.monto FROM KIOSCO3.KFC_Kiosco3.dbo.PAGO g JOIN KIOSCO3.KFC_Kiosco3.dbo.FORMA_PAGO f ON f.id_forma_pago=g.id_forma_pago WHERE g.estado='Aprobado'
) t GROUP BY t.forma_pago ORDER BY total DESC;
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

-- 8. Pedidos no entregados en todos los nodos
SELECT 'Cumbaya' AS nodo, numero_orden, fecha_hora, estado COLLATE DATABASE_DEFAULT AS estado FROM KFC_Kiosco1.dbo.PEDIDO WHERE estado<>'Entregado'
UNION ALL
SELECT 'Sangolqui' AS nodo, numero_orden, fecha_hora, estado COLLATE DATABASE_DEFAULT AS estado FROM KIOSCO2.KFC_Kiosco2.dbo.PEDIDO WHERE estado<>'Entregado'
UNION ALL
SELECT 'Norte y Sur' AS nodo, numero_orden, fecha_hora, estado COLLATE DATABASE_DEFAULT AS estado FROM KIOSCO3.KFC_Kiosco3.dbo.PEDIDO WHERE estado<>'Entregado'
ORDER BY fecha_hora;
GO

-- 9. Ticket promedio por nodo y tipo de consumo
SELECT 'Cumbaya' AS nodo, d.tipo_consumo COLLATE DATABASE_DEFAULT AS tipo, CAST(AVG(f.valor_total) AS DECIMAL(10,2)) AS promedio FROM KFC_Kiosco1.dbo.PEDIDO d JOIN KFC_Kiosco1.dbo.CABECERA_FACTURA f ON f.id_pedido=d.id_pedido GROUP BY d.tipo_consumo
UNION ALL
SELECT 'Sangolqui' AS nodo, d.tipo_consumo COLLATE DATABASE_DEFAULT AS tipo, CAST(AVG(f.valor_total) AS DECIMAL(10,2)) AS promedio FROM KIOSCO2.KFC_Kiosco2.dbo.PEDIDO d JOIN KIOSCO2.KFC_Kiosco2.dbo.CABECERA_FACTURA f ON f.id_pedido=d.id_pedido GROUP BY d.tipo_consumo
UNION ALL
SELECT 'Norte y Sur' AS nodo, d.tipo_consumo COLLATE DATABASE_DEFAULT AS tipo, CAST(AVG(f.valor_total) AS DECIMAL(10,2)) AS promedio FROM KIOSCO3.KFC_Kiosco3.dbo.PEDIDO d JOIN KIOSCO3.KFC_Kiosco3.dbo.CABECERA_FACTURA f ON f.id_pedido=d.id_pedido GROUP BY d.tipo_consumo;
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
