<?php
header('Content-Type: application/json; charset=utf-8');
error_reporting(E_ALL);
header('Content-Type: application/json; charset=utf-8');
header('Pragma: no-cache'); //compatibilidad con navegadores antiguos para que no se guarde cache
header('Cache-Control: no-cache, no-store, must-revalidate'); //le dice al navegador que no guarde cache de esta url porque se envian diferentes datos cada vez
header('Expires: 0');  // Expira inmediatamente
ini_set('display_errors', 1);

global $dbh;
global $bdabierta;
require 'conexion.php'; // aquí incluyes tu abrirbds()  
abrirbds();
if ($bdabierta == 0) {
    http_response_code(500);
    echo json_encode(["ok" => false, "error" => "SIN CONEXION", "descripcion" => "SIN CONEXION"]);
    exit;	
}

// ==== Entrada ====
$sitio_id    = $_REQUEST['sitio'] ?? null;
$fechahora   = $_REQUEST['fecha'] ?? null;
$meta_venta  = $_REQUEST['im_venta'] ?? null;
$meta_ticket = $_REQUEST['im_ticket'] ?? null;
$meta_pzasxticket = $_REQUEST['im_pzasxticket'] ?? null;
$meta_tprom  = $_REQUEST['im_tprom'] ?? null;
$meta_tconversion = $_REQUEST['im_tconversion'] ?? null;

$avanze_venta  = $_REQUEST['av_venta'] ?? null;
$avanze_ticket = $_REQUEST['av_ticket'] ?? null;
$avanze_pzasxticket = $_REQUEST['av_pzasxticket'] ?? null;
$avanze_tprom  = $_REQUEST['av_tprom'] ?? null;
$avanze_tconversion = $_REQUEST['av_tconversion'] ?? null;
$avanze_prospectos  = $_REQUEST['av_prospectos'] ?? null;

// ==== Validaciones ====
if ($sitio_id === null || $fechahora === null || $meta_venta === null || $meta_ticket === null || $meta_pzasxticket === null || 
	$meta_tprom === null || $meta_tconversion === null || $avanze_venta === null || $avanze_ticket === null || $avanze_pzasxticket === null || 
	$avanze_tprom === null || $avanze_tconversion === null || $avanze_prospectos === null ) {
    http_response_code(400);
    echo json_encode(["ok" => false, "error" => "Faltan datos obligatorios", "descripcion" => "todos los datos son obligatorios"]);
	cerrarbds();
    exit;
}
if (!is_numeric($meta_venta) || !is_numeric($meta_ticket) || !is_numeric($meta_pzasxticket) || !is_numeric($meta_tprom) || 
	!is_numeric($meta_tconversion) || !is_numeric($avanze_venta) || !is_numeric($avanze_ticket) || !is_numeric($avanze_pzasxticket) || 
	!is_numeric($avanze_tprom) || !is_numeric($avanze_tconversion) || !is_numeric($avanze_prospectos)) {
    http_response_code(400);
    echo json_encode(["ok" => false, "error" => "Datos inválidos", "descripcion" => "todos los indicadores son númericos"]);
	cerrarbds();
    exit;
}

// ==== Verifica sitio ====
try {	
	$sqlCheck = "SELECT 1 FROM TSITIO WHERE SITI_SITIO = ? ROWS 1";
	$stmtCheck = ibase_prepare($dbh, $sqlCheck);
	$resultCheck = ibase_execute($stmtCheck, $sitio_id);
	if (!ibase_fetch_row($resultCheck)) {	
        http_response_code(400);
        echo json_encode(["ok" => false, "error" => "Sitio no encontrado", "descripcion" => "Sitio no está registrado"]);
		cerrarbds();
        exit;
    }
} catch (Throwable $e) {
    http_response_code(500);
    echo json_encode(["ok" => false, "error" => "BD TSITIO", "descripcion" => "DB query failed (sitio)"]);
	cerrarbds();
    exit;
}

// ==== Fecha para registrar los nuevos datos ====
$rsNow = ibase_query($dbh, "SELECT CURRENT_TIMESTAMP AS FCH FROM RDB\$DATABASE");
$rowNow = ibase_fetch_assoc($rsNow);
$fch = $rowNow['FCH']; // Formato TIMESTAMP de Firebird

// CHATGPT
// ==== Normaliza fechas ====
// $fechahora viene del request; para metas necesitamos solo la fecha:
try {
    $dt = new DateTime($fechahora);
    $solofecha = $dt->format('Y-m-d'); // formato aceptado por Firebird DATE
    // Opcional: normaliza también la fechahora a formato estándar
    $fechahora_norm = $dt->format('Y-m-d H:i:s');
} catch (Throwable $e) {
    http_response_code(400);
    echo json_encode(["ok" => false, "error" => "Fecha inválida", "descripcion" => "El parámetro 'fecha' no tiene un formato válido"]);
    cerrarbds();
    exit;
}

// ==== UPSERT: TINDIC_METAS (por IM_SITIO + IM_FECHA) ====
$resp_metas = null;
try {
    // ¿Existe ya metas para ese sitio y fecha?
    $sqlMetaSel = "SELECT IM_ID FROM TINDIC_METAS WHERE IM_SITIO = ? AND IM_FECHA = ? ROWS 1";
    $stmtMetaSel = ibase_prepare($dbh, $sqlMetaSel);
    $rsMetaSel   = ibase_execute($stmtMetaSel, $sitio_id, $solofecha);

    if ($rowMeta = ibase_fetch_assoc($rsMetaSel)) {
        // UPDATE existente
        $sqlMetaUpd = "UPDATE TINDIC_METAS
                       SET IM_MT_VENTA = ?, IM_MT_TICKET = ?, IM_MT_PZASXTICKET = ?, IM_MT_TPROM = ?, IM_MT_TCONVERSION = ?, IM_FCH_MODI = ?
                       WHERE IM_SITIO = ? AND IM_FECHA = ?
                       RETURNING IM_ID, IM_FECHA";
        $stmtMetaUpd = ibase_prepare($dbh, $sqlMetaUpd);
        $rsMetaUpd = ibase_execute(
            $stmtMetaUpd,
            (float)$meta_venta,
            (float)$meta_ticket,
            (float)$meta_pzasxticket,
            (float)$meta_tprom,
            (float)$meta_tconversion,
            $fch,
            $sitio_id,
            $solofecha
        );
        $row = ibase_fetch_assoc($rsMetaUpd);
        $resp_metas = [
            "accion" => "update",
            "id"     => (int)$row['IM_ID'],
            "fecha"  => $row['IM_FECHA']
        ];
    } else {
        // INSERT nuevo
        $sqlMetaIns = "INSERT INTO TINDIC_METAS
                          (IM_SITIO, IM_FECHA, IM_MT_VENTA, IM_MT_TICKET, IM_MT_PZASXTICKET, IM_MT_TPROM, IM_MT_TCONVERSION, IM_FCH_MODI)
                       VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                       RETURNING IM_ID, IM_FECHA";
        $stmtMetaIns = ibase_prepare($dbh, $sqlMetaIns);
        $rsMetaIns = ibase_execute(
            $stmtMetaIns,
            $sitio_id,
            $solofecha,
            (float)$meta_venta,
            (float)$meta_ticket,
            (float)$meta_pzasxticket,
            (float)$meta_tprom,
            (float)$meta_tconversion,
            $fch
        );
        $row = ibase_fetch_assoc($rsMetaIns);
        $resp_metas = [
            "accion" => "insert",
            "id"     => (int)$row['IM_ID'],
            "fecha"  => $row['IM_FECHA']
        ];
    }
} catch (Throwable $e) {
    http_response_code(500);
    echo json_encode(["ok" => false, "error" => "BD METAS", "descripcion" => "No se pudo guardar/actualizar metas", "msg" => ibase_errmsg()]);
    cerrarbds();
    exit;
}

// ==== UPSERT: TINDIC_AVANCE (por IA_SITIO + IA_FECHAHORA) ====
$resp_avance = null;
try {
    // ¿Existe ya avance para ese sitio en esa fechahora exacta?
    $sqlAvSel = "SELECT IA_ID FROM TINDIC_AVANCE WHERE IA_SITIO = ? AND IA_FECHAHORA = ? ROWS 1";
    $stmtAvSel = ibase_prepare($dbh, $sqlAvSel);
    $rsAvSel   = ibase_execute($stmtAvSel, $sitio_id, $fechahora_norm);

    if ($rowAv = ibase_fetch_assoc($rsAvSel)) {
        // UPDATE existente
        $sqlAvUpd = "UPDATE TINDIC_AVANCE
                     SET IA_AV_VENTA = ?, IA_AV_TICKET = ?, IA_AV_PZASXTICKET = ?, IA_AV_TPROM = ?, IA_AV_TCONVERSION = ?, IA_AV_PROSPECTOS = ?, IA_FCH_MODI = ?
                     WHERE IA_SITIO = ? AND IA_FECHAHORA = ?
                     RETURNING IA_ID, IA_FECHAHORA";
        $stmtAvUpd = ibase_prepare($dbh, $sqlAvUpd);
        $rsAvUpd = ibase_execute(
            $stmtAvUpd,
            (float)$avanze_venta,
            (float)$avanze_ticket,
            (float)$avanze_pzasxticket,
            (float)$avanze_tprom,
            (float)$avanze_tconversion,
            (float)$avanze_prospectos,
            $fch,
            $sitio_id,
            $fechahora_norm
        );
        $row = ibase_fetch_assoc($rsAvUpd);
        $resp_avance = [
            "accion"    => "update",
            "id"        => (int)$row['IA_ID'],
            "fechahora" => $row['IA_FECHAHORA']
        ];
    } else {
        // INSERT nuevo
        $sqlAvIns = "INSERT INTO TINDIC_AVANCE
                        (IA_SITIO, IA_FECHAHORA, IA_AV_VENTA, IA_AV_TICKET, IA_AV_PZASXTICKET, IA_AV_TPROM, IA_AV_TCONVERSION, IA_AV_PROSPECTOS, IA_FCH_MODI)
                     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                     RETURNING IA_ID, IA_FECHAHORA";
        $stmtAvIns = ibase_prepare($dbh, $sqlAvIns);
        $rsAvIns = ibase_execute(
            $stmtAvIns,
            $sitio_id,
            $fechahora_norm,
            (float)$avanze_venta,
            (float)$avanze_ticket,
            (float)$avanze_pzasxticket,
            (float)$avanze_tprom,
            (float)$avanze_tconversion,
            (float)$avanze_prospectos,
            $fch
        );
        $row = ibase_fetch_assoc($rsAvIns);
        $resp_avance = [
            "accion"    => "insert",
            "id"        => (int)$row['IA_ID'],
            "fechahora" => $row['IA_FECHAHORA']
        ];
    }
} catch (Throwable $e) {
    http_response_code(500);
    echo json_encode(["ok" => false, "error" => "BD AVANCE", "descripcion" => "No se pudo guardar/actualizar avance", "msg" => ibase_errmsg()]);
    cerrarbds();
    exit;
}

// ==== Respuesta final ====
echo json_encode([
    "ok"      => true,
    "metas"   => $resp_metas,
    "avance"  => $resp_avance,
    "sitio"   => $sitio_id,
    "fecha"   => $solofecha,
    "fechahora" => $fechahora_norm
], JSON_UNESCAPED_UNICODE);

cerrarbds();
exit;

