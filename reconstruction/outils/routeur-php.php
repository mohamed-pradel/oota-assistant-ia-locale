<?php
// Routeur pour le serveur intégré de PHP (php -S), utilisable par tout projet PHP qui a un public/index.php (Symfony, Laravel…).
// Usage (depuis le dossier du projet) :
//   php -S 127.0.0.1:8000 -t public "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\routeur-php.php"
// Pourquoi (16/11/2026, oOTA-v2) : avec « php -S -t public » seul, les fichiers que l'application fournit elle-même (Symfony AssetMapper :
// /assets/…css, …js) répondaient 404 -> site « tout cassé » ; avec « public/index.php » comme routeur, TOUT passait par l'application,
// y compris les images qui existent sur le disque (500). Ici : un vrai fichier est servi tel quel, le reste va à index.php.
$racine = rtrim($_SERVER['DOCUMENT_ROOT'], '/\\');
$chemin = urldecode(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) ?? '/');
if ($chemin !== '/' && is_file($racine . $chemin)) {
    return false;   // fichier réel : servi directement par php -S
}
// l'application croit être appelée directement (Symfony Runtime relit SCRIPT_FILENAME)
$_SERVER['SCRIPT_FILENAME'] = $racine . DIRECTORY_SEPARATOR . 'index.php';
$_SERVER['SCRIPT_NAME'] = '/index.php';
$_SERVER['PHP_SELF'] = '/index.php';
chdir($racine);
require $racine . DIRECTORY_SEPARATOR . 'index.php';
