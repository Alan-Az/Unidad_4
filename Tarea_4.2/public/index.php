<?php
// Define estas variables en el entorno del servidor, no en el repositorio.
try {
    $db = new PDO(
        "mysql:host=127.0.0.1;dbname=empresa;charset=utf8mb4",
        getenv("EMPRESA_DB_USER"),
        getenv("EMPRESA_DB_PASSWORD"),
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]
    );
    $anuncios = $db->query("SELECT mensaje FROM anuncios ORDER BY id")->fetchAll(PDO::FETCH_COLUMN);
} catch (PDOException $error) {
    http_response_code(503);
    error_log("No se pudo consultar la base de datos: " . $error->getMessage());
    exit("Servicio temporalmente no disponible.");
}
?><!doctype html>
<html lang="es"><head><meta charset="utf-8"><title>Empresa</title></head>
<body><h1>Servicios de la empresa</h1><ul>
<?php foreach ($anuncios as $anuncio): ?>
<li><?= htmlspecialchars($anuncio, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?></li>
<?php endforeach; ?>
</ul></body></html>
