CREATE DATABASE IF NOT EXISTS empresa CHARACTER SET utf8mb4;
USE empresa;
CREATE TABLE IF NOT EXISTS anuncios (
    id INT PRIMARY KEY AUTO_INCREMENT,
    mensaje VARCHAR(200) NOT NULL
);
INSERT INTO anuncios (mensaje) VALUES ("Servicios de red disponibles");
