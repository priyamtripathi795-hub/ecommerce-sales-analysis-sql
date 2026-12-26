/* =====================================================================
   E-COMMERCE SQL PROJECT - DATA SETUP  (SQL Server 2012 or newer, SSMS)
   Run the WHOLE script once (F5). It takes about 10-30 seconds.
   Creates database EcomProject with 6 messy raw tables.
   Raw tables are preserved by 02_cleaning.sql, which creates cleaned copies.
   Run the setup script only when you intend to rebuild the synthetic dataset.
   ===================================================================== */

IF DB_ID('EcomProject') IS NULL CREATE DATABASE EcomProject;
GO
USE EcomProject;