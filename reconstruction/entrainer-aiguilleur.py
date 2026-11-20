# Idée n°50 : ré-entraîner le petit modèle (Qwen3.5 4B) sur l'aiguillage d'oOTA (QLoRA), 18/11/2026.
# Tout le lourd (environnement, modèle d'origine, sorties) est dans %LOCALAPPDATA%\oOTA\entrainement, PAS dans le projet.
#   python entrainer-aiguilleur.py preparer     -> donnees\exemples-entrainement.jsonl (+ part tenue à l'écart pour mesurer)
#   python entrainer-aiguilleur.py essai        -> 2 pas d'entraînement : vérifie la mémoire de la carte et mesure le temps
#   python entrainer-aiguilleur.py entrainer    -> adaptateur LoRA (reprend au dernier point de sauvegarde)
#   python entrainer-aiguilleur.py fusionner    -> modèle complet (adaptateur fondu), prêt pour la conversion GGUF
# Carte Pascal (NVIDIA 6 Go, sm_61) : pas de bf16 et fp16 très lent sur ces cartes -> calculs en float32.
import json, os, random, re, sys, time, glob, unicodedata

ICI = os.path.dirname(os.path.abspath(__file__))
DONNEES = os.path.join(ICI, 'donnees')
TRAVAIL = os.path.join(os.environ['LOCALAPPDATA'], 'oOTA', 'entrainement')
BASE = os.path.join(TRAVAIL, 'Qwen3.5-4B')
# OOTA_ADAPTATEUR / OOTA_FUSION : nom des dossiers de sortie (pour une nouvelle séance sans écraser l'ancienne).
ADAPTATEUR = os.path.join(TRAVAIL, os.environ.get('OOTA_ADAPTATEUR') or 'adaptateur')
FUSION = os.path.join(TRAVAIL, os.environ.get('OOTA_FUSION') or 'Qwen3.5-4B-aiguilleur')
CONSIGNE = os.path.join(TRAVAIL, 'consigne-classer.txt')   # écrite par ecrire-consignes-aiguilleur.ps1 (Consigne-Classer), la vraie consigne
CONSIGNE_COURTE = os.path.join(TRAVAIL, 'consigne-classer-courte.txt')   # Consigne-Classer-Courte (piste 3)
ENTREE = os.path.join(DONNEES, 'exemples-entrainement.jsonl')
TEMOIN = os.path.join(DONNEES, 'exemples-temoin.jsonl')       # jamais vus à l'entraînement : mesure honnête avant / après
JOURNAL = os.path.join(TRAVAIL, 'entrainement.log')
STOP = os.path.join(TRAVAIL, 'ARRETER')   # posé par arreter-seance-entrainement.ps1 : arrêt propre après l'exemple en cours
# Ordre des champs : le schéma d'Ollama laisse le modèle libre (mesuré le 18/11 : le 4B officiel écrit sujet, complexe,
# fiche, type… ; le même modèle converti par llama.cpp écrit dans l'ordre alphabétique). On lui apprend à décider le type
# d'abord, puis la fiche : c'est l'ordre de la consigne.
ORDRE = os.environ.get('OOTA_ORDRE_CHAMPS', 'type,fiche,sujet,complexe,documents').split(',')


def dire(*t):
    ligne = time.strftime('%H:%M:%S ') + ' '.join(str(x) for x in t)
    print(ligne, flush=True)
    with open(JOURNAL, 'a', encoding='utf-8') as f:
        f.write(ligne + '\n')


def cle(q):
    q = unicodedata.normalize('NFD', q.lower())
    q = ''.join(c for c in q if unicodedata.category(c) != 'Mn')
    return re.sub(r'[^a-z0-9]+', ' ', q).strip()


def reponse(x):
    return json.dumps({k: x[k] for k in ORDRE}, ensure_ascii=False)


def preparer():
    retires = json.load(open(os.path.join(DONNEES, 'relecture-retires.json'), encoding='utf-8'))
    retires = {cle(k) for k in retires}
    vus, ex = set(), []
    for chemin in sorted(glob.glob(os.path.join(DONNEES, 'exemples-fabriques*.jsonl'))):
        for ligne in open(chemin, encoding='utf-8'):
            x = json.loads(ligne)
            if x.get('sorte') != 'aiguillage':
                continue
            # piste 2 (19/11) : une suite de conversation se reconnaît à sa demande précédente (« et pourquoi ? » revient souvent)
            k = cle(x.get('precedente', '') + ' || ' + x['demande']) if x.get('precedente') else cle(x['demande'])
            if k in retires or k in vus:
                continue
            vus.add(k)
            e = {'demande': x['demande'], 'type': x['type'], 'sujet': x['sujet'], 'complexe': bool(x['complexe']),
                 'documents': bool(x['documents']), 'fiche': x['fiche'], 'groupe': x['groupe'], 'rapide_ok': x['rapide_ok']}
            if x.get('precedente'):
                e['precedente'] = x['precedente']; e['precedente_type'] = x['precedente_type']
            ex.append(e)
    # 15 % de chaque groupe mis de côté (au moins 1) : le témoin mesure le modèle sur des demandes qu'il n'a jamais vues.
    random.seed(50)
    groupes = {}
    for x in ex:
        groupes.setdefault(x['groupe'], []).append(x)
    app, tem = [], []
    for g, l in sorted(groupes.items()):
        random.shuffle(l)
        n = max(1, round(len(l) * 0.15)) if len(l) >= 4 else 0
        tem += l[:n]; app += l[n:]
    for chemin, l in ((ENTREE, app), (TEMOIN, tem)):
        with open(chemin, 'w', encoding='utf-8', newline='\n') as f:
            for x in l:
                f.write(json.dumps(x, ensure_ascii=False) + '\n')
    compte = {}
    for x in app:
        compte[x['type']] = compte.get(x['type'], 0) + 1
    dire(f'préparé : {len(app)} pour apprendre, {len(tem)} témoins ; par type : {compte} ; '
         f'ratés du 4B parmi les exemples : {sum(1 for x in app if not x["rapide_ok"])}')


def charger(pour_entrainer=True):
    import torch
    from transformers import AutoTokenizer, AutoModelForImageTextToText, BitsAndBytesConfig
    tok = AutoTokenizer.from_pretrained(BASE)
    q = BitsAndBytesConfig(load_in_4bit=True, bnb_4bit_quant_type='nf4', bnb_4bit_compute_dtype=torch.float32,
                           bnb_4bit_use_double_quant=True, llm_int8_skip_modules=['visual', 'lm_head', 'embed_tokens'],
                           llm_int8_enable_fp32_cpu_offload=True)
    # Essai 1 (18/11) : 6,6 Go sur une carte de 6 Go -> débordement en mémoire vive, 321 s par exemple. Deux gaspillages :
    # la vision (1,3 Go, inutile pour classer du texte) et le dictionnaire de mots en float32 (2,5 Go). La vision reste
    # sur le processeur puis est retirée ; le dictionnaire reste en float16.
    modele = AutoModelForImageTextToText.from_pretrained(BASE, quantization_config=q, dtype=torch.float16,
                                                        device_map={'model.visual': 'cpu', '': 0}, low_cpu_mem_usage=True)
    modele.model.visual = torch.nn.Module()
    return tok, modele


def contenu_utilisateur(x):
    """EXACTEMENT ce que Classer (assistant.ps1) envoie : la demande seule, ou avec la demande précédente (piste 2, 19/11)."""
    if x.get('precedente'):
        return f"Demande précédente : « {x['precedente']} » (traitée en type {x['precedente_type']}).\n\nNouvelle demande : {x['demande']}"
    return x['demande']


def exemples_tokenises(tok, chemin):
    # piste 3 (19/11) : OOTA_CONSIGNE_COURTE=1 -> consigne courte (~10 fois moins de jetons relus par exemple) ;
    # le modèle apprend ce que la longue consigne expliquait. Classer doit alors envoyer la même (OOTA_AIGUILLEUR_COURT=1).
    # 19/11 13 h 30 : OOTA_CONSIGNE_COURTE=2 -> consigne moyenne (noms + première phrase des descriptions des fiches)
    choix = {'1': CONSIGNE_COURTE, '2': os.path.join(TRAVAIL, 'consigne-classer-moyenne.txt')}
    consigne = open(choix.get(os.environ.get('OOTA_CONSIGNE_COURTE', ''), CONSIGNE), encoding='utf-8').read()
    sortie = []
    for ligne in open(chemin, encoding='utf-8'):
        x = json.loads(ligne)
        msgs = [{'role': 'system', 'content': consigne}, {'role': 'user', 'content': contenu_utilisateur(x)}]
        debut = tok.apply_chat_template(msgs, tokenize=False, add_generation_prompt=True, enable_thinking=False)
        fin = reponse(x) + '<|im_end|>'
        a = tok(debut, add_special_tokens=False)['input_ids']
        b = tok(fin, add_special_tokens=False)['input_ids']
        sortie.append((a, b, x))
    return sortie


def avec_lora(modele):
    import torch
    from peft import LoraConfig, get_peft_model
    # (pas prepare_model_for_kbit_training : il passe TOUT en float32, dont le dictionnaire de 248 000 mots)
    for n, p in modele.named_parameters():
        p.requires_grad_(False)
        if p.dtype == torch.float16 and 'embed_tokens' not in n and 'lm_head' not in n:
            p.data = p.data.float()       # petites pièces (normes, convolution…) : calcul en float32 (Pascal)
    emb = modele.get_input_embeddings()
    emb.register_forward_hook(lambda m, i, o: o.float())
    tete = modele.get_output_embeddings()
    tete.register_forward_pre_hook(lambda m, i: (i[0].to(m.weight.dtype),))
    tete.register_forward_hook(lambda m, i, o: o.float())
    modele.gradient_checkpointing_enable(gradient_checkpointing_kwargs={'use_reentrant': False})
    modele.config.use_cache = False
    # Seulement les couches du texte (pas la vision) : toutes les projections linéaires quantifiées.
    noms = set()
    for n, m in modele.named_modules():
        if 'language_model' in n and type(m).__name__ == 'Linear4bit':
            noms.add(n.split('.')[-1])
    motif = r'.*language_model.*\.(' + '|'.join(sorted(noms)) + r')$'
    dire('couches adaptées :', sorted(noms))
    cfg = LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05, target_modules=motif, task_type='CAUSAL_LM')
    return get_peft_model(modele, cfg)


def perte(modele, a, b):
    import torch
    ids = torch.tensor([a + b], device='cuda')
    # Seuls les jetons de la réponse comptent ; on ne calcule les logits que pour eux (vocabulaire de 248 000 mots :
    # les logits de toute la consigne prendraient ~2,7 Go).
    garder = len(b) + 1
    sortie = modele(input_ids=ids, logits_to_keep=garder, use_cache=False)
    logits = sortie.logits[0, :-1].float()
    cible = torch.tensor(b, device='cuda')
    return torch.nn.functional.cross_entropy(logits, cible)


def entrainer(nb_pas=None, epoques=2, accu=8, lr=1e-4):
    import torch
    tok, modele = charger()
    modele = avec_lora(modele)
    donnees = exemples_tokenises(tok, ENTREE)
    dire(f'{len(donnees)} exemples, ~{sum(len(a) + len(b) for a, b, _ in donnees) // len(donnees)} jetons chacun')
    params = [p for p in modele.parameters() if p.requires_grad]
    opt = torch.optim.AdamW(params, lr=lr, weight_decay=0.0)
    total = (len(donnees) * epoques) // accu
    sched = torch.optim.lr_scheduler.LambdaLR(opt, lambda s: min(1.0, (s + 1) / 10) * max(0.05, 1 - s / max(1, total)))
    etat = os.path.join(ADAPTATEUR, 'etat.json')
    # Reprise À L'EXEMPLE PRÈS (l'utilisateur, 18/11 : pouvoir arrêter à tout moment et reprendre là où on s'est arrêté).
    deja, pas = 0, 0
    if nb_pas is None and os.path.exists(etat):
        from peft import set_peft_model_state_dict
        from safetensors.torch import load_file
        e = json.load(open(etat))
        pas = e['pas']; deja = e.get('exemple', pas * accu)
        set_peft_model_state_dict(modele, load_file(os.path.join(ADAPTATEUR, 'adapter_model.safetensors')))
        if os.path.exists(os.path.join(ADAPTATEUR, 'optimiseur.pt')):
            opt.load_state_dict(torch.load(os.path.join(ADAPTATEUR, 'optimiseur.pt')))
        for _ in range(pas):
            sched.step()
        dire(f'reprise à l\'exemple {deja}/{len(donnees) * epoques} (pas {pas})')
    if os.path.exists(STOP):
        os.remove(STOP)                    # une vieille demande d'arrêt ne doit pas couper la nouvelle séance
    modele.train()
    random.seed(1)
    ordre = []
    for _ in range(epoques):
        l = list(range(len(donnees))); random.shuffle(l); ordre += l
    heures = float(os.environ.get('OOTA_HEURES', '0') or 0)
    t0, cumul, enAttente, faits = time.time(), 0.0, 0, 0

    def sauver(i_suivant):
        modele.save_pretrained(ADAPTATEUR)
        torch.save(opt.state_dict(), os.path.join(ADAPTATEUR, 'optimiseur.pt'))
        json.dump({'pas': pas, 'exemple': i_suivant}, open(etat, 'w'))

    for i, k in enumerate(ordre):
        if i < deja:
            continue
        a, b, _ = donnees[k]
        l = perte(modele, a, b) / accu
        l.backward(); cumul += l.item(); enAttente += 1; faits += 1
        dure = time.time() - t0
        arret = os.path.exists(STOP)
        fin_seance = heures and dure + 300 > heures * 3600
        if enAttente == accu or arret or fin_seance or i == len(ordre) - 1:
            # (arrêt au milieu d'un paquet de 8 : on applique quand même ce qui a été appris, rien n'est perdu)
            if enAttente < accu:
                for p in params:
                    if p.grad is not None:
                        p.grad.mul_(accu / enAttente)
            torch.nn.utils.clip_grad_norm_(params, 1.0)
            opt.step(); sched.step(); opt.zero_grad(set_to_none=True)
            pas += 1; enAttente = 0
            reste = (len(ordre) - i - 1) * dure / faits
            dire(f'exemple {i + 1}/{len(ordre)} (pas {pas}) perte {cumul:.4f} | {dure / faits:.0f} s/exemple, reste ~{reste / 3600:.1f} h'
                 f' | mémoire carte max {torch.cuda.max_memory_allocated() / 2**30:.2f} Go')
            cumul = 0.0
            if nb_pas:
                # essai de mesure : jamais de sauvegarde (19/11 : elle écrasait l'adaptateur de la séance en cours)
                if pas >= nb_pas:
                    return
                continue
            sauver(i + 1)
            if arret:
                os.remove(STOP)
                dire(f'arrêt demandé : sauvegardé à l\'exemple {i + 1}/{len(ordre)}, la prochaine séance reprendra ici')
                return
            if fin_seance:
                dire(f'séance finie ({dure / 3600:.1f} h) à l\'exemple {i + 1}/{len(ordre)} : relancer pour continuer')
                return
    modele.save_pretrained(ADAPTATEUR)
    json.dump({'pas': pas, 'exemple': len(ordre), 'fini': True}, open(etat, 'w'))
    dire('entraînement fini')


def fusionner():
    import torch
    from transformers import AutoModelForImageTextToText, AutoTokenizer, AutoProcessor
    from peft import PeftModel
    dire('fusion : chargement du modèle d\'origine en 16 bits (mémoire vive)')
    m = AutoModelForImageTextToText.from_pretrained(BASE, dtype=torch.bfloat16, device_map={'': 'cpu'}, low_cpu_mem_usage=True)
    m = PeftModel.from_pretrained(m, ADAPTATEUR).merge_and_unload()
    m.save_pretrained(FUSION, safe_serialization=True)
    AutoTokenizer.from_pretrained(BASE).save_pretrained(FUSION)
    try:
        AutoProcessor.from_pretrained(BASE).save_pretrained(FUSION)
    except Exception as e:
        dire('processeur non copié :', e)
    for f in ('chat_template.jinja', 'preprocessor_config.json', 'video_preprocessor_config.json'):
        s = os.path.join(BASE, f)
        if os.path.exists(s) and not os.path.exists(os.path.join(FUSION, f)):
            open(os.path.join(FUSION, f), 'wb').write(open(s, 'rb').read())
    dire('fusion écrite dans', FUSION)


if __name__ == '__main__':
    os.makedirs(ADAPTATEUR, exist_ok=True)
    quoi = sys.argv[1] if len(sys.argv) > 1 else ''
    if quoi == 'preparer':
        preparer()
    elif quoi == 'essai':
        entrainer(nb_pas=2, accu=1)
    elif quoi == 'entrainer':
        entrainer(epoques=int(os.environ.get('OOTA_EPOQUES', '2')))
    elif quoi == 'fusionner':
        fusionner()
    else:
        print(__doc__ or 'preparer | essai | entrainer | fusionner')
