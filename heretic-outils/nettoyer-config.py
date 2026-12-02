# Retire « auto_map » du config.json d'un modèle téléchargé quand transformers connaît déjà son architecture.
# Pourquoi : Heretic marque tout modèle chargé comme « de confiance » et, pour fusionner (export merge),
# le recharge avec trust_remote_code=True. Le code Python fourni par le modèle (modeling_*.py) est alors
# utilisé à la place de celui de transformers ; s'il est périmé, l'enregistrement plante
# (ex. Phi-4-mini : « cannot import name 'LossKwargs' from 'transformers.utils' »).
# python nettoyer-config.py <dossier du modèle>   (une copie config.json.orig est gardée)
import json
import os
import shutil
import sys

import transformers

config = os.path.join(sys.argv[1], "config.json")
donnees = json.load(open(config, encoding="utf-8"))
architectures = donnees.get("architectures") or []
if "auto_map" in donnees and architectures and all(hasattr(transformers, a) for a in architectures):
    if not os.path.exists(config + ".orig"):
        shutil.copy(config, config + ".orig")
    del donnees["auto_map"]
    json.dump(donnees, open(config, "w", encoding="utf-8"), indent=2, ensure_ascii=False)
    print("auto_map retiré :", ", ".join(architectures), "est intégré à transformers.")
