# Start here · existing training account

1. Open sql/validation/00_preflight.sql in Snowsight. Run each statement. Expect NIFTY50_WH, NIFTY50_DB, the five custom schemas, the three training roles and the ten-column AUDIT.PIPELINE_RUN. Check for prior project objects. If a previous standalone package was installed, stop and compare the schemas before using this update. Do not run both installers.
2. Open deployment/existing_setup_upgrade/01_upgrade.sql. Run the file in order with an authorized administrator who can switch between USERADMIN, SECURITYADMIN and SYSADMIN. Stop at the first error. Keep the Python procedure between the two double-dollar delimiters as one statement. No data loads or schedules start here.
3. As SYSADMIN upload the two unmodified files from the separate STAGE_ONLY/B001 folder into NIFTY50_DB.UTIL.N50_INPUT at path B001/. Keep filenames, capitalization and headers. Disable compression or automatic renaming. Keep STAGE_ONLY outside Git.
4. Open sql/bronze/08_load_batch.sql. Run through LIST first. Confirm B001/NIFTY50_all.csv and B001/stock_metadata.csv. Run the final CALL once. The stored procedure runs Bronze, Silver, Gold, audit and both simulations. It uses warehouse credits.
5. Run sql/validation/09_verify.sql and 12_reconcile.sql one statement at a time. The first result should read 235192 | 235192 | 235192 | 50 | 65 | 0. Save the results. Do not run synthetic test batches in this database.

Fresh account only: replace step 1 with a check for unused names and step 2 with deployment/fresh_install/01_install.sql. Assign the developer role separately if required. See docs/rbac_matrix.md.
