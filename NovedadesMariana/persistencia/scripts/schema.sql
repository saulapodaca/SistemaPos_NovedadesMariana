-- Esquema de Novedades Mariana, equivalente a las entidades JPA de persistencia/dominio.
-- persistence.xml usa schema-generation = none, así que las tablas deben crearse con este script.
--
-- Orden de ejecución en MySQL Workbench (base nueva):
--   1. schema.sql                    (este archivo: tablas, ya incluye Usuarios.activo)
--   2. crear_solicitudes_factura.sql (tabla SolicitudesFactura)
--   3. seed.sql                      (usuarios, categorías, productos, tallas y 3 ventas)
--   4. seed_reportes.sql             (ventas con fechas relativas a hoy para probar reportes)
--
-- No ejecutes agregar_estado_empleados.sql sobre una base creada con este script:
-- la columna activo ya existe. Ese archivo es solo para bases creadas antes.
--
-- Para la base de pruebas (persistenciaPU_Test) cambia el nombre en las dos líneas
-- marcadas con <BD> por novedadesmariana_test y vuelve a ejecutar el archivo.

CREATE DATABASE IF NOT EXISTS novedadesmariana            -- <BD>
    CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE novedadesmariana;                                     -- <BD>
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS Usuarios (
    id              BIGINT       NOT NULL AUTO_INCREMENT,
    usuario         VARCHAR(50)  NOT NULL,
    contrasenia     VARCHAR(255) NOT NULL,
    nombres         VARCHAR(50)  NOT NULL,
    primerApellido  VARCHAR(50)  NOT NULL,
    segundoApellido VARCHAR(50)  NULL,
    rolEmpleado     VARCHAR(20)  NOT NULL,   -- ADMINISTRADORA | EMPLEADO
    activo          BOOLEAN      NOT NULL DEFAULT TRUE,
    PRIMARY KEY (id),
    UNIQUE KEY uq_usuarios_usuario (usuario)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS Categorias (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    nombre      VARCHAR(50)  NOT NULL,
    descripcion VARCHAR(200) NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_categorias_nombre (nombre)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS Productos (
    id            BIGINT       NOT NULL AUTO_INCREMENT,
    sku           VARCHAR(50)  NOT NULL,
    codigo_barras VARCHAR(50)  NOT NULL,
    nombre        VARCHAR(50)  NOT NULL,
    descripcion   VARCHAR(200) NOT NULL,
    precio        FLOAT        NOT NULL,
    tipoPrenda    VARCHAR(30)  NOT NULL,     -- valores de enums.TipoPrenda
    PRIMARY KEY (id),
    UNIQUE KEY uq_productos_sku (sku),
    UNIQUE KEY uq_productos_codigo_barras (codigo_barras)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS producto_categoria (
    idProducto  BIGINT NOT NULL,
    idCategoria BIGINT NOT NULL,
    PRIMARY KEY (idProducto, idCategoria),
    CONSTRAINT fk_pc_producto  FOREIGN KEY (idProducto)  REFERENCES Productos (id),
    CONSTRAINT fk_pc_categoria FOREIGN KEY (idCategoria) REFERENCES Categorias (id)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS ProductosTallas (
    id          BIGINT      NOT NULL AUTO_INCREMENT,
    talla       VARCHAR(30) NOT NULL,
    stockActual INT         NOT NULL,
    idProducto  BIGINT      NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_productos_tallas (idProducto, talla),
    CONSTRAINT fk_tallas_producto FOREIGN KEY (idProducto) REFERENCES Productos (id)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS Pagos (
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    metodoPago    VARCHAR(20) NOT NULL,      -- EFECTIVO | TARJETA | TRANSFERENCIA
    monto         FLOAT       NOT NULL,
    montoRecibido FLOAT       NULL,
    cambio        FLOAT       NULL,
    fechaHora     DATETIME    NOT NULL,
    PRIMARY KEY (id)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS Ventas (
    id        BIGINT      NOT NULL AUTO_INCREMENT,
    folio     VARCHAR(50) NOT NULL,
    fechaHora DATETIME    NOT NULL,
    subtotal  FLOAT       NOT NULL,
    iva       FLOAT       NOT NULL,
    total     FLOAT       NOT NULL,
    idUsuario BIGINT      NOT NULL,
    idPago    BIGINT      NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_ventas_folio (folio),
    UNIQUE KEY uq_ventas_pago (idPago),
    KEY ix_ventas_fecha (fechaHora),         -- acelera la consulta por periodo del reporte
    CONSTRAINT fk_ventas_usuario FOREIGN KEY (idUsuario) REFERENCES Usuarios (id),
    CONSTRAINT fk_ventas_pago    FOREIGN KEY (idPago)    REFERENCES Pagos (id)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS DetallesVentas (
    id             BIGINT NOT NULL AUTO_INCREMENT,
    cantidad       INT    NOT NULL,
    precioUnitario FLOAT  NOT NULL,
    subtotal       FLOAT  NOT NULL,
    idVenta        BIGINT NOT NULL,
    idProducto     BIGINT NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_detalles_venta    FOREIGN KEY (idVenta)    REFERENCES Ventas (id),
    CONSTRAINT fk_detalles_producto FOREIGN KEY (idProducto) REFERENCES Productos (id)
) ENGINE = InnoDB;

SHOW TABLES;
