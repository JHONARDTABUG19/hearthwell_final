<?php
require 'inc.php';

$code = strtoupper(trim($_GET['code'] ?? ''));
$booking = $code !== '' ? booking_find($code) : null;
if (!$booking) {
    http_response_code(404);
    exit('Ticket not found.');
}
$event = event_get((int)$booking['event_id']);
if (!$event) {
    http_response_code(404);
    exit('Event not found.');
}

function pdf_text(string $value): string
{
    $value = iconv('UTF-8', 'Windows-1252//TRANSLIT//IGNORE', $value);
    $value = str_replace(["\\", '(', ')', "\r", "\n"], ["\\\\", '\\(', '\\)', ' ', ' '], $value ?: '');
    return $value;
}

$lines = [
    'HEARTHWELL - EVENT PASS',
    '----------------------------------------------',
    'Ticket code: ' . $booking['code'],
    'Guest: ' . $booking['name'],
    'Event: ' . $event['title'],
    'Date: ' . date('D, M j, Y', strtotime($event['date'])),
    'Time: ' . date('g:i A', strtotime($event['start'])) . ' - ' . date('g:i A', strtotime($event['end'])),
    'Location: ' . $event['location'],
    '',
    'Present this pass or show your ticket code at the event.',
    'Keep your ticket code safe. It can be used to view or cancel this booking.'
];
$content = "BT\n/F1 18 Tf\n50 760 Td\n(" . pdf_text(array_shift($lines)) . ") Tj\n/F1 11 Tf\n";
foreach ($lines as $line) {
    $content .= "0 -28 Td\n(" . pdf_text($line) . ") Tj\n";
}
$content .= "ET";
$objects = [];
$objects[] = '<< /Type /Catalog /Pages 2 0 R >>';
$objects[] = '<< /Type /Pages /Kids [3 0 R] /Count 1 >>';
$objects[] = '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>';
$objects[] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>';
$objects[] = '<< /Length ' . strlen($content) . ">>\nstream\n" . $content . "\nendstream";
$pdf = "%PDF-1.4\n";
$offsets = [0];
foreach ($objects as $i => $object) {
    $offsets[] = strlen($pdf);
    $pdf .= ($i + 1) . " 0 obj\n" . $object . "\nendobj\n";
}
$xref = strlen($pdf);
$pdf .= "xref\n0 " . (count($objects) + 1) . "\n0000000000 65535 f \n";
for ($i = 1; $i <= count($objects); $i++) {
    $pdf .= sprintf("%010d 00000 n \n", $offsets[$i]);
}
$pdf .= "trailer\n<< /Size " . (count($objects) + 1) . " /Root 1 0 R >>\nstartxref\n" . $xref . "\n%%EOF";
header('Content-Type: application/pdf');
header('Content-Disposition: attachment; filename="Hearthwell-' . preg_replace('/[^A-Z0-9-]/', '', $code) . '-Pass.pdf"');
header('Content-Length: ' . strlen($pdf));
echo $pdf;
