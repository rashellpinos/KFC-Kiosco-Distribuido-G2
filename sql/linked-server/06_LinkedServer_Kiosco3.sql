/* Linked Server - KIOSCO 3 (Norte y Sur) hacia Kiosco 1 y Kiosco 2
   Ejecutar en SSMS conectado al Kiosco 3.
   Credenciales SQL de los 3 nodos: usuario sa / clave Kfc#Grupo2026 */
USE master;
GO
EXEC sp_addlinkedserver @server = N'KIOSCO1', @srvproduct = N'', @provider = N'MSOLEDBSQL', @datasrc = N'10.0.0.4';
EXEC sp_addlinkedsrvlogin @rmtsrvname = N'KIOSCO1', @useself = N'false', @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'Kfc#Grupo2026';
GO
EXEC sp_addlinkedserver @server = N'KIOSCO2', @srvproduct = N'', @provider = N'MSOLEDBSQL', @datasrc = N'10.0.0.5';
EXEC sp_addlinkedsrvlogin @rmtsrvname = N'KIOSCO2', @useself = N'false', @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'Kfc#Grupo2026';
GO
EXEC sp_testlinkedserver KIOSCO1;
EXEC sp_testlinkedserver KIOSCO2;
GO
SELECT name AS servidor_vinculado, data_source AS ip_privada, provider FROM sys.servers WHERE is_linked = 1;
GO
