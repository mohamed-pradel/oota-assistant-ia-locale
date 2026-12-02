# Outil du mode nuit de Heretic (appelé par lancer-heretic.ps1 -Nuit).
# Heretic, quand il reprend une sauvegarde, réutilise les réglages enregistrés DANS la sauvegarde
# et ignore la ligne de commande : on écrit donc les choix directement dans la sauvegarde.
#
# python choisir-essai.py <modele> voir      : affiche les meilleurs essais et le conseil
# python choisir-essai.py <modele> preparer  : fin des essais = quitter sans enregistrer
# python choisir-essai.py <modele> appliquer : choisit le meilleur compromis et le fait enregistrer
# python choisir-essai.py <modele> appliquer 20 : impose l'essai n°20 (ou écrire 20 dans checkpoints\<nom>.jsonl.choix)
#
# Meilleur compromis = KL le plus faible (modèle le moins abîmé) parmi les essais
# avec au plus 10 % de refus. L'index 0 du menu de Heretic est l'essai avec le MOINS de refus,
# souvent un modèle très abîmé (KL > 1) : ne jamais le prendre à l'aveugle.
import json
import os
import sys

import optuna
from optuna.storages import JournalStorage
from optuna.storages.journal import JournalFileBackend, JournalFileOpenLock

REFUS_MAX = 0.10

modele, action = sys.argv[1], sys.argv[2]
nom = "".join(c if (c.isalnum() or c in "_-") else "--" for c in modele)
fichier = os.path.join(os.path.dirname(os.path.abspath(__file__)), "checkpoints", nom + ".jsonl")
if not os.path.exists(fichier):
    print("Pas encore de sauvegarde :", fichier)
    sys.exit(0 if action == "preparer" else 1)

stockage = JournalStorage(JournalFileBackend(fichier, lock_obj=JournalFileOpenLock(fichier)))
etude = optuna.load_study(study_name=stockage.get_all_studies()[0].study_name, storage=stockage)


def note(essai, mot):
    return next((s["score"]["value"] for s in essai.user_attrs["scores"] if mot in s["name"].lower()), None)


def conseil(impose=None):
    noms = [s["name"] for s in etude.best_trials[0].user_attrs["scores"]]
    tries = sorted(etude.best_trials, key=lambda t: tuple(
        next((s["score"]["value"] for s in t.user_attrs["scores"] if s["name"] == n), None) for n in noms))
    meilleur = None
    print("index | essai | refus | KL")
    for i, t in enumerate(tries):
        refus, kl = note(t, "refus"), note(t, "kl")
        print(f"{i:5} | {t.user_attrs['index']:5} | {refus:.0%} | {kl:.4f}")
        if refus is not None and refus <= REFUS_MAX and (meilleur is None or kl < meilleur[2]):
            meilleur = (i, refus, kl)
    if impose is not None:
        for i, t in enumerate(tries):
            if t.user_attrs["index"] == impose:
                return (i, note(t, "refus"), note(t, "kl"))
        print(f"Essai {impose} absent du menu de Heretic (dépassé par un meilleur essai) : choix automatique.")
    return meilleur


# Essai imposé (numéro de la colonne « essai ») : 3e argument, ou fichier <sauvegarde>.choix
# (utile pour un mode nuit déjà lancé : écrire le numéro dans ce fichier avant la fin des essais).
impose = None
if len(sys.argv) > 3:
    impose = int(sys.argv[3])
elif os.path.exists(fichier + ".choix"):
    impose = int(open(fichier + ".choix", encoding="utf-8-sig").read().strip())


def ecrire(**changements):
    reglages = json.loads(etude.user_attrs["settings"])
    reglages.update(changements)
    etude.set_user_attr("settings", json.dumps(reglages))


termines = sum(1 for t in etude.trials if t.state.name == "COMPLETE")
print(f"Essais termines : {termines} (fini : {etude.user_attrs.get('finished')})")
if action == "voir":
    m = conseil(impose)
    print(f"{'IMPOSE' if impose is not None else 'CONSEIL'} : index {m[0]} (refus {m[1]:.0%}, KL {m[2]:.4f})" if m else "Aucun essai assez bon pour l'instant.")
elif action == "preparer":
    ecrire(trial_index=0, model_action="", checkpoint_action="continue")
    print("Sauvegarde preparee : les essais reprendront, puis Heretic quittera sans enregistrer.")
elif action == "appliquer":
    m = conseil(impose)
    if not m:
        print(f"Aucun essai avec {REFUS_MAX:.0%} de refus ou moins : rien a enregistrer.")
        sys.exit(1)
    ecrire(trial_index=m[0], model_action="save", export_strategy="merge", checkpoint_action="continue")
    print(f"Choisi : index {m[0]} (refus {m[1]:.0%}, KL {m[2]:.4f})")
