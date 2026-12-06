# Modèle libre 8B huihui (05/12/2026)

Depuis le 05/12/2026, le GROS modèle « libre » (décensuré) d'oOTA vient de **huihui-ai** (abliteration), à la demande de l'utilisateur — c'est la même version que celle de son frère. Le PETIT (4B) a été essayé en huihui puis **remis au Heretic Qwen3.5** (l'utilisateur préfère la base 3.5). Secours gardés : `qwen3-8b-libre-heretic` (ancien 8B), `qwen3.5-4b-libre-32k-qwen35` (le 4B actuel).

oOTA utilise le même NOM qu'avant (`qwen3-8b-libre`) : rien à changer dans le code. Seuls les poids changent.

## Pour recréer le 8B huihui sur un PC

8B (Qwen3-8B-abliterated-v2 huihui, Q3_K_M ~4,1 Go pour tenir sur une carte 6 Go) :

    ollama pull hf.co/mradermacher/Huihui-Qwen3-8B-abliterated-v2-GGUF:Q3_K_M
    ollama create qwen3-8b-libre -f Modelfile-qwen3-8b-libre-huihui

Notes :
- Le GGUF HuggingFace du 8B n'embarque pas de template ChatML (Ollama met `{{ .Prompt }}` brut) : le Modelfile `Modelfile-qwen3-8b-libre-huihui` fournit donc le vrai template ChatML Qwen3 (sinon le 8B répond mal via `/api/chat`). Le 4B huihui, lui, a déjà son template.
- Les paramètres repris de l'ancien réglage d'oOTA : 4B `temperature 1, top_k 20, top_p 0.95, num_ctx 32768, presence_penalty 1.5` ; 8B `temperature 0.6, top_k 20, top_p 0.95, min_p 0, repeat_penalty 1, stop <|im_start|>/<|im_end|>`.
- huihui ≠ plus puissant que Heretic : même technique (abliteration, enlever les refus), autre auteur. La capacité tient à la taille du modèle, pas à l'abliteration.
