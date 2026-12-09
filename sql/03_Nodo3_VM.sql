/* KFC autoservicio - Nodo 3 (Norte y Sur) - Grupo 2
   Fragmentacion horizontal por sucursal; catalogo replicado. */
USE master;
GO
IF DB_ID('KFC_Kiosco3') IS NULL CREATE DATABASE KFC_Kiosco3;
GO
USE KFC_Kiosco3;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    IF DB_NAME() <> N'KFC_Kiosco3'
        THROW 50001, 'La conexion no corresponde a KFC_Kiosco3.', 1;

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
(3, '072', 'KFC Norte', 'Av. 6 de Diciembre y Av. Eloy Alfaro', 'Quito', 'Pichincha', '159', 'Activo'),
(4, '085', 'KFC Sur', 'Av. Morán Valverde y Av. Maldonado', 'Quito', 'Pichincha', '160', 'Activo');

INSERT INTO KIOSCO VALUES
(5, 3, 'K072KIOSK01', '080', 'Activo'),
(6, 4, 'K085KIOSK01', '080', 'Activo');

INSERT INTO CLIENTE VALUES
(1, 'Consumidor final', '9999999999999', 'Consumidor final', NULL, NULL, NULL, NULL),
(2, 'Cedula', '9000000002', 'Cliente de prueba 2', NULL, NULL, NULL, NULL),
(3, 'Cedula', '9000000003', 'Cliente de prueba 3', NULL, NULL, NULL, NULL),
(5, 'Cedula', '9000000005', 'Cliente de prueba 5', NULL, NULL, NULL, NULL),
(6, 'RUC', '9000000006001', 'Cliente de prueba 6', NULL, NULL, NULL, NULL),
(9, 'Cedula', '9000000009', 'Cliente de prueba 9', NULL, NULL, NULL, NULL),
(10, 'Cedula', '9000000010', 'Cliente de prueba 10', NULL, NULL, NULL, NULL);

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
(1, 5, 6, 82, '001301133', '2026-10-02 12:52', 'Llevar', 'Entregado'),
(2, 1, 6, 115, '001312321', '2026-10-05 20:51', 'Servir', 'Entregado'),
(9, 10, 6, 106, '001307657', '2026-10-18 12:28', 'Llevar', 'Entregado'),
(13, 10, 5, 64, '001313159', '2026-10-17 19:48', 'Llevar', 'Entregado'),
(15, 3, 5, 96, '001304358', '2026-10-08 12:04', 'Llevar', 'Entregado'),
(16, 6, 5, 56, '001306151', '2026-10-04 20:40', 'Servir', 'Entregado'),
(18, 1, 5, 12, '001302151', '2026-10-03 17:42', 'Llevar', 'Entregado'),
(21, 2, 6, 28, '001312574', '2026-10-10 18:39', 'Servir', 'Entregado'),
(23, 2, 5, 39, '001309927', '2026-10-02 20:56', 'Servir', 'Entregado'),
(24, 9, 5, 93, '001309668', '2026-10-04 15:34', 'Servir', 'Entregado'),
(26, 1, 5, 7, '001303259', '2026-10-11 13:39', 'Servir', 'Entregado');

INSERT INTO DETALLE_PEDIDO VALUES
(1, 1, 3, NULL, 1, 6.7826, 0.0000, 6.7826),
(2, 1, 1, NULL, 1, 1.9565, 0.0000, 1.9565),
(3, 2, 6, NULL, 1, 4.6957, 0.0000, 4.6957),
(15, 9, 3, NULL, 2, 6.7826, 0.0000, 13.5652),
(16, 9, NULL, 9, 1, 1.2174, 0.0000, 1.2174),
(22, 13, 3, NULL, 1, 6.7826, 0.0000, 6.7826),
(26, 15, 5, NULL, 1, 5.4348, 0.0000, 5.4348),
(27, 15, NULL, 9, 1, 1.2174, 0.0000, 1.2174),
(28, 16, 4, NULL, 1, 6.8696, 0.0000, 6.8696),
(29, 16, 3, NULL, 1, 6.7826, 0.0000, 6.7826),
(32, 18, 3, NULL, 2, 6.7826, 0.0000, 13.5652),
(36, 21, 5, NULL, 1, 5.4348, 0.0000, 5.4348),
(39, 23, 2, NULL, 1, 6.5217, 0.0000, 6.5217),
(40, 23, 2, NULL, 1, 6.5217, 0.0000, 6.5217),
(41, 23, NULL, 15, 1, 0.7826, 0.0000, 0.7826),
(42, 24, 1, NULL, 2, 1.9565, 0.0000, 3.9130),
(43, 24, 6, NULL, 1, 4.6957, 0.0000, 4.6957),
(44, 24, NULL, 14, 1, 1.6957, 0.0000, 1.6957),
(47, 26, 4, NULL, 2, 6.8696, 0.0000, 13.7392),
(48, 26, 4, NULL, 1, 6.8696, 0.0000, 6.8696),
(49, 26, NULL, 13, 2, 1.8261, 0.0000, 3.6522);

INSERT INTO PAGO VALUES
(1, 1, 1, 10.05, '2026-10-02 12:52', NULL, NULL, 'Aprobado'),
(2, 2, 3, 5.41, '2026-10-05 20:51', 'VISA', '10002', 'Aprobado'),
(10, 9, 1, 8, '2026-10-18 12:28', NULL, NULL, 'Aprobado'),
(11, 9, 3, 9.00, '2026-10-18 12:28', 'VISA', '10011', 'Aprobado'),
(16, 13, 1, 7.80, '2026-10-17 19:48', NULL, NULL, 'Aprobado'),
(19, 15, 3, 7.65, '2026-10-08 12:04', 'DINERS', '10019', 'Aprobado'),
(20, 16, 3, 15.70, '2026-10-04 20:40', 'DINERS', '10020', 'Aprobado'),
(22, 18, 3, 15.61, '2026-10-03 17:42', 'MASTERCARD', '10022', 'Aprobado'),
(26, 21, 3, 6.24, '2026-10-10 18:39', 'MASTERCARD', '10026', 'Aprobado'),
(29, 23, 1, 8, '2026-10-02 20:56', NULL, NULL, 'Aprobado'),
(30, 23, 3, 7.90, '2026-10-02 20:56', 'VISA', '10030', 'Aprobado'),
(31, 24, 3, 11.85, '2026-10-04 15:34', 'VISA', '10031', 'Aprobado'),
(33, 26, 1, 27.90, '2026-10-11 13:39', NULL, NULL, 'Aprobado');

INSERT INTO CABECERA_FACTURA VALUES
(1, 1, '160-080-000010601', '0000000000000000000000000000000000030000000000001', '2026-10-02 12:52', 'Produccion', 'Normal', 8.74, 0.00, 0.00, 8.74, 15.00, 1.31, 10.05, 'Autorizada'),
(2, 2, '160-080-000010602', '0000000000000000000000000000000000030000000000002', '2026-10-05 20:51', 'Produccion', 'Normal', 4.70, 0.00, 0.00, 4.70, 15.00, 0.71, 5.41, 'Autorizada'),
(9, 9, '160-080-000010603', '0000000000000000000000000000000000030000000000009', '2026-10-18 12:28', 'Produccion', 'Normal', 14.78, 0.00, 0.00, 14.78, 15.00, 2.22, 17.00, 'Autorizada'),
(13, 13, '159-080-000010601', '0000000000000000000000000000000000030000000000013', '2026-10-17 19:48', 'Produccion', 'Normal', 6.78, 0.00, 0.00, 6.78, 15.00, 1.02, 7.80, 'Autorizada'),
(15, 15, '159-080-000010602', '0000000000000000000000000000000000030000000000015', '2026-10-08 12:04', 'Produccion', 'Normal', 6.65, 0.00, 0.00, 6.65, 15.00, 1.00, 7.65, 'Autorizada'),
(16, 16, '159-080-000010603', '0000000000000000000000000000000000030000000000016', '2026-10-04 20:40', 'Produccion', 'Normal', 13.65, 0.00, 0.00, 13.65, 15.00, 2.05, 15.70, 'Autorizada'),
(18, 18, '159-080-000010604', '0000000000000000000000000000000000030000000000018', '2026-10-03 17:42', 'Produccion', 'Normal', 13.57, 0.00, 0.00, 13.57, 15.00, 2.04, 15.61, 'Autorizada'),
(21, 21, '160-080-000010604', '0000000000000000000000000000000000030000000000021', '2026-10-10 18:39', 'Produccion', 'Normal', 5.43, 0.00, 0.00, 5.43, 15.00, 0.81, 6.24, 'Autorizada'),
(23, 23, '159-080-000010605', '0000000000000000000000000000000000030000000000023', '2026-10-02 20:56', 'Produccion', 'Normal', 13.83, 0.00, 0.00, 13.83, 15.00, 2.07, 15.90, 'Autorizada'),
(24, 24, '159-080-000010606', '0000000000000000000000000000000000030000000000024', '2026-10-04 15:34', 'Produccion', 'Normal', 10.30, 0.00, 0.00, 10.30, 15.00, 1.55, 11.85, 'Autorizada'),
(26, 26, '159-080-000010607', '0000000000000000000000000000000000030000000000026', '2026-10-11 13:39', 'Produccion', 'Normal', 24.26, 0.00, 0.00, 24.26, 15.00, 3.64, 27.90, 'Autorizada');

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
