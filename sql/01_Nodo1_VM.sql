/* KFC autoservicio - Nodo 1 (Cumbaya) - Grupo 2
   Fragmentacion horizontal por sucursal; catalogo replicado. */
USE master;
GO
IF DB_ID('KFC_Kiosco1') IS NULL CREATE DATABASE KFC_Kiosco1;
GO
USE KFC_Kiosco1;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    IF DB_NAME() <> N'KFC_Kiosco1'
        THROW 50001, 'La conexion no corresponde a KFC_Kiosco1.', 1;

    BEGIN TRANSACTION;
    DECLARE @bloqueo INT;
    EXEC @bloqueo = sys.sp_getapplock
        @Resource = N'KFC.CargaInicial',
        @LockMode = 'Exclusive',
        @LockOwner = 'Transaction',
        @LockTimeout = 10000;
    IF @bloqueo < 0
        THROW 50002, 'No se pudo obtener el bloqueo de carga inicial.', 1;
    IF EXISTS (SELECT 1 FROM sys.objects WHERE is_ms_shipped = 0)
        THROW 50003, 'La base contiene objetos. Verifique los datos antes de cualquier intervencion.', 1;

    -- La carga conserva las claves y usa datos de prueba en los campos sensibles.
CREATE TABLE SUCURSAL (
    id_sucursal            INT          NOT NULL,
    codigo_local        VARCHAR(5)   NOT NULL,   -- LOCAL: 056
    nombre              VARCHAR(60)  NOT NULL,
    direccion           VARCHAR(150) NOT NULL,   -- SUCURSAL de la factura
    ciudad              VARCHAR(40)  NOT NULL,
    provincia           VARCHAR(40)  NOT NULL,
    establecimiento_sri CHAR(3)      NOT NULL,   -- primer bloque del N. de factura (157)
    estado              VARCHAR(15)  NOT NULL,
    CONSTRAINT Identificador_Sucursal PRIMARY KEY (id_sucursal),
    CONSTRAINT CK_SUCURSAL_ESTADO CHECK (estado IN ('Activo','Inactivo'))
);

CREATE TABLE KIOSCO (
    id_kiosco           INT          NOT NULL,
    id_sucursal            INT          NOT NULL,
    codigo              VARCHAR(15)  NOT NULL,   -- CAJERO/A: K056KIOSK01
    punto_emision_sri   CHAR(3)      NOT NULL,   -- segundo bloque del N. de factura (080)
    estado              VARCHAR(15)  NOT NULL,
    CONSTRAINT Identificador_Kiosco PRIMARY KEY (id_kiosco),
    CONSTRAINT ubicado_en FOREIGN KEY (id_sucursal) REFERENCES SUCURSAL(id_sucursal),
    CONSTRAINT CK_KIOSCO_ESTADO CHECK (estado IN ('Activo','Inactivo','Mantenimiento'))
);

CREATE TABLE CLIENTE (
    id_cliente          INT          NOT NULL,
    tipo_identificacion VARCHAR(20)  NOT NULL,
    identificacion      VARCHAR(13)  NOT NULL,   -- RUC/CI; consumidor final = 9999999999999
    nombres             VARCHAR(60)  NOT NULL,
    apellidos           VARCHAR(60)  NULL,
    direccion           VARCHAR(150) NULL,
    correo              VARCHAR(100) NULL,
    telefono            VARCHAR(15)  NULL,
    CONSTRAINT Identificador_Cliente PRIMARY KEY (id_cliente),
    CONSTRAINT CK_CLIENTE_TIPO CHECK (tipo_identificacion IN ('Cedula','RUC','Pasaporte','Consumidor final'))
);

CREATE TABLE CATEGORIA (
    id_categoria        INT          NOT NULL,
    nombre              VARCHAR(40)  NOT NULL,
    descripcion         VARCHAR(150) NULL,
    CONSTRAINT Identificador_Categoria PRIMARY KEY (id_categoria)
);

CREATE TABLE PRODUCTO (
    id_producto         INT           NOT NULL,
    id_categoria        INT           NOT NULL,
    codigo              VARCHAR(15)   NOT NULL,
    nombre              VARCHAR(60)   NOT NULL,
    descripcion         VARCHAR(150)  NULL,
    precio_unitario     DECIMAL(10,4) NOT NULL,  -- sin IVA, 4 decimales como la factura
    graba_iva           BIT           NOT NULL,  -- 1 = grava IVA 15 %
    disponible          BIT           NOT NULL,
    CONSTRAINT Identificador_Producto PRIMARY KEY (id_producto),
    CONSTRAINT pertenece FOREIGN KEY (id_categoria) REFERENCES CATEGORIA(id_categoria),
    CONSTRAINT CK_PRODUCTO_PRECIO CHECK (precio_unitario >= 0)
);

CREATE TABLE COMBO (
    id_combo            INT           NOT NULL,
    codigo              VARCHAR(15)   NOT NULL,
    nombre              VARCHAR(60)   NOT NULL,
    descripcion         VARCHAR(150)  NULL,      -- aquí se indican cantidades (p. ej. "2 presas")
    precio              DECIMAL(10,4) NOT NULL,  -- sin IVA
    disponible          BIT           NOT NULL,
    CONSTRAINT Identificador_Combo PRIMARY KEY (id_combo),
    CONSTRAINT CK_COMBO_PRECIO CHECK (precio >= 0)
);

/* Relación N:M directa COMBO - PRODUCTO.
   En el modelo conceptual no es entidad: PowerDesigner genera esta tabla
   automáticamente al pasar al modelo físico. */
CREATE TABLE COMBO_PRODUCTO (
    id_combo            INT NOT NULL,
    id_producto         INT NOT NULL,
    CONSTRAINT Identificador_Combo_Producto PRIMARY KEY (id_combo, id_producto),
    CONSTRAINT compuesto_por    FOREIGN KEY (id_combo)    REFERENCES COMBO(id_combo),
    CONSTRAINT forma_parte FOREIGN KEY (id_producto) REFERENCES PRODUCTO(id_producto)
);

CREATE TABLE FORMA_PAGO (
    id_forma_pago       INT          NOT NULL,
    codigo_sri          CHAR(2)      NOT NULL,   -- tabla de formas de pago del SRI
    nombre              VARCHAR(60)  NOT NULL,
    CONSTRAINT Identificador_Forma_Pago PRIMARY KEY (id_forma_pago)
);

/* =========================== MOVIMIENTOS =========================== */

CREATE TABLE PEDIDO (
    id_pedido           INT          NOT NULL,
    id_cliente          INT          NULL,       -- opcional (0,1)
    id_kiosco           INT          NOT NULL,
    numero_orden        INT          NOT NULL,   -- Orden #36
    numero_transaccion  VARCHAR(15)  NOT NULL,   -- TRANS: 001314636
    fecha_hora          DATETIME2(0)     NOT NULL,
    tipo_consumo        VARCHAR(10)  NOT NULL,
    estado              VARCHAR(20)  NOT NULL,
    CONSTRAINT Identificador_Pedido PRIMARY KEY (id_pedido),
    CONSTRAINT realiza  FOREIGN KEY (id_cliente) REFERENCES CLIENTE(id_cliente),
    CONSTRAINT registra FOREIGN KEY (id_kiosco)  REFERENCES KIOSCO(id_kiosco),
    CONSTRAINT CK_PEDIDO_CONSUMO CHECK (tipo_consumo IN ('Servir','Llevar')),
    CONSTRAINT CK_PEDIDO_ESTADO  CHECK (estado IN ('Registrado','En preparacion','Listo','Entregado','Anulado'))
);

CREATE TABLE DETALLE_PEDIDO (
    id_detalle          INT           NOT NULL,
    id_pedido           INT           NOT NULL,
    id_combo            INT           NULL,      -- opcional (0,1)
    id_producto         INT           NULL,      -- opcional (0,1)
    cantidad            INT           NOT NULL,  -- CNT
    precio_unitario     DECIMAL(10,4) NOT NULL,  -- P.UNI
    descuento           DECIMAL(10,4) NOT NULL,
    subtotal            DECIMAL(10,4) NOT NULL,  -- VALOR
    CONSTRAINT Identificador_Detalle PRIMARY KEY (id_detalle),
    CONSTRAINT contiene         FOREIGN KEY (id_pedido)   REFERENCES PEDIDO(id_pedido),
    CONSTRAINT incluye_combo    FOREIGN KEY (id_combo)    REFERENCES COMBO(id_combo),
    CONSTRAINT incluye_producto FOREIGN KEY (id_producto) REFERENCES PRODUCTO(id_producto),
    CONSTRAINT CK_DP_CANTIDAD CHECK (cantidad > 0),
    CONSTRAINT CK_DP_ITEM CHECK (
        (id_combo IS NOT NULL AND id_producto IS NULL) OR
        (id_combo IS NULL AND id_producto IS NOT NULL))
);

CREATE TABLE PAGO (
    id_pago             INT           NOT NULL,
    id_pedido           INT           NOT NULL,
    id_forma_pago       INT           NOT NULL,
    monto               DECIMAL(10,2) NOT NULL,
    fecha_hora          DATETIME2(0)      NOT NULL,
    marca_tarjeta       VARCHAR(20)   NULL,      -- MASTERCARD, VISA...
    codigo_autorizacion VARCHAR(20)   NULL,      -- "KIOSKO - TARJETA 63979"
    estado              VARCHAR(15)   NOT NULL,
    CONSTRAINT Identificador_Pago PRIMARY KEY (id_pago),
    CONSTRAINT se_paga_con FOREIGN KEY (id_pedido)     REFERENCES PEDIDO(id_pedido),
    CONSTRAINT utiliza     FOREIGN KEY (id_forma_pago) REFERENCES FORMA_PAGO(id_forma_pago),
    CONSTRAINT CK_PAGO_ESTADO CHECK (estado IN ('Aprobado','Rechazado','Pendiente'))
);

CREATE TABLE CABECERA_FACTURA (
    id_factura             INT           NOT NULL,
    id_pedido              INT           NOT NULL,
    numero_factura         VARCHAR(17)   NOT NULL,  -- 157-080-000010636
    clave_acceso           CHAR(49)      NOT NULL,  -- N. Autorización / Clave de Acceso
    fecha_emision          DATETIME2(0)      NOT NULL,
    ambiente               VARCHAR(12)   NOT NULL,
    tipo_emision           VARCHAR(15)   NOT NULL,
    subtotal_sin_impuestos DECIMAL(10,2) NOT NULL,
    descuento              DECIMAL(10,2) NOT NULL,
    subtotal_0             DECIMAL(10,2) NOT NULL,  -- base 0 %
    subtotal_iva           DECIMAL(10,2) NOT NULL,  -- base 15 %
    porcentaje_iva         DECIMAL(5,2)  NOT NULL,  -- 15.00
    valor_iva              DECIMAL(10,2) NOT NULL,
    valor_total            DECIMAL(10,2) NOT NULL,
    estado                 VARCHAR(15)   NOT NULL,
    CONSTRAINT Identificador_Factura PRIMARY KEY (id_factura),
    CONSTRAINT genera FOREIGN KEY (id_pedido) REFERENCES PEDIDO(id_pedido),
    CONSTRAINT CK_CF_AMBIENTE CHECK (ambiente IN ('Produccion','Pruebas')),
    CONSTRAINT CK_CF_EMISION  CHECK (tipo_emision IN ('Normal','Contingencia')),
    CONSTRAINT CK_CF_ESTADO   CHECK (estado IN ('Autorizada','Anulada')),
    CONSTRAINT CK_CF_TOTAL    CHECK (valor_total = subtotal_sin_impuestos + valor_iva)
);

CREATE UNIQUE INDEX IX_CLIENTE_IDENT    ON CLIENTE(identificacion);
CREATE UNIQUE INDEX IX_SUCURSAL_CODIGO     ON SUCURSAL(codigo_local);
CREATE UNIQUE INDEX IX_KIOSCO_CODIGO    ON KIOSCO(codigo);
CREATE UNIQUE INDEX IX_PRODUCTO_CODIGO  ON PRODUCTO(codigo);
CREATE UNIQUE INDEX IX_COMBO_CODIGO     ON COMBO(codigo);
CREATE UNIQUE INDEX IX_CF_NUMERO        ON CABECERA_FACTURA(numero_factura);
CREATE UNIQUE INDEX IX_CF_CLAVE         ON CABECERA_FACTURA(clave_acceso);
CREATE UNIQUE INDEX IX_CF_PEDIDO        ON CABECERA_FACTURA(id_pedido);   -- 1 factura por pedido

INSERT INTO SUCURSAL VALUES
(1, '056', 'KFC Cumbayá', 'Vía Interoceánica S/N', 'Quito', 'Pichincha', '157', 'Activo');

INSERT INTO KIOSCO VALUES
(1, 1, 'K056KIOSK01', '080', 'Activo'),
(2, 1, 'K056KIOSK02', '081', 'Activo');

INSERT INTO CLIENTE VALUES
(1, 'Consumidor final', '9999999999999', 'Consumidor final', NULL, NULL, NULL, NULL),
(3, 'Cedula', '9000000003', 'Cliente de prueba 3', NULL, NULL, NULL, NULL),
(6, 'RUC', '9000000006001', 'Cliente de prueba 6', NULL, NULL, NULL, NULL),
(7, 'Cedula', '9000000007', 'Cliente de prueba 7', NULL, NULL, NULL, NULL);

INSERT INTO CATEGORIA VALUES
(1, 'Pollo', 'Presas de pollo receta original y crispy'),
(2, 'Sanduches', 'Sanduches y wraps'),
(3, 'Acompañantes', 'Papas, ensaladas y puré'),
(4, 'Bebidas', 'Gaseosas y jugos'),
(5, 'Postres', 'Helados y postres');

INSERT INTO PRODUCTO VALUES
(1, 1, 'POL001', 'Presa de pollo original', 'Presa receta original 11 especias', 2.1739, 1, 1),
(2, 1, 'POL002', 'Presa de pollo crispy', 'Presa empanizada crujiente', 2.2609, 1, 1),
(3, 1, 'POL003', 'Alitas x6', 'Seis alitas picantes', 4.5652, 1, 1),
(4, 1, 'POL004', 'Popcorn chicken', 'Porción de popcorn de pollo', 2.7826, 1, 1),
(5, 2, 'SAN001', 'Sanduche Ruster', 'Sanduche de pollo crispy', 1.9565, 1, 1),
(6, 2, 'SAN002', 'Twister', 'Wrap de pollo con vegetales', 3.5652, 1, 1),
(7, 3, 'ACO001', 'Papas medianas', 'Papas fritas medianas', 1.6957, 1, 1),
(8, 3, 'ACO002', 'Papas grandes', 'Papas fritas grandes', 2.2609, 1, 1),
(9, 3, 'ACO003', 'Ensalada de col', 'Porción de ensalada de col', 1.2174, 1, 1),
(10, 3, 'ACO004', 'Puré con gravy', 'Puré de papa con salsa gravy', 1.3913, 1, 1),
(11, 4, 'BEB001', 'Gaseosa mediana', 'Gaseosa 500 ml', 1.4783, 1, 1),
(12, 4, 'BEB002', 'Gaseosa grande', 'Gaseosa 1 litro', 2.0870, 1, 1),
(13, 4, 'BEB003', 'Jugo natural', 'Jugo de naranja 400 ml', 1.8261, 1, 1),
(14, 5, 'POS001', 'Sundae chocolate', 'Helado con salsa de chocolate', 1.6957, 1, 1),
(15, 5, 'POS002', 'Cono de vainilla', 'Cono de helado de vainilla', 0.7826, 1, 1);

INSERT INTO COMBO VALUES
(1, 'RUSTER', 'COMBO RUSTER', 'Sanduche Ruster + papas medianas + gaseosa mediana', 1.9565, 1),
(2, 'CLASICO', 'COMBO CLÁSICO', '2 presas originales + papas medianas + gaseosa mediana', 6.5217, 1),
(3, 'CRISPY', 'COMBO CRISPY', '2 presas crispy + puré + gaseosa mediana', 6.7826, 1),
(4, 'ALITAS', 'COMBO ALITAS', 'Alitas x6 + papas medianas + gaseosa mediana', 6.8696, 1),
(5, 'TWISTER', 'COMBO TWISTER', 'Twister + papas medianas + gaseosa mediana', 5.4348, 1),
(6, 'POPCORN', 'COMBO POPCORN', 'Popcorn chicken + papas medianas + gaseosa mediana', 4.6957, 1),
(7, 'FAMILIAR8', 'COMBO FAMILIAR 8', '8 presas + 2 papas grandes + 2 ensaladas + gaseosa 1 L', 24.2609, 1),
(8, 'MEGA12', 'MEGA COMBO 12', '12 presas + 3 papas grandes + 3 purés + 2 gaseosas 1 L', 34.6957, 1);

INSERT INTO COMBO_PRODUCTO VALUES
(1, 5),
(1, 7),
(1, 11),
(2, 1),
(2, 7),
(2, 11),
(3, 2),
(3, 10),
(3, 11),
(4, 3),
(4, 7),
(4, 11),
(5, 6),
(5, 7),
(5, 11),
(6, 4),
(6, 7),
(6, 11),
(7, 1),
(7, 8),
(7, 9),
(7, 12),
(8, 1),
(8, 2),
(8, 8),
(8, 10),
(8, 12);

INSERT INTO FORMA_PAGO VALUES
(1, '01', 'Efectivo (sin utilización del sistema financiero)'),
(2, '16', 'Tarjeta de débito'),
(3, '19', 'Tarjeta de crédito'),
(4, '20', 'Otros con utilización del sistema financiero');

INSERT INTO PEDIDO VALUES
(3, 7, 1, 69, '001309068', '2026-10-18 13:15', 'Llevar', 'Entregado'),
(4, 1, 1, 94, '001303248', '2026-10-09 15:00', 'Llevar', 'Entregado'),
(5, 1, 1, 87, '001301808', '2026-10-17 20:08', 'Servir', 'Entregado'),
(6, 6, 1, 70, '001310428', '2026-10-06 16:05', 'Servir', 'Entregado'),
(8, 7, 1, 56, '001305824', '2026-10-17 16:03', 'Servir', 'En preparacion'),
(10, 6, 1, 4, '001307460', '2026-10-01 11:30', 'Servir', 'Entregado'),
(11, 1, 1, 97, '001312279', '2026-10-07 18:16', 'Llevar', 'Entregado'),
(12, 1, 2, 47, '001302100', '2026-10-16 14:28', 'Servir', 'Entregado'),
(14, 1, 2, 48, '001300114', '2026-10-08 16:35', 'Llevar', 'Entregado'),
(17, 1, 1, 115, '001312650', '2026-10-02 19:37', 'Llevar', 'Entregado'),
(20, 1, 2, 69, '001305101', '2026-10-02 11:18', 'Llevar', 'Listo'),
(28, 3, 2, 57, '001309609', '2026-10-09 19:28', 'Servir', 'Entregado'),
(30, 1, 1, 36, '001314636', '2026-10-19 10:45', 'Llevar', 'Entregado');

INSERT INTO DETALLE_PEDIDO VALUES
(4, 3, 1, NULL, 1, 1.9565, 0.0000, 1.9565),
(5, 3, 3, NULL, 1, 6.7826, 0.0000, 6.7826),
(6, 3, NULL, 14, 2, 1.6957, 0.0000, 3.3914),
(7, 4, 6, NULL, 1, 4.6957, 0.0000, 4.6957),
(8, 4, NULL, 15, 1, 0.7826, 0.0000, 0.7826),
(9, 5, 7, NULL, 1, 24.2609, 0.0000, 24.2609),
(10, 5, 3, NULL, 1, 6.7826, 0.0000, 6.7826),
(11, 6, 5, NULL, 2, 5.4348, 0.0000, 10.8696),
(13, 8, 3, NULL, 1, 6.7826, 0.0000, 6.7826),
(14, 8, NULL, 9, 1, 1.2174, 0.0000, 1.2174),
(17, 10, 4, NULL, 1, 6.8696, 0.0000, 6.8696),
(18, 11, 6, NULL, 2, 4.6957, 0.0000, 9.3914),
(19, 11, NULL, 11, 1, 1.4783, 0.0000, 1.4783),
(20, 12, 4, NULL, 1, 6.8696, 0.0000, 6.8696),
(21, 12, NULL, 9, 1, 1.2174, 0.0000, 1.2174),
(23, 14, 8, NULL, 1, 34.6957, 0.0000, 34.6957),
(24, 14, 2, NULL, 1, 6.5217, 0.0000, 6.5217),
(25, 14, NULL, 14, 1, 1.6957, 0.0000, 1.6957),
(30, 17, 8, NULL, 2, 34.6957, 0.0000, 69.3914),
(31, 17, NULL, 11, 1, 1.4783, 0.0000, 1.4783),
(35, 20, 2, NULL, 1, 6.5217, 0.0000, 6.5217),
(51, 28, 3, NULL, 1, 6.7826, 0.0000, 6.7826),
(52, 28, NULL, 9, 2, 1.2174, 0.0000, 2.4348),
(55, 30, 1, NULL, 1, 1.9565, 0.0000, 1.9565);

INSERT INTO PAGO VALUES
(3, 3, 3, 13.95, '2026-10-18 13:15', 'MASTERCARD', '10003', 'Aprobado'),
(4, 4, 1, 6.30, '2026-10-09 15:00', NULL, NULL, 'Aprobado'),
(5, 5, 4, 35.70, '2026-10-17 20:08', 'DEUNA', '10005', 'Aprobado'),
(6, 6, 4, 12.50, '2026-10-06 16:05', 'DEUNA', '10006', 'Aprobado'),
(8, 8, 1, 5, '2026-10-17 16:03', NULL, NULL, 'Aprobado'),
(9, 8, 3, 4.20, '2026-10-17 16:03', 'VISA', '10009', 'Aprobado'),
(12, 10, 3, 7.90, '2026-10-01 11:30', 'MASTERCARD', '10012', 'Aprobado'),
(13, 11, 3, 12.50, '2026-10-07 18:16', 'MASTERCARD', '10013', 'Aprobado'),
(14, 12, 1, 5, '2026-10-16 14:28', NULL, NULL, 'Aprobado'),
(15, 12, 3, 4.30, '2026-10-16 14:28', 'VISA', '10015', 'Aprobado'),
(17, 14, 1, 25, '2026-10-08 16:35', NULL, NULL, 'Aprobado'),
(18, 14, 3, 24.35, '2026-10-08 16:35', 'VISA', '10018', 'Aprobado'),
(21, 17, 2, 81.50, '2026-10-02 19:37', 'MASTERCARD', '10021', 'Aprobado'),
(24, 20, 1, 4, '2026-10-02 11:18', NULL, NULL, 'Aprobado'),
(25, 20, 3, 3.50, '2026-10-02 11:18', 'VISA', '10025', 'Aprobado'),
(35, 28, 2, 10.60, '2026-10-09 19:28', 'DINERS', '10035', 'Aprobado'),
(38, 30, 3, 2.25, '2026-10-19 10:45', 'MASTERCARD', '10038', 'Aprobado');

INSERT INTO CABECERA_FACTURA VALUES
(3, 3, '157-080-000010601', '0000000000000000000000000000000000010000000000003', '2026-10-18 13:15', 'Produccion', 'Normal', 12.13, 0.00, 0.00, 12.13, 15.00, 1.82, 13.95, 'Autorizada'),
(4, 4, '157-080-000010602', '0000000000000000000000000000000000010000000000004', '2026-10-09 15:00', 'Produccion', 'Normal', 5.48, 0.00, 0.00, 5.48, 15.00, 0.82, 6.30, 'Autorizada'),
(5, 5, '157-080-000010603', '0000000000000000000000000000000000010000000000005', '2026-10-17 20:08', 'Produccion', 'Normal', 31.04, 0.00, 0.00, 31.04, 15.00, 4.66, 35.70, 'Autorizada'),
(6, 6, '157-080-000010604', '0000000000000000000000000000000000010000000000006', '2026-10-06 16:05', 'Produccion', 'Normal', 10.87, 0.00, 0.00, 10.87, 15.00, 1.63, 12.50, 'Autorizada'),
(8, 8, '157-080-000010605', '0000000000000000000000000000000000010000000000008', '2026-10-17 16:03', 'Produccion', 'Normal', 8.00, 0.00, 0.00, 8.00, 15.00, 1.20, 9.20, 'Autorizada'),
(10, 10, '157-080-000010606', '0000000000000000000000000000000000010000000000010', '2026-10-01 11:30', 'Produccion', 'Normal', 6.87, 0.00, 0.00, 6.87, 15.00, 1.03, 7.90, 'Autorizada'),
(11, 11, '157-080-000010607', '0000000000000000000000000000000000010000000000011', '2026-10-07 18:16', 'Produccion', 'Normal', 10.87, 0.00, 0.00, 10.87, 15.00, 1.63, 12.50, 'Autorizada'),
(12, 12, '157-081-000010601', '0000000000000000000000000000000000010000000000012', '2026-10-16 14:28', 'Produccion', 'Normal', 8.09, 0.00, 0.00, 8.09, 15.00, 1.21, 9.30, 'Autorizada'),
(14, 14, '157-081-000010602', '0000000000000000000000000000000000010000000000014', '2026-10-08 16:35', 'Produccion', 'Normal', 42.91, 0.00, 0.00, 42.91, 15.00, 6.44, 49.35, 'Autorizada'),
(17, 17, '157-080-000010608', '0000000000000000000000000000000000010000000000017', '2026-10-02 19:37', 'Produccion', 'Normal', 70.87, 0.00, 0.00, 70.87, 15.00, 10.63, 81.50, 'Autorizada'),
(20, 20, '157-081-000010603', '0000000000000000000000000000000000010000000000020', '2026-10-02 11:18', 'Produccion', 'Normal', 6.52, 0.00, 0.00, 6.52, 15.00, 0.98, 7.50, 'Autorizada'),
(28, 28, '157-081-000010604', '0000000000000000000000000000000000010000000000028', '2026-10-09 19:28', 'Produccion', 'Normal', 9.22, 0.00, 0.00, 9.22, 15.00, 1.38, 10.60, 'Autorizada'),
(30, 30, '157-080-000010636', '0000000000000000000000000000000000010000000000030', '2026-10-19 10:45', 'Produccion', 'Normal', 1.96, 0.00, 0.00, 1.96, 15.00, 0.29, 2.25, 'Autorizada');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT 'SUCURSAL' AS tabla, COUNT(*) AS registros FROM SUCURSAL UNION ALL
SELECT 'KIOSCO' AS tabla, COUNT(*) AS registros FROM KIOSCO UNION ALL
SELECT 'CLIENTE' AS tabla, COUNT(*) AS registros FROM CLIENTE UNION ALL
SELECT 'CATEGORIA' AS tabla, COUNT(*) AS registros FROM CATEGORIA UNION ALL
SELECT 'PRODUCTO' AS tabla, COUNT(*) AS registros FROM PRODUCTO UNION ALL
SELECT 'COMBO' AS tabla, COUNT(*) AS registros FROM COMBO UNION ALL
SELECT 'COMBO_PRODUCTO' AS tabla, COUNT(*) AS registros FROM COMBO_PRODUCTO UNION ALL
SELECT 'FORMA_PAGO' AS tabla, COUNT(*) AS registros FROM FORMA_PAGO UNION ALL
SELECT 'PEDIDO' AS tabla, COUNT(*) AS registros FROM PEDIDO UNION ALL
SELECT 'DETALLE_PEDIDO' AS tabla, COUNT(*) AS registros FROM DETALLE_PEDIDO UNION ALL
SELECT 'PAGO' AS tabla, COUNT(*) AS registros FROM PAGO UNION ALL
SELECT 'CABECERA_FACTURA' AS tabla, COUNT(*) AS registros FROM CABECERA_FACTURA;
