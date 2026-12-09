let menu;
let vista = 'combos';
let carrito = [];
let pagando = false;
const $ = selector => document.querySelector(selector);
const pestanas = [...document.querySelectorAll('.tabs button')];
const dinero = centavos => '$' + (centavos / 100).toFixed(2);
const unidades = articulo => Math.round(articulo.precio_base * 10000) * articulo.cantidad;

function elemento(etiqueta, texto) {
  const nodo = document.createElement(etiqueta);
  if (texto != null) nodo.textContent = texto;
  return nodo;
}

async function api(ruta, opciones) {
  const respuesta = await fetch(ruta, { ...opciones, signal: AbortSignal.timeout(18000) });
  const datos = await respuesta.json();
  if (!respuesta.ok) throw new Error(datos.error || 'El kiosco no respondió.');
  return datos;
}

function estado(texto, reintentar = false) {
  $('#estado').textContent = texto;
  $('#estado').hidden = !texto;
  $('#btnReintentar').hidden = !reintentar;
}

async function iniciar() {
  estado('Cargando el menú…');
  try {
    const [kiosco, datos] = await Promise.all([api('/api/kiosco'), api('/api/menu')]);
    $('#info').textContent = `Nodo ${kiosco.nodo} · ${kiosco.sucursal} · Kiosco ${kiosco.codigo}`;
    menu = datos;
    $('#pago').replaceChildren(...menu.formas.map(forma => {
      const opcion = elemento('option', forma.nombre);
      opcion.value = forma.id_forma_pago;
      return opcion;
    }));
    pestanas.forEach(boton => { boton.disabled = false; });
    pintarMenu();
    actualizarCarrito();
    estado('');
  } catch {
    $('#info').textContent = 'Kiosco temporalmente no disponible';
    estado('El menú no pudo cargarse.', true);
  }
}

function pintarMenu() {
  if (!menu) return;
  const combos = vista === 'combos';
  $('#lista').replaceChildren(...menu[vista].map(item => {
    const articulo = {
      ...item, id: combos ? item.id_combo : item.id_producto,
      tipo: combos ? 'combo' : 'producto'
    };
    const tarjeta = elemento('article');
    tarjeta.className = 'card';
    const boton = elemento('button', 'Agregar');
    boton.type = 'button';
    boton.setAttribute('aria-label', `Agregar ${item.nombre}`);
    boton.disabled = pagando;
    boton.addEventListener('click', () => agregar(articulo));
    tarjeta.append(elemento('h3', item.nombre), elemento('p', combos ? item.descripcion : item.categoria),
      elemento('b', dinero(Math.round(Number(item.pvp) * 100))), boton);
    return tarjeta;
  }));
}

function agregar(articulo) {
  const existente = carrito.find(item => item.tipo === articulo.tipo && item.id === articulo.id);
  if (existente) ajustar(existente, existente.cantidad + 1);
  else if (carrito.length < 100) {
    carrito.push({ ...articulo, cantidad: 1 });
    actualizarCarrito();
  }
}

function ajustar(item, cantidad) {
  if (cantidad > 99 || pagando) return;
  if (cantidad === 0) carrito = carrito.filter(entrada => entrada !== item);
  else item.cantidad = cantidad;
  actualizarCarrito();
}

function actualizarCarrito() {
  let totalUnidades = 0;
  let gravadas = 0;
  $('#carrito').replaceChildren(...carrito.map(item => {
    const valor = unidades(item);
    totalUnidades += valor;
    if (item.grava_iva) gravadas += valor;
    const fila = elemento('li');
    const controles = elemento('div');
    controles.className = 'acciones';
    for (const [texto, accion, cantidad] of [
      ['−', 'Disminuir', item.cantidad - 1],
      ['+', 'Aumentar', item.cantidad + 1],
      ['✕', 'Eliminar', 0]
    ]) {
      const boton = elemento('button', texto);
      boton.type = 'button';
      boton.disabled = pagando || cantidad > 99;
      boton.setAttribute('aria-label', `${accion} ${item.nombre}`);
      boton.addEventListener('click', () => ajustar(item, cantidad));
      controles.append(boton);
    }
    fila.append(elemento('span', `${item.cantidad} × ${item.nombre} · ${dinero(Math.round(valor / 100))} sin IVA`), controles);
    return fila;
  }));
  const base = Math.round(totalUnidades / 100);
  const iva = Math.round(Math.round(gravadas / 100) * 15 / 100);
  $('#subtotal').textContent = dinero(base);
  $('#iva').textContent = dinero(iva);
  $('#total').textContent = dinero(base + iva);
  $('#consumo').disabled = pagando;
  $('#pago').disabled = pagando || !menu?.formas.length;
  $('#btnPagar').disabled = pagando || !carrito.length || !menu?.formas.length;
}

function modal(titulo, ...contenido) {
  $('#tituloModal').textContent = titulo;
  $('#modalTxt').replaceChildren(...contenido);
  if (!$('#modal').open) $('#modal').showModal();
}

for (const boton of pestanas) {
  boton.addEventListener('click', () => {
    vista = boton.dataset.t;
    pestanas.forEach(pestana => {
      pestana.classList.toggle('act', pestana === boton);
      pestana.setAttribute('aria-pressed', String(pestana === boton));
    });
    pintarMenu();
  });
}
$('#btnReintentar').addEventListener('click', iniciar);

$('#btnPagar').addEventListener('click', async () => {
  pagando = true;
  actualizarCarrito();
  pintarMenu();
  try {
    const pedido = await api('/api/pedidos', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        items: carrito.map(({ tipo, id, cantidad }) => ({ tipo, id, cantidad })),
        id_forma_pago: Number($('#pago').value), tipo_consumo: $('#consumo').value
      })
    });
    modal('¡Gracias por tu compra!',
      elemento('p', `Orden #${pedido.orden}`),
      elemento('p', `Factura ${pedido.factura}`),
      elemento('p', `Subtotal ${dinero(Math.round(pedido.subtotal * 100))} · IVA 15% ${dinero(Math.round(pedido.iva * 100))}`),
      elemento('h3', `Total ${dinero(Math.round(pedido.total * 100))}`));
    carrito = [];
  } catch (error) {
    modal('No se pudo confirmar la compra', elemento('p', error.message));
  } finally {
    pagando = false;
    actualizarCarrito();
    pintarMenu();
  }
});

$('#btnRed').addEventListener('click', async () => {
  $('#btnRed').disabled = true;
  try {
    const red = await api('/api/red');
    const contenedor = elemento('div');
    contenedor.className = 'tabla-red';
    const tabla = elemento('table');
    const cabecera = tabla.createTHead().insertRow();
    for (const etiqueta of ['Nodo', 'Base', 'Estado', 'Pedidos', 'Ventas']) {
      const columna = elemento('th', etiqueta);
      columna.scope = 'col';
      cabecera.append(columna);
    }
    const cuerpo = tabla.createTBody();
    for (const nodo of red) {
      const fila = cuerpo.insertRow();
      for (const valor of [nodo.nodo, nodo.base, nodo.conectado ? 'Conectado' : 'Sin conexión',
        nodo.pedidos ?? '–', nodo.ventas == null ? '–' : dinero(Math.round(nodo.ventas * 100))]) {
        fila.append(elemento('td', valor));
      }
    }
    contenedor.append(tabla);
    modal('Red de kioscos', contenedor);
  } catch {
    modal('Red de kioscos', elemento('p', 'No se pudo consultar el estado de la red.'));
  } finally {
    $('#btnRed').disabled = false;
  }
});

iniciar();
