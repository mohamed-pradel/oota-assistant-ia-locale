# Module « aiguillage » d'oOTA (refonte de l'aiguillage, étape I, 28/11/2026) : l'aiguilleur IA (le 4B), appelé seulement quand les
# règles du code (Trier-Rapide, porte d'entrée) n'ont pas tranché. Sa consigne se change avec la méthode Letta et se mesure
# au banc d'aiguillage (tests\lancer-tests.ps1 -Complet). Chargé par assistant.ps1.
# La consigne de l'aiguilleur, à part : elle sert aussi à PRÉCHAUFFER le 4B (voir Prechauffer-Tri)
function Consigne-Classer($liste) {
    $catalogue = ($liste | ForEach-Object { "- $($_.Nom) : $($_.Description)" }) -join "`n"
    @"
Tu es l'aiguilleur d'oOTA. Classe la demande de l'utilisateur. Réponds uniquement en JSON.
type :
- "action" : il faut AGIR sur l'ordinateur ou un appareil : chercher/lire/créer/modifier/déplacer/supprimer des fichiers ou dossiers, lancer une commande, installer/désinstaller un logiciel, ouvrir un programme, diagnostiquer le PC, téléphone Android (adb), programmer dans un projet du PC. Chercher ou retrouver quelque chose dans SES documents, fichiers ou dossiers (« dans mes documents », « mes fichiers ») est toujours "action", jamais "recent". Toute question dont la réponse est DANS l'ordinateur (le nom de l'utilisateur, ses comptes, son adresse mail, son matériel, sa version de Windows, ses logiciels, son réseau) est "action" avec la fiche enqueter-sur-le-pc.
- "recent" : question qui demande une info récente ou en ligne : actualité, météo, prix, score, horaires, dernière version, événement daté, "cherche sur internet".
- "expert" : question qui mérite la réponse d'UN expert, sans agir sur le PC : écrire ou corriger du code, analyser un bug ou une erreur de programme, problème de maths ou de logique, rédiger ou résumer un texte long, explication approfondie, comparaison, étude, plan, stratégie, avis argumenté sur un sujet.
- "important" : SEULEMENT un vrai choix PERSONNEL que l'utilisateur doit faire (« je dois choisir entre… », « j'hésite entre… », « que ferais-tu à ma place ? », décision de vie). Un avis général sur un sujet ou une comparaison générale = "expert".
- "simple" : salutation, petite question de culture générale, définition, calcul simple, traduction, reformulation courte, blague, discussion courte. Aussi toute question sur oOTA lui-même ou sur le projet d'assistant (qui es-tu, que sais-tu faire, ton avis sur oOTA ou sur « mon projet », comment tu marches).
sujet (seulement si type = "expert", sinon "aucun") : "code" (programmation, script, bug, erreur de programme), "maths" (calcul difficile, logique, raisonnement pas à pas), "redaction" (écrire ou résumer un texte, une lettre, un mail), "explication" (explication approfondie, comparaison, plan, avis argumenté).
complexe : true si c'est une tâche longue en plusieurs étapes ou difficile.
documents : true si la demande concerne un fichier Word, PDF ou Excel (.docx .pdf .xlsx).
fiche : si type = "action" et qu'une de ces fiches correspond VRAIMENT au sujet de la demande, son nom ; sinon "aucune". Dans le doute, "aucune". Renommer, copier, déplacer, créer ou supprimer un fichier ou un dossier = "aucune" (sauf ranger un dossier ou chercher des doublons).
$catalogue
Si la demande fait suite à la précédente (ex. « et maintenant… », « c'est quoi cette erreur », « continue », « refais-le »), garde le même type que la demande précédente.
"@
}
# 19/11/2026 (idée n°50, piste 3) : la longue consigne (~2 200 jetons) était relue à chaque exemple d'entraînement pour ~30 jetons
# appris. Un modèle entraîné avec CETTE consigne courte apprend ce que la longue expliquait ; il doit la recevoir aussi dans oOTA
# (OOTA_AIGUILLEUR_COURT=1). Les noms des fiches restent : une nouvelle fiche a au moins un nom à reconnaître.
function Consigne-Classer-Courte($liste) {
    "Tu es l'aiguilleur d'oOTA. Classe la demande de l'utilisateur. Réponds uniquement en JSON : type (simple, recent, expert, important, action), sujet (aucun, code, maths, redaction, explication), complexe, documents, fiche.`nFiches : $(($liste | ForEach-Object { $_.Nom }) -join ', ')"
}
# 19/11/2026 (13 h 30) : avec les noms seuls, le modèle entraîné trouvait le type (61/70) mais se trompait de fiche (45/70 au
# lieu de 51/70) : une dizaine d'exemples par fiche ne suffit pas à apprendre à quoi sert un nom. La consigne moyenne garde
# la première phrase de chaque description (OOTA_AIGUILLEUR_COURT=2).
function Consigne-Classer-Moyenne($liste) {
    $catalogue = ($liste | ForEach-Object {
        # 1re phrase, sans les exemples « … » entre parenthèses, ~70 caractères : avec 140, 1 500 jetons = 44 s par exemple
        # d'entraînement (9 h la séance) ; l'essentiel de « à quoi sert la fiche » tient dans le début.
        $d = (($_.Description -split '(?<=[.!?])\s')[0] -replace '\s*\([^)]*\)', '').Trim()
        if ($d.Length -gt 70) { $d = $d.Substring(0, $d.LastIndexOf(' ', 70)).TrimEnd(' ,:;') }
        "- $($_.Nom) : $d" }) -join "`n"
    "Tu es l'aiguilleur d'oOTA. Classe la demande de l'utilisateur. Réponds uniquement en JSON : type (simple, recent, expert, important, action), sujet (aucun, code, maths, redaction, explication), complexe, documents, fiche.`nfiche : si type = action et qu'une fiche correspond vraiment, son nom ; sinon aucune.`n$catalogue"
}
function Consigne-Aiguilleur($liste) {
    switch ($env:OOTA_AIGUILLEUR_COURT) { '1' { Consigne-Classer-Courte $liste } '2' { Consigne-Classer-Moyenne $liste } default { Consigne-Classer $liste } }
}
function Classer([string]$q) {
    $liste = @(Fiches)
    # Étape 2 bis : plus de type « mission » ici (équipe retirée le 16/11/2026) ; type « expert » + son sujet
    $schema = @{ type = 'object'; required = @('type','sujet','complexe','documents','fiche');
        properties = @{ type = @{ type = 'string'; enum = @('simple','recent','expert','important','action') };
                        sujet = @{ type = 'string'; enum = @('aucun','code','maths','redaction','explication') };
                        complexe = @{ type = 'boolean' }; documents = @{ type = 'boolean' };
                        fiche = @{ type = 'string'; enum = @(@('aucune') + @($liste.Nom)) } } }
    $sys = Consigne-Aiguilleur $liste
    $contexte =if ($script:derniere) { "Demande précédente : « $($script:derniere.Question) » (traitée en type $($script:derniere.Type)).`n`nNouvelle demande : $q" } else { $q }
    $msgs = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = $contexte })
    try {
        $r = Envoyer @{ model = $modeleAiguilleur; messages = $msgs; stream = $false; think = $false; format = $schema; options = @{ num_ctx = $ctxRapide; temperature = 0; num_predict = 100 } } 60
        return ($r.message.content | ConvertFrom-Json)
    } catch { return [pscustomobject]@{ type = 'simple'; sujet = 'aucun'; complexe = $false; documents = $false; fiche = 'aucune' } }
}
