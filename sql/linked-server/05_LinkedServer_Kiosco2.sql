/* Linked Server - KIOSCO 2 (Sangolqui) hacia Kiosco 1 y Kiosco 3
   Ejecutar en SSMS conectado al Kiosco 2.
   Credenciales SQL de los 3 nodos: usuario sa / clave Kfc#Grupo2026 */
USE master;
GO
EXEC sp_addlinkedserver @server = N'KIOSCO1', @srvproduct = N'', @provider = N'MSOLEDBSQL', @datasrc = N'10.0.0.4';
EXEC sp_addlinkedsrvlogin @rmtsrvname = N'KIOSCO1', @useself = N'false', @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'Kfc#Grupo2026';
GO
EXEC sp_addlinkedserver @server = N'KIOSCO3', @srvproduct = N'', @provider = N'MSOLEDBSQL', @datasrc = N'10.0.0.6';
EXEC sp_addlinkedsrvlogin @rmtsrvname = N'KIOSCO3', @useself = N'false', @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'Kfc#Grupo2026';
GO
EXEC sp_testlinkedserver KIOSCO1;
EXEC sp_testlinkedserver KIOSCO3;
GO
SELECT name AS servidor_vinculado, data_source AS ip_privada, provider FROM sys.servers WHERE is_linked = 1;
GO
