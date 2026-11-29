-- Ventas de ejemplo para probar el caso de uso Generar reporte de ventas.
-- Requiere haber ejecutado schema.sql y seed.sql (usa sus usuarios y productos).
--
-- Las fechas son RELATIVAS AL DÍA EN QUE SE EJECUTA, para que siempre haya ventas
-- hoy, esta semana, este mes y el mes pasado. Se puede volver a ejecutar cualquier día:
-- primero borra las ventas REP-* anteriores (IDs 910001 en adelante) y las crea de nuevo.
--
-- No descuenta existencias: estas ventas solo sirven para los reportes.

USE novedadesmariana;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS seed_reportes_novedadesmariana;

DELIMITER $$

CREATE PROCEDURE seed_reportes_novedadesmariana()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        DROP TEMPORARY TABLE IF EXISTS tmp_rep_ventas, tmp_rep_detalles, tmp_rep_totales;
        RESIGNAL;
    END;

    DROP TEMPORARY TABLE IF EXISTS tmp_rep_ventas, tmp_rep_detalles, tmp_rep_totales;

    -- n: número de venta | dias: días antes de hoy | metodo: forma de pago
    CREATE TEMPORARY TABLE tmp_rep_ventas (
        n INT PRIMARY KEY, dias INT, hora TIME, idUsuario BIGINT, metodo VARCHAR(20));
    CREATE TEMPORARY TABLE tmp_rep_detalles (
        n INT, linea INT, idProducto BIGINT, cantidad INT);

    INSERT INTO tmp_rep_ventas VALUES
        -- Hoy: 4 ventas (la primera justo a las 00:00:00 para probar el límite del día)
        (1,  0, '00:00:00', 900001, 'EFECTIVO'),
        (2,  0, '09:30:00', 900001, 'TARJETA'),
        (3,  0, '13:10:00', 900003, 'EFECTIVO'),
        (4,  0, '18:45:00', 900002, 'TRANSFERENCIA'),
        -- Ayer: 3 ventas (una a las 23:59:59, NO debe salir en el reporte de hoy)
        (5,  1, '11:00:00', 900003, 'EFECTIVO'),
        (6,  1, '16:20:00', 900001, 'TARJETA'),
        (7,  1, '23:59:59', 900001, 'EFECTIVO'),
        -- Días anteriores (según el día de hoy caen en esta semana o en la pasada)
        (8,  2, '12:00:00', 900002, 'EFECTIVO'),
        (9,  3, '10:40:00', 900003, 'TARJETA'),
        (10, 5, '17:15:00', 900001, 'EFECTIVO'),
        (11, 6, '19:05:00', 900003, 'TRANSFERENCIA'),
        -- Más atrás en el mes (o el mes anterior si hoy es inicio de mes)
        (12, 9,  '12:30:00', 900001, 'EFECTIVO'),
        (13, 14, '15:45:00', 900002, 'TARJETA'),
        (14, 20, '11:25:00', 900003, 'EFECTIVO'),
        -- Mes pasado o antes
        (15, 35, '10:10:00', 900001, 'TARJETA'),
        (16, 40, '14:50:00', 900003, 'EFECTIVO'),
        (17, 62, '13:00:00', 900002, 'EFECTIVO');

    -- Productos de seed.sql (900001 a 900012); el precio se toma de la tabla Productos.
    INSERT INTO tmp_rep_detalles VALUES
        (1, 1, 900003, 1),
        (2, 1, 900001, 2), (2, 2, 900012, 1),
        (3, 1, 900002, 1), (3, 2, 900009, 2), (3, 3, 900006, 1),
        (4, 1, 900005, 1),
        (5, 1, 900011, 2),
        (6, 1, 900007, 1), (6, 2, 900004, 1),
        (7, 1, 900010, 1),
        (8, 1, 900008, 1), (8, 2, 900003, 3),
        (9, 1, 900006, 2),
        (10, 1, 900001, 1), (10, 2, 900002, 1), (10, 3, 900011, 1),
        (11, 1, 900005, 2),
        (12, 1, 900009, 1), (12, 2, 900012, 2),
        (13, 1, 900007, 2),
        (14, 1, 900004, 1), (14, 2, 900010, 1),
        (15, 1, 900008, 2), (15, 2, 900006, 1),
        (16, 1, 900003, 2),
        (17, 1, 900002, 2), (17, 2, 900005, 1);

    -- Totales por venta: IVA del 16% sobre el subtotal.
    CREATE TEMPORARY TABLE tmp_rep_totales AS
    SELECT v.n,
           TIMESTAMP(CURDATE() - INTERVAL v.dias DAY, v.hora) AS fechaHora,
           v.idUsuario,
           v.metodo,
           ROUND(SUM(p.precio * d.cantidad), 2)        AS subtotal,
           ROUND(SUM(p.precio * d.cantidad) * 0.16, 2) AS iva,
           ROUND(SUM(p.precio * d.cantidad) * 1.16, 2) AS total
    FROM tmp_rep_ventas v
    JOIN tmp_rep_detalles d ON d.n = v.n
    JOIN Productos p ON p.id = d.idProducto
    GROUP BY v.n, v.dias, v.hora, v.idUsuario, v.metodo;

    START TRANSACTION;

    -- Limpia una carga anterior de este mismo script.
    DELETE FROM DetallesVentas WHERE idVenta BETWEEN 910001 AND 919999;
    DELETE FROM Ventas         WHERE id      BETWEEN 910001 AND 919999;
    DELETE FROM Pagos          WHERE id      BETWEEN 910001 AND 919999;

    -- En efectivo se recibe el total redondeado a la siguiente centena.
    INSERT INTO Pagos (id, metodoPago, monto, montoRecibido, cambio, fechaHora)
    SELECT 910000 + t.n, t.metodo, t.total,
           IF(t.metodo = 'EFECTIVO', CEIL(t.total / 100) * 100, t.total),
           IF(t.metodo = 'EFECTIVO', ROUND(CEIL(t.total / 100) * 100 - t.total, 2), 0),
           t.fechaHora
    FROM tmp_rep_totales t;

    INSERT INTO Ventas (id, folio, fechaHora, subtotal, iva, total, idUsuario, idPago)
    SELECT 910000 + t.n, CONCAT('REP-', LPAD(t.n, 3, '0')), t.fechaHora,
           t.subtotal, t.iva, t.total, t.idUsuario, 910000 + t.n
    FROM tmp_rep_totales t;

    INSERT INTO DetallesVentas (id, cantidad, precioUnitario, subtotal, idVenta, idProducto)
    SELECT 910000 + d.n * 10 + d.linea, d.cantidad, p.precio,
           ROUND(p.precio * d.cantidad, 2), 910000 + d.n, d.idProducto
    FROM tmp_rep_detalles d
    JOIN Productos p ON p.id = d.idProducto;

    COMMIT;

    DROP TEMPORARY TABLE IF EXISTS tmp_rep_ventas, tmp_rep_detalles, tmp_rep_totales;
END$$

DELIMITER ;

CALL seed_reportes_novedadesmariana();
DROP PROCEDURE seed_reportes_novedadesmariana;

-- Lo que debería mostrar la pantalla de reportes para cada periodo (incluye las
-- 3 ventas DEMO-VEN de seed.sql si caen en el periodo).
SELECT 'Día (hoy)' AS periodo, COUNT(*) AS ventas, ROUND(SUM(total), 2) AS total
FROM Ventas
WHERE fechaHora >= CURDATE() AND fechaHora < CURDATE() + INTERVAL 1 DAY
UNION ALL
SELECT 'Semana (lunes a domingo)', COUNT(*), ROUND(SUM(total), 2)
FROM Ventas
WHERE fechaHora >= CURDATE() - INTERVAL WEEKDAY(CURDATE()) DAY
  AND fechaHora <  CURDATE() - INTERVAL WEEKDAY(CURDATE()) DAY + INTERVAL 7 DAY
UNION ALL
SELECT 'Mes', COUNT(*), ROUND(SUM(total), 2)
FROM Ventas
WHERE fechaHora >= DATE_FORMAT(CURDATE(), '%Y-%m-01')
  AND fechaHora <  DATE_FORMAT(CURDATE(), '%Y-%m-01') + INTERVAL 1 MONTH;

SELECT folio, fechaHora, subtotal, iva, total
FROM Ventas
WHERE id BETWEEN 910001 AND 919999
ORDER BY fechaHora;
