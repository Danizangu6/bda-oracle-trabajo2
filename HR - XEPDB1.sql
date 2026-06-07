-- ============================================================
-- TRABAJO 2 - Índices y Restricciones en Oracle
-- Bases de Datos Avanzadas - UNIR
-- Esquema: HR | Usuario: HR - XEPDB1
-- ============================================================


-- ============================================================
-- PUNTO 1: Consultar índices disponibles
-- ============================================================

-- Índices de la tabla EMPLOYEES
SELECT ui.index_name, ui.index_type, ui.uniqueness, uic.column_name
FROM user_indexes ui
JOIN user_ind_columns uic ON ui.index_name = uic.index_name
WHERE ui.table_name = 'EMPLOYEES';

-- Índices de la tabla DEPARTMENTS
SELECT ui.index_name, ui.index_type, ui.uniqueness, uic.column_name
FROM user_indexes ui
JOIN user_ind_columns uic ON ui.index_name = uic.index_name
WHERE ui.table_name = 'DEPARTMENTS';


-- ============================================================
-- PUNTO 2: Desactivar restricciones
-- ============================================================

-- Estado inicial: todas las restricciones ENABLED
SELECT constraint_name, constraint_type, status
FROM user_constraints
WHERE table_name IN ('EMPLOYEES', 'DEPARTMENTS')
ORDER BY table_name, constraint_type;

-- Desactivar restricciones de EMPLOYEES
ALTER TABLE employees DISABLE CONSTRAINT EMP_EMP_ID_PK CASCADE;
ALTER TABLE employees DISABLE CONSTRAINT EMP_EMAIL_UK;
ALTER TABLE employees DISABLE CONSTRAINT EMP_DEPT_FK;
ALTER TABLE employees DISABLE CONSTRAINT EMP_JOB_FK;
ALTER TABLE employees DISABLE CONSTRAINT EMP_MANAGER_FK;

-- Desactivar restricciones de DEPARTMENTS
ALTER TABLE departments DISABLE CONSTRAINT DEPT_ID_PK CASCADE;
ALTER TABLE departments DISABLE CONSTRAINT DEPT_LOC_FK;
ALTER TABLE departments DISABLE CONSTRAINT DEPT_MGR_FK;

-- Verificación: PK, FK y UK deben aparecer en DISABLED
SELECT constraint_name, constraint_type, status
FROM user_constraints
WHERE table_name IN ('EMPLOYEES', 'DEPARTMENTS')
ORDER BY table_name, constraint_type;


-- ============================================================
-- PUNTO 3: Insertar tuplas que violan las restricciones
-- ============================================================

-- Intento de violar PK: department_id 10 ya existe
-- Falla porque el índice UNIQUE sigue activo aunque la PK esté desactivada
INSERT INTO departments VALUES (10, 'Test Dept', NULL, NULL);

-- Viola FK: department_id 9999 no existe en DEPARTMENTS
-- Funciona porque EMP_DEPT_FK está desactivada
INSERT INTO employees (employee_id, first_name, last_name, email, hire_date, job_id, department_id)
VALUES (999, 'Juan', 'Perez', 'JPEREZ', SYSDATE, 'IT_PROG', 9999);

COMMIT;

-- Insertar en DEPARTMENTS con ID inexistente (sí se acepta)
INSERT INTO departments VALUES (300, 'Test Dept', NULL, NULL);
COMMIT;


-- ============================================================
-- PUNTO 4: Reactivar las restricciones
-- ============================================================

-- Orden correcto: primero PKs, luego UKs, luego FKs

-- PKs primero
ALTER TABLE departments ENABLE CONSTRAINT DEPT_ID_PK;
ALTER TABLE employees ENABLE CONSTRAINT EMP_EMP_ID_PK;

-- UKs
ALTER TABLE employees ENABLE CONSTRAINT EMP_EMAIL_UK;

-- FKs de DEPARTMENTS
ALTER TABLE departments ENABLE CONSTRAINT DEPT_MGR_FK;
ALTER TABLE departments ENABLE CONSTRAINT DEPT_LOC_FK;

-- FKs de EMPLOYEES
ALTER TABLE employees ENABLE CONSTRAINT EMP_JOB_FK;
ALTER TABLE employees ENABLE CONSTRAINT EMP_MANAGER_FK;

-- Borrar registro inválido antes de reactivar EMP_DEPT_FK
-- (employee_id 999 tiene department_id 9999 que no existe)
DELETE FROM employees WHERE employee_id = 999;
COMMIT;

ALTER TABLE employees ENABLE CONSTRAINT EMP_DEPT_FK;

-- Verificación final: todas deben aparecer en ENABLED
SELECT constraint_name, constraint_type, status
FROM user_constraints
WHERE table_name IN ('EMPLOYEES', 'DEPARTMENTS')
ORDER BY table_name, constraint_type;


-- ============================================================
-- PUNTO 5: Crear duplicado de DEPARTMENTS
-- ============================================================

-- Copia estructura y datos, pero NO copia restricciones ni índices
CREATE TABLE departments2 AS SELECT * FROM departments;


-- ============================================================
-- PUNTO 6: Insertar tres tuplas en departments2
-- ============================================================

INSERT INTO departments2 VALUES (300, 'Marketing Digital', NULL, 1700);
INSERT INTO departments2 VALUES (310, 'Data Analytics', NULL, 1700);
INSERT INTO departments2 VALUES (320, 'DevOps', NULL, 1800);
COMMIT;


-- ============================================================
-- PUNTO 7: Cerrar sesión y verificar persistencia
-- ============================================================

-- Después de reconectar como HR, los datos deben seguir presentes
SELECT * FROM departments2;


-- ============================================================
-- PUNTO 8: Bloque anónimo con transacción
-- ============================================================

SET DEFINE OFF

BEGIN
  DBMS_OUTPUT.PUT_LINE('Inicio de transacción');

  INSERT INTO departments2 VALUES (331, 'Cloud Infra', NULL, 1900);
  UPDATE departments2 SET department_name = 'BI Analytics' WHERE department_id = 310;

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Transacción finalizada y confirmada');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Error - transacción revertida: ' || SQLERRM);
END;
/


-- ============================================================
-- PUNTO 9: Demostrar ROLLBACK
-- ============================================================

-- Cambios sin confirmar
INSERT INTO departments2 VALUES (500, 'Prueba Rollback', NULL, 1700);
UPDATE departments2 SET department_name = 'ERROR TEMPORAL' WHERE department_id = 300;

-- Estado ANTES del rollback
SELECT department_id, department_name
FROM departments2
WHERE department_id IN (500, 300);

ROLLBACK;

-- Estado DESPUÉS del rollback: cambios revertidos
SELECT department_id, department_name
FROM departments2
WHERE department_id IN (500, 300);


-- ============================================================
-- PUNTO 10: Archivos Redo Log
-- (Ejecutar desde conexión SYSTEM - XEPDB1)
-- ============================================================

-- Modo de funcionamiento de la base de datos
SELECT log_mode FROM v$database;

-- Estructura de los grupos de redo logs
SELECT group#, members, bytes/1024/1024 AS size_mb, status
FROM v$log;