// Lanceur PowerShell en UTF-8 pour Goose (11/11/2026).
// Goose lance chaque commande avec : powershell -NoProfile -NonInteractive -Command "<commande>"
// dans un PowerShell caché qui écrit en ibm850, alors que Goose lit de l'UTF-8 : tous les accents devenaient « � ».
// Ce lanceur (nommé powershell.exe, désigné par GOOSE_SHELL) ajoute au début de la commande le passage
// de la sortie en UTF-8, puis lance le vrai PowerShell avec exactement les mêmes arguments.
//
// GARDE-FOU (idée n°13, 11/11/2026) : contrôle EN DEHORS du modèle. Si la commande peut détruire quelque chose
// (suppression récursive, formatage, registre, arrêt du PC, commande cachée en base64…), une fenêtre
// explique EN FRANÇAIS ce qui va être fait (et sur quoi), puis demande l'accord de l'utilisateur.
// Non par défaut ; sans réponse en 2 minutes = refus.
// Chaque décision est notée dans %LOCALAPPDATA%\oOTA\garde-fou.log.
// Désactivation (déconseillée) : variable d'environnement OOTA_GARDE_FOU=0 avant de lancer Goose.
// Limite connue : une commande volontairement déguisée peut passer à travers ; c'est un filet, pas une prison.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;

public static class Lanceur {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int MessageBoxTimeoutW(IntPtr hWnd, string texte, string titre, uint type, ushort langue, uint delaiMs);

    // Une règle = un motif + une explication en français. {cible} = ce qui est visé (dossier, disque, clé…).
    class Regle {
        public string Motif; public string Explication; public string SansCible;
        public Regle(string m, string e, string s) { Motif = m; Explication = e; SansCible = s; }
    }
    const string Sup = @"\b(?<verbe>Remove-Item|rm|ri|del|erase|rmdir|rd)\b";
    static readonly Regle[] Regles = {
        new Regle(Sup + @"(?<suite>[^;|\n]*)\s-r(f|e(c(u(r(s(e)?)?)?)?)?)?\b",
            "SUPPRIMER DÉFINITIVEMENT {cible}, avec tous les sous-dossiers et fichiers qu'il y a dedans. Rien ne passe par la corbeille : impossible de récupérer.",
            "SUPPRIMER DÉFINITIVEMENT des dossiers ET TOUT LEUR CONTENU. Rien ne passe par la corbeille : impossible de récupérer."),
        new Regle(@"\b(?<verbe>Remove-Item|rm|ri|del|erase)\b(?<suite>[^;|\n]*\*[^\s;|""']*)",
            "SUPPRIMER DÉFINITIVEMENT plusieurs fichiers d'un coup : tous ceux qui correspondent à {cible}. Rien ne passe par la corbeille.",
            "SUPPRIMER DÉFINITIVEMENT plusieurs fichiers d'un coup. Rien ne passe par la corbeille."),
        new Regle(@"\b(?<verbe>rmdir|rd)(?<suite>\s+/s[^;|\n]*)",
            "SUPPRIMER DÉFINITIVEMENT {cible} ET TOUT CE QU'IL CONTIENT (commande « rd /s »). Rien ne passe par la corbeille.",
            "SUPPRIMER DÉFINITIVEMENT un dossier ET TOUT SON CONTENU (commande « rd /s »)."),
        new Regle(@"\b(?<verbe>del)(?<suite>\s[^;|\n]*/[sq][^;|\n]*)",
            "SUPPRIMER DÉFINITIVEMENT les fichiers {cible}, aussi dans tous les sous-dossiers, sans confirmation (commande « del /s /q »).",
            "SUPPRIMER DÉFINITIVEMENT des fichiers dans un dossier et tous ses sous-dossiers, sans confirmation."),
        new Regle(@"\b(Format-Volume|Clear-Disk|Initialize-Disk|Remove-Partition|Set-Partition|diskpart)\b",
            "EFFACER ou MODIFIER UN DISQUE ou une partition : toutes les données de ce disque peuvent être perdues.", null),
        new Regle(@"\bformat(\.com)?\s+(?<cible>[a-z]:)",
            "FORMATER LE DISQUE {cible} : TOUT son contenu sera effacé.", null),
        new Regle(@"\breg(\.exe)?\s+delete\s+(?<cible>""[^""]+""|\S+)",
            "SUPPRIMER une partie du REGISTRE de Windows : la clé {cible} (réglages de Windows ou d'un logiciel). Un logiciel ou Windows peut ne plus marcher correctement.", null),
        new Regle(@"\bRemove-ItemProperty\b(?<suite>[^;|\n]*)",
            "SUPPRIMER un réglage du REGISTRE de Windows dans {cible}. Un logiciel ou Windows peut ne plus marcher correctement.",
            "SUPPRIMER un réglage du REGISTRE de Windows. Un logiciel ou Windows peut ne plus marcher correctement."),
        new Regle(@"\b(?<verbe>Remove-Item|rm|ri|del)\b(?<suite>[^;|\n]*\b(HKLM|HKCU|HKEY_|Registry::)[^;|\n]*)",
            "SUPPRIMER une clé du REGISTRE de Windows : {cible}. Un logiciel ou Windows peut ne plus marcher correctement.", null),
        new Regle(@"\bStop-Computer\b", "ÉTEINDRE LE PC tout de suite (le travail non enregistré sera perdu).", null),
        new Regle(@"\bRestart-Computer\b", "REDÉMARRER LE PC tout de suite (le travail non enregistré sera perdu).", null),
        new Regle(@"\bshutdown(\.exe)?\s+[/-]s\b", "ÉTEINDRE LE PC (le travail non enregistré sera perdu).", null),
        new Regle(@"\bshutdown(\.exe)?\s+[/-]r\b", "REDÉMARRER LE PC (le travail non enregistré sera perdu).", null),
        new Regle(@"\bshutdown(\.exe)?\s+[/-][pfh]\b", "ÉTEINDRE ou METTRE EN VEILLE PROLONGÉE LE PC tout de suite.", null),
        new Regle(@"\bshutdown(\.exe)?\s+[/-]l\b", "FERMER TA SESSION Windows (les programmes ouverts seront fermés).", null),
        new Regle(@"\bbcdedit\b", "MODIFIER LE DÉMARRAGE DE WINDOWS : si c'est mal fait, le PC peut ne plus démarrer.", null),
        new Regle(@"\b(vssadmin\s+delete|wmic\s+shadowcopy)\b", "SUPPRIMER LES POINTS DE RESTAURATION de Windows : tu ne pourras plus revenir en arrière en cas de problème.", null),
        new Regle(@"\bwbadmin\s+delete\b", "SUPPRIMER LES SAUVEGARDES de Windows.", null),
        new Regle(@"\bcipher(\.exe)?\s+/w", "EFFACER POUR TOUJOURS l'espace libre du disque : les fichiers déjà supprimés ne pourront plus jamais être récupérés.", null),
        new Regle(@"\bClear-RecycleBin\b", "VIDER LA CORBEILLE : les fichiers qui s'y trouvent seront perdus définitivement.", null),
        new Regle(@"\b(Stop-Process|taskkill)\b[^;|\n]*\b(?<cible>csrss|wininit|winlogon|lsass|smss|services)\b",
            "ARRÊTER le programme de Windows {cible} : Windows peut planter ou redémarrer d'un coup.", null),
        new Regle(@"\s-e(nc(odedcommand)?)?\s+[A-Za-z0-9+/=]{20,}", "LANCER UNE COMMANDE CACHÉE (codée en base64) : impossible de savoir ce qu'elle fait vraiment.", null),
        new Regle(@"FromBase64String", "DÉCODER ET UTILISER UN TEXTE CACHÉ (base64) : ce qu'il contient n'est pas lisible ici.", null)
    };

    // Trouve ce qui est visé : le premier argument qui n'est pas une option (-Force, /q…).
    // Si la suppression reçoit des éléments par un tuyau « | », on montre la commande qui les fournit.
    static string PremierArgument(string s) {
        foreach (Match t in Regex.Matches(s, @"'[^']*'|""[^""]*""|[^\s;|""]+")) {
            string v = t.Value;
            if (v.StartsWith("-") || v.StartsWith("/")) continue;   // option (-Force, -Path, /q…)
            v = v.Trim('"', '\'');
            if (v.Length > 0) return v;
        }
        return null;
    }
    static string Cible(Match m, string commande) {
        Group g = m.Groups["cible"];
        if (g.Success) return "« " + g.Value.Trim('"', '\'') + " »";
        Group suite = m.Groups["suite"];
        if (!suite.Success) return null;
        string v = PremierArgument(suite.Value);
        if (v == null) {
            // la cible peut venir après l'option (« rm -rf C:\x »)
            string apres = commande.Substring(m.Index + m.Length);
            int stop = apres.IndexOfAny(new[] { ';', '|', '\n' });
            v = PremierArgument(stop >= 0 ? apres.Substring(0, stop) : apres);
        }
        if (v != null) return "« " + v + " »";
        // suppression de ce qu'envoie une autre commande par le tuyau « | »
        Group verbe = m.Groups["verbe"];
        if (verbe.Success) {
            string avant = commande.Substring(0, verbe.Index);
            int tuyau = avant.LastIndexOf('|');
            if (tuyau > 0) {
                string source = avant.Substring(0, tuyau);
                int debut = Math.Max(source.LastIndexOf(';'), source.LastIndexOf('"'));
                source = source.Substring(debut + 1).Trim();
                Match liste = Regex.Match(source, @"^(Get-ChildItem|gci|ls|dir)\b(?<reste>.*)$", RegexOptions.IgnoreCase);
                if (liste.Success) {
                    string dossier = PremierArgument(Regex.Replace(liste.Groups["reste"].Value, @"-(Filter|Include|Exclude)\s+('[^']*'|""[^""]*""|\S+)", "", RegexOptions.IgnoreCase));
                    Match filtre = Regex.Match(liste.Groups["reste"].Value, @"-(Filter|Include)\s+('[^']*'|""[^""]*""|\S+)", RegexOptions.IgnoreCase);
                    string texte = "les fichiers et dossiers trouvés dans « " + (dossier ?? "le dossier actuel") + " »";
                    if (Regex.IsMatch(liste.Groups["reste"].Value, @"\s-r(e(c(u(r(s(e)?)?)?)?)?)?\b", RegexOptions.IgnoreCase)) texte += " et dans tous ses sous-dossiers";
                    if (filtre.Success) texte += " (seulement ceux du type « " + filtre.Groups[2].Value.Trim('"', '\'') + " »)";
                    return texte;
                }
                if (source.Length > 150) source = source.Substring(0, 150) + " …";
                return "tout ce que trouve la commande « " + source + " »";
            }
        }
        return null;
    }

    static List<string> Expliquer(string commande) {
        var actions = new List<string>();
        bool suppressionDejaDite = false;
        for (int n = 0; n < Regles.Length; n++) {
            Regle r = Regles[n];
            Match m = Regex.Match(commande, r.Motif, RegexOptions.IgnoreCase);
            if (!m.Success) continue;
            // règles 0 (récursif) et 3 (del /s) disent déjà la suppression : pas de 2e ligne « avec joker * » (règle 1)
            if (n == 0 || n == 3) suppressionDejaDite = true;
            if (n == 1 && (suppressionDejaDite || Regex.IsMatch(commande, Regles[0].Motif, RegexOptions.IgnoreCase) || Regex.IsMatch(commande, Regles[3].Motif, RegexOptions.IgnoreCase))) continue;
            string cible = Cible(m, commande);
            string phrase = (cible == null && r.SansCible != null) ? r.SansCible : r.Explication.Replace("{cible}", cible ?? "(cible non précisée)");
            if (!actions.Contains(phrase)) actions.Add(phrase);
        }
        return actions;
    }

    static void Noter(string decision, string commande) {
        try {
            string dossier = Environment.ExpandEnvironmentVariables(@"%LOCALAPPDATA%\oOTA");
            Directory.CreateDirectory(dossier);
            string ligne = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + " | " + decision + " | " + commande.Replace("\r", " ").Replace("\n", " ") + Environment.NewLine;
            File.AppendAllText(Path.Combine(dossier, "garde-fou.log"), ligne, new UTF8Encoding(false));
        } catch { }
    }

    public static int Main() {
        try { Console.OutputEncoding = new UTF8Encoding(false); } catch { }   // pas de console : sans importance
        string ligne = Environment.CommandLine;
        // retirer le nom du programme (entre guillemets ou non)
        string reste;
        if (ligne.StartsWith("\"")) { int fin = ligne.IndexOf('"', 1); reste = fin < 0 ? "" : ligne.Substring(fin + 1); }
        else { int esp = ligne.IndexOf(' '); reste = esp < 0 ? "" : ligne.Substring(esp); }

        // --- garde-fou : on regarde la commande AVANT de la lancer
        if (Environment.GetEnvironmentVariable("OOTA_GARDE_FOU") != "0") {
            string lisible = reste.Replace("\\\"", "\"");   // Goose échappe les guillemets : \" -> "
            List<string> actions = Expliquer(lisible);
            if (actions.Count > 0) {
                string montre = lisible.Trim(); if (montre.Length > 500) montre = montre.Substring(0, 500) + " …";
                var texte = new StringBuilder();
                texte.Append("⚠ Goose (oOTA) veut faire ceci sur ton PC :\n\n");
                foreach (string a in actions) texte.Append("• ").Append(a).Append("\n\n");
                if (Regex.IsMatch(lisible, @"\s-WhatIf\b", RegexOptions.IgnoreCase))
                    texte.Append("ℹ La commande contient « -WhatIf » : les parties marquées ainsi sont seulement SIMULÉES (elles montrent ce qui serait fait, sans le faire).\n\n");
                texte.Append("Tu autorises ?\n");
                texte.Append("Oui = la commande est lancée.   Non = rien n'est fait.\n");
                texte.Append("(Non par défaut. Sans réponse dans 2 minutes, c'est refusé.)\n\n");
                texte.Append("───────────────\nCommande exacte (pour information) :\n").Append(montre);
                // 4 = Oui/Non, 0x30 = avertissement, 0x100 = Non par défaut, 0x10000 = premier plan, 0x40000 = toujours visible
                int rep = MessageBoxTimeoutW(IntPtr.Zero, texte.ToString(), "oOTA - garde-fou : action dangereuse", 0x4 | 0x30 | 0x100 | 0x10000 | 0x40000, 0, 120000);
                string resume = string.Join(" / ", actions.ToArray());
                if (rep != 6) {   // 6 = Oui ; 7 = Non ; 32000 = délai dépassé
                    Noter((rep == 32000 ? "REFUSÉ (pas de réponse)" : "REFUSÉ") + " | " + resume, reste.Trim());
                    Console.WriteLine("BLOQUÉ PAR LE GARDE-FOU D'oOTA : l'utilisateur n'a pas autorisé cette action (" + resume + "). " +
                                      "Rien n'a été fait. Ne relance pas cette commande et n'essaie pas de la contourner : explique à l'utilisateur ce que tu voulais faire et pourquoi.");
                    return 1;
                }
                Noter("AUTORISÉ | " + resume, reste.Trim());
            }
        }

        string prefixe = "[Console]::OutputEncoding=[Text.Encoding]::UTF8; $OutputEncoding=[Text.Encoding]::UTF8; ";
        // 15/11/2026 (corbeille) : si corbeille.ps1 est à côté du lanceur, il est chargé (Remove-Item -> corbeille). Le code reste dans le
        // script : le 1er essai, avec le code DANS ce .exe, a été mis en quarantaine par Windows Defender.
        string corbeille = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "corbeille.ps1");
        if (File.Exists(corbeille) && Environment.GetEnvironmentVariable("OOTA_CORBEILLE") != "0") prefixe += ". '" + corbeille.Replace("'", "''") + "'; ";
        int i = reste.IndexOf("-Command \"", StringComparison.OrdinalIgnoreCase);
        if (i >= 0) { int pos = i + "-Command \"".Length; reste = reste.Substring(0, pos) + prefixe + reste.Substring(pos); }
        else {
            i = reste.IndexOf("-Command ", StringComparison.OrdinalIgnoreCase);
            if (i >= 0) { int pos = i + "-Command ".Length; reste = reste.Substring(0, pos) + prefixe + reste.Substring(pos); }
        }
        string vrai = Environment.ExpandEnvironmentVariables(@"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe");
        var psi = new ProcessStartInfo(vrai, reste.Trim());
        psi.UseShellExecute = false;   // la sortie va directement dans les tuyaux de Goose
        using (var p = Process.Start(psi)) { p.WaitForExit(); return p.ExitCode; }
    }
}
