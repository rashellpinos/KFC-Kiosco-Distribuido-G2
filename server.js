const path = require('node:path');
const express = require('express');
const { sql, conectar } = require('./db');

const app = express();
const nodo = Number(process.env.NODO);
const kiosco = Number(process.env.KIOSCO_ID);
const puerto = Number(process.env.PORT || 3000);
const identificador = /^[A-Za-z_][A-Za-z0-9_]{0,127}$/;
const vinculados = (process.env.LINKED || '').split(',').filter(Boolean)
  .map(valor => valor.trim().split(':'));

function enteroSql(numero) {
  return Number.isInteger(numero) && numero > 0 && numero <= 2147483647;
}

if (![1, 2, 3].includes(nodo) || !enteroSql(kiosco) || !enteroSql(puerto) || puerto > 65535 ||
    !['DB_SERVER', 'DB_USER', 'DB_PASS', 'DB_NAME'].every(variable => process.env[variable]) ||
    vinculados.some(partes => partes.length !== 2 || partes.some(valor => !identificador.test(valor)))) {
  throw new Error('La configuración del kiosco es incompleta o inválida.');
}

app.disable('x-powered-by');
app.use((req, res, next) => {
  res.set({
    'Content-Security-Policy': "default-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'",
    'X-Content-Type-Options': 'nosniff'
  });
  if (req.path.startsWith('/api/')) res.set('Cache-Control', 'no-store');
  next();
});
app.use(express.json({ limit: '32kb' }));
app.use(express.static(path.join(__dirname, 'public'), { dotfiles: 'deny' }));

function errorSql(res, operacion, error) {
  const desconectado = ['ELOGIN', 'ETIMEOUT', 'ESOCKET', 'ECONNCLOSED', 'ENOTOPEN', 'ENOCONN']
    .includes(error.code);
  console.error(`Fallo SQL: ${operacion}${Number.isInteger(error.number) ? ` (${error.number})` : ''}.`);
  res.status(desconectado ? 503 : 500).json({ error: 'No se pudo completar la operación.' });
}

const consultaKiosco = `
  SELECT k.codigo, k.punto_emision_sri, s.nombre AS sucursal, s.establecimiento_sri
  FROM dbo.KIOSCO k JOIN dbo.SUCURSAL s ON s.id_sucursal = k.id_sucursal
  WHERE k.id_kiosco = @k AND k.estado = 'Activo' AND s.estado = 'Activo'`;

app.get('/api/kiosco', async (req, res) => {
  try {
    const pool = await conectar();
    const { recordset: [datos] } = await pool.request().input('k', sql.Int, kiosco).query(consultaKiosco);
    if (!datos) return res.status(404).json({ error: 'Kiosco no disponible.' });
    res.json({ nodo: process.env.NODO, ...datos });
  } catch (error) {
    errorSql(res, 'identificar kiosco', error);
  }
});

app.get('/api/menu', async (req, res) => {
  try {
    const pool = await conectar();
    const [combos, productos, formas] = await Promise.all([
      pool.request().query(`SELECT id_combo, nombre, descripcion, precio AS precio_base,
        CAST(1 AS bit) AS grava_iva,
        CAST(ROUND(precio, 2) + ROUND(ROUND(precio, 2) * 0.15, 2) AS DECIMAL(10,2)) AS pvp
        FROM dbo.COMBO WHERE disponible = 1 ORDER BY pvp, id_combo`),
      pool.request().query(`SELECT p.id_producto, p.nombre, c.nombre AS categoria,
        p.precio_unitario AS precio_base, p.graba_iva AS grava_iva,
        CAST(ROUND(p.precio_unitario, 2) + CASE WHEN p.graba_iva = 1
          THEN ROUND(ROUND(p.precio_unitario, 2) * 0.15, 2) ELSE 0 END AS DECIMAL(10,2)) AS pvp
        FROM dbo.PRODUCTO p JOIN dbo.CATEGORIA c ON c.id_categoria = p.id_categoria
        WHERE p.disponible = 1 ORDER BY c.id_categoria, p.nombre`),
      pool.request().query('SELECT id_forma_pago, nombre FROM dbo.FORMA_PAGO ORDER BY id_forma_pago')
    ]);
    res.json({ combos: combos.recordset, productos: productos.recordset, formas: formas.recordset });
  } catch (error) {
    errorSql(res, 'cargar menú', error);
  }
});

const itemsCatalogo = {
  combo: 'SELECT precio AS precio, CAST(1 AS bit) AS grava_iva FROM dbo.COMBO WHERE id_combo = @id AND disponible = 1',
  producto: 'SELECT precio_unitario AS precio, graba_iva AS grava_iva FROM dbo.PRODUCTO WHERE id_producto = @id AND disponible = 1'
};

class PedidoInvalido extends Error {}

app.post('/api/pedidos', async (req, res) => {
  const { items, id_forma_pago: forma, tipo_consumo: consumo, marca_tarjeta: marca } = req.body || {};
  if (!enteroSql(forma) || !['Servir', 'Llevar'].includes(consumo) ||
      !Array.isArray(items) || !items.length || items.length > 100 ||
      !items.every(item => item && ['combo', 'producto'].includes(item.tipo) &&
        enteroSql(item.id) && enteroSql(item.cantidad) && item.cantidad <= 99) ||
      (marca != null && (typeof marca !== 'string' || !/^[A-Za-z0-9 -]{1,20}$/.test(marca)))) {
    return res.status(400).json({ error: 'Los datos del pedido son inválidos.' });
  }

  let tx;
  let iniciada = false;
  try {
    tx = new sql.Transaction(await conectar());
    await tx.begin();
    iniciada = true;

    const q = (texto, parametros = []) => {
      const solicitud = new sql.Request(tx);
      for (const [nombre, tipo, valor] of parametros) solicitud.input(nombre, tipo, valor);
      return solicitud.query(texto);
    };
    const siguiente = async (tabla, columna) => {
      const { recordset: [{ ultimo }] } = await q(
        `SELECT ISNULL(MAX(${columna}), 0) AS ultimo FROM dbo.${tabla} WITH (UPDLOCK, HOLDLOCK)`
      );
      // Los IDs a partir de 1000 se intercalan por nodo para que no colisionen al unir fragmentos.
      const primero = 999 + nodo;
      return primero + Math.max(0, Math.floor((ultimo - primero) / 3) + 1) * 3;
    };
    const { recordset: [datosKiosco] } = await q(consultaKiosco, [['k', sql.Int, kiosco]]);
    const { recordset: [pago] } = await q(
      'SELECT codigo_sri FROM dbo.FORMA_PAGO WHERE id_forma_pago = @forma', [['forma', sql.Int, forma]]
    );
    if (!datosKiosco || !pago) throw new PedidoInvalido('Kiosco o forma de pago no disponible.');

    let unidades = 0;
    let gravadas = 0;
    const detalles = [];
    for (const item of items) {
      const { recordset: [articulo] } = await q(itemsCatalogo[item.tipo], [['id', sql.Int, item.id]]);
      if (!articulo) throw new PedidoInvalido('Uno de los artículos ya no está disponible.');
      const valor = Math.round(articulo.precio * 10000) * item.cantidad;
      if (valor > 9999999999) throw new PedidoInvalido('El subtotal del artículo excede el límite.');
      unidades += valor;
      if (articulo.grava_iva) gravadas += valor;
      detalles.push({ ...item, precio: articulo.precio, subtotal: valor / 10000 });
    }
    const base = Math.round(unidades / 100);
    const baseIva = Math.round(gravadas / 100);
    const iva = Math.round(baseIva * 15 / 100);
    const total = base + iva;
    if (total > 9999999999) throw new PedidoInvalido('El monto del pedido excede el límite.');

    const idPedido = await siguiente('PEDIDO', 'id_pedido');
    const { recordset: [{ orden }] } = await q('SELECT ISNULL(MAX(numero_orden), 0) + 1 AS orden FROM dbo.PEDIDO');
    const transaccion = String(1314000 + idPedido * 7).padStart(9, '0');
    await q(`INSERT INTO dbo.PEDIDO
      (id_pedido, id_cliente, id_kiosco, numero_orden, numero_transaccion, fecha_hora, tipo_consumo, estado)
      VALUES (@id, 1, @k, @orden, @transaccion, SYSDATETIME(), @consumo, 'Registrado')`, [
      ['id', sql.Int, idPedido], ['k', sql.Int, kiosco], ['orden', sql.Int, orden],
      ['transaccion', sql.VarChar(15), transaccion], ['consumo', sql.VarChar(10), consumo]
    ]);

    let idDetalle = await siguiente('DETALLE_PEDIDO', 'id_detalle');
    for (const detalle of detalles) {
      await q(`INSERT INTO dbo.DETALLE_PEDIDO
        (id_detalle, id_pedido, id_combo, id_producto, cantidad, precio_unitario, descuento, subtotal)
        VALUES (@id, @pedido, @combo, @producto, @cantidad, @precio, 0, @subtotal)`, [
        ['id', sql.Int, idDetalle], ['pedido', sql.Int, idPedido],
        ['combo', sql.Int, detalle.tipo === 'combo' ? detalle.id : null],
        ['producto', sql.Int, detalle.tipo === 'producto' ? detalle.id : null],
        ['cantidad', sql.Int, detalle.cantidad], ['precio', sql.Decimal(10, 4), detalle.precio],
        ['subtotal', sql.Decimal(10, 4), detalle.subtotal]
      ]);
      idDetalle += 3;
    }

    const tarjeta = ['16', '19'].includes(pago.codigo_sri);
    await q(`INSERT INTO dbo.PAGO
      (id_pago, id_pedido, id_forma_pago, monto, fecha_hora, marca_tarjeta, codigo_autorizacion, estado)
      VALUES (@id, @pedido, @forma, @monto, SYSDATETIME(), @marca, @autorizacion, 'Aprobado')`, [
      ['id', sql.Int, await siguiente('PAGO', 'id_pago')], ['pedido', sql.Int, idPedido],
      ['forma', sql.Int, forma], ['monto', sql.Decimal(10, 2), total / 100],
      ['marca', sql.VarChar(20), tarjeta ? (marca || 'VISA') : null],
      ['autorizacion', sql.VarChar(20), tarjeta ? String(Math.floor(10000 + Math.random() * 90000)) : null]
    ]);

    const idFactura = await siguiente('CABECERA_FACTURA', 'id_factura');
    const numero = `${datosKiosco.establecimiento_sri}-${datosKiosco.punto_emision_sri}-${String(10700 + idFactura).padStart(9, '0')}`;
    const clave = String(Date.now()).padEnd(36, '0') + String(idFactura).padStart(13, '0');
    await q(`INSERT INTO dbo.CABECERA_FACTURA
      (id_factura, id_pedido, numero_factura, clave_acceso, fecha_emision, ambiente, tipo_emision,
       subtotal_sin_impuestos, descuento, subtotal_0, subtotal_iva, porcentaje_iva,
       valor_iva, valor_total, estado)
      VALUES (@id, @pedido, @numero, @clave, SYSDATETIME(), 'Pruebas', 'Normal',
              @base, 0, @baseCero, @baseIva, 15, @iva, @total, 'Autorizada')`, [
      ['id', sql.Int, idFactura], ['pedido', sql.Int, idPedido],
      ['numero', sql.VarChar(17), numero], ['clave', sql.Char(49), clave],
      ['base', sql.Decimal(10, 2), base / 100], ['baseCero', sql.Decimal(10, 2), (base - baseIva) / 100],
      ['baseIva', sql.Decimal(10, 2), baseIva / 100], ['iva', sql.Decimal(10, 2), iva / 100],
      ['total', sql.Decimal(10, 2), total / 100]
    ]);
    await tx.commit();
    iniciada = false;
    res.json({ ok: true, orden, factura: numero, subtotal: base / 100, iva: iva / 100, total: total / 100 });
  } catch (error) {
    if (iniciada) await tx.rollback().catch(() => {});
    if (error instanceof PedidoInvalido) return res.status(400).json({ error: error.message });
    errorSql(res, 'registrar pedido', error);
  }
});

app.get('/api/red', async (req, res) => {
  try {
    const pool = await conectar();
    const nodos = [['LOCAL', process.env.DB_NAME], ...vinculados];
    const estados = await Promise.all(nodos.map(async ([servidor, base]) => {
      const prefijo = servidor === 'LOCAL' ? 'dbo.' : `[${servidor}].[${base}].dbo.`;
      try {
        const { recordset: [datos] } = await pool.request().query(
          `SELECT (SELECT COUNT(*) FROM ${prefijo}PEDIDO) AS pedidos,
                  (SELECT ISNULL(SUM(valor_total),0) FROM ${prefijo}CABECERA_FACTURA) AS ventas`
        );
        return { nodo: servidor, base, conectado: true, ...datos };
      } catch {
        return { nodo: servidor, base, conectado: false };
      }
    }));
    res.json(estados);
  } catch (error) {
    errorSql(res, 'consultar red', error);
  }
});

app.use((error, req, res, next) => {
  if (res.headersSent) return next(error);
  const estado = [400, 413].includes(error.status) ? error.status : 500;
  res.status(estado).json({ error: estado === 500 ? 'Error interno del kiosco.' : 'Cuerpo de solicitud inválido.' });
});

app.listen(puerto, '0.0.0.0', () => {
  console.log(`Kiosco ${kiosco} (nodo ${nodo}) en http://0.0.0.0:${puerto}`);
  conectar().then(() => console.log('SQL Server conectado.'), () => {
    console.error('SQL Server no disponible al iniciar.');
  });
});
