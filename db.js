const path = require('node:path');
require('dotenv').config({ path: path.join(__dirname, '.env') });
const sql = require('mssql');

const pool = new sql.ConnectionPool({
  server: process.env.DB_SERVER,
  user: process.env.DB_USER,
  password: process.env.DB_PASS,
  database: process.env.DB_NAME,
  connectionTimeout: 5000,
  requestTimeout: 10000,
  options: {
    encrypt: true,
    trustServerCertificate: process.env.DB_TRUST_SERVER_CERTIFICATE !== 'false'
  }
});

pool.on('error', () => console.error('El pool de SQL Server perdió una conexión.'));

function conectar() {
  return pool.connect();
}

module.exports = { sql, conectar };
