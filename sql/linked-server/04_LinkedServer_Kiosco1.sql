/* Linked Server - KIOSCO 1 (Cumbaya) hacia Kiosco 2 y Kiosco 3
   Ejecutar en SSMS conectado al Kiosco 1.
   Credenciales SQL de los 3 nodos: usuario sa / clave Kfc#Grupo2026 */
USE master;
GO
EXEC sp_addlinkedserver @server = N'KIOSCO2', @srvproduct = N'', @provider = N'MSOLEDBSQL', @datasrc = N'10.0.0.5';
EXEC sp_addlinkedsrvlogin @rmtsrvname = N'KIOSCO2', @useself = N'false', @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'Kfc#Grupo2026';
GO
EXEC sp_addlinkedserver @server = N'KIOSCO3', @srvproduct = N'', @provider = N'MSOLEDBSQL', @datasrc = N'10.0.0.6';
EXEC sp_addlinkedsrvlogin @rmtsrvname = N'KIOSCO3', @useself = N'false', @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'Kfc#Grupo2026';
GO
EXEC sp_testlinkedserver KIOSCO2;
EXEC sp_testlinkedserver KIOSCO3;
GO
SELECT name AS servidor_vinculado, data_source AS ip_privada, provider FROM sys.servers WHERE is_linked = 1;
GO
